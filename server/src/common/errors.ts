import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
} from '@nestjs/common';
import type { Request, Response } from 'express';

import { DbService } from '../db/db.service';

/**
 * Bảng mã lỗi dùng chung giữa server và app (docs/api/error-codes.md).
 * App dựa vào `code` để chọn câu báo, không dựa vào `message`
 */
export const ErrorCode = {
  VALIDATION_FAILED: 'VALIDATION_FAILED',
  NOT_FOUND: 'NOT_FOUND',
  SERVER_ERROR: 'SERVER_ERROR',

  AUTH_INVALID_CREDENTIALS: 'AUTH_INVALID_CREDENTIALS',
  AUTH_REQUIRED: 'AUTH_REQUIRED',
  AUTH_FORBIDDEN: 'AUTH_FORBIDDEN',
  AUTH_TOO_MANY_TRIES: 'AUTH_TOO_MANY_TRIES',

  DEVICE_REQUIRED: 'DEVICE_REQUIRED',
  DEVICE_MISMATCH: 'DEVICE_MISMATCH',
  DEVICE_CHANGE_PENDING: 'DEVICE_CHANGE_PENDING',
  DEVICE_CHANGE_NOT_FOUND: 'DEVICE_CHANGE_NOT_FOUND',

  SESSION_NOT_FOUND: 'SESSION_NOT_FOUND',
  SESSION_NOT_OPEN: 'SESSION_NOT_OPEN',
  SESSION_ENDED: 'SESSION_ENDED',
  NOT_ENROLLED: 'NOT_ENROLLED',

  QR_INVALID: 'QR_INVALID',
  QR_EXPIRED: 'QR_EXPIRED',
  ALREADY_CHECKED_IN: 'ALREADY_CHECKED_IN',
  CHECKIN_EXPIRED: 'CHECKIN_EXPIRED',
  MARKED_ABSENT: 'MARKED_ABSENT',

  FACE_NOT_REGISTERED: 'FACE_NOT_REGISTERED',
  FACE_MISMATCH: 'FACE_MISMATCH',
  FACE_TOO_MANY_TRIES: 'FACE_TOO_MANY_TRIES',
  FACE_CHANGE_NOT_FOUND: 'FACE_CHANGE_NOT_FOUND',

  PAIRING_INVALID: 'PAIRING_INVALID',

  LEAVE_EXISTS: 'LEAVE_EXISTS',
  LEAVE_NOT_FOUND: 'LEAVE_NOT_FOUND',

  SURPRISE_NOT_FOUND: 'SURPRISE_NOT_FOUND',
  SURPRISE_EXPIRED: 'SURPRISE_EXPIRED',
} as const;

export type ErrorCode = (typeof ErrorCode)[keyof typeof ErrorCode];

const defaults: Record<ErrorCode, [HttpStatus, string]> = {
  VALIDATION_FAILED: [HttpStatus.BAD_REQUEST, 'Dữ liệu gửi lên chưa hợp lệ.'],
  NOT_FOUND: [HttpStatus.NOT_FOUND, 'Không tìm thấy.'],
  SERVER_ERROR: [HttpStatus.INTERNAL_SERVER_ERROR, 'Máy chủ gặp lỗi, thử lại sau.'],
  AUTH_INVALID_CREDENTIALS: [HttpStatus.UNAUTHORIZED, 'Tài khoản hoặc mật khẩu chưa đúng.'],
  AUTH_REQUIRED: [HttpStatus.UNAUTHORIZED, 'Phiên đăng nhập đã hết, hãy đăng nhập lại.'],
  AUTH_FORBIDDEN: [HttpStatus.FORBIDDEN, 'Bạn không có quyền làm thao tác này.'],
  AUTH_TOO_MANY_TRIES: [
    HttpStatus.TOO_MANY_REQUESTS,
    'Nhập sai mật khẩu quá nhiều lần, hãy thử lại sau 1 phút.',
  ],
  DEVICE_REQUIRED: [HttpStatus.BAD_REQUEST, 'Thiếu mã thiết bị.'],
  DEVICE_MISMATCH: [HttpStatus.FORBIDDEN, 'Tài khoản đã gắn với một điện thoại khác.'],
  DEVICE_CHANGE_PENDING: [HttpStatus.CONFLICT, 'Yêu cầu đổi máy đang chờ giảng viên duyệt.'],
  DEVICE_CHANGE_NOT_FOUND: [HttpStatus.NOT_FOUND, 'Không tìm thấy yêu cầu đổi máy.'],
  SESSION_NOT_FOUND: [HttpStatus.NOT_FOUND, 'Không tìm thấy buổi học.'],
  SESSION_NOT_OPEN: [HttpStatus.CONFLICT, 'Giảng viên chưa mở điểm danh cho buổi này.'],
  SESSION_ENDED: [HttpStatus.CONFLICT, 'Buổi học đã kết thúc.'],
  NOT_ENROLLED: [HttpStatus.FORBIDDEN, 'Bạn không có tên trong lớp này.'],
  QR_INVALID: [HttpStatus.BAD_REQUEST, 'Mã QR không hợp lệ.'],
  QR_EXPIRED: [HttpStatus.GONE, 'Mã QR đã hết hạn, hãy quét mã mới.'],
  ALREADY_CHECKED_IN: [HttpStatus.CONFLICT, 'Bạn đã điểm danh buổi này rồi.'],
  CHECKIN_EXPIRED: [HttpStatus.GONE, 'Quá thời gian xác thực, hãy quét lại mã QR.'],
  MARKED_ABSENT: [
    HttpStatus.CONFLICT,
    'Giảng viên đã ghi bạn vắng buổi này. Hãy gặp giảng viên nếu cần sửa.',
  ],
  LEAVE_EXISTS: [HttpStatus.CONFLICT, 'Bạn đã có đơn nghỉ cho buổi này.'],
  LEAVE_NOT_FOUND: [HttpStatus.NOT_FOUND, 'Không tìm thấy đơn, hoặc đơn đã được xử lý.'],
  SURPRISE_NOT_FOUND: [HttpStatus.NOT_FOUND, 'Không tìm thấy lượt điểm danh bất ngờ.'],
  SURPRISE_EXPIRED: [HttpStatus.GONE, 'Đã hết giờ xác thực của lượt này.'],
  FACE_NOT_REGISTERED: [HttpStatus.CONFLICT, 'Bạn chưa đăng ký khuôn mặt.'],
  FACE_MISMATCH: [HttpStatus.FORBIDDEN, 'Khuôn mặt không khớp với tài khoản này.'],
  FACE_TOO_MANY_TRIES: [
    HttpStatus.TOO_MANY_REQUESTS,
    'Khuôn mặt không khớp quá nhiều lần, hãy quét lại mã QR.',
  ],
  FACE_CHANGE_NOT_FOUND: [HttpStatus.NOT_FOUND, 'Không tìm thấy yêu cầu đổi khuôn mặt.'],
  PAIRING_INVALID: [HttpStatus.NOT_FOUND, 'Mã ghép không đúng hoặc đã hết hạn.'],
};

