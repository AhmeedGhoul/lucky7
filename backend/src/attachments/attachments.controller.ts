import {
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Post,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Role } from '@prisma/client';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import {
  AttachmentsService,
  type UploadedFileLike,
} from './attachments.service';
import { MAX_ATTACHMENT_BYTES } from './file-type';

/** One file per request, kept in memory (multer's default, ≤ 10 MB), so its bytes can be checked before storage. */
const upload = FileInterceptor('file', {
  limits: { fileSize: MAX_ATTACHMENT_BYTES, files: 1, fields: 0, parts: 2 },
});

/**
 * Receipts / proof (R3). Both roles; the explicit @Roles makes the role check run
 * before any signed URL is created. The service writes the audit rows.
 */
@Controller()
@Roles(Role.VP_FINANCE, Role.FINANCE_MANAGER)
@AuditedInService()
export class AttachmentsController {
  constructor(private readonly attachments: AttachmentsService) {}

  @Get('transactions/:id/attachments')
  listForTransaction(@Param('id', ParseUUIDPipe) id: string) {
    return this.attachments.list({ kind: 'TRANSACTION', id });
  }

  @Post('transactions/:id/attachments')
  @UseInterceptors(upload)
  uploadForTransaction(
    @Param('id', ParseUUIDPipe) id: string,
    @UploadedFile() file: UploadedFileLike | undefined,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.attachments.upload({ kind: 'TRANSACTION', id }, file, {
      user,
      ip,
    });
  }

  @Get('exchange/payments/:paymentId/attachments')
  listForExchangePayment(@Param('paymentId', ParseUUIDPipe) id: string) {
    return this.attachments.list({ kind: 'EXCHANGE_PAYMENT', id });
  }

  @Post('exchange/payments/:paymentId/attachments')
  @UseInterceptors(upload)
  uploadForExchangePayment(
    @Param('paymentId', ParseUUIDPipe) id: string,
    @UploadedFile() file: UploadedFileLike | undefined,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.attachments.upload({ kind: 'EXCHANGE_PAYMENT', id }, file, {
      user,
      ip,
    });
  }

  /** A fresh signed link for each request (default 5 minutes). */
  @Get('attachments/:id/url')
  downloadUrl(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.attachments.downloadUrl(id, { user, ip });
  }

  /** Only on Draft / Pending transactions (409 otherwise). */
  @Delete('attachments/:id')
  @HttpCode(HttpStatus.NO_CONTENT)
  remove(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.attachments.remove(id, { user, ip });
  }
}
