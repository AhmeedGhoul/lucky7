import { BadRequestException } from '@nestjs/common';
import type { Person } from '@prisma/client';

/** Shared check for services that reference people in NEW records. */
export function assertActivePerson(
  person: Pick<Person, 'isActive' | 'fullName'>,
  field: string,
): void {
  if (!person.isActive) {
    throw new BadRequestException(
      `${field} refers to ${person.fullName}, who is inactive`,
    );
  }
}