export class AppError extends Error {
  constructor(
    readonly code: ErrorCode,
    message?: string,
    readonly status: HttpStatus = defaults[code][0],
  ) {
    super(message ?? defaults[code][1]);
  }
}

function isClientError(e: unknown): e is { status: number } {
  const status = (e as { status?: unknown } | null)?.status;
  return typeof status === 'number' && status >= 400 && status < 500;
}

/** Mọi lỗi trả về cùng khung với lúc thành công, chỉ khác status = false */
@Catch()
export class AppErrorFilter implements ExceptionFilter {
  constructor(private readonly db: DbService) {}

  catch(exception: unknown, host: ArgumentsHost): void {
    const res = host.switchToHttp().getResponse<Response>();
    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let code: ErrorCode = ErrorCode.SERVER_ERROR;
    let message = defaults.SERVER_ERROR[1];

    if (exception instanceof AppError) {
      status = exception.status;
      code = exception.code;
      message = exception.message;
    } else if (exception instanceof HttpException) {
      status = exception.getStatus();
      if (status === HttpStatus.NOT_FOUND) {
        code = ErrorCode.NOT_FOUND;
        message = defaults.NOT_FOUND[1];
      } else if (status === HttpStatus.UNAUTHORIZED) {
        code = ErrorCode.AUTH_REQUIRED;
        message = defaults.AUTH_REQUIRED[1];
      } else if (status === HttpStatus.FORBIDDEN) {
        code = ErrorCode.AUTH_FORBIDDEN;
        message = defaults.AUTH_FORBIDDEN[1];
      } else if (status < 500) {
        code = ErrorCode.VALIDATION_FAILED;
        message = defaults.VALIDATION_FAILED[1];
      }
    } else if (isClientError(exception)) {
      // Lỗi khi đọc nội dung gửi lên: JSON hỏng hoặc quá lớn
      status = exception.status;
      code = ErrorCode.VALIDATION_FAILED;
      message =
        status === HttpStatus.PAYLOAD_TOO_LARGE
          ? 'Dữ liệu gửi lên quá lớn.'
          : defaults.VALIDATION_FAILED[1];
    }

    if (status >= 500) {
      void this.saveLog(exception, host.switchToHttp().getRequest<Request>());
    }
    res.status(status).json({ status: false, message, code, data: null });
  }

  /** Ghi lỗi vào bảng error_logs, không ghi nội dung gửi lên vì có mật khẩu và khuôn mặt */
  private async saveLog(exception: unknown, req: Request & { user?: { id: string } }): Promise<void> {
    console.error(exception);
    const message = exception instanceof Error ? exception.message : String(exception);
    const detail = exception instanceof Error ? exception.stack : null;
    const userId = req.user ? req.user.id : null;
    try {
      await this.db.query(
        `INSERT INTO error_logs (created_at, method, path, user_id, message, detail)
         VALUES (now(), $1, $2, $3, $4, $5)`,
        [req.method, req.path, userId, message, detail],
      );
    } catch (e) {
      console.error('Không ghi được log lỗi:', e);
    }
  }
}

/** Kiểm tra dữ liệu đầu vào đơn giản, ném VALIDATION_FAILED kèm tên trường */
export function requireString(body: unknown, field: string, maxLength = 256): string {
  const v = (body as Record<string, unknown> | undefined)?.[field];
  if (typeof v !== 'string' || v.trim() === '' || v.length > maxLength) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, `Trường "${field}" chưa hợp lệ.`);
  }
  return v.trim();
}

/** Giống requireString nhưng được bỏ trống, không gửi thì trả chuỗi rỗng */
export function optionalString(body: unknown, field: string, maxLength: number): string {
  const v = (body as Record<string, unknown> | undefined)?.[field] ?? '';
  if (typeof v !== 'string' || v.length > maxLength) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, `Trường "${field}" chưa hợp lệ.`);
  }
  return v.trim();
}
