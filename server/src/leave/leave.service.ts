import { randomUUID } from 'node:crypto';

import { Injectable } from '@nestjs/common';

import { AttendanceService } from '../attendance/attendance.service';
import { UserRow } from '../auth/auth.service';
import { AppError, ErrorCode, optionalString } from '../common/errors';
import { DbService } from '../db/db.service';
import { RealtimeService } from '../realtime/realtime.service';
import { ScheduleService } from '../schedule/schedule.service';

const MAX_FILES = 3;
const MAX_FILE_BYTES = 3 * 1024 * 1024;
/** Ảnh gửi dạng base64 nên dài hơn bản gốc khoảng 4/3 lần */
export const MAX_LEAVE_BODY = Math.ceil(MAX_FILES * MAX_FILE_BYTES * 1.4);

interface LeaveRow {
  id: string;
  student_id: string;
  student_name: string;
  student_code: string;
  department: string;
  lecturer_id: string;
  lecturer_name: string;
  session_id: string;
  course_code: string;
  course_name: string;
  session_start: Date;
  reason: string;
  status: 'pending' | 'approved' | 'rejected';
  note: string | null;
  created_at: Date;
  reviewed_at: Date | null;
  class_name: string;
  phone: string;
  place: string;
  files: number;
}

interface Image {
  mime: string;
  data: Buffer;
}

/** Thông tin người viết tự điền để in trên đơn, được bỏ trống */
export interface PaperInfo {
  className: string;
  phone: string;
  place: string;
}

export function parsePaperInfo(body: unknown): PaperInfo {
  return {
    className: optionalString(body, 'className', 30),
    phone: optionalString(body, 'phone', 20),
    place: optionalString(body, 'place', 60),
  };
}

/** Nhận loại ảnh theo các byte đầu, không tin tên hay loại do máy gửi khai */
function mimeOf(b: Buffer): string | null {
  if (b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'image/jpeg';
  if (b.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) {
    return 'image/png';
  }
  if (b.toString('latin1', 0, 4) === 'RIFF' && b.toString('latin1', 8, 12) === 'WEBP') {
    return 'image/webp';
  }
  return null;
}

/** Trường "images": tối đa 3 ảnh JPEG, PNG hoặc WebP, mã hóa base64. Có thể bỏ trống */
export function parseImages(body: unknown): Image[] {
  const raw = (body as Record<string, unknown> | undefined)?.images ?? [];
  if (!Array.isArray(raw) || raw.length > MAX_FILES) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, `Chỉ gửi được tối đa ${MAX_FILES} ảnh.`);
  }
  return raw.map((v) => {
    const data = Buffer.from(typeof v === 'string' ? v : '', 'base64');
    if (data.length > MAX_FILE_BYTES) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Ảnh minh chứng quá lớn (tối đa 3 MB).');
    }
    const mime = mimeOf(data);
    if (!mime) throw new AppError(ErrorCode.VALIDATION_FAILED, 'Ảnh minh chứng không đọc được.');
    return { mime, data };
  });
}

const SELECT = `
  SELECT l.id, l.student_id, u.name AS student_name, u.code AS student_code, u.department,
         c.lecturer_id, g.name AS lecturer_name, l.session_id, l.course_code, l.course_name,
         l.session_start, l.reason, l.status, l.note, l.created_at, l.reviewed_at,
         l.class_name, l.phone, l.place,
         (SELECT count(*) FROM leave_files f WHERE f.leave_id = l.id) AS files
    FROM leave_requests l
    JOIN users u ON u.id = l.student_id
    JOIN courses c ON c.code = l.course_code
    JOIN users g ON g.id = c.lecturer_id`;

function toJson(r: LeaveRow) {
  return {
    id: r.id,
    studentId: r.student_id,
    studentName: r.student_name,
    studentCode: r.student_code,
    department: r.department,
    lecturerId: r.lecturer_id,
    lecturerName: r.lecturer_name,
    sessionId: r.session_id,
    courseCode: r.course_code,
    courseName: r.course_name,
    sessionStart: r.session_start.toISOString(),
    reason: r.reason,
    status: r.status,
    note: r.note,
    className: r.class_name,
    phone: r.phone,
    place: r.place,
    createdAt: r.created_at.toISOString(),
    reviewedAt: r.reviewed_at ? r.reviewed_at.toISOString() : null,
    attachments: Array.from({ length: r.files }, (_, i) => `/leaves/${r.id}/files/${i}`),
  };
}

