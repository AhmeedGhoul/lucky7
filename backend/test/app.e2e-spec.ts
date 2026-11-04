import {
  Body,
  Controller,
  INestApplication,
  Module,
  Post,
} from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { IsString } from 'class-validator';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { Public } from '../src/auth/decorators/public.decorator';
import { configureApp } from '../src/app.setup';
import { ErrorResponse } from '../src/common/filters/all-exceptions.filter';

// A throwaway endpoint used only to prove the global ValidationPipe works.
class EchoDto {
  @IsString()
  name: string;
}

@Public()
@Controller('echo')
class EchoController {
  @Post()
  echo(@Body() dto: EchoDto): EchoDto {
    return dto;
  }
}

@Module({ controllers: [EchoController] })
class EchoModule {}

// Requires Postgres running (docker compose up -d).
describe('App (e2e)', () => {
  let app: INestApplication<App>;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule, EchoModule],
    }).compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
  });

  afterAll(async () => {
    await app.close();
  });

  it('GET /health reports ok with database up', async () => {
    const res = await request(app.getHttpServer()).get('/health').expect(200);
    expect(res.body).toMatchObject({ status: 'ok', database: 'up' });
  });

  it('rejects invalid bodies with the standard error format', async () => {
    const res = await request(app.getHttpServer())
      .post('/echo')
      .send({ name: 42, extra: 'x' })
      .expect(400);

    expect(res.body).toMatchObject({
      statusCode: 400,
      error: 'Bad Request',
      message: 'Validation failed',
      path: '/echo',
    });
    expect((res.body as ErrorResponse).details).toEqual(
      expect.arrayContaining([
        'property extra should not exist',
        'name must be a string',
      ]),
    );
  });

  it('unknown routes use the standard error format', async () => {
    const res = await request(app.getHttpServer()).get('/nope').expect(404);
    expect(res.body).toMatchObject({
      statusCode: 404,
      error: 'Not Found',
      path: '/nope',
    });
  });
});
