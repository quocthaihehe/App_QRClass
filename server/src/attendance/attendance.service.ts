import { randomUUID } from 'node:crypto';

import { Inject, Injectable } from '@nestjs/common';

import { UserRow, userToJson } from '../auth/auth.service';
import { AppError, ErrorCode } from '../common/errors';
import { APP_CONFIG, AppConfig } from '../config';
import { DbService } from '../db/db.service';
import { RealtimeService } from '../realtime/realtime.service';
import { ClassSession, ScheduleService } from '../schedule/schedule.service';
import { QrService, QrTicket } from './qr.service';

export type AttendanceStatus = 'present' | 'late' | 'absent' | 'excused';
const STATUSES: AttendanceStatus[] = ['present', 'late', 'absent', 'excused'];
const ATTENDED = new Set<AttendanceStatus>(['present', 'late']);

interface AttendanceRow {
  id: string;
  session_id: string;
  student_id: string;
  student_name: string;
  course_code: string;
  course_name: string;
  room: string;
  session_start: Date;
  checked_at: Date;
  status: AttendanceStatus;
  manual: boolean;
  lat: number | null;
  lng: number | null;
  accuracy_m: number | null;
  is_mock: boolean | null;
  edited_by_id: string | null;
  edited_by_name: string | null;
  edited_at: Date | null;
}

interface StateRow {
  session_id: string;
  is_open: boolean;
  secret: string;
}

export interface CheckInInput {
  token: string;
  lat: number | null;
  lng: number | null;
  accuracyM: number | null;
  isMock: boolean | null;
}

export type SessionChange = 'attendance' | 'opened' | 'closed';

const SELECT_RECORD = `
  SELECT a.*, u.name AS student_name
    FROM attendance a JOIN users u ON u.id = a.student_id`;

export function recordToJson(r: AttendanceRow) {
  return {
    id: r.id,
    sessionId: r.session_id,
    studentId: r.student_id,
    studentName: r.student_name,
    courseCode: r.course_code,
    courseName: r.course_name,
    room: r.room,
    sessionStart: r.session_start.toISOString(),
    checkedAt: r.checked_at.toISOString(),
    status: r.status,
    manual: r.manual,
    lat: r.lat,
    lng: r.lng,
    editedById: r.edited_by_id,
    editedByName: r.edited_by_name,
    editedAt: r.edited_at ? r.edited_at.toISOString() : null,
  };
}

@Injectable()
export class AttendanceService {
  private readonly listeners: ((sessionId: string, change: SessionChange) => void)[] = [];

  constructor(
    private readonly db: DbService,
    private readonly schedule: ScheduleService,
    private readonly qr: QrService,
    private readonly realtime: RealtimeService,
    @Inject(APP_CONFIG) private readonly config: AppConfig,
  ) {
    realtime.onWatch(async ({ sessionId, socket }, user) => {
      const session = await this.sessionForLecturer(sessionId, user);
      this.realtime.send(socket, 'session.state', await this.state(session.id));
      this.realtime.send(socket, 'attendance', {
        sessionId: session.id,
        records: (await this.recordsOf(session.id)).map(recordToJson),
      });
    });
  }

  onChange(fn: (sessionId: string, change: SessionChange) => void): void {
    this.listeners.push(fn);
  }

  private async emit(sessionId: string, change: SessionChange): Promise<void> {
    if (change === 'attendance') {
      this.realtime.publishSession(sessionId, 'attendance', {
        sessionId,
        records: (await this.recordsOf(sessionId)).map(recordToJson),
      });
    } else {
      this.realtime.publishSession(sessionId, 'session.state', await this.state(sessionId));
    }
    for (const fn of this.listeners) fn(sessionId, change);
  }

  // ---------- Truy vấn chung ----------

  async sessionOr404(id: string): Promise<ClassSession> {
    const s = await this.schedule.byId(id);
    if (!s) throw new AppError(ErrorCode.SESSION_NOT_FOUND);
    return s;
  }

  async sessionForLecturer(id: string, user: UserRow): Promise<ClassSession> {
    const s = await this.sessionOr404(id);
    if (user.role !== 'lecturer' || s.lecturerId !== user.id) {
      throw new AppError(ErrorCode.AUTH_FORBIDDEN);
    }
    return s;
  }

  private async stateRow(sessionId: string): Promise<StateRow | null> {
    return this.db.one<StateRow>('SELECT * FROM session_state WHERE session_id = $1', [sessionId]);
  }

