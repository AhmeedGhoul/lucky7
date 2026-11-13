import { INestApplication } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { PrismaService } from '../src/prisma/prisma.service';
import { OBJECT_STORAGE } from '../src/storage/object-storage';
import { S3ObjectStorage } from '../src/storage/s3-object-storage';
import { storageFromConfig } from '../src/storage/storage.module';
import { FakeStorage } from './fake-storage';
import { TestData, TestUser } from './helpers';

/**
 * Receipts and proof (P4, R3, decision A17). Runs against the local S3-compatible server
 * (RustFS, docker-compose) when it answers, otherwise against an in-memory fake.
 */
const OFFICE = 'LC | Overhead Costs: (Office)';
const TEN_MB = 10 * 1024 * 1024;

const JPG = Buffer.concat([
  Buffer.from([0xff, 0xd8, 0xff, 0xe0]),
  Buffer.from('jpeg-body'),
]);
const PNG = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  Buffer.from('png-body'),
]);
const PDF = Buffer.from('%PDF-1.7\n% a receipt\n%%EOF\n');

type Body = Record<string, unknown>;
interface AttachmentView {
  id: string;
  fileName: string;
  mimeType: string;
  sizeBytes: number;
  canDelete: boolean;
  uploadedBy: { id: string };
}

/** Real S3 (RustFS) if it answers within a second; creates the test bucket if missing. */
async function realStorageOrNull(): Promise<S3ObjectStorage | null> {
  const config = new ConfigService(process.env);
  const bucket = process.env.S3_BUCKET!;
  try {
    const storage = storageFromConfig(config);
    await storage.ensureBucket(bucket, 1500);
    return storage;
  } catch (err) {
    console.info(
      `attachments e2e: no S3 server (${(err as Error).name}); using the fake storage`,
    );
    return null;
  }
}

