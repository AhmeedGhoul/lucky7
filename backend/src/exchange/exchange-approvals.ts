import { Injectable, OnModuleInit } from '@nestjs/common';
import { ApprovalKind, Prisma } from '@prisma/client';
import {
  ApprovalActor,
  ApprovalsService,
  needsApproval,
} from '../approvals/approvals.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreateExchangePaymentDto,
  ReapprovalDto,
  UpdateCollectionDto,
} from './dto/exchange.dto';
import { ExchangePaymentsService } from './exchange-payments.service';
import { ExchangeService } from './exchange.service';

const METHOD: Record<string, string> = {
  BANK_1: 'Bank 1',
  BANK_2: 'Bank 2',
  CASH: 'Cash',
};

const text = (v: unknown) => (typeof v === 'string' ? v : '');

/**
 * V17 for exchange participants: a Finance Manager's payment, payment reversal or contract
 * answer waits for VP Finance. Approving runs the same ExchangePaymentsService call as the
 * requester. Every request carries its participantId so the participant screen can show it.
 */
@Injectable()
export class ExchangeApprovals implements OnModuleInit {
  constructor(
    private readonly payments: ExchangePaymentsService,
    private readonly exchange: ExchangeService,
    private readonly approvals: ApprovalsService,
    private readonly prisma: PrismaService,
  ) {}

  onModuleInit(): void {
    this.approvals.register(ApprovalKind.EXCHANGE_PAYMENT, async (p, actor) => {
      await this.payments.create(
        text(p.participantId),
        p.dto as unknown as CreateExchangePaymentDto,
        actor,
      );
    });
    this.approvals.register(
      ApprovalKind.EXCHANGE_PAYMENT_REVERSE,
      async (p, actor, req) => {
        await this.payments.reverse(req.targetId!, text(p.reason), actor);
        return req.targetId;
      },
    );
    this.approvals.register(
      ApprovalKind.EXCHANGE_CONTRACT,
      async (p, actor) => {
        await this.payments.updateCollection(
          text(p.participantId),
          p.dto as unknown as UpdateCollectionDto,
          actor,
        );
      },
    );
    this.approvals.register(
      ApprovalKind.EXCHANGE_REAPPROVAL,
      async (p, actor) => {
        await this.payments.setReapproval(
          text(p.participantId),
          p.dto as unknown as ReapprovalDto,
          actor,
        );
      },
    );
  }

  async payment(
    participantId: string,
    dto: CreateExchangePaymentDto,
    actor: ApprovalActor,
  ) {
    if (!needsApproval(actor))
      return this.payments.create(participantId, dto, actor);
    const p = await this.exchange.get(participantId); // 404 before asking
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.EXCHANGE_PAYMENT,
        payload: { participantId, dto: plain(dto) },
        summary: `Exchange payment ${new Prisma.Decimal(dto.amount).toFixed(3)} TND (${METHOD[dto.method]}) · ${p.fullName}`,
        amount: dto.amount,
      },
      actor,
    );
    return { ...(await this.exchange.get(participantId)), approval };
  }

  async reversePayment(
    paymentId: string,
    reason: string,
    actor: ApprovalActor,
  ) {
    if (!needsApproval(actor))
      return this.payments.reverse(paymentId, reason, actor);
    const pay = await this.prisma.exchangePayment.findUniqueOrThrow({
      where: { id: paymentId },
      include: { collection: { include: { participant: true } } },
    });
    const participantId = pay.collection.participantId;
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.EXCHANGE_PAYMENT_REVERSE,
        targetId: paymentId,
        payload: { participantId, reason },
        summary: `Reverse exchange payment ${pay.amount.toFixed(3)} TND · ${pay.collection.participant.fullName}`,
        amount: pay.amount,
      },
      actor,
    );
    return { ...(await this.exchange.get(participantId)), approval };
  }

  /** V22: re-approved / reported to the National Committee. A Finance Manager's answer waits for VP Finance. */
  async reapproval(
    participantId: string,
    dto: ReapprovalDto,
    actor: ApprovalActor,
  ) {
    if (!needsApproval(actor))
      return this.payments.setReapproval(participantId, dto, actor);
    const p = await this.exchange.get(participantId); // 404 before asking
    const what =
      dto.reapproved === true
        ? 'Re-approved (amount due 0)'
        : dto.reapproved === false
          ? 'Undo re-approved'
          : dto.reportedToNc
            ? 'Reported to the DM'
            : 'Not reported to the DM';
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.EXCHANGE_REAPPROVAL,
        targetId: participantId,
        payload: { participantId, dto: plain(dto) },
        summary: `${what} · ${p.fullName}`,
      },
      actor,
    );
    return { ...(await this.exchange.get(participantId)), approval };
  }

  /** The amount due is VP Finance's own (A26): only the contract answer is sent for approval. */
  async collection(
    participantId: string,
    dto: UpdateCollectionDto,
    actor: ApprovalActor,
  ) {
    if (!needsApproval(actor) || dto.expectedAmount !== undefined)
      return this.payments.updateCollection(participantId, dto, actor);
    const p = await this.exchange.get(participantId);
    const answer =
      dto.contractSigned === true
        ? 'Yes'
        : dto.contractSigned === false
          ? 'No'
          : 'holder';
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.EXCHANGE_CONTRACT,
        targetId: participantId,
        payload: { participantId, dto: plain(dto) },
        summary: `Contract signed: ${answer} · ${p.fullName}`,
      },
      actor,
    );
    return { ...(await this.exchange.get(participantId)), approval };
  }
}

function plain(dto: object): Prisma.JsonObject {
  return JSON.parse(JSON.stringify(dto)) as Prisma.JsonObject;
}
