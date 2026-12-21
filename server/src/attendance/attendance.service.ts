import { randomUUID } from 'node:crypto';

import { Inject, Injectable } from '@nestjs/common';

import { UserRow, userToJson } from '../auth/auth.service';
import { AppError, ErrorCode } from '../common/errors';
import { APP_CONFIG, AppConfig } from '../config';
import { DbService } from '../db/db.service';
import {
  AnchorSource,
  chooseAnchor,
  clampRadius,
  classify,
  GeoFix,
  Geofence,
  isValidFix,
  usableAnchor,
} from '../geo/geo';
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
  revoked: boolean;
  fence_lat: number | null;
  fence_lng: number | null;
  fence_radius_m: number | null;
}

interface StateRow {
  session_id: string;
  is_open: boolean;
  secret: string;
  anchor_lat: number | null;
  anchor_lng: number | null;
  anchor_accuracy_m: number | null;
  anchor_source: AnchorSource | null;
  radius_m: number | null;
}

export interface GeofenceInput {
  /** Đặt tâm tại vị trí này (điện thoại giảng viên). */
  fix: GeoFix | null;
  /** Đưa tâm về tọa độ phòng học. */
  useRoom: boolean;
  radiusM: number | null;
}

export interface CheckInInput {
  token: string;
  lat: number | null;
  lng: number | null;
  accuracyM: number | null;
  isMock: boolean | null;
}

export type SessionChange = 'attendance' | 'opened' | 'closed';

/**
 * Mỗi lượt kèm tâm và bán kính của buổi. Buổi chưa từng mở (dữ liệu cũ) lấy tọa độ phòng học,
 * nên khoảng cách luôn tính theo tâm hiện tại: giảng viên dời tâm thì mọi khoảng cách đổi theo.
 */
const SELECT_RECORD = `
  SELECT a.*, u.name AS student_name,
         COALESCE(ss.anchor_lat, r.lat) AS fence_lat,
         COALESCE(ss.anchor_lng, r.lng) AS fence_lng,
         COALESCE(ss.radius_m, r.radius_m) AS fence_radius_m
    FROM attendance a
    JOIN users u ON u.id = a.student_id
    LEFT JOIN session_state ss ON ss.session_id = a.session_id
    LEFT JOIN rooms r ON r.code = a.room`;