describe('Attachments / receipts (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;
  let real: S3ObjectStorage | null;
  let fake: FakeStorage | null = null;

  const http = () => request(app.getHttpServer());
  const createTx = async (body: Body, user: TestUser = vp) =>
    (await http().post('/transactions').set(user.auth).send(body).expect(201))
      .body as Body & { id: string };
  const draft = () =>
    createTx({ type: 'EXPENSE', amount: '12.5', accountId: acc[OFFICE] });
  const doneExpense = async () => {
    const supplier = await data.other('Receipt supplier');
    return createTx({
      type: 'EXPENSE',
      amount: '20',
      accountId: acc[OFFICE],
      paymentSource: 'BANK_2',
      payeeId: supplier.id,
      status: 'DONE',
    });
  };
  const upload = (
    path: string,
    buf: Buffer,
    name: string,
    user: TestUser = vp,
    contentType?: string,
  ) =>
    http()
      .post(path)
      .set(user.auth)
      .attach('file', buf, {
        filename: name,
        contentType: contentType ?? 'image/jpeg',
      });
  const uploadTx = (
    id: string,
    buf: Buffer,
    name: string,
    user?: TestUser,
    ct?: string,
  ) => upload(`/transactions/${id}/attachments`, buf, name, user, ct);
  const audits = (entityId: string) =>
    prisma.auditLog.findMany({
      where: { entityType: 'Attachment', entityId },
      orderBy: { createdAt: 'asc' },
    });

  /** An exchange payment row (posting is covered by exchange-payments.e2e-spec.ts). */
  async function exchangePayment(): Promise<string> {
    const participant = await prisma.exchangeParticipant.create({
      data: {
        applicationId: `att-${randomUUID()}`,
        gisPersonId: 'p',
        fullName: 'Receipt Participant',
        direction: 'ICX',
        gisStatus: 'approved',
        raw: {},
        lastSeenAt: new Date(),
      },
    });
    const collection = await prisma.exchangeCollection.create({
      data: { participantId: participant.id, expectedAmount: '250' },
    });
    const payment = await prisma.exchangePayment.create({
      data: {
        collectionId: collection.id,
        amount: '100',
        date: new Date('2026-11-08'),
        method: 'BANK_1',
        responsibleUserId: fm.id,
        createdById: fm.id,
      },
    });
    return payment.id;
  }

  beforeAll(async () => {
    real = await realStorageOrNull();
    let builder = Test.createTestingModule({ imports: [AppModule] });
    if (!real) {
      fake = new FakeStorage();
      builder = builder.overrideProvider(OBJECT_STORAGE).useValue(fake);
    }
    const moduleRef = await builder.compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    await data.fund(vp, 'BANK_2');
    console.info(
      `attachments e2e: using ${real ? 'the local S3 server (RustFS)' : 'the in-memory fake storage'}`,
    );
  });

  afterAll(async () => {
    await app.close();
  });

  describe('upload: types and size (A17)', () => {
    it.each([
      ['JPG', JPG, 'ticket.jpg', 'image/jpeg'],
      ['PNG', PNG, 'screenshot.png', 'image/png'],
      ['PDF', PDF, 'invoice.pdf', 'application/pdf'],
    ])(
      'accepts a %s, keeps the original name as metadata only',
      async (_l, buf, name, mime) => {
        const tx = await draft();
        const res = await uploadTx(tx.id, buf, name).expect(201);
        const body = res.body as AttachmentView;
        expect(body).toMatchObject({
          fileName: name,
          mimeType: mime,
          sizeBytes: buf.length,
          canDelete: true,
          uploadedBy: { id: vp.id },
        });
        const row = await prisma.attachment.findUniqueOrThrow({
          where: { id: body.id },
        });
        expect(row.storageKey).toMatch(/^attachments\/[0-9a-f-]{36}$/);
        expect(row.storageKey).not.toContain(name);
        expect(JSON.stringify(res.body)).not.toContain(row.storageKey); // never exposed
      },
    );

    it('detects the type by content: a text file named .jpg is rejected (415)', async () => {
      const tx = await draft();
      await uploadTx(
        tx.id,
        Buffer.from('not really a picture'),
        'fake.jpg',
      ).expect(415);
      // An HTML page sent as "application/pdf" is rejected too: the client's type is ignored.
      await uploadTx(
        tx.id,
        Buffer.from('<html></html>'),
        'x.pdf',
        fm,
        'application/pdf',
      ).expect(415);
      expect(
        await prisma.attachment.count({ where: { financialEventId: tx.id } }),
      ).toBe(0);
    });

    it('stores the detected type, not the one the client claims', async () => {
      const tx = await draft();
      const res = await uploadTx(
        tx.id,
        PDF,
        'looks-like.jpg',
        fm,
        'image/jpeg',
      ).expect(201);
      expect((res.body as AttachmentView).mimeType).toBe('application/pdf');
    });

    it('rejects a file over 10 MB (413) and accepts exactly 10 MB', async () => {
      const tx = await draft();
      const big = Buffer.concat([PDF, Buffer.alloc(TEN_MB + 1 - PDF.length)]);
      await uploadTx(tx.id, big, 'big.pdf').expect(413);
      const exact = Buffer.concat([PDF, Buffer.alloc(TEN_MB - PDF.length)]);
      await uploadTx(tx.id, exact, 'exact.pdf').expect(201);
    });

    it('rejects a request without a file (400) and an unknown record (404)', async () => {
      const tx = await draft();
      await http()
        .post(`/transactions/${tx.id}/attachments`)
        .set(vp.auth)
        .expect(400);
      await uploadTx(randomUUID(), JPG, 'a.jpg').expect(404);
    });

    it('needs a login', async () => {
      const tx = await draft();
      await http()
        .post(`/transactions/${tx.id}/attachments`)
        .attach('file', JPG, 'a.jpg')
        .expect(401);
    });
  });

  describe('proof never blocks saving or Done (§7.3)', () => {
    it('a Done transaction without proof is accepted', async () => {
      const tx = await doneExpense();
      expect(tx).toMatchObject({ status: 'DONE', hasProof: false });
    });
  });

  describe('add-only once posted (immutability)', () => {
    it('Draft: proof can be deleted; the stored file goes too', async () => {
      const tx = await draft();
      const a = (await uploadTx(tx.id, JPG, 'a.jpg').expect(201))
        .body as AttachmentView;
      const key = (
        await prisma.attachment.findUniqueOrThrow({ where: { id: a.id } })
      ).storageKey;
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(204);
      expect(
        await prisma.attachment.findUnique({ where: { id: a.id } }),
      ).toBeNull();
      if (fake) expect(fake.objects.has(key)).toBe(false);
    });

    it('Pending: proof can be deleted', async () => {
      const tx = await createTx({
        type: 'EXPENSE',
        amount: '3',
        accountId: acc[OFFICE],
        status: 'PENDING',
      });
      const a = (await uploadTx(tx.id, PNG, 'p.png').expect(201))
        .body as AttachmentView;
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(204);
    });

    it('Done: proof can be ADDED but never deleted (409), even by VP Finance', async () => {
      const tx = await doneExpense();
      const a = (await uploadTx(tx.id, PDF, 'late-receipt.pdf').expect(201))
        .body as AttachmentView;
      expect(a.canDelete).toBe(false);
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(409);
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(409);
      expect(
        await prisma.attachment.findUnique({ where: { id: a.id } }),
      ).not.toBeNull();
      // A second proof is still welcome.
      await uploadTx(tx.id, JPG, 'photo.jpg').expect(201);
    });

    it('a Draft that turns Done keeps its proof, which becomes add-only', async () => {
      const supplier = await data.other('Late supplier');
      const tx = await draft();
      const a = (await uploadTx(tx.id, JPG, 'a.jpg').expect(201))
        .body as AttachmentView;
      await http()
        .patch(`/transactions/${tx.id}`)
        .set(vp.auth)
        .send({ status: 'DONE', paymentSource: 'BANK_2', payeeId: supplier.id })
        .expect(200);
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(409);
      const list = (
        await http()
          .get(`/transactions/${tx.id}/attachments`)
          .set(fm.auth)
          .expect(200)
      ).body as AttachmentView[];
      expect(list.map((x) => [x.id, x.canDelete])).toEqual([[a.id, false]]);
    });
  });

  describe('exchange payments', () => {
    it('accept proof, list it, expose hasProof; delete is always refused', async () => {
      const paymentId = await exchangePayment();
      const a = (
        await upload(
          `/exchange/payments/${paymentId}/attachments`,
          PDF,
          'transfer.pdf',
        ).expect(201)
      ).body as AttachmentView;
      expect(a.canDelete).toBe(false);
      const list = (
        await http()
          .get(`/exchange/payments/${paymentId}/attachments`)
          .set(fm.auth)
          .expect(200)
      ).body as AttachmentView[];
      expect(list).toHaveLength(1);
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(409);
      await upload(
        `/exchange/payments/${randomUUID()}/attachments`,
        PDF,
        'x.pdf',
      ).expect(404);
    });
  });

  describe('signed download URL', () => {
    it('is created per request only after auth + role checks', async () => {
      const tx = await draft();
      const a = (await uploadTx(tx.id, JPG, 'a.jpg').expect(201))
        .body as AttachmentView;
      const signedBefore = fake?.signCalls ?? 0;
      await http().get(`/attachments/${a.id}/url`).expect(401);
      await http()
        .get(`/attachments/${a.id}/url`)
        .set({ Authorization: 'Bearer not-a-real-token' })
        .expect(401);
      if (fake) expect(fake.signCalls).toBe(signedBefore); // nothing signed for refused calls

      const first = (
        await http().get(`/attachments/${a.id}/url`).set(fm.auth).expect(200)
      ).body as { url: string; expiresAt: string };
      expect(first.url).toMatch(/X-Amz-Signature=/);
      expect(first.url).toMatch(/X-Amz-Expires=300/);
      expect(new Date(first.expiresAt).getTime()).toBeGreaterThan(Date.now());
      await http()
        .get(`/attachments/${randomUUID()}/url`)
        .set(fm.auth)
        .expect(404);

      if (real) {
        // The signed link really serves the bytes, with the original name.
        const res = await fetch(first.url);
        expect(res.status).toBe(200);
        expect(Buffer.from(await res.arrayBuffer()).equals(JPG)).toBe(true);
        expect(res.headers.get('content-disposition')).toContain('a.jpg');
        // Without a signature the object is private.
        const unsigned = first.url.split('?')[0];
        expect((await fetch(unsigned)).status).toBe(403);
      }
    });
  });

  describe('audit', () => {
    it('records upload, download URL and delete with actor, before/after', async () => {
      const tx = await draft();
      const a = (await uploadTx(tx.id, JPG, 'audited.jpg').expect(201))
        .body as AttachmentView;
      await http().get(`/attachments/${a.id}/url`).set(vp.auth).expect(200);
      await http().delete(`/attachments/${a.id}`).set(vp.auth).expect(204);
      const rows = await audits(a.id);
      expect(rows.map((r) => [r.action, r.actorUserId])).toEqual([
        ['attachment.uploaded', vp.id],
        ['attachment.download_url_issued', vp.id],
        ['attachment.deleted', vp.id],
      ]);
      expect(rows[0].after).toMatchObject({
        fileName: 'audited.jpg',
        mimeType: 'image/jpeg',
        financialEventId: tx.id,
      });
      expect(rows[2].before).toMatchObject({
        id: a.id,
        fileName: 'audited.jpg',
      });
      expect(rows.every((r) => r.source === 'APP')).toBe(true);
    });
  });

  describe('hasProof filter keeps working', () => {
    it('lists transactions with and without proof', async () => {
      const marker = `proof-${randomUUID().slice(0, 8)}`;
      const withProof = await createTx({
        type: 'EXPENSE',
        amount: '1',
        accountId: acc[OFFICE],
        description: marker,
      });
      await createTx({
        type: 'EXPENSE',
        amount: '2',
        accountId: acc[OFFICE],
        description: marker,
      });
      await uploadTx(withProof.id, PNG, 'p.png').expect(201);
      const list = async (hasProof: string) =>
        (
          await http()
            .get('/transactions')
            .query({ q: marker, hasProof })
            .set(fm.auth)
            .expect(200)
        ).body as { total: number; items: { id: string; hasProof: boolean }[] };
      const yes = await list('true');
      expect(yes.items.map((i) => i.id)).toEqual([withProof.id]);
      expect(yes.items[0].hasProof).toBe(true);
      expect((await list('false')).total).toBe(1);
    });
  });
});
