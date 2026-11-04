import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import {
  CreatePersonDto,
  ListPeopleQueryDto,
  StatementQueryDto,
  UpdatePersonDto,
} from './dto/people.dto';
import { PeopleService } from './people.service';
import { PersonStatementService } from './person-statement.service';

/**
 * People & Members (spec §5). Both roles. The statement is read-only: no endpoint can
 * set or adjust a balance — balances only change through real, posted financial events.
 */
@Controller('people')
@AuditedInService()
export class PeopleController {
  constructor(
    private readonly people: PeopleService,
    private readonly statements: PersonStatementService,
  ) {}

  @Get()
  list(@Query() query: ListPeopleQueryDto) {
    return this.people.list(query);
  }

  @Post()
  create(
    @Body() dto: CreatePersonDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.people.create(dto, { user, ip });
  }

  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.people.get(id);
  }

  @Get(':id/statement')
  statement(
    @Param('id', ParseUUIDPipe) id: string,
    @Query() query: StatementQueryDto,
  ) {
    return this.statements.statement(id, query);
  }

  @Patch(':id')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdatePersonDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.people.update(id, dto, { user, ip });
  }

  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  remove(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.people.remove(id, { user, ip });
  }
}
