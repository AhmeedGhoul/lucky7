import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { parseIfMatch } from '../common/stale-version';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import {
  CreateTodoDto,
  ListTodosQueryDto,
  UpdateTodoDto,
} from './dto/todo.dto';
import { TodosService } from './todos.service';

/**
 * To-Do list (spec §12). Both finance roles write; viewers only read (RolesGuard).
 * Not money: no approval needed (V17).
 */
@Controller('todos')
@AuditedInService()
export class TodosController {
  constructor(private readonly todos: TodosService) {}

  @Get()
  list(@Query() q: ListTodosQueryDto, @CurrentUser() user: AuthUser) {
    return this.todos.list(q, user);
  }

  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.todos.get(id);
  }

  @Post()
  create(
    @Body() dto: CreateTodoDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.todos.create(dto, { user, ip });
  }

  @Patch(':id')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateTodoDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
    @Headers('if-match') ifMatch?: string,
  ) {
    return this.todos.update(id, dto, { user, ip }, parseIfMatch(ifMatch));
  }

  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  remove(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.todos.remove(id, { user, ip });
  }
}
