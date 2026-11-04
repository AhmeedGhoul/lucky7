import { BadRequestException, Injectable } from '@nestjs/common';
import { NormalBalance, Prisma } from '@prisma/client';
import { LedgerService } from '../ledger/ledger.service';
import {
  LedgerValidationError,
  LineInput,
  toMoney,
} from '../ledger/ledger.validation';

/**
 * Balances that may never go below zero, by systemKey:
 * - the three cash locations (decided with the user: no book overdraft);
 * - what a member holds or was advanced (they can't hand over / spend more than that);
 * - what the LC owes a member or a lender (it can't repay more than it owes).
 * The suspense and equity accounts are not guarded.
 */
export const GUARDED_ACCOUNTS: Readonly<Record<string, string>> = {
  BANK_1: 'Bank Account 1',
  BANK_2: 'Bank Account 2',
  PETTY_CASH: 'Petty Cash',
  MEMBER_HELD_FUNDS: 'member-held LC funds',
  MEMBER_ADVANCES: 'open advance',
  OWED_TO_MEMBERS: 'amount owed by the LC',
  LOANS_PAYABLE: 'loan owed by the LC',
};

interface GuardedAccount {
  id: string;
  systemKey: string;
  normalBalance: NormalBalance;
}

/** One balance that a set of journal lines would reduce. */
interface Reduction {
  account: GuardedAccount;
  personId: string | null;
  amount: Prisma.Decimal;
}

/**
 * The single place that decides whether money may leave a balance.
 * Used by BOTH the transaction book and treasury operations (and their reversals),
 * so every path applies the same rule with the same error message.
 */
@Injectable()
export class TreasuryGuard {
  constructor(private readonly ledger: LedgerService) {}

  /**
   * Throws 400 if posting `lines` would make any guarded balance negative.
   * Must run inside the posting transaction, before LedgerService.postEntry.
   * Takes a Postgres advisory lock per affected balance (released at commit), so two
   * concurrent withdrawals can't both pass the check.
   */
  async assertNoOverdraw(
    tx: Prisma.TransactionClient,
    lines: LineInput[],
  ): Promise<void> {
    const reductions = await this.reductions(tx, lines);
    // Lock in a stable order so two operations can never deadlock each other.
    const sorted = [...reductions].sort((a, b) =>
      lockKey(a).localeCompare(lockKey(b)),
    );
    for (const r of sorted) await this.lock(tx, lockKey(r));

    for (const r of sorted) {
      const balance = await this.ledger.balanceIn(tx, r.account, {
        personId: r.personId ?? undefined,
      });
      if (balance.lessThan(r.amount)) {
        throw new BadRequestException(await this.message(tx, r, balance));
      }
    }
  }

  /** Locks one balance (e.g. a member's "owed" balance) without checking it. */
  async lock(tx: Prisma.TransactionClient, key: string): Promise<void> {
    // hashtextextended gives a 64-bit key; the lock is held until the transaction ends.
    await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${key}, 0))`;
  }

  /** The lock key of a member's balance on a control account (shared with services that lock first). */
  static memberKey(accountId: string, personId: string): string {
    return `${accountId}:${personId}`;
  }

  private async reductions(
    tx: Prisma.TransactionClient,
    lines: LineInput[],
  ): Promise<Reduction[]> {
    const accounts = await tx.chartOfAccount.findMany({
      where: { systemKey: { in: Object.keys(GUARDED_ACCOUNTS) } },
      select: { id: true, systemKey: true, normalBalance: true },
    });
    const byId = new Map(
      accounts
        .filter((a): a is GuardedAccount => a.systemKey !== null)
        .map((a) => [a.id, a]),
    );

    // Net effect per (account, person): a line on the "decreasing" side reduces the balance.
    const net = new Map<string, Reduction>();
    for (const line of lines) {
      const account = byId.get(line.accountId);
      if (!account) continue;
      const debit = money(line.debit);
      const credit = money(line.credit);
      const decrease =
        account.normalBalance === NormalBalance.DEBIT
          ? credit.minus(debit)
          : debit.minus(credit);
      const personId = line.personId ?? null;
      const key = `${account.id}:${personId ?? ''}`;
      const current = net.get(key);
      net.set(key, {
        account,
        personId,
        amount: (current?.amount ?? new Prisma.Decimal(0)).plus(decrease),
      });
    }
    return [...net.values()].filter((r) => r.amount.greaterThan(0));
  }

  private async message(
    tx: Prisma.TransactionClient,
    r: Reduction,
    balance: Prisma.Decimal,
  ): Promise<string> {
    const label = GUARDED_ACCOUNTS[r.account.systemKey];
    const figures = `(book ${balance.toFixed(3)}, requested ${r.amount.toFixed(3)})`;
    if (!r.personId) return `Insufficient balance in ${label} ${figures}`;
    const person = await tx.person.findUnique({
      where: { id: r.personId },
      select: { fullName: true },
    });
    return `Insufficient ${label} for ${person?.fullName ?? 'this person'} ${figures}`;
  }
}

function lockKey(r: Reduction): string {
  return r.personId
    ? TreasuryGuard.memberKey(r.account.id, r.personId)
    : r.account.id;
}

function money(value: LineInput['debit']): Prisma.Decimal {
  try {
    return toMoney(value);
  } catch (e) {
    if (e instanceof LedgerValidationError)
      throw new BadRequestException(e.message);
    throw e;
  }
}
