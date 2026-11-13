import { Injectable, OnModuleInit } from '@nestjs/common';
import { ApprovalKind, Prisma } from '@prisma/client';
import {
  ApprovalActor,
  ApprovalsService,
  needsApproval,
} from '../approvals/approvals.service';
import { CreateNcPaymentDto } from './dto/nc.dto';
import { NationalCommitteeService } from './national-committee.service';

const text = (v: unknown) => (typeof v === 'string' ? v : '');

/**
 * V17 for the National Committee: a Finance Manager's payment or payment reversal waits for
 * VP Finance. Calculating a month and moving its pay-by date move no money and stay direct.
 */
@Injectable()
export class NcApprovals implements OnModuleInit {
  constructor(
    private readonly nc: NationalCommitteeService,
    private readonly approvals: ApprovalsService,
  ) {}

  onModuleInit(): void {
    this.approvals.register(ApprovalKind.NC_PAYMENT, async (p, actor) => {
      await this.nc.pay(
        text(p.month),
        p.dto as unknown as CreateNcPaymentDto,
        actor,
      );
    });
    this.approvals.register(
      ApprovalKind.NC_PAYMENT_REVERSE,
      async (p, actor, req) => {
        await this.nc.reverse(req.targetId!, text(p.reason), actor);
        return req.targetId;
      },
    );
  }

  async pay(month: string, dto: CreateNcPaymentDto, actor: ApprovalActor) {
    if (!needsApproval(actor)) return this.nc.pay(month, dto, actor);
    const before = await this.nc.get(month); // 400 on a bad month before asking
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.NC_PAYMENT,
        payload: {
          month,
          dto: JSON.parse(JSON.stringify(dto)) as Prisma.JsonObject,
        },
        summary: `DM payment ${new Prisma.Decimal(dto.amount).toFixed(3)} TND for ${month} (${NationalCommitteeService.locationName(dto.location)})`,
        amount: dto.amount,
      },
      actor,
    );
    return { ...before, approval };
  }

  async reverse(paymentId: string, reason: string, actor: ApprovalActor) {
    if (!needsApproval(actor)) return this.nc.reverse(paymentId, reason, actor);
    const info = await this.nc.paymentInfo(paymentId);
    const approval = await this.approvals.request(
      {
        kind: ApprovalKind.NC_PAYMENT_REVERSE,
        targetId: paymentId,
        payload: { month: info.month, reason },
        summary: `Reverse DM payment ${info.amount.toFixed(3)} TND for ${info.month}`,
        amount: info.amount,
      },
      actor,
    );
    return { ...(await this.nc.get(info.month)), approval };
  }

  /** Waiting requests for one month, shown on its screen. */
  pendingFor(month: string) {
    return this.approvals.pendingWhere({
      kind: { in: [ApprovalKind.NC_PAYMENT, ApprovalKind.NC_PAYMENT_REVERSE] },
      payload: { path: ['month'], equals: month },
    });
  }
}
