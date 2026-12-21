import { randomUUID } from 'node:crypto';

import { Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';

import { AppError, ErrorCode } from '../common/errors';
import { DbService } from '../db/db.service';

export interface UserRow {
  id: string;
  email: string;
  password_hash: string;
  name: string;
  code: string;
  role: 'student' | 'lecturer';
  department: string;
  device_id: string | null;
}

export function userToJson(u: UserRow) {
  return {
    id: u.id,
    name: u.name,
    email: u.email,
    code: u.code,
    role: u.role,
    department: u.department,
  };
}

/** Băm sẵn để so sánh khi email không tồn tại, giữ thời gian phản hồi như nhau. */
const DUMMY_HASH = bcrypt.hashSync('not-a-real-password', 10);

interface DeviceChangeRow {
  id: string;
  user_id: string;
  new_device_id: string;
  status: 'pending' | 'approved' | 'rejected';
  created_at: Date;
  reviewed_at: Date | null;
}

@Injectable()
export class AuthService {
  constructor(
    private readonly db: DbService,
    private readonly jwt: JwtService,
  ) {}

  async findByEmail(email: string): Promise<UserRow | null> {
    return this.db.one<UserRow>('SELECT * FROM users WHERE email = $1', [
      email.trim().toLowerCase(),
    ]);
  }

  async findById(id: string): Promise<UserRow | null> {
    return this.db.one<UserRow>('SELECT * FROM users WHERE id = $1', [id]);
  }

  private async checkPassword(email: string, password: string): Promise<UserRow> {
    const user = await this.findByEmail(email);
    // So sánh cả khi không có user để thời gian phản hồi không lộ email nào tồn tại.
    const ok = await bcrypt.compare(
      password,
      user?.password_hash ?? DUMMY_HASH,
    );
    if (!user || !ok) throw new AppError(ErrorCode.AUTH_INVALID_CREDENTIALS);
    return user;
  }

  /**
   * Đăng nhập. Sinh viên phải gửi mã thiết bị: lần đầu thì gắn tài khoản vào máy đó,
   * các lần sau máy khác sẽ bị chặn cho tới khi giảng viên duyệt yêu cầu đổi máy.
   */
  async login(email: string, password: string, deviceId: string | null) {
    const user = await this.checkPassword(email, password);
    if (user.role === 'student') {
      if (!deviceId) throw new AppError(ErrorCode.DEVICE_REQUIRED);
      if (!user.device_id) {
        await this.db.query(
          'UPDATE users SET device_id = $2, device_bound_at = now() WHERE id = $1',
          [user.id, deviceId],
        );
        user.device_id = deviceId;
      } else if (user.device_id !== deviceId) {
        const pending = await this.db.one(
          `SELECT id FROM device_change_requests
            WHERE user_id = $1 AND new_device_id = $2 AND status = 'pending'`,
          [user.id, deviceId],
        );
        throw new AppError(
          pending ? ErrorCode.DEVICE_CHANGE_PENDING : ErrorCode.DEVICE_MISMATCH,
        );
      }
    }
    const accessToken = await this.jwt.signAsync({ sub: user.id, role: user.role });
    return { accessToken, user: userToJson(user) };
  }

  async userFromToken(token: string): Promise<UserRow> {
    let sub: string;
    try {
      sub = (await this.jwt.verifyAsync<{ sub: string }>(token)).sub;
    } catch {
      throw new AppError(ErrorCode.AUTH_REQUIRED);
    }
    const user = await this.findById(sub);
    if (!user) throw new AppError(ErrorCode.AUTH_REQUIRED);
    return user;
  }

  /** Sinh viên bị chặn vì máy khác gửi yêu cầu đổi máy, xác thực bằng chính mật khẩu. */
  async requestDeviceChange(email: string, password: string, deviceId: string) {
    const user = await this.checkPassword(email, password);
    if (user.role !== 'student') throw new AppError(ErrorCode.AUTH_FORBIDDEN);
    if (user.device_id === deviceId) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Máy này đã được gắn với tài khoản.');
    }
    const existing = await this.db.one<DeviceChangeRow>(
      `SELECT * FROM device_change_requests WHERE user_id = $1 AND status = 'pending'`,
      [user.id],
    );
    if (existing) {
      const row = await this.db.one<DeviceChangeRow>(
        `UPDATE device_change_requests SET new_device_id = $2, created_at = now()
          WHERE id = $1 RETURNING *`,
        [existing.id, deviceId],
      );
      return { id: row!.id, status: row!.status };
    }
    const row = await this.db.one<DeviceChangeRow>(
      `INSERT INTO device_change_requests (id, user_id, new_device_id, status)
       VALUES ($1, $2, $3, 'pending') RETURNING *`,
      [`dcr_${randomUUID()}`, user.id, deviceId],
    );
    return { id: row!.id, status: row!.status };
  }

  /** Yêu cầu đổi máy của sinh viên học các môn do giảng viên này dạy. */
  async deviceChangesFor(lecturerId: string, status: string) {
    const rows = await this.db.query<
      DeviceChangeRow & { student_name: string; student_code: string }
    >(
      `SELECT DISTINCT r.*, u.name AS student_name, u.code AS student_code
         FROM device_change_requests r
         JOIN users u ON u.id = r.user_id
         JOIN enrollments e ON e.student_id = r.user_id
         JOIN courses c ON c.code = e.course_code
        WHERE c.lecturer_id = $1 AND r.status = $2
        ORDER BY r.created_at DESC`,
      [lecturerId, status],
    );
    return rows.map((r) => ({
      id: r.id,
      studentId: r.user_id,
      studentName: r.student_name,
      studentCode: r.student_code,
      status: r.status,
      createdAt: r.created_at.toISOString(),
    }));
  }

  async reviewDeviceChange(lecturerId: string, id: string, approve: boolean) {
    return this.db.tx(async (c) => {
      const res = await c.query<DeviceChangeRow>(
        `SELECT r.* FROM device_change_requests r
           JOIN enrollments e ON e.student_id = r.user_id
           JOIN courses co ON co.code = e.course_code
          WHERE r.id = $1 AND co.lecturer_id = $2
          LIMIT 1 FOR UPDATE OF r`,
        [id, lecturerId],
      );
      const req = res.rows[0];
      if (!req) throw new AppError(ErrorCode.DEVICE_CHANGE_NOT_FOUND);
      if (req.status !== 'pending') {
        throw new AppError(ErrorCode.VALIDATION_FAILED, 'Yêu cầu này đã được xử lý.');
      }
      const status = approve ? 'approved' : 'rejected';
      await c.query(
        `UPDATE device_change_requests SET status = $2, reviewed_by = $3, reviewed_at = now()
          WHERE id = $1`,
        [id, status, lecturerId],
      );
      if (approve) {
        await c.query(
          'UPDATE users SET device_id = $2, device_bound_at = now() WHERE id = $1',
          [req.user_id, req.new_device_id],
        );
      }
      return { id, status };
    });
  }
}