export function recordToJson(r: AttendanceRow) {
  const fence =
    r.fence_lat === null || r.fence_lng === null || r.fence_radius_m === null
      ? null
      : { lat: r.fence_lat, lng: r.fence_lng, radiusM: r.fence_radius_m };
  const geo = classify(
    { lat: r.lat, lng: r.lng, accuracyM: r.accuracy_m, isMock: r.is_mock },
    fence,
  );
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
    accuracyM: r.accuracy_m === null ? null : Math.round(r.accuracy_m),
    isMock: r.is_mock === true,
    distanceM: geo.distanceM,
    zone: geo.zone,
    revoked: r.revoked,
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
    return { sessionId, isOpen: row?.is_open ?? false, geofence: fenceOf(row) };
  }

  /** Gửi trạng thái mới (có tâm) và bảng điểm danh tính lại khoảng cách. */
  private async publishGeofence(sessionId: string): Promise<void> {
    this.realtime.publishSession(sessionId, 'session.state', await this.state(sessionId));
    await this.emit(sessionId, 'attendance');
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

  /**
   * Mở điểm danh. [fix] là vị trí điện thoại giảng viên lúc bấm mở, có thể thiếu.
   * Vị trí đủ tin cậy thì làm tâm mới. Không có thì giữ tâm cũ khi mở lại,
   * hoặc dùng tọa độ phòng học khi mở lần đầu.
   */
  async open(sessionId: string, user: UserRow, fix: GeoFix | null = null) {
    const s = await this.sessionForLecturer(sessionId, user);
    if (new Date() >= s.end) throw new AppError(ErrorCode.SESSION_ENDED);
    const prev = await this.stateRow(s.id);
    const room = { lat: s.roomLat, lng: s.roomLng, radiusM: s.roomRadiusM };
    const kept = fenceOf(prev);
    const fence: Geofence =
      !usableAnchor(fix) && kept ? kept : chooseAnchor(fix, room, prev?.radius_m);
    await this.db.query(
      `INSERT INTO session_state (session_id, is_open, secret, opened_at,
                                  anchor_lat, anchor_lng, anchor_accuracy_m, anchor_source, radius_m)
       VALUES ($1, true, $2, now(), $3, $4, $5, $6, $7)
       ON CONFLICT (session_id) DO UPDATE
         SET is_open = true, opened_at = now(),
             anchor_lat = EXCLUDED.anchor_lat, anchor_lng = EXCLUDED.anchor_lng,
             anchor_accuracy_m = EXCLUDED.anchor_accuracy_m,
             anchor_source = EXCLUDED.anchor_source, radius_m = EXCLUDED.radius_m`,
      [s.id, this.qr.newSecret(), fence.lat, fence.lng, fence.accuracyM, fence.source, fence.radiusM],
    );
    await this.emit(s.id, 'opened');
    if (kept && (kept.lat !== fence.lat || kept.lng !== fence.lng)) await this.emit(s.id, 'attendance');
    return this.state(s.id);
  }

  /**
   * Giảng viên dời tâm về chỗ đang đứng, đưa tâm về phòng học hoặc đổi bán kính.
   * Chỉ làm được sau khi buổi đã mở ít nhất một lần.
   */
  async updateGeofence(sessionId: string, user: UserRow, input: GeofenceInput) {
    const s = await this.sessionForLecturer(sessionId, user);
    const prev = await this.stateRow(s.id);
    const current = fenceOf(prev);
    if (!prev || !current) throw new AppError(ErrorCode.SESSION_NOT_OPEN);
    const room = { lat: s.roomLat, lng: s.roomLng, radiusM: s.roomRadiusM };
    const radius = input.radiusM === null ? current.radiusM : clampRadius(input.radiusM);
    let next: Geofence = { ...current, radiusM: radius };
    if (input.fix) {
      if (!usableAnchor(input.fix)) {
        const acc = input.fix.accuracyM === null ? '' : ` (sai số ${Math.round(input.fix.accuracyM)} m)`;
        throw new AppError(
          ErrorCode.VALIDATION_FAILED,
          input.fix.isMock === true
            ? 'Không dùng được vị trí giả lập làm tâm.'
            : `Vị trí chưa đủ chính xác để làm tâm${acc}. Ra gần cửa sổ rồi thử lại.`,
        );
      }
      next = chooseAnchor(input.fix, room, radius);
    } else if (input.useRoom) {
      next = chooseAnchor(null, room, radius);
    }
    await this.db.query(
      `UPDATE session_state
          SET anchor_lat = $2, anchor_lng = $3, anchor_accuracy_m = $4, anchor_source = $5, radius_m = $6
        WHERE session_id = $1`,
      [s.id, next.lat, next.lng, next.accuracyM, next.source, next.radiusM],
    );
    await this.publishGeofence(s.id);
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
         SET status = EXCLUDED.status, manual = true, revoked = false,
             edited_by_id = EXCLUDED.edited_by_id,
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

  /**
   * Gỡ một lượt điểm danh (thường là lượt ngoài vòng). Lượt chuyển thành vắng và bị khóa:
   * sinh viên không tự quét lại được, chỉ giảng viên sửa tay mới mở lại.
   * Tọa độ được giữ để bản đồ vẫn hiện lượt đã gỡ.
   */
  async revoke(sessionId: string, studentId: string, editor: UserRow) {
    const s = await this.sessionForLecturer(sessionId, editor);
    const updated = await this.db.query<{ id: string }>(
      `UPDATE attendance
          SET status = 'absent', manual = true, revoked = true,
              edited_by_id = $3, edited_by_name = $4, edited_at = now()
        WHERE session_id = $1 AND student_id = $2 AND status IN ('present', 'late')
        RETURNING id`,
      [s.id, studentId, editor.id, editor.name],
    );
    if (updated.length === 0) {
      throw new AppError(ErrorCode.NOT_FOUND, 'Sinh viên này chưa có lượt điểm danh để gỡ.');
    }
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
   * chữ ký đúng, mã còn hạn, đúng điện thoại đã gắn, chưa điểm danh, chưa bị gỡ,
   * có vị trí. Lượt ngoài vòng vẫn được ghi, kèm khoảng cách để giảng viên xem trên bản đồ.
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
      const existing = await c.query<{ status: AttendanceStatus; revoked: boolean }>(
        'SELECT status, revoked FROM attendance WHERE session_id = $1 AND student_id = $2 FOR UPDATE',
        [s.id, user.id],
      );
      const prev = existing.rows[0];
      if (prev && ATTENDED.has(prev.status)) throw new AppError(ErrorCode.ALREADY_CHECKED_IN);
      if (prev?.revoked) throw new AppError(ErrorCode.CHECKIN_REVOKED);
      if (!isValidFix(input.lat, input.lng)) throw new AppError(ErrorCode.LOCATION_REQUIRED);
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

function fenceOf(row: StateRow | null): Geofence | null {
  if (!row || row.anchor_lat === null || row.anchor_lng === null || row.radius_m === null) {
    return null;
  }
  return {
    lat: row.anchor_lat,
    lng: row.anchor_lng,
    accuracyM: row.anchor_accuracy_m === null ? null : Math.round(row.anchor_accuracy_m),
    source: row.anchor_source ?? 'room',
    radiusM: row.radius_m,
  };
}
