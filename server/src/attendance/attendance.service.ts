import { randomUUID } from 'node:crypto';

import { Inject, Injectable } from '@nestjs/common';

import { UserRow, userToJson } from '../auth/auth.service';
import { AppError, ErrorCode } from '../common/errors';
import { APP_CONFIG, AppConfig } from '../config';
import { DbService } from '../db/db.service';
import { FaceService } from '../face/face.service';
import { RealtimeService } from '../realtime/realtime.service';
import { ClassSession, courseOf, ScheduleService, sessionToJson } from '../schedule/schedule.service';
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
  edited_by_id: string | null;
  edited_by_name: string | null;
  edited_at: Date | null;
  is_demo: number;
}

interface StateRow {
  session_id: string;
  is_open: boolean;
  secret: string;
}

interface TicketRow {
  id: string;
  session_id: string;
  device_id: string;
  scanned_at: Date;
  expires_at: Date;
  attempts: number;
}

/** Một lượt quét được thử khuôn mặt tối đa bao nhiêu lần. */
const MAX_FACE_TRIES = 5;

export type SessionChange = 'attendance' | 'opened' | 'closed';

const SELECT_RECORD = `
  SELECT a.*, u.name AS student_name,
         EXISTS (SELECT 1 FROM demo_ids d WHERE d.session_id = a.session_id) AS is_demo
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
    editedById: r.edited_by_id,
    editedByName: r.edited_by_name,
    editedAt: r.edited_at ? r.edited_at.toISOString() : null,
    isDemo: Boolean(r.is_demo),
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
    private readonly faces: FaceService,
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

  /** Hết giờ học thì coi như đã đóng, dù giảng viên quên bấm đóng. */
  async state(sessionId: string) {
    const row = await this.stateRow(sessionId);
    const s = row?.is_open ? await this.schedule.byId(sessionId) : null;
    return { sessionId, isOpen: s !== null && new Date() < s.end };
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

  async enrolled(studentId: string, courseCode: string): Promise<boolean> {
    return !!(await this.db.one(
      'SELECT 1 FROM enrollments WHERE student_id = $1 AND course_code = $2',
      [studentId, courseCode],
    ));
  }

  /** Mã của các sinh viên có tên trong lớp. */
  async studentIds(courseCode: string): Promise<string[]> {
    const rows = await this.db.query<{ student_id: string }>(
      'SELECT student_id FROM enrollments WHERE course_code = $1',
      [courseCode],
    );
    return rows.map((r) => r.student_id);
  }

  // ---------- Giảng viên ----------

  /** Danh sách lớp của đúng môn trong buổi này. */
  async rosterOf(sessionId: string, user: UserRow) {
    const s = await this.sessionForLecturer(sessionId, user);
    const rows = await this.db.query<UserRow>(
      `SELECT u.* FROM users u JOIN enrollments e ON e.student_id = u.id
        WHERE e.course_code = $1 ORDER BY u.code`,
      [s.courseCode],
    );
    return rows.map(userToJson);
  }

  /** Số người có mặt và sĩ số của nhiều buổi trong một lần hỏi. Buổi của người khác thì bỏ qua. */
  async counts(sessionIds: string[], user: UserRow) {
    const courses = await this.schedule.coursesOf(user);
    const mine = sessionIds.filter((id) => courses.has(courseOf(id)));
    const attended = await this.db.query<{ session_id: string; n: number }>(
      `SELECT session_id, count(*) AS n FROM attendance
        WHERE session_id IN (SELECT value FROM json_each($1)) AND status IN ('present', 'late')
        GROUP BY session_id`,
      [JSON.stringify(mine)],
    );
    const roster = await this.db.query<{ course_code: string; n: number }>(
      'SELECT course_code, count(*) AS n FROM enrollments GROUP BY course_code',
    );
    const bySession = new Map(attended.map((r) => [r.session_id, r.n]));
    const byCourse = new Map(roster.map((r) => [r.course_code, r.n]));
    return mine.map((id) => ({
      sessionId: id,
      attended: bySession.get(id) ?? 0,
      roster: byCourse.get(courseOf(id)) ?? 0,
    }));
  }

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
    if (!row || !(await this.state(sessionId)).isOpen) {
      throw new AppError(ErrorCode.SESSION_NOT_OPEN);
    }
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
    this.realtime.notifyUsers([studentId], 'attendance');
    const row = await this.db.one<AttendanceRow>(
      `${SELECT_RECORD} WHERE a.session_id = $1 AND a.student_id = $2`,
      [s.id, studentId],
    );
    return recordToJson(row!);
  }

  /** Đơn nghỉ được duyệt: ghi "có phép", trừ khi sinh viên đã có mặt trong buổi đó. */
  async excuse(s: ClassSession, studentId: string, editor: UserRow): Promise<void> {
    if (await this.attended(s.id, studentId)) return;
    await this.markManual(s.id, studentId, 'excused', editor);
  }

  // ---------- Sinh viên ----------

  async history(user: UserRow) {
    const rows = await this.db.query<AttendanceRow>(
      `${SELECT_RECORD} WHERE a.student_id = $1 ORDER BY a.session_start DESC`,
      [user.id],
    );
    const out = [...rows.map(recordToJson), ...(await this.missed(user, rows))];
    return out.sort((a, b) => b.sessionStart.localeCompare(a.sessionStart));
  }

  /**
   * Buổi đã mở điểm danh, đã kết thúc mà sinh viên không có lượt nào thì là vắng.
   * Buổi giảng viên không mở điểm danh và buổi mẫu thì không tính.
   */
  private async missed(user: UserRow, records: AttendanceRow[]) {
    const known = new Set(records.map((r) => r.session_id));
    const courses = await this.schedule.coursesOf(user);
    const opened = await this.db.query<{ session_id: string }>(
      'SELECT session_id FROM session_state WHERE opened_at IS NOT NULL',
    );
    const now = new Date();
    const out: ReturnType<typeof recordToJson>[] = [];
    for (const { session_id: id } of opened) {
      if (known.has(id) || !courses.has(courseOf(id))) continue;
      const s = await this.schedule.byId(id);
      if (!s || s.isDemo || now < s.end) continue;
      out.push({
        id: `vang_${id}`,
        sessionId: id,
        studentId: user.id,
        studentName: user.name,
        courseCode: s.courseCode,
        courseName: s.courseName,
        room: s.room,
        sessionStart: s.start.toISOString(),
        checkedAt: s.end.toISOString(),
        status: 'absent',
        manual: false,
        editedById: null,
        editedByName: null,
        editedAt: null,
        isDemo: false,
      });
    }
    return out;
  }

  /**
   * Bước 1, ngay khi quét: kiểm tra mã trong lúc nó còn hạn rồi giữ chỗ để xác thực khuôn mặt.
   * Nhờ vậy mã đổi trong lúc đang chụp mặt cũng không làm hỏng lượt điểm danh.
   *
   * Kiểm tra theo thứ tự cố định để mỗi lượt sai chỉ nhận đúng một mã lỗi:
   * mã đúng dạng, buổi tồn tại, có tên trong lớp, buổi đang mở, chưa kết thúc,
   * chữ ký đúng, mã còn hạn, đúng điện thoại đã gắn, chưa điểm danh, đã có khuôn mặt.
   */
  async scan(user: UserRow, deviceId: string | null, token: string) {
    const now = new Date();
    const qr = this.qr.parse(token);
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
    this.assertCanCheckIn(await this.statusOf(s.id, user.id));
    if (!(await this.faces.isRegistered(user.id))) throw new AppError(ErrorCode.FACE_NOT_REGISTERED);

    const id = `ci_${randomUUID()}`;
    const expiresAt = new Date(now.getTime() + this.config.checkinTtlSeconds * 1000);
    await this.db.query(
      `INSERT INTO checkin_tickets (id, session_id, student_id, device_id, scanned_at, expires_at)
       VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (session_id, student_id) DO UPDATE
         SET id = EXCLUDED.id, device_id = EXCLUDED.device_id, scanned_at = EXCLUDED.scanned_at,
             expires_at = EXCLUDED.expires_at, attempts = 0`,
      [id, s.id, user.id, deviceId, now, expiresAt],
    );
    return { ticket: id, seconds: this.config.checkinTtlSeconds, session: sessionToJson(s) };
  }

  private async statusOf(sessionId: string, studentId: string): Promise<AttendanceStatus | null> {
    const row = await this.db.one<{ status: AttendanceStatus }>(
      'SELECT status FROM attendance WHERE session_id = $1 AND student_id = $2',
      [sessionId, studentId],
    );
    return row?.status ?? null;
  }

  private async attended(sessionId: string, studentId: string): Promise<boolean> {
    const status = await this.statusOf(sessionId, studentId);
    return status !== null && ATTENDED.has(status);
  }

  /** Giảng viên đã ghi vắng thì quét lại mã cũng không đổi được, phải do giảng viên sửa. */
  private assertCanCheckIn(status: AttendanceStatus | null): void {
    if (status && ATTENDED.has(status)) throw new AppError(ErrorCode.ALREADY_CHECKED_IN);
    if (status === 'absent') throw new AppError(ErrorCode.MARKED_ABSENT);
  }

  /** Bước 2: khuôn mặt khớp thì ghi nhận. Giờ điểm danh là giờ quét mã. */
  async checkIn(user: UserRow, deviceId: string | null, ticketId: string, face: Float32Array) {
    const ticket = await this.db.one<TicketRow>(
      'SELECT * FROM checkin_tickets WHERE id = $1 AND student_id = $2',
      [ticketId, user.id],
    );
    if (!ticket || new Date() >= ticket.expires_at) throw new AppError(ErrorCode.CHECKIN_EXPIRED);
    if (ticket.device_id !== deviceId) throw new AppError(ErrorCode.DEVICE_MISMATCH);
    const s = await this.sessionOr404(ticket.session_id);
    // Tăng số lần thử trước khi so khớp, để gửi dồn nhiều request cùng lúc cũng không vượt giới hạn.
    const tries = await this.db.one<{ attempts: number }>(
      'UPDATE checkin_tickets SET attempts = attempts + 1 WHERE id = $1 RETURNING attempts',
      [ticket.id],
    );
    if (!tries) throw new AppError(ErrorCode.CHECKIN_EXPIRED);
    if (tries.attempts > MAX_FACE_TRIES) throw new AppError(ErrorCode.FACE_TOO_MANY_TRIES);
    if (!(await this.faces.matches(user.id, face))) throw new AppError(ErrorCode.FACE_MISMATCH);

    const at = ticket.scanned_at;
    const late = at.getTime() > s.start.getTime() + this.config.lateAfterMinutes * 60_000;
    const status: AttendanceStatus = late ? 'late' : 'present';

    await this.db.tx(async (c) => {
      const existing = await c.query<{ status: AttendanceStatus }>(
        'SELECT status FROM attendance WHERE session_id = $1 AND student_id = $2',
        [s.id, user.id],
      );
      this.assertCanCheckIn(existing.rows[0]?.status ?? null);
      await c.query(
        `INSERT INTO attendance (id, session_id, student_id, course_code, course_name, room,
                                 session_start, checked_at, status, manual, device_id)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, false, $10)
         ON CONFLICT (session_id, student_id) DO UPDATE
           SET checked_at = EXCLUDED.checked_at, status = EXCLUDED.status, manual = false,
               device_id = EXCLUDED.device_id,
               edited_by_id = NULL, edited_by_name = NULL, edited_at = NULL`,
        [
          `att_${randomUUID()}`,
          s.id,
          user.id,
          s.courseCode,
          s.courseName,
          s.room,
          s.start,
          at,
          status,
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
