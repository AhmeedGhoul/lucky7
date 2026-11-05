import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import {
  AccountDirection,
  AccountNode,
  buildAccountTree,
} from './chart-of-accounts.tree';

@Injectable()
export class ChartOfAccountsService {
  constructor(private readonly prisma: PrismaService) {}

  async tree(direction?: AccountDirection): Promise<{ items: AccountNode[] }> {
    const rows = await this.prisma.chartOfAccount.findMany({
      select: {
        id: true,
        name: true,
        classification: true,
        parentId: true,
        isPostable: true,
        isActive: true,
        sortOrder: true,
      },
    });
    return { items: buildAccountTree(rows, direction) };
  }
}
