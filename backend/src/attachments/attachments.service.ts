import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  UnsupportedMediaTypeException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Prisma } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import { AuditService } from '../audit/audit.service';
import type { AuthUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import { OBJECT_STORAGE, type ObjectStorage } from '../storage/object-storage';
import { type AttachmentParent, canDeleteAttachment } from './attachment-rules';
import {
  cleanFileName,
  detectFileType,
  MAX_ATTACHMENT_BYTES,
} from './file-type';

const ENTITY = 'Attachment';

export interface Actor {
  user: AuthUser;
  ip: string | null;
}

/** The record a receipt hangs off, by route. */
export type ParentRef =
  | { kind: 'TRANSACTION'; id: string }
  | { kind: 'EXCHANGE_PAYMENT'; id: string };

/** What an uploaded file looks like after multer (memory storage). */
export interface UploadedFileLike {
  buffer: Buffer;
  originalname?: string;
  size: number;
}

const select = {
  id: true,
  fileName: true,
  mimeType: true,
  sizeBytes: true,
  createdAt: true,
  financialEventId: true,
  exchangePaymentId: true,
  uploadedBy: { select: { id: true, fullName: true } },
} satisfies Prisma.AttachmentSelect;
type Row = Prisma.AttachmentGetPayload<{ select: typeof select }>;

export interface AttachmentView {
  id: string;
  fileName: string;
  mimeType: string;
  sizeBytes: number;
  createdAt: Date;
  uploadedBy: { id: string; fullName: string };
  /** Whether this user may delete it now (Draft / Pending only). The backend re-checks. */
  canDelete: boolean;
}

/** Receipts and proof (R3, decision A17). Files are private; access is per-request signed URLs. */
@Injectable()
export class AttachmentsService {
  private readonly logger = new Logger(AttachmentsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
    private readonly config: ConfigService,
    @Inject(OBJECT_STORAGE) private readonly storage: ObjectStorage,
  ) {}

  async list(ref: ParentRef): Promise<AttachmentView[]> {
    const parent = await this.loadParent(this.prisma, ref);
    const rows = await this.prisma.attachment.findMany({
      where: whereParent(ref),
      select,
      orderBy: { createdAt: 'asc' },
    });
    return rows.map((r) => view(r, parent));
  }

  async upload(
    ref: ParentRef,
    file: UploadedFileLike | undefined,
    actor: Actor,
  ): Promise<AttachmentView> {
    if (!file || !file.buffer || file.size === 0) {
      throw new BadRequestException('Attach a file in the "file" field');
    }
    // Multer already stops bigger uploads with 413; this re-check keeps the rule in one place.
    if (file.size > MAX_ATTACHMENT_BYTES) {
      throw new BadRequestException('The file is larger than 10 MB');
    }
    const mimeType = detectFileType(file.buffer);
    if (!mimeType) {
      throw new UnsupportedMediaTypeException(
        'Only JPG, PNG or PDF files are accepted',
      );
    }
    await this.loadParent(this.prisma, ref); // 404 before writing anything to storage

    const storageKey = `attachments/${randomUUID()}`;
    const fileName = cleanFileName(file.originalname, mimeType);
    await this.storage.put(storageKey, file.buffer, mimeType);

    try {
      return await this.prisma.$transaction(async (tx) => {
        const parent = await this.loadParent(tx, ref);
        const row = await tx.attachment.create({
          data: {
            storageKey,
            fileName,
            mimeType,
            sizeBytes: file.size,
            uploadedById: actor.user.id,
            ...parentData(ref),
          },
          select,
        });
        await this.audit.record(
          {
            ...this.auditBase(actor, row.id),
            action: 'attachment.uploaded',
            after: auditJson(row, ref, storageKey),
          },
          tx,
        );
        return view(row, parent);
      });
    } catch (err) {
      // Nothing points at the object: remove it so storage holds no orphan.
      await this.storage
        .delete(storageKey)
        .catch(() => this.logger.warn(`Orphan object left: ${storageKey}`));
      throw err;
    }
  }

  /** A short-lived link, made for this request only, after auth + role checks (guards). */
  async downloadUrl(
    id: string,
    actor: Actor,
  ): Promise<{ url: string; expiresAt: Date }> {
    const row = await this.prisma.attachment.findUnique({
      where: { id },
      select: { ...select, storageKey: true },
    });
    if (!row || !refOf(row))
      throw new NotFoundException('Attachment not found');
    const ttl = this.config.get<number>('S3_SIGNED_URL_TTL', 300);
    const url = await this.storage.signedGetUrl(row.storageKey, {
      expiresInSeconds: ttl,
      downloadName: row.fileName,
      contentType: row.mimeType,
    });
    await this.audit.record({
      ...this.auditBase(actor, row.id),
      action: 'attachment.download_url_issued',
      after: { expiresInSeconds: ttl, ...parentJson(refOf(row)!) },
    });
    return { url, expiresAt: new Date(Date.now() + ttl * 1000) };
  }

  async remove(id: string, actor: Actor): Promise<void> {
    const storageKey = await this.prisma.$transaction(async (tx) => {
      const row = await tx.attachment.findUnique({
        where: { id },
        select: { ...select, storageKey: true },
      });
      const ref = row && refOf(row);
      if (!row || !ref) throw new NotFoundException('Attachment not found');
      // Locks the transaction row, so it can't turn Done while its proof is being removed.
      const parent = await this.loadParent(tx, ref, { lock: true });
      if (!canDeleteAttachment(parent)) {
        throw new ConflictException(
          'Proof on Done records can only be added, never replaced or deleted',
        );
      }
      await tx.attachment.delete({ where: { id } });
      await this.audit.record(
        {
          ...this.auditBase(actor, id),
          action: 'attachment.deleted',
          before: auditJson(row, ref, row.storageKey),
        },
        tx,
      );
      return row.storageKey;
    });
    // After the commit: if this fails the file is only an unreachable orphan, never a lost receipt.
    await this.storage
      .delete(storageKey)
      .catch(() => this.logger.warn(`Orphan object left: ${storageKey}`));
  }

  private async loadParent(
    tx: Prisma.TransactionClient,
    ref: ParentRef,
    opts: { lock?: boolean } = {},
  ): Promise<AttachmentParent> {
    if (ref.kind === 'TRANSACTION') {
      if (opts.lock) {
        await tx.$queryRaw`SELECT id FROM financial_events WHERE id = ${ref.id}::uuid FOR UPDATE`;
      }
      const ev = await tx.financialEvent.findUnique({
        where: { id: ref.id },
        select: { status: true },
      });
      if (!ev) throw new NotFoundException('Transaction not found');
      return { kind: 'TRANSACTION', status: ev.status };
    }
    const p = await tx.exchangePayment.findUnique({
      where: { id: ref.id },
      select: { id: true },
    });
    if (!p) throw new NotFoundException('Exchange payment not found');
    return { kind: 'EXCHANGE_PAYMENT' };
  }

  private auditBase(actor: Actor, entityId: string) {
    return {
      actorUserId: actor.user.id,
      entityType: ENTITY,
      entityId,
      ipAddress: actor.ip,
    };
  }
}

function whereParent(ref: ParentRef): Prisma.AttachmentWhereInput {
  return ref.kind === 'TRANSACTION'
    ? { financialEventId: ref.id }
    : { exchangePaymentId: ref.id };
}

function parentData(ref: ParentRef) {
  return ref.kind === 'TRANSACTION'
    ? { financialEventId: ref.id }
    : { exchangePaymentId: ref.id };
}

function refOf(
  row: Pick<Row, 'financialEventId' | 'exchangePaymentId'>,
): ParentRef | null {
  if (row.financialEventId)
    return { kind: 'TRANSACTION', id: row.financialEventId };
  if (row.exchangePaymentId)
    return { kind: 'EXCHANGE_PAYMENT', id: row.exchangePaymentId };
  return null; // reconciliation / movement proof: not served by this API yet
}

function parentJson(ref: ParentRef) {
  return ref.kind === 'TRANSACTION'
    ? { financialEventId: ref.id }
    : { exchangePaymentId: ref.id };
}

function auditJson(
  row: Row,
  ref: ParentRef,
  storageKey: string,
): Prisma.InputJsonValue {
  return {
    id: row.id,
    fileName: row.fileName,
    mimeType: row.mimeType,
    sizeBytes: row.sizeBytes,
    storageKey,
    ...parentJson(ref),
  };
}

function view(row: Row, parent: AttachmentParent): AttachmentView {
  return {
    id: row.id,
    fileName: row.fileName,
    mimeType: row.mimeType,
    sizeBytes: row.sizeBytes,
    createdAt: row.createdAt,
    uploadedBy: row.uploadedBy,
    canDelete: canDeleteAttachment(parent),
  };
}
