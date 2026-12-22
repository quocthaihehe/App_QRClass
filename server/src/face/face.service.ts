import { createCipheriv, createDecipheriv, randomBytes, randomUUID } from 'node:crypto';

import { Inject, Injectable } from '@nestjs/common';

import { UserRow } from '../auth/auth.service';
import { AppError, ErrorCode } from '../common/errors';
import { APP_CONFIG, AppConfig } from '../config';
import { DbService } from '../db/db.service';
import { RealtimeService } from '../realtime/realtime.service';

/** Model tạo vector trên điện thoại. Đổi model thì vector cũ không so được nữa. */
export const FACE_MODEL = 'intel0095';
export const FACE_SIZE = 256;

interface FaceRow {
  embedding: Uint8Array;
  model: string;
}

interface FaceChangeRow {
  id: string;
  user_id: string;
  embedding: Uint8Array | null;
  model: string;
  status: 'pending' | 'approved' | 'rejected';
  created_at: Date;
}

/** Đọc vector 256 số từ request và chuẩn hóa về độ dài 1. */
export function parseFace(body: unknown): Float32Array {
  const raw = (body as Record<string, unknown> | undefined)?.face;
  if (!Array.isArray(raw) || raw.length !== FACE_SIZE) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, `Trường "face" phải có ${FACE_SIZE} số.`);
  }
  let sum = 0;
  for (const v of raw) {
    if (typeof v !== 'number' || !Number.isFinite(v)) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Trường "face" chưa hợp lệ.');
    }
    sum += v * v;
  }
  const norm = Math.sqrt(sum);
  if (norm < 0.5 || norm > 1.5) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, 'Trường "face" chưa được chuẩn hóa.');
  }
  return Float32Array.from(raw as number[], (v) => v / norm);
}

/** Độ giống nhau của hai vector đã chuẩn hóa, từ -1 đến 1. */
export function similarity(a: Float32Array, b: Float32Array): number {
  let dot = 0;
  for (let i = 0; i < a.length; i++) dot += a[i] * b[i];
  return dot;
}

/**
 * Khuôn mặt của sinh viên. Điện thoại chỉ gửi vector đặc trưng, server lưu bản mã hóa và so khớp.
 * Đăng ký lần đầu có hiệu lực ngay, các lần sau phải được giảng viên duyệt.
 * Lần đầu mà giống khuôn mặt của tài khoản khác thì cũng phải duyệt: nếu không, một người
 * có thể đăng ký mặt mình lên máy của bạn rồi điểm danh hộ.
 */
@Injectable()
export class FaceService {
  constructor(
    private readonly db: DbService,
    private readonly realtime: RealtimeService,
    @Inject(APP_CONFIG) private readonly config: AppConfig,
  ) {}

  /** Mã người dùng được buộc vào bản mã, nên chép dữ liệu sang tài khoản khác sẽ không giải mã được. */
  private encrypt(userId: string, face: Float32Array): Buffer {
    const iv = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', this.config.faceKey, iv);
    cipher.setAAD(Buffer.from(userId));
    const data = Buffer.from(face.buffer, face.byteOffset, face.byteLength);
    return Buffer.concat([iv, cipher.update(data), cipher.final(), cipher.getAuthTag()]);
  }

  private decrypt(userId: string, stored: Uint8Array): Float32Array {
    const raw = Buffer.from(stored);
    const decipher = createDecipheriv('aes-256-gcm', this.config.faceKey, raw.subarray(0, 12));
    decipher.setAAD(Buffer.from(userId));
    decipher.setAuthTag(raw.subarray(raw.length - 16));
    const plain = Buffer.concat([decipher.update(raw.subarray(12, raw.length - 16)), decipher.final()]);
    const out = new Float32Array(FACE_SIZE);
    for (let i = 0; i < FACE_SIZE; i++) out[i] = plain.readFloatLE(i * 4);
    return out;
  }

  private async stored(userId: string): Promise<FaceRow | null> {
    return this.db.one<FaceRow>('SELECT embedding, model FROM faces WHERE user_id = $1', [userId]);
  }

  async isRegistered(userId: string): Promise<boolean> {
    return (await this.stored(userId))?.model === FACE_MODEL;
  }

  async status(userId: string) {
    const pending = await this.db.one(
      `SELECT 1 FROM face_change_requests WHERE user_id = $1 AND status = 'pending'`,
      [userId],
    );
    return { registered: await this.isRegistered(userId), changePending: pending !== null };
  }

  async matches(userId: string, face: Float32Array): Promise<boolean> {
    const row = await this.stored(userId);
    if (row?.model !== FACE_MODEL) throw new AppError(ErrorCode.FACE_NOT_REGISTERED);
    let saved: Float32Array;
    try {
      saved = this.decrypt(userId, row.embedding);
    } catch {
      // FACE_KEY đã đổi: dữ liệu cũ không đọc được nữa, phải đăng ký lại.
      await this.db.query('DELETE FROM faces WHERE user_id = $1', [userId]);
      throw new AppError(ErrorCode.FACE_NOT_REGISTERED);
    }
    return similarity(saved, face) >= this.config.faceThreshold;
  }

