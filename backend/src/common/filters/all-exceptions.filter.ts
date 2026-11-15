import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import type { Request, Response } from 'express';
import { mapDbError } from '../prisma-errors';

/**
 * The one error shape every endpoint returns:
 * {
 *   "statusCode": 400,
 *   "error": "Bad Request",
 *   "message": "Validation failed",
 *   "details": ["amount must be a positive number"],
 *   "path": "/transactions",
 *   "timestamp": "2026-11-04T10:00:00.000Z"
 * }
 */
export interface ErrorResponse {
  statusCode: number;
  error: string;
  message: string;
  details?: string[];
  /** Machine-readable reason when the client must react to it (e.g. STALE_VERSION, V29). */
  code?: string;
  /** V31: on STALE_VERSION, who saved the version the edit clashed with, and when. */
  conflict?: unknown;
  path: string;
  timestamp: string;
}

@Catch()
export class AllExceptionsFilter implements ExceptionFilter {
  private readonly logger = new Logger(AllExceptionsFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    const body = this.toErrorResponse(exception, request.url);
    if (body.statusCode >= 500) {
      // Log the real cause server-side; never leak internals to the client.
      this.logger.error(
        exception instanceof Error ? exception.stack : exception,
      );
    } else if (!(exception instanceof HttpException)) {
      // A DB error mapped to a 4xx: the client's fault, not a server error.
      this.logger.warn(
        exception instanceof Error ? exception.message : String(exception),
      );
    }
    response.status(body.statusCode).json(body);
  }

  private toErrorResponse(exception: unknown, path: string): ErrorResponse {
    const timestamp = new Date().toISOString();

    if (exception instanceof HttpException) {
      const statusCode = exception.getStatus();
      const res = exception.getResponse();
      const error = HttpStatus[statusCode]
        ? toTitle(HttpStatus[statusCode])
        : 'Error';

      // ValidationPipe errors arrive as { message: string[] }.
      if (typeof res === 'object' && res !== null && 'message' in res) {
        const msg = res.message;
        if (Array.isArray(msg)) {
          return {
            statusCode,
            error,
            message: 'Validation failed',
            details: msg.map(String),
            path,
            timestamp,
          };
        }
        const code =
          'code' in res && typeof res.code === 'string' ? res.code : undefined;
        const conflict = 'conflict' in res ? res.conflict : undefined;
        return {
          statusCode,
          error,
          message: String(msg),
          ...(code ? { code } : {}),
          ...(conflict ? { conflict } : {}),
          path,
          timestamp,
        };
      }
      const message = typeof res === 'string' ? res : exception.message;
      return { statusCode, error, message, path, timestamp };
    }

    const db = mapDbError(exception);
    if (db) {
      return {
        statusCode: db.status,
        error: toTitle(HttpStatus[db.status]),
        message: db.message,
        path,
        timestamp,
      };
    }

    return {
      statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
      error: 'Internal Server Error',
      message: 'An unexpected error occurred',
      path,
      timestamp,
    };
  }
}

/** "BAD_REQUEST" -> "Bad Request" */
function toTitle(enumKey: string): string {
  return enumKey
    .toLowerCase()
    .split('_')
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(' ');
}
