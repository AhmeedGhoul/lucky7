import { PrismaService } from '../prisma/prisma.service';

/**
 * How the audit interceptor loads a record by id to capture before/after values.
 * Add one line here when a new module wants @Audit({ entity: ... }).
 */
export const AUDITABLE_ENTITIES = {
  User: (prisma: PrismaService, id: string) =>
    prisma.user.findUnique({ where: { id } }),
  Person: (prisma: PrismaService, id: string) =>
    prisma.person.findUnique({ where: { id } }),
  FinancialEvent: (prisma: PrismaService, id: string) =>
    prisma.financialEvent.findUnique({ where: { id } }),
  ExchangeParticipant: (prisma: PrismaService, id: string) =>
    prisma.exchangeParticipant.findUnique({ where: { id } }),
  ExchangeCollection: (prisma: PrismaService, id: string) =>
    prisma.exchangeCollection.findUnique({ where: { id } }),
  ExchangeFeeRate: (prisma: PrismaService, id: string) =>
    prisma.exchangeFeeRate.findUnique({ where: { id } }),
  Attachment: (prisma: PrismaService, id: string) =>
    prisma.attachment.findUnique({ where: { id } }),
} as const;

export type AuditableEntity = keyof typeof AUDITABLE_ENTITIES;
