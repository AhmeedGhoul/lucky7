import { PasswordService } from './password.service';

describe('PasswordService', () => {
  const passwords = new PasswordService();

  it('hashes with bcrypt and verifies the right password', async () => {
    const hash = await passwords.hash('correct horse battery');
    expect(hash).toMatch(/^\$2[aby]\$12\$/); // bcrypt, cost 12
    expect(hash).not.toContain('correct horse battery');
    await expect(passwords.verify('correct horse battery', hash)).resolves.toBe(
      true,
    );
  });

  it('rejects a wrong password', async () => {
    const hash = await passwords.hash('correct horse battery');
    await expect(passwords.verify('wrong password', hash)).resolves.toBe(false);
  });

  it('returns false (not an error) when there is no hash, e.g. unknown email', async () => {
    await expect(passwords.verify('anything', null)).resolves.toBe(false);
    await expect(
      passwords.verify('finbardo-dummy-password-never-matches', undefined),
    ).resolves.toBe(false);
  });
});