  async state(sessionId: string) {
    const row = await this.stateRow(sessionId);
    return { sessionId, isOpen: row?.is_open ?? false };
  }

  async recordsOf(sessionId: string): Promise<AttendanceRow[]> {
    return this.db.query<AttendanceRow>(
      `${SELECT_RECORD} WHERE a.session_id = $1 ORDER BY a.checked_at`,
      [sessionId],
    );
  }

  async attendedCount(sessionId: string): Promise<number> {
    const row = await this.db.one<{ n: string }>(
      `SELECT count(*) AS n FROM attendance WHERE session_id = $1 AND status IN ('present', 'late')`,
      [sessionId],
    );
    return Number(row?.n ?? 0);
  }

  async rosterSize(courseCode: string): Promise<number> {
    const row = await this.db.one<{ n: string }>(
      'SELECT count(*) AS n FROM enrollments WHERE course_code = $1',
      [courseCode],
    );
    return Number(row?.n ?? 0);
  }

  private async enrolled(studentId: string, courseCode: string): Promise<boolean> {
    return !!(await this.db.one(
      'SELECT 1 FROM enrollments WHERE student_id = $1 AND course_code = $2',
      [studentId, courseCode],
    ));
  }

  // ---------- Giảng viên ----------

  async open(sessionId: string, user: UserRow) {
    const s = await this.sessionForLecturer(sessionId, user);
    if (new Date() >= s.end) throw new AppError(ErrorCode.SESSION_ENDED);
    await this.db.query(
      `INSERT INTO session_state (session_id, is_open, secret, opened_at)
       VALUES ($1, true, $2, now())
       ON CONFLICT (session_id) DO UPDATE SET is_open = true, opened_at = now()`,
      [s.id, this.qr.newSecret()],
    );
    await this.emit(s.id, 'opened');
    return this.state(s.id);
  }

  async close(sessionId: string, user: UserRow) {
    const s = await this.sessionForLecturer(sessionId, user);
    await this.db.query(
      'UPDATE session_state SET is_open = false, closed_at = now() WHERE session_id = $1',
      [s.id],
    );
    await this.emit(s.id, 'closed');
    return this.state(s.id);
  }

  /** Mã QR hiện tại của buổi đang mở. Chỉ giảng viên của buổi và trang chiếu đã ghép mới lấy được. */
  async ticketFor(sessionId: string, now = new Date()): Promise<QrTicket> {
    const row = await this.stateRow(sessionId);
    if (!row?.is_open) throw new AppError(ErrorCode.SESSION_NOT_OPEN);
    return this.qr.issue(row.secret, sessionId, now);
  }

  async qrForLecturer(sessionId: string, user: UserRow): Promise<QrTicket> {
    const s = await this.sessionForLecturer(sessionId, user);
    return this.ticketFor(s.id);
  }

  async listForLecturer(sessionId: string, user: UserRow) {
    const s = await this.sessionForLecturer(sessionId, user);
    return (await this.recordsOf(s.id)).map(recordToJson);
  }

  async roster(user: UserRow) {
    const rows = await this.db.query<UserRow>(
      `SELECT DISTINCT u.* FROM users u
         JOIN enrollments e ON e.student_id = u.id
         JOIN courses c ON c.code = e.course_code
        WHERE c.lecturer_id = $1
        ORDER BY u.code`,
      [user.id],
    );
    return rows.map(userToJson);
  }

