import { ForbiddenException, Injectable, OnModuleInit } from '@nestjs/common';
import { ApprovalKind, MovementType, Prisma } from '@prisma/client';
import {
  ApprovalActor,
  ApprovalsService,
  needsApproval,
} from '../approvals/approvals.service';
import { LOCATION_LABELS, type TreasuryLocation } from './locations';
import { TreasuryService } from './treasury.service';

/** The treasury operations a Finance Manager sends for approval (V17). */
export const TREASURY_OPS = [
  'transfer',
  'deposit',
  'withdrawal',
  'handover',
  'reimbursement',
  'advance',
  'advanceReturn',
] as const;
export type TreasuryOp = (typeof TREASURY_OPS)[number];

type Body = Record<string, unknown>;

const where = (l: unknown) =>
  typeof l === 'string' && l in LOCATION_LABELS
    ? LOCATION_LABELS[l as TreasuryLocation]
    : '';

/** One line for the approvals list, e.g. "Transfer 100.000 TND Bank Account 1 → Bank Account 2". */
export function treasurySummary(op: TreasuryOp, dto: Body): string {
  const amount =
    typeof dto.amount === 'string'
      ? `${new Prisma.Decimal(dto.amount).toFixed(3)} TND`
      : '';
  const cash =
    dto.nature === 'TRANSFER' && dto.counterLocation === 'PETTY_CASH';
  switch (op) {
    case 'transfer':
      return `Transfer ${amount} ${where(dto.fromLocation)} → ${where(dto.toLocation)}`;
    case 'deposit':
      return cash
        ? `Cash deposit ${amount} Petty Cash → ${where(dto.location)}`
        : `Deposit ${amount} to ${where(dto.location)}`;
    case 'withdrawal':
      return cash
        ? `Cash withdrawal ${amount} ${where(dto.location)} → Petty Cash`
        : `Withdrawal ${amount} from ${where(dto.location)}`;
    case 'handover':
      return `Handover ${amount} to ${where(dto.toLocation)}`;
    case 'reimbursement':
      return `Reimbursement from ${where(dto.fromLocation)}`;
    case 'advance':
      return `Advance ${amount} from ${where(dto.fromLocation)}`;
    case 'advanceReturn':
      return `Advance returned ${amount} to ${where(dto.toLocation)}`;
  }
}

/**
 * V17 for the treasury: a Finance Manager's operation becomes an approval request; VP Finance's
 * approval runs the same TreasuryService call as the requester (same checks, one posting).
 */
@Injectable()
export class TreasuryApprovals implements OnModuleInit {
  constructor(
    private readonly treasury: TreasuryService,
    private readonly approvals: ApprovalsService,
  ) {}

  onModuleInit(): void {
    this.approvals.register(
      ApprovalKind.TREASURY_OPERATION,
      async (payload, actor) =>
        (await this.apply(payload.op as TreasuryOp, payload.dto as Body, actor))
          .id,
    );
    this.approvals.register(
      ApprovalKind.MOVEMENT_REVERSE,
      async (payload, actor, req) => {
        await this.treasury.reverseMovement(
          req.targetId!,
          typeof payload.reason === 'string' ? payload.reason : '',
          actor,
        );
        return req.targetId;
      },
    );
  }

  /** Runs [op] now, or (Finance Manager) asks VP Finance first: then returns `{ approval }`. */
  async run(op: TreasuryOp, dto: object, actor: ApprovalActor) {
    if (!needsApproval(actor)) return this.apply(op, dto as Body, actor);
    const body = JSON.parse(JSON.stringify(dto)) as Prisma.JsonObject;
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.TREASURY_OPERATION,
        payload: { op, dto: body },
        summary: treasurySummary(op, body),
        amount: typeof body.amount === 'string' ? body.amount : null,
      },
      actor,
    );
    return { approval };
  }

  async reverse(id: string, reason: string, actor: ApprovalActor) {
    if (!needsApproval(actor))
      return this.treasury.reverseMovement(id, reason, actor);
    const movement = await this.treasury.getMovement(id);
    // Opening balances are VP Finance's own: refused now, not queued for approval.
    if (movement.type === MovementType.OPENING_BALANCE)
      throw new ForbiddenException(
        'Only VP Finance can reverse an opening balance',
      );
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.MOVEMENT_REVERSE,
        targetId: id,
        payload: { reason },
        summary: `Reverse: ${movement.type.toLowerCase().replace(/_/g, ' ')} ${movement.amount} TND`,
        amount: movement.amount,
      },
      actor,
    );
    return { approval };
  }

  private apply(op: TreasuryOp, dto: Body, actor: ApprovalActor) {
    const t = this.treasury;
    switch (op) {
      case 'transfer':
        return t.transfer(dto as never, actor);
      case 'deposit':
        return t.deposit(dto as never, actor);
      case 'withdrawal':
        return t.withdrawal(dto as never, actor);
      case 'handover':
        return t.handover(dto as never, actor);
      case 'reimbursement':
        return t.reimbursement(dto as never, actor);
      case 'advance':
        return t.advance(dto as never, actor);
      case 'advanceReturn':
        return t.advanceReturn(dto as never, actor);
    }
  }
}
