import { Role } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { PasswordService } from '../auth/password.service';
import { PrismaService } from '../prisma/prisma.service';
import { UsersService } from './users.service';

const existing = {
  id: '00000000-0000-4000-8000-000000000001',
  email: 'fm@test.org',
  fullName: 'FM',
  role: Role.FINANCE_MANAGER,
  isActive: true,
  personId: null,
  passwordHash: '$2b$12$secret',
  createdAt: new Date(),
  updatedAt: new Date(),
};
const actor = { id: '00000000-0000-4000-8000-000000000002', ip: '127.0.0.1' };

/** A Prisma double whose $transaction hands the same `tx` client to the callback. */
function setup(auditFails = false) {
  const tx = {
    user: {
      findUnique: jest.fn().mockResolvedValue(existing),
      update: jest.fn().mockResolvedValue({ ...existing, isActive: false }),
      create: jest.fn().mockResolvedValue(existing),
    },
    refreshToken: { updateMany: jest.fn().mockResolvedValue({ count: 2 }) },
  };
  const prisma = {
    $transaction: jest.fn((fn: (t: typeof tx) => unknown) => fn(tx)),
  } as unknown as PrismaService;
  const record = jest.fn(() =>
    auditFails ? Promise.reject(new Error('audit down')) : Promise.resolve(),
  );
  const audit = { record } as unknown as AuditService;
  const passwords = {
    hash: jest.fn().mockResolvedValue('hash'),
  } as unknown as PasswordService;
  return { tx, record, service: new UsersService(prisma, passwords, audit) };
}

describe('UsersService audit', () => {
  it('update: writes, revokes sessions and audits with the same transaction client', async () => {
    const { tx, record, service } = setup();
    await service.update(existing.id, { isActive: false }, actor);

    expect(tx.user.update).toHaveBeenCalled();
    expect(tx.refreshToken.updateMany).toHaveBeenCalled();
    expect(record).toHaveBeenCalledWith(
      expect.objectContaining({
        action: 'user.updated',
        actorUserId: actor.id,
        before: expect.objectContaining({ isActive: true }) as unknown,
        after: expect.objectContaining({ isActive: false }) as unknown,
      }),
      tx,
    );
    expect(JSON.stringify(record.mock.calls)).not.toContain('passwordHash');
  });

  it('update: a failing audit fails the whole call (the transaction rolls back)', async () => {
    const { service } = setup(true);
    await expect(
      service.update(existing.id, { fullName: 'x' }, actor),
    ).rejects.toThrow('audit down');
  });

  it('create: audits inside the same transaction, never the password', async () => {
    const { tx, record, service } = setup();
    await service.create(
      {
        email: existing.email,
        fullName: 'FM',
        role: Role.FINANCE_MANAGER,
        password: 'a-long-password-123',
      },
      actor,
    );
    expect(record).toHaveBeenCalledWith(
      expect.objectContaining({ action: 'user.created' }),
      tx,
    );
    expect(JSON.stringify(record.mock.calls)).not.toMatch(
      /a-long-password-123|passwordHash/,
    );
  });
});