/** Đơn xin nghỉ: sinh viên gửi cho giảng viên của buổi đó, duyệt xong thì ghi "có phép" */
@Injectable()
export class LeaveService {
  constructor(
    private readonly db: DbService,
    private readonly schedule: ScheduleService,
    private readonly attendance: AttendanceService,
    private readonly realtime: RealtimeService,
  ) {}

  async listFor(user: UserRow) {
    const mine = user.role === 'student' ? 'l.student_id' : 'c.lecturer_id';
    const rows = await this.db.query<LeaveRow>(
      `${SELECT} WHERE ${mine} = $1 ORDER BY l.created_at DESC LIMIT 200`,
      [user.id],
    );
    return rows.map(toJson);
  }

  private async byId(id: string): Promise<LeaveRow | null> {
    return this.db.one<LeaveRow>(`${SELECT} WHERE l.id = $1`, [id]);
  }

  /** Đơn mà người này được xem: của chính mình, hoặc của lớp mình dạy */
  private async visible(user: UserRow, id: string): Promise<LeaveRow> {
    const r = await this.byId(id);
    if (!r || (r.student_id !== user.id && r.lecturer_id !== user.id)) {
      throw new AppError(ErrorCode.LEAVE_NOT_FOUND);
    }
    return r;
  }

  async create(user: UserRow, sessionId: string, reason: string, images: Image[], info: PaperInfo) {
    const s = await this.schedule.byId(sessionId);
    if (!s) throw new AppError(ErrorCode.SESSION_NOT_FOUND);
    if (!(await this.attendance.enrolled(user.id, s.courseCode))) {
      throw new AppError(ErrorCode.NOT_ENROLLED);
    }
    if (new Date() >= s.end) {
      throw new AppError(ErrorCode.SESSION_ENDED, 'Buổi học đã kết thúc, không gửi đơn được nữa.');
    }
    if (reason.length < 5) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Lý do cần ít nhất 5 ký tự.');
    }
    const id = `lv_${randomUUID()}`;
    await this.db.tx(async (c) => {
      const active = await c.query(
        `SELECT 1 FROM leave_requests
          WHERE session_id = $1 AND student_id = $2 AND status IN ('pending', 'approved')`,
        [s.id, user.id],
      );
      if (active.rows.length > 0) throw new AppError(ErrorCode.LEAVE_EXISTS);
      await c.query(
        `INSERT INTO leave_requests (id, student_id, session_id, course_code, course_name,
                                     session_start, reason, class_name, phone, place, status, created_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'pending', now())`,
        [id, user.id, s.id, s.courseCode, s.courseName, s.start, reason,
          info.className, info.phone, info.place],
      );
      for (const [i, image] of images.entries()) {
        await c.query(
          'INSERT INTO leave_files (leave_id, position, mime, data) VALUES ($1, $2, $3, $4)',
          [id, i, image.mime, image.data],
        );
      }
    });
    this.realtime.notifyUsers([s.lecturerId], 'leave');
    return toJson((await this.byId(id))!);
  }

  async cancel(user: UserRow, id: string) {
    const r = await this.visible(user, id);
    const gone = await this.db.query(
      `DELETE FROM leave_requests WHERE id = $1 AND student_id = $2 AND status = 'pending' RETURNING id`,
      [id, user.id],
    );
    if (gone.length === 0) throw new AppError(ErrorCode.LEAVE_NOT_FOUND);
    this.realtime.notifyUsers([r.lecturer_id], 'leave');
    return { id };
  }

  async review(user: UserRow, id: string, approve: boolean, note: string | null) {
    const r = await this.visible(user, id);
    const done = await this.db.query(
      `UPDATE leave_requests SET status = $2, note = $3, reviewed_by = $4, reviewed_at = now()
        WHERE id = $1 AND status = 'pending' RETURNING id`,
      [id, approve ? 'approved' : 'rejected', note, user.id],
    );
    if (done.length === 0) throw new AppError(ErrorCode.LEAVE_NOT_FOUND);
    if (approve) {
      const s = await this.schedule.byId(r.session_id);
      if (s) await this.attendance.excuse(s, r.student_id, user);
    }
    this.realtime.notifyUsers([r.student_id, user.id], 'leave');
    return toJson((await this.byId(id))!);
  }

  async file(user: UserRow, id: string, position: number): Promise<Image> {
    await this.visible(user, id);
    const f = await this.db.one<{ mime: string; data: Uint8Array }>(
      'SELECT mime, data FROM leave_files WHERE leave_id = $1 AND position = $2',
      [id, position],
    );
    if (!f) throw new AppError(ErrorCode.NOT_FOUND);
    return { mime: f.mime, data: Buffer.from(f.data) };
  }
}
