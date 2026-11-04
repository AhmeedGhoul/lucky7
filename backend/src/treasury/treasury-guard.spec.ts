import { BadRequestException } from '@nestjs/common';
import { NormalBalance, Prisma } from '@prisma/client';
import { LedgerService } from '../ledger/ledger.service';
import { TreasuryGuard } from './treasury-guard';

/** A fake transaction client with just what the guard uses. */
function fakeTx() {
  return {
    chartOfAccount: {
      findMany: jest.fn().mockResolvedValue([
        {
          id: 'petty',
          systemKey: 'PETTY_CASH',
          normalBalance: NormalBalance.DEBIT,
        },
        {
          id: 'held',
          systemKey: 'MEMBER_HELD_FUNDS',
          normalBalance: NormalBalance.DEBIT,
        },
        {
          id: 'owed',
          systemKey: 'OWED_TO_MEMBERS',
          normalBalance: NormalBalance.CREDIT,
        },
      ]),
    },
    person: { findUnique: jest.fn().mockResolvedValue({ fullName: 'Ali' }) },
    $executeRaw: jest.fn().mockResolvedValue(1),
  } as unknown as Prisma.TransactionClient & { $executeRaw: jest.Mock };
}

function guardWithBalances(balances: Record<string, string>) {
  const ledger = {
    balanceIn: jest.fn(
      (_tx: unknown, account: { id: string }, opts: { personId?: string }) =>
        Promise.resolve(
          new Prisma.Decimal(
            balances[`${account.id}:${opts.personId ?? ''}`] ?? '0',
          ),
        ),
    ),
  } as unknown as LedgerService;
  return new TreasuryGuard(ledger);
}

describe('TreasuryGuard.assertNoOverdraw', () => {
  it('allows spending up to the exact balance', async () => {
    const guard = guardWithBalances({ 'petty:': '100' });
    await expect(
      guard.assertNoOverdraw(fakeTx(), [
        { accountId: 'expense', debit: '100' },
        { accountId: 'petty', credit: '100' },
      ]),
    ).resolves.toBeUndefined();
  });

  it('refuses taking more than the location holds, with a clear message', async () => {
    const guard = guardWithBalances({ 'petty:': '120' });
    await expect(
      guard.assertNoOverdraw(fakeTx(), [
        { accountId: 'expense', debit: '200' },
        { accountId: 'petty', credit: '200' },
      ]),
    ).rejects.toThrow(
      new BadRequestException(
        'Insufficient balance in Petty Cash (book 120.000, requested 200.000)',
      ),
    );
  });

  it('ignores lines that INCREASE a guarded balance (money coming in)', async () => {
    const guard = guardWithBalances({});
    await expect(
      guard.assertNoOverdraw(fakeTx(), [
        { accountId: 'petty', debit: '500' },
        { accountId: 'revenue', credit: '500' },
      ]),
    ).resolves.toBeUndefined();
  });

  it('checks member balances per person: a handover above what the member holds fails', async () => {
    const guard = guardWithBalances({ 'held:ali': '100' });
    await expect(
      guard.assertNoOverdraw(fakeTx(), [
        { accountId: 'petty', debit: '150' },
        { accountId: 'held', personId: 'ali', credit: '150' },
      ]),
    ).rejects.toThrow(
      'Insufficient member-held LC funds for Ali (book 100.000, requested 150.000)',
    );
  });

  it('credit-normal balances decrease with a debit: reimbursing more than owed fails', async () => {
    const guard = guardWithBalances({ 'owed:ali': '50', 'petty:': '1000' });
    await expect(
      guard.assertNoOverdraw(fakeTx(), [
        { accountId: 'owed', personId: 'ali', debit: '80' },
        { accountId: 'petty', credit: '80' },
      ]),
    ).rejects.toThrow(/amount owed by the LC for Ali/);
  });

  it('takes one advisory lock per reduced balance', async () => {
    const tx = fakeTx();
    const guard = guardWithBalances({ 'owed:ali': '80', 'petty:': '80' });
    await guard.assertNoOverdraw(tx, [
      { accountId: 'owed', personId: 'ali', debit: '80' },
      { accountId: 'petty', credit: '80' },
    ]);
    expect(tx.$executeRaw).toHaveBeenCalledTimes(2);
  });
});
