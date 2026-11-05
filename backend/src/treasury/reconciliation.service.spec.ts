import { Prisma } from '@prisma/client';
import type { AuditService } from '../audit/audit.service';
import type { LedgerService } from '../ledger/ledger.service';
import type { PrismaService } from '../prisma/prisma.service';
import { ReconciliationService } from './reconciliation.service';
import type { TreasuryGuard } from './treasury-guard';
import type { Actor } from './treasury.service';

/**
 * M4: the expected (book) balance must be read inside the transaction, after locking the location,
 * so a movement committed at the same moment can't be missed.
 */
describe('ReconciliationService.create (M4)', () => {
  it('locks the location, then reads the book balance with the transaction client', async () => {
    const calls: string[] = [];
    const account = { id: 'bank1', systemKey: 'BANK_1' };
    const stop = new Error('stop after create');
    const tx = {
      reconciliation: {
        create: jest.fn((args: unknown) => {
          calls.push('create');
          void args;
          return Promise.reject(stop);
        }),
      },
    };
    const prisma = {
      chartOfAccount: {
        findUniqueOrThrow: jest.fn().mockResolvedValue(account),
      },
      $transaction: jest.fn((fn: (t: typeof tx) => Promise<unknown>) => fn(tx)),
    } as unknown as PrismaService;
    const guard = {
      lock: jest.fn((t: unknown, key: string) => {
        calls.push(`lock:${key}`);
        expect(t).toBe(tx);
        return Promise.resolve();
      }),
    } as unknown as TreasuryGuard;
    const ledger = {
      balanceIn: jest.fn((client: unknown) => {
        calls.push('balance');
        expect(client).toBe(tx);
        return Promise.resolve(new Prisma.Decimal('100.500'));
      }),
    } as unknown as LedgerService;
    const clock = { now: () => new Date('2026-11-05T10:00:00Z') };
    const service = new ReconciliationService(
      prisma,
      ledger,
      guard,
      {} as AuditService,
      clock,
    );

    await expect(
      service.create(
        { location: 'BANK_1', countedBalance: '90.500' } as never,
        { user: { id: 'u1' } } as unknown as Actor,
      ),
    ).rejects.toBe(stop);

    expect(calls).toEqual(['lock:bank1', 'balance', 'create']);
    const data = (
      tx.reconciliation.create.mock.calls[0][0] as {
        data: Record<string, Prisma.Decimal>;
      }
    ).data;
    expect(data.expectedBalance.toFixed(3)).toBe('100.500');
    expect(data.difference.toFixed(3)).toBe('-10.000');
  });
});
