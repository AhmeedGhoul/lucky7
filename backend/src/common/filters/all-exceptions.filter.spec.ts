import {
  ArgumentsHost,
  BadRequestException,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AllExceptionsFilter, ErrorResponse } from './all-exceptions.filter';

function mockHost(url = '/test') {
  const json = jest.fn<void, [ErrorResponse]>();
  const status = jest.fn().mockReturnValue({ json });
  const host = {
    switchToHttp: () => ({
      getResponse: () => ({ status }),
      getRequest: () => ({ url }),
    }),
  } as unknown as ArgumentsHost;
  const body = (): ErrorResponse => json.mock.calls[0][0];
  return { host, status, body };
}

describe('AllExceptionsFilter', () => {
  const filter = new AllExceptionsFilter();

  it('formats validation errors with a details array', () => {
    const { host, status, body } = mockHost('/things');
    filter.catch(
      new BadRequestException({ message: ['a must be a string'] }),
      host,
    );

    expect(status).toHaveBeenCalledWith(400);
    expect(body()).toMatchObject({
      statusCode: 400,
      error: 'Bad Request',
      message: 'Validation failed',
      details: ['a must be a string'],
      path: '/things',
    });
  });

  it('formats a simple HttpException', () => {
    const { host, status, body } = mockHost();
    filter.catch(new NotFoundException('Person not found'), host);

    expect(status).toHaveBeenCalledWith(404);
    expect(body()).toMatchObject({
      error: 'Not Found',
      message: 'Person not found',
    });
    expect(body().details).toBeUndefined();
  });

  it('hides internals of unknown errors behind a 500', () => {
    jest.spyOn(console, 'error').mockImplementation(() => undefined);
    const { host, status, body } = mockHost();
    filter.catch(new Error('secret db password leaked'), host);

    expect(status).toHaveBeenCalledWith(500);
    expect(body().message).toBe('An unexpected error occurred');
  });
});

describe('AllExceptionsFilter: database errors (M7)', () => {
  const filter = new AllExceptionsFilter();
  const clientVersion = 'test';

  it('maps a unique violation to 409', () => {
    const { host, status, body } = mockHost('/x');
    filter.catch(
      new Prisma.PrismaClientKnownRequestError('dup', {
        code: 'P2002',
        clientVersion,
      }),
      host,
    );
    expect(status).toHaveBeenCalledWith(409);
    expect(body()).toMatchObject({
      statusCode: 409,
      error: 'Conflict',
      message: 'A record with these values already exists',
    });
  });

  it('maps a foreign-key violation to 400', () => {
    const { host, status } = mockHost();
    filter.catch(
      new Prisma.PrismaClientKnownRequestError('fk', {
        code: 'P2003',
        clientVersion,
      }),
      host,
    );
    expect(status).toHaveBeenCalledWith(400);
  });

  it('maps a ledger trigger check_violation to 400 with its message', () => {
    const { host, status, body } = mockHost();
    filter.catch(
      new Prisma.PrismaClientUnknownRequestError(
        'PostgresError { code: "23514", message: "Account \\"Bank 1\\" requires a personId on every line" }',
        { clientVersion },
      ),
      host,
    );
    expect(status).toHaveBeenCalledWith(400);
    expect(body().message).toBe(
      'Account "Bank 1" requires a personId on every line',
    );
  });

  it('keeps unknown errors as a generic 500', () => {
    const { host, status, body } = mockHost();
    filter.catch(new Error('secret internals'), host);
    expect(status).toHaveBeenCalledWith(500);
    expect(body().message).toBe('An unexpected error occurred');
  });
});