  /** Tài khoản khác có khuôn mặt giống đến mức xác thực thay nhau được. */
  private async lookAlike(userId: string, face: Float32Array): Promise<string | null> {
    const rows = await this.db.query<{ user_id: string; embedding: Uint8Array }>(
      'SELECT user_id, embedding FROM faces WHERE user_id <> $1 AND model = $2',
      [userId, FACE_MODEL],
    );
    let best: string | null = null;
    let score = this.config.faceThreshold;
    for (const r of rows) {
      try {
        const s = similarity(this.decrypt(r.user_id, r.embedding), face);
        if (s >= score) [best, score] = [r.user_id, s];
      } catch {
        // Dữ liệu mã hóa bằng khóa cũ: chủ tài khoản sẽ phải đăng ký lại, bỏ qua ở đây.
      }
    }
    return best;
  }

  /** Chỉ điện thoại đã gắn với tài khoản mới đăng ký được. */
  async register(user: UserRow, deviceId: string | null, face: Float32Array) {
    if (!deviceId) throw new AppError(ErrorCode.DEVICE_REQUIRED);
    if (user.device_id !== deviceId) throw new AppError(ErrorCode.DEVICE_MISMATCH);
    const data = this.encrypt(user.id, face);
    const duplicateOf = await this.lookAlike(user.id, face);
    let needsReview = false;
    await this.db.tx(async (c) => {
      const current = await c.query<FaceRow>('SELECT model FROM faces WHERE user_id = $1', [user.id]);
      if (current.rows[0]?.model !== FACE_MODEL && !duplicateOf) {
        await c.query(
          `INSERT INTO faces (user_id, embedding, model, created_at) VALUES ($1, $2, $3, now())
           ON CONFLICT (user_id) DO UPDATE
             SET embedding = EXCLUDED.embedding, model = EXCLUDED.model, created_at = now()`,
          [user.id, data, FACE_MODEL],
        );
        return;
      }
      needsReview = true;
      await c.query(
        `DELETE FROM face_change_requests WHERE user_id = $1 AND status = 'pending'`,
        [user.id],
      );
      await c.query(
        `INSERT INTO face_change_requests
           (id, user_id, embedding, model, status, created_at, duplicate_of)
         VALUES ($1, $2, $3, $4, 'pending', now(), $5)`,
        [`fcr_${randomUUID()}`, user.id, data, FACE_MODEL, duplicateOf],
      );
    });
    if (needsReview) {
      const lecturers = await this.db.query<{ id: string }>(
        `SELECT DISTINCT c.lecturer_id AS id FROM courses c
           JOIN enrollments e ON e.course_code = c.code WHERE e.student_id = $1`,
        [user.id],
      );
      this.realtime.notifyUsers(lecturers.map((l) => l.id), 'requests');
    }
    return this.status(user.id);
  }

  /** Yêu cầu đổi khuôn mặt của sinh viên học các môn do giảng viên này dạy. */
  async pendingFor(lecturerId: string) {
    const rows = await this.db.query<
      FaceChangeRow & { student_name: string; student_code: string; twin: string | null }
    >(
      `SELECT DISTINCT r.id, r.user_id, r.created_at, u.name AS student_name, u.code AS student_code,
              d.name || ' (' || d.code || ')' AS twin
         FROM face_change_requests r
         JOIN users u ON u.id = r.user_id
         LEFT JOIN users d ON d.id = r.duplicate_of
         JOIN enrollments e ON e.student_id = r.user_id
         JOIN courses c ON c.code = e.course_code
        WHERE c.lecturer_id = $1 AND r.status = 'pending'
        ORDER BY r.created_at DESC`,
      [lecturerId],
    );
    return rows.map((r) => ({
      id: r.id,
      studentId: r.user_id,
      studentName: r.student_name,
      studentCode: r.student_code,
      /** Tài khoản đã có khuôn mặt giống như vậy, null nếu không có. */
      duplicateOf: r.twin,
      createdAt: r.created_at.toISOString(),
    }));
  }

  async review(lecturerId: string, id: string, approve: boolean) {
    const done = await this.db.tx(async (c) => {
      const res = await c.query<FaceChangeRow>(
        `SELECT r.* FROM face_change_requests r
           JOIN enrollments e ON e.student_id = r.user_id
           JOIN courses co ON co.code = e.course_code
          WHERE r.id = $1 AND r.status = 'pending' AND co.lecturer_id = $2
          LIMIT 1`,
        [id, lecturerId],
      );
      const req = res.rows[0];
      if (!req) throw new AppError(ErrorCode.FACE_CHANGE_NOT_FOUND);
      if (approve) {
        await c.query(
          `INSERT INTO faces (user_id, embedding, model, created_at) VALUES ($1, $2, $3, now())
           ON CONFLICT (user_id) DO UPDATE
             SET embedding = EXCLUDED.embedding, model = EXCLUDED.model, created_at = now()`,
          [req.user_id, req.embedding, req.model],
        );
      }
      // Xử lý xong thì không giữ lại dữ liệu khuôn mặt trong yêu cầu.
      const status = approve ? 'approved' : 'rejected';
      await c.query(
        `UPDATE face_change_requests
            SET status = $2, embedding = NULL, reviewed_by = $3, reviewed_at = now()
          WHERE id = $1`,
        [id, status, lecturerId],
      );
      return { id, status, userId: req.user_id };
    });
    this.realtime.notifyUsers([done.userId], 'requests');
    return { id: done.id, status: done.status };
  }
}
