import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Person, PersonType, Prisma } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import type { AuthUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import {
  CreatePersonDto,
  ListPeopleQueryDto,
  UpdatePersonDto,
} from './dto/people.dto';
import { PersonStatementService } from './person-statement.service';
import { toListBalances } from './list-balances';
import { PERSON_BALANCE_KEYS } from './statement-rows';

const ENTITY = 'Person';

export interface Actor {
  user: AuthUser;
  ip: string | null;
}

function toView(p: Person) {
  return {
    id: p.id,
    type: p.type,
    fullName: p.fullName,
    email: p.email,
    phone: p.phone,
    isActive: p.isActive,
    createdAt: p.createdAt,
    updatedAt: p.updatedAt,
  };
}

/** People & Members (spec §5): LC members and other persons. Profile data only — never balances. */
@Injectable()
export class PeopleService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly statements: PersonStatementService,
    private readonly audit: AuditService,
  ) {}

  async list(query: ListPeopleQueryDto) {
    const q = query.q?.trim();
    const contains = q
      ? { contains: q, mode: 'insensitive' as const }
      : undefined;
    const where: Prisma.PersonWhereInput = {
      type: query.type,
      isActive: query.isActive,
      OR: contains
        ? [{ fullName: contains }, { email: contains }, { phone: contains }]
        : undefined,
      // V41: exchange participants that only came from GIS stay in Operations, not in People.
      // A person shows here once someone uses them (a transaction, a treasury move, a To-Do).
      NOT: {
        type: PersonType.OTHER,
        gisPersonId: { not: null },
        eventsAsCounterparty: { none: {} },
        eventsAsMember: { none: {} },
        movements: { none: {} },
        todos: { none: {} },
      },
    };
    const [total, rows] = await Promise.all([
      this.prisma.person.count({ where }),
      this.prisma.person.findMany({
        where,
        orderBy: [{ fullName: 'asc' }, { createdAt: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
    ]);
    const balances = await this.listBalances(rows.map((r) => r.id));
    return {
      items: rows.map((r) => ({
        ...toView(r),
        openBalances: balances.get(r.id),
      })),
      page: query.page,
      pageSize: query.pageSize,
      total,
    };
  }

  /** Profile plus the headline balances (from the journal). */
  async get(id: string) {
    const person = await this.find(id);
    const b = await this.statements.balances(id);
    return {
      ...toView(person),
      summary: {
        memberHeldFunds: b.memberHeldFunds.toFixed(3),
        advancesOutstanding: b.advancesOutstanding.toFixed(3),
        ...this.statements.position(b),
      },
    };
  }

  async create(dto: CreatePersonDto, actor: Actor) {
    return this.prisma.$transaction(async (tx) => {
      const person = await tx.person.create({
        data: {
          type: dto.type,
          fullName: dto.fullName,
          email: dto.email ?? null,
          phone: dto.phone ?? null,
        },
      });
      const view = toView(person);
      await this.audit.record(
        {
          ...this.auditBase(actor, person.id),
          action: 'person.created',
          after: redact(view),
        },
        tx,
      );
      return view;
    });
  }

  async update(id: string, dto: UpdatePersonDto, actor: Actor) {
    const existing = await this.find(id);

    if (dto.isActive === false && existing.isActive) {
      const open = await this.openBalances(id);
      if (open.length > 0) {
        throw new ConflictException(
          `Settle open balances before deactivating: ${open.join(', ')}`,
        );
      }
    }
    if (
      dto.type === PersonType.OTHER &&
      existing.type === PersonType.LC_MEMBER
    ) {
      const [asMember, movements, open] = await Promise.all([
        this.prisma.financialEvent.count({ where: { memberId: id } }),
        this.prisma.paymentMovement.count({
          where: { personId: id, type: { notIn: ['DEPOSIT', 'WITHDRAWAL'] } },
        }),
        this.openBalances(id),
      ]);
      if (asMember + movements > 0 || open.length > 0) {
        throw new ConflictException(
          'This member appears in member transactions or movements; they cannot become an Other person',
        );
      }
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.person.update({ where: { id }, data: dto });
      const view = toView(updated);
      await this.audit.record(
        {
          ...this.auditBase(actor, id),
          action: 'person.updated',
          before: redact(toView(existing)),
          after: redact(view),
        },
        tx,
      );
      return view;
    });
  }

  /** Only a person nobody ever used can be deleted; everyone else is deactivated instead. */
  async remove(id: string, actor: Actor): Promise<void> {
    const existing = await this.find(id);
    const [events, movements, lines, users] = await Promise.all([
      this.prisma.financialEvent.count({
        where: { OR: [{ counterpartyId: id }, { memberId: id }] },
      }),
      this.prisma.paymentMovement.count({ where: { personId: id } }),
      this.prisma.journalLine.count({ where: { personId: id } }),
      this.prisma.user.count({ where: { personId: id } }),
    ]);
    if (events + movements + lines + users > 0) {
      throw new ConflictException(
        'This person is referenced by financial records; deactivate them instead (isActive: false)',
      );
    }
    await this.prisma.$transaction(async (tx) => {
      await tx.person.delete({ where: { id } });
      await this.audit.record(
        {
          ...this.auditBase(actor, id),
          action: 'person.deleted',
          before: redact(toView(existing)),
        },
        tx,
      );
    });
  }

  /** Open balances for a page of people (badge only), from journal lines, in one grouped query. */
  private async listBalances(ids: string[]) {
    if (ids.length === 0) return toListBalances([], []);
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { systemKey: { in: Object.keys(PERSON_BALANCE_KEYS) } },
      select: { id: true, systemKey: true, normalBalance: true },
    });
    const byId = new Map(accounts.map((a) => [a.id, a]));
    const grouped = await this.prisma.journalLine.groupBy({
      by: ['personId', 'accountId'],
      where: { personId: { in: ids }, accountId: { in: [...byId.keys()] } },
      _sum: { debit: true, credit: true },
    });
    return toListBalances(
      ids,
      grouped.map((g) => {
        const a = byId.get(g.accountId)!;
        return {
          personId: g.personId,
          systemKey: a.systemKey,
          normalBalance: a.normalBalance,
          debit: g._sum.debit,
          credit: g._sum.credit,
        };
      }),
    );
  }

  /** Names of the person's non-zero balances (things that must be settled first). */
  private async openBalances(id: string): Promise<string[]> {
    const b = await this.statements.balances(id);
    const labels: [keyof typeof b, string][] = [
      ['memberHeldFunds', 'member-held LC funds'],
      ['advancesOutstanding', 'open advance'],
      ['owedForPersonalExpenses', 'amount owed by the LC'],
      ['loanOwedByLc', 'loan owed by the LC'],
    ];
    return labels
      .filter(([k]) => !b[k].isZero())
      .map(([k, label]) => `${label} ${b[k].toFixed(3)}`);
  }

  private async find(id: string): Promise<Person> {
    const person = await this.prisma.person.findUnique({ where: { id } });
    if (!person) throw new NotFoundException('Person not found');
    return person;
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