  async markManual(sessionId: string, studentId: string, status: string, editor: UserRow) {
    const s = await this.sessionForLecturer(sessionId, editor);
    if (!STATUSES.includes(status as AttendanceStatus)) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Trạng thái không hợp lệ.');
    }
    if (!(await this.enrolled(studentId, s.courseCode))) {
      throw new AppError(ErrorCode.NOT_ENROLLED, 'Sinh viên không có tên trong lớp này.');
    }
    await this.db.query(
      `INSERT INTO attendance (id, session_id, student_id, course_code, course_name, room,
                               session_start, checked_at, status, manual,
                               edited_by_id, edited_by_name, edited_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, now(), $8, true, $9, $10, now())
       ON CONFLICT (session_id, student_id) DO UPDATE
         SET status = EXCLUDED.status, manual = true, edited_by_id = EXCLUDED.edited_by_id,
             edited_by_name = EXCLUDED.edited_by_name, edited_at = now()`,
      [
        `att_${randomUUID()}`,
        s.id,
        studentId,
        s.courseCode,
        s.courseName,
        s.room,
        s.start,
        status,
        editor.id,
        editor.name,
      ],
    );
    await this.emit(s.id, 'attendance');
    const row = await this.db.one<AttendanceRow>(
      `${SELECT_RECORD} WHERE a.session_id = $1 AND a.student_id = $2`,
      [s.id, studentId],
    );
    return recordToJson(row!);
  }

  // ---------- Sinh viên ----------

  async history(user: UserRow) {
    const rows = await this.db.query<AttendanceRow>(
      `${SELECT_RECORD} WHERE a.student_id = $1 ORDER BY a.session_start DESC`,
      [user.id],
    );
    return rows.map(recordToJson);
  }

  /**
   * Kiểm tra theo thứ tự cố định để mỗi lượt sai chỉ nhận đúng một mã lỗi:
   * mã đúng dạng, buổi tồn tại, có tên trong lớp, buổi đang mở, chưa kết thúc,
   * chữ ký đúng, mã còn hạn, đúng điện thoại đã gắn, chưa điểm danh.
   */
  async checkIn(user: UserRow, deviceId: string | null, input: CheckInInput) {
    if (user.role !== 'student') throw new AppError(ErrorCode.AUTH_FORBIDDEN);
    const now = new Date();
    const qr = this.qr.parse(input.token);
    if (!qr) throw new AppError(ErrorCode.QR_INVALID);
    const s = await this.schedule.byId(qr.sessionId);
    if (!s) throw new AppError(ErrorCode.QR_INVALID);
    if (!(await this.enrolled(user.id, s.courseCode))) throw new AppError(ErrorCode.NOT_ENROLLED);
    const state = await this.stateRow(s.id);
    if (!state?.is_open) throw new AppError(ErrorCode.SESSION_NOT_OPEN);
    if (now >= s.end) throw new AppError(ErrorCode.SESSION_ENDED);
    if (!this.qr.signatureValid(state.secret, qr)) throw new AppError(ErrorCode.QR_INVALID);
    if (!this.qr.isFresh(qr.slot, now)) throw new AppError(ErrorCode.QR_EXPIRED);
    if (!deviceId) throw new AppError(ErrorCode.DEVICE_REQUIRED);
    if (user.device_id !== deviceId) throw new AppError(ErrorCode.DEVICE_MISMATCH);

    const late = now.getTime() > s.start.getTime() + this.config.lateAfterMinutes * 60_000;
    const status: AttendanceStatus = late ? 'late' : 'present';

    await this.db.tx(async (c) => {
      const existing = await c.query<{ status: AttendanceStatus }>(
        'SELECT status FROM attendance WHERE session_id = $1 AND student_id = $2 FOR UPDATE',
        [s.id, user.id],
      );
      const prev = existing.rows[0];
      if (prev && ATTENDED.has(prev.status)) throw new AppError(ErrorCode.ALREADY_CHECKED_IN);
      await c.query(
        `INSERT INTO attendance (id, session_id, student_id, course_code, course_name, room,
                                 session_start, checked_at, status, manual,
                                 lat, lng, accuracy_m, is_mock, device_id)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, false, $10, $11, $12, $13, $14)
         ON CONFLICT (session_id, student_id) DO UPDATE
           SET checked_at = EXCLUDED.checked_at, status = EXCLUDED.status, manual = false,
               lat = EXCLUDED.lat, lng = EXCLUDED.lng, accuracy_m = EXCLUDED.accuracy_m,
               is_mock = EXCLUDED.is_mock, device_id = EXCLUDED.device_id,
               edited_by_id = NULL, edited_by_name = NULL, edited_at = NULL`,
        [
          `att_${randomUUID()}`,
          s.id,
          user.id,
          s.courseCode,
          s.courseName,
          s.room,
          s.start,
          now,
          status,
          input.lat,
          input.lng,
          input.accuracyM,
          input.isMock,
          deviceId,
        ],
      );
    });
    await this.emit(s.id, 'attendance');
    const row = await this.db.one<AttendanceRow>(
      `${SELECT_RECORD} WHERE a.session_id = $1 AND a.student_id = $2`,
      [s.id, user.id],
    );
    return recordToJson(row!);
  }
}
