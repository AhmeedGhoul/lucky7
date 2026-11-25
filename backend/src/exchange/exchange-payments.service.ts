import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { JournalSourceType, PersonType, Prisma, Role } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { parseDateOnly, todayIn } from '../common/dates';
import { LedgerService } from '../ledger/ledger.service';
import { PrismaService } from '../prisma/prisma.service';
import { loadPostingAccounts } from '../transactions/posting';
import { TreasuryGuard } from '../treasury/treasury-guard';
import {
  CreateExchangePaymentDto,
  ReapprovalDto,
  UpdateCollectionDto,
} from './dto/exchange.dto';
import { ExchangeService } from './exchange.service';
import { REVIEW } from './map-application';
import { paymentLines } from './payment-posting';

export interface Actor {
  user: AuthUser;
  ip: string | null;
}

const ZERO = new Prisma.Decimal(0);

/**
 * Exchange payments (VP §8, R10). A payment is Finance input: it posts exactly one balanced
 * journal entry (EXCHANGE_PAYMENT). The amount due itself never posts. A correction is a
 * reversal entry with a reason, never a delete.
 */
@Injectable()
export class ExchangePaymentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
    private readonly guard: TreasuryGuard,
    private readonly audit: AuditService,
    private readonly clock: Clock,
    private readonly exchange: ExchangeService,
  ) {}

  async create(
    participantId: string,
    dto: CreateExchangePaymentDto,
    actor: Actor,
  ) {
    const memberId = dto.collectedByMemberId ?? null;
    if (memberId && dto.method !== 'CASH')
      throw new BadRequestException(
        'collectedByMemberId is only allowed when the method is CASH',
      );

    await this.prisma.$transaction(async (tx) => {
      const collection = await this.lockedCollection(tx, participantId);
      if (collection.reapprovedAt)
        throw new ConflictException(
          'This participant was re-approved and owes nothing. Undo the re-approval first.',
        );
      if (collection.expectedAmount === null)
        throw new ConflictException(
          'The amount due for this participant is not set yet. VP Finance must set it before a payment can be recorded.',
        );
      if (!collection.revenueAccountId)
        throw new ConflictException(
          'This participant has no exchange category yet, so there is no revenue account to record the payment on.',
        );
      if (memberId) await this.assertActiveMember(tx, memberId);

      const amount = new Prisma.Decimal(dto.amount);
      const paid = await this.paidOn(tx, collection.id);
      const outstanding = collection.expectedAmount.minus(paid);
      if (amount.greaterThan(outstanding))
        throw new BadRequestException(
          `This payment would exceed the amount due (outstanding ${Prisma.Decimal.max(outstanding, ZERO).toFixed(3)} TND)`,
        );

      const payment = await tx.exchangePayment.create({
        data: {
          collectionId: collection.id,
          amount,
          date: parseDateOnly(dto.date ?? todayIn(this.clock.now())),
          method: dto.method,
          collectedByMemberId: memberId,
          description: dto.description ?? null,
          responsibleUserId: actor.user.id,
          createdById: actor.user.id,
        },
      });
      // V41: a payment of 0 is only a note on the participant: no money moved, nothing posts.
      if (!amount.isZero()) {
        const lines = paymentLines(
          payment,
          collection.revenueAccountId,
          await loadPostingAccounts(tx),
        );
        await this.ledger.postEntry(
          {
            entryDate: payment.date,
            description: `Exchange payment: ${collection.participant.fullName} (${collection.participant.category ?? 'exchange'})`,
            sourceType: JournalSourceType.EXCHANGE_PAYMENT,
            sourceId: payment.id,
            createdById: actor.user.id,
            lines,
          },
          tx,
        );
      }
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'exchange_payment.created',
          entityType: 'ExchangePayment',
          entityId: payment.id,
          after: redact(payment),
        },
        tx,
      );
    });
    return this.exchange.get(participantId);
  }

  async reverse(paymentId: string, reason: string, actor: Actor) {
    const participantId = await this.prisma.$transaction(async (tx) => {
      const payment = await tx.exchangePayment.findUnique({
        where: { id: paymentId },
        include: { collection: true },
      });
      if (!payment) throw new NotFoundException('Exchange payment not found');
      const { count } = await tx.exchangePayment.updateMany({
        where: { id: paymentId, reversedAt: null },
        data: {
          reversedAt: this.clock.now(),
          reversedById: actor.user.id,
          reversalReason: reason,
        },
      });
      if (count === 0)
        throw new ConflictException('This payment was already reversed');

      // V41: a payment of 0 never posted, so there is no entry to reverse.
      const entry = await tx.journalEntry.findFirst({
        where: {
          sourceType: JournalSourceType.EXCHANGE_PAYMENT,
          sourceId: paymentId,
          reversesEntryId: null,
        },
        include: { lines: true },
      });
      if (entry) {
        // Reversing cash that was already handed over or spent would overdraw: same guard as transactions.
        await this.guard.assertNoOverdraw(
          tx,
          entry.lines.map((l) => ({
            accountId: l.accountId,
            personId: l.personId,
            debit: l.credit,
            credit: l.debit,
          })),
        );
        await this.ledger.reverseEntry(entry.id, reason, actor.user.id, tx);
      }
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: 'exchange_payment.reversed',
          entityType: 'ExchangePayment',
          entityId: paymentId,
          before: redact(payment),
          after: redact({ reversedAt: this.clock.now(), reason }),
        },
        tx,
      );
      return payment.collection.participantId;
    });
    return this.exchange.get(participantId);
  }

  /** Amount due (VP Finance only, with a reason) and contract signed (both roles). Never posts. */
  async updateCollection(
    participantId: string,
    dto: UpdateCollectionDto,
    actor: Actor,
  ) {
    const changesAmount = dto.expectedAmount !== undefined;
    if (changesAmount && actor.user.role !== Role.VP_FINANCE)
      throw new ForbiddenException(
        'Only VP Finance can set or correct the amount due',
      );
    if (changesAmount && !dto.reason)
      throw new BadRequestException(
        'A reason is required to set or correct the amount due',
      );
    if (
      !changesAmount &&
      dto.contractSigned === undefined &&
      dto.contractHolderId === undefined
    )
      throw new BadRequestException('Nothing to update');

    await this.prisma.$transaction(async (tx) => {
      const collection = await this.lockedCollection(tx, participantId);
      // Plain columns, so "No" and "no holder" go in ONE UPDATE (the CHECK sees both at once).
      const data: Prisma.ExchangeCollectionUncheckedUpdateInput = {};
      const before: Record<string, unknown> = {};
      const after: Record<string, unknown> = {};

      if (changesAmount) {
        if (collection.reapprovedAt)
          throw new ConflictException(
            'This participant was re-approved and owes nothing. Undo the re-approval first.',
          );
        const amount = new Prisma.Decimal(dto.expectedAmount!);
        const paid = await this.paidOn(tx, collection.id);
        if (amount.lessThan(paid))
          throw new BadRequestException(
            `The amount due cannot be below what was already paid (${paid.toFixed(3)} TND)`,
          );
        data.expectedAmount = amount;
        before.expectedAmount = collection.expectedAmount;
        after.expectedAmount = amount;

        // The fee is now set by the VP: clear that flag only.
        const reasons = collection.participant.reviewReasons.filter(
          (r) => r !== REVIEW.FEE_TO_BE_SET,
        );
        if (reasons.length !== collection.participant.reviewReasons.length)
          await tx.exchangeParticipant.update({
            where: { id: participantId },
            data: { reviewReasons: reasons, needsReview: reasons.length > 0 },
          });
      }
      if (dto.contractSigned !== undefined) {
        data.contractSigned = dto.contractSigned;
        before.contractSigned = collection.contractSigned;
        after.contractSigned = dto.contractSigned;
      }
      // V10: who keeps the contract. Only for a signed contract; "No" clears it.
      const signed =
        dto.contractSigned !== undefined
          ? dto.contractSigned
          : collection.contractSigned;
      let holderId =
        dto.contractHolderId !== undefined
          ? dto.contractHolderId
          : collection.contractHolderId;
      if (signed !== true) {
        if (dto.contractHolderId)
          throw new BadRequestException(
            'A contract holder can only be set when the contract is signed',
          );
        holderId = null;
      }
      if (holderId && holderId !== collection.contractHolderId)
        await this.assertActivePerson(tx, holderId);
      if (holderId !== collection.contractHolderId) {
        data.contractHolderId = holderId;
        before.contractHolderId = collection.contractHolderId;
        after.contractHolderId = holderId;
      }

      await tx.exchangeCollection.update({
        where: { id: collection.id },
        data,
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action: changesAmount
            ? 'exchange_collection.amount_due_set'
            : 'exchange_collection.updated',
          entityType: 'ExchangeCollection',
          entityId: collection.id,
          before: redact(before),
          after: redact({ ...after, reason: dto.reason ?? null }),
        },
        tx,
      );
    });
    return this.exchange.get(participantId);
  }

  /**
   * V22: a re-approved OGX participant owes nothing (shown and counted as 0; the stored amount due is
   * kept, so undo restores it) and is not counted by the National Committee. `reportedToNc` says the NC was told. Never posts.
   */
  async setReapproval(participantId: string, dto: ReapprovalDto, actor: Actor) {
    if (dto.reapproved === undefined && dto.reportedToNc === undefined)
      throw new BadRequestException('Nothing to update');
    await this.prisma.$transaction(async (tx) => {
      const collection = await this.lockedCollection(tx, participantId);
      const p = collection.participant;
      if (p.direction !== 'OGX')
        throw new BadRequestException(
          'Only an outgoing (OGX) participant can be marked re-approved',
        );
      const now = this.clock.now();
      const data: Prisma.ExchangeCollectionUncheckedUpdateInput = {};
      let reasons = p.reviewReasons;
      let reapproved = collection.reapprovedAt !== null;

      if (dto.reapproved === true && !reapproved) {
        const paid = await this.paidOn(tx, collection.id);
        if (paid.greaterThan(0))
          throw new ConflictException(
            `This participant already paid ${paid.toFixed(3)} TND. Reverse the payment first.`,
          );
        data.reapprovedAt = now;
        data.reapprovedById = actor.user.id;
        reasons = reasons.filter((r) => r !== REVIEW.FEE_TO_BE_SET);
        reapproved = true;
      } else if (dto.reapproved === false && reapproved) {
        data.reapprovedAt = null;
        data.reapprovedById = null;
        data.reportedToNc = false;
        data.reportedToNcAt = null;
        if (
          collection.expectedAmount === null &&
          !reasons.includes(REVIEW.FEE_TO_BE_SET)
        )
          reasons = [...reasons, REVIEW.FEE_TO_BE_SET];
        reapproved = false;
      }

      if (dto.reportedToNc !== undefined && dto.reapproved !== false) {
        if (!reapproved)
          throw new BadRequestException(
            'Only a re-approved participant can be reported to the DM',
          );
        if (dto.reportedToNc !== collection.reportedToNc) {
          data.reportedToNc = dto.reportedToNc;
          data.reportedToNcAt = dto.reportedToNc ? now : null;
        }
      }
      if (Object.keys(data).length === 0) return; // already as asked

      if (reasons !== p.reviewReasons)
        await tx.exchangeParticipant.update({
          where: { id: participantId },
          data: { reviewReasons: reasons, needsReview: reasons.length > 0 },
        });
      await tx.exchangeCollection.update({
        where: { id: collection.id },
        data,
      });
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          ipAddress: actor.ip,
          action:
            dto.reapproved === true && data.reapprovedAt
              ? 'exchange_collection.reapproved'
              : dto.reapproved === false && 'reapprovedAt' in data
                ? 'exchange_collection.reapproval_undone'
                : 'exchange_collection.reported_to_nc',
          entityType: 'ExchangeCollection',
          entityId: collection.id,
          before: redact({
            reapprovedAt: collection.reapprovedAt,
            reportedToNc: collection.reportedToNc,
          }),
          after: redact(data),
        },
        tx,
      );
    });
    return this.exchange.get(participantId);
  }

  /** The participant's collection, row-locked so concurrent payments can't both pass the overpay check. */
  private async lockedCollection(
    tx: Prisma.TransactionClient,
    participantId: string,
  ) {
    const collection = await tx.exchangeCollection.findUnique({
      where: { participantId },
      include: { participant: true },
    });
    if (!collection)
      throw new NotFoundException('Exchange participant not found');
    await tx.$queryRaw`SELECT id FROM exchange_collections WHERE id = ${collection.id}::uuid FOR UPDATE`;
    // Re-read after the lock: another transaction may have changed it while we waited.
    return tx.exchangeCollection.findUniqueOrThrow({
      where: { id: collection.id },
      include: { participant: true },
    });
  }

  private async paidOn(tx: Prisma.TransactionClient, collectionId: string) {
    const agg = await tx.exchangePayment.aggregate({
      where: { collectionId, reversedAt: null },
      _sum: { amount: true },
    });
    return agg._sum.amount ?? ZERO;
  }

  private async assertActivePerson(tx: Prisma.TransactionClient, id: string) {
    const person = await tx.person.findUnique({ where: { id } });
    if (!person)
      throw new BadRequestException('contractHolderId does not exist');
    if (!person.isActive)
      throw new BadRequestException(
        `${person.fullName} is inactive and cannot be used in new records`,
      );
  }

  private async assertActiveMember(tx: Prisma.TransactionClient, id: string) {
    const member = await tx.person.findUnique({ where: { id } });
    if (!member)
      throw new BadRequestException('collectedByMemberId does not exist');
    if (member.type !== PersonType.LC_MEMBER)
      throw new BadRequestException('collectedByMemberId must be an LC member');
    if (!member.isActive)
      throw new BadRequestException(
        `${member.fullName} is inactive and cannot be used in new records`,
      );
  }
}
