import { Injectable } from '@nestjs/common';
import * as bcrypt from 'bcryptjs';

/** bcrypt cost factor: 2^12 rounds (~250 ms). Slow on purpose, to make password guessing expensive. */
const BCRYPT_COST = 12;

/**
 * A real bcrypt hash of a random string. Login compares against it when the email is unknown,
 * so "unknown email" and "wrong password" take the same time and can't be told apart.
 */
const DUMMY_HASH = bcrypt.hashSync(
  'finbardo-dummy-password-never-matches',
  BCRYPT_COST,
);

@Injectable()
export class PasswordService {
  hash(plain: string): Promise<string> {
    return bcrypt.hash(plain, BCRYPT_COST);
  }

  /** Compares against `hash`, or against a dummy hash when there is none (constant-ish time). */
  verify(plain: string, hash: string | null | undefined): Promise<boolean> {
    return bcrypt.compare(plain, hash ?? DUMMY_HASH).then((ok) => ok && !!hash);
  }
}
