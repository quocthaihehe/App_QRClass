import { randomUUID } from 'node:crypto';

import { Injectable } from '@nestjs/common';

import { AttendanceService } from '../attendance/attendance.service';
import { UserRow } from '../auth/auth.service';
import { AppError, ErrorCode } from '../common/errors';
import { DbService } from '../db/db.service';
import { FaceService } from '../face/face.service';
import { RealtimeService } from '../realtime/realtime.service';
import { ClassSession, courseOf, isOngoing, ScheduleService } from '../schedule/schedule.service';

const DURATION_SECONDS = 60;
const MAX_FACE_TRIES = 5;

interface CheckRow {
  id: string;
  session_id: string;
  created_at: Date;
  expires_at: Date;
}

/**
 * Điểm danh bất ngờ: giảng viên gửi giữa giờ, sinh viên có 60 giây để xác thực khuôn mặt.
 * Kết quả chỉ để giảng viên tham khảo, không tự đổi trạng thái điểm danh.
 */
@Injectable()
export class SurpriseService {
  constructor(
    private readonly db: DbService,
    private readonly schedule: ScheduleService,
    private readonly attendance: AttendanceService,
    private readonly faces: FaceService,
    private readonly realtime: RealtimeService,
  ) {}

  /** Sinh viên chỉ thấy lượt trả lời của chính mình. */
  private async toJson(r: CheckRow, s: ClassSession, user: UserRow) {
    const responses = await this.db.query<{
      student_id: string;
      student_name: string;
      verified_at: Date;
    }>(
      `SELECT r.student_id, u.name AS student_name, r.verified_at
         FROM surprise_responses r JOIN users u ON u.id = r.student_id
        WHERE r.check_id = $1 AND r.verified_at IS NOT NULL ORDER BY r.verified_at`,
      [r.id],
    );
    return {
      id: r.id,
      sessionId: s.id,
      courseCode: s.courseCode,
      courseName: s.courseName,
      room: s.room,
      lecturerId: s.lecturerId,
      lecturerName: s.lecturerName,
      createdAt: r.created_at.toISOString(),
      durationSeconds: Math.round((r.expires_at.getTime() - r.created_at.getTime()) / 1000),
      /** App tính giờ hết hạn theo đồng hồ của nó từ số này, nên máy lệch giờ cũng không sao. */
      remainingMs: Math.max(0, r.expires_at.getTime() - Date.now()),
      responses: responses
        .filter((x) => user.role === 'lecturer' || x.student_id === user.id)
        .map((x) => ({
          studentId: x.student_id,
          studentName: x.student_name,
          verifiedAt: x.verified_at.toISOString(),
          faceMatched: true,
        })),
    };
  }

  private async listJson(rows: CheckRow[], user: UserRow) {
    const out = [];
    for (const r of rows) {
      const s = await this.schedule.byId(r.session_id);
      if (s) out.push(await this.toJson(r, s, user));
    }
    return out;
  }

  async trigger(user: UserRow, sessionId: string) {
    const s = await this.attendance.sessionForLecturer(sessionId, user);
    if (!isOngoing(s, new Date())) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Chỉ gửi được trong giờ học của buổi này.');
    }
    const row = await this.db.tx(async (c) => {
      // Bấm hai lần liền nhau, hoặc bấm trên hai máy, thì vẫn là một lượt.
      const running = await c.query<CheckRow>(
        'SELECT * FROM surprise_checks WHERE session_id = $1 AND expires_at > now()',
        [s.id],
      );
      if (running.rows[0]) return running.rows[0];
      const now = Date.now();
      const made = await c.query<CheckRow>(
        `INSERT INTO surprise_checks (id, session_id, lecturer_id, created_at, expires_at)
         VALUES ($1, $2, $3, $4, $5) RETURNING *`,
        [`sp_${randomUUID()}`, s.id, user.id, new Date(now), new Date(now + DURATION_SECONDS * 1000)],
      );
      return made.rows[0];
    });
    this.realtime.notifyUsers(
      [...(await this.attendance.studentIds(s.courseCode)), user.id],
      'surprise',
    );
    return this.toJson(row, s, user);
  }

  async ofSession(user: UserRow, sessionId: string) {
    const s = await this.attendance.sessionForLecturer(sessionId, user);
    const rows = await this.db.query<CheckRow>(
      'SELECT * FROM surprise_checks WHERE session_id = $1 ORDER BY created_at DESC LIMIT 5',
      [s.id],
    );
    return this.listJson(rows, user);
  }

  async recentOf(user: UserRow) {
    const rows = await this.db.query<CheckRow>(
      'SELECT * FROM surprise_checks WHERE lecturer_id = $1 ORDER BY created_at DESC LIMIT 5',
      [user.id],
    );
    return this.listJson(rows, user);
  }

  async activeFor(user: UserRow) {
    const rows = await this.db.query<CheckRow>(
      `SELECT * FROM surprise_checks k
        WHERE k.expires_at > now()
          AND NOT EXISTS (SELECT 1 FROM surprise_responses r
                           WHERE r.check_id = k.id AND r.student_id = $1 AND r.verified_at IS NOT NULL)
        ORDER BY k.created_at DESC`,
      [user.id],
    );
    const courses = await this.schedule.coursesOf(user);
    return this.listJson(rows.filter((r) => courses.has(courseOf(r.session_id))), user);
  }

  private async visible(user: UserRow, id: string): Promise<{ row: CheckRow; s: ClassSession }> {
    const row = await this.db.one<CheckRow>('SELECT * FROM surprise_checks WHERE id = $1', [id]);
    const s = row ? await this.schedule.byId(row.session_id) : null;
    if (!row || !s || !(await this.schedule.coursesOf(user)).has(s.courseCode)) {
      throw new AppError(ErrorCode.SURPRISE_NOT_FOUND);
    }
    return { row, s };
  }

  async one(user: UserRow, id: string) {
    const { row, s } = await this.visible(user, id);
    return this.toJson(row, s, user);
  }

  async verify(user: UserRow, deviceId: string | null, id: string, face: Float32Array) {
    const { row, s } = await this.visible(user, id);
    if (new Date() >= row.expires_at) throw new AppError(ErrorCode.SURPRISE_EXPIRED);
    if (!deviceId) throw new AppError(ErrorCode.DEVICE_REQUIRED);
    if (user.device_id !== deviceId) throw new AppError(ErrorCode.DEVICE_MISMATCH);
    if (!(await this.faces.isRegistered(user.id))) throw new AppError(ErrorCode.FACE_NOT_REGISTERED);
    // Đếm trước khi so khớp để gửi dồn cũng không vượt giới hạn.
    const tries = await this.db.one<{ attempts: number }>(
      `INSERT INTO surprise_responses (check_id, student_id, attempts) VALUES ($1, $2, 1)
       ON CONFLICT (check_id, student_id) DO UPDATE SET attempts = attempts + 1
       RETURNING attempts`,
      [row.id, user.id],
    );
    if (tries!.attempts > MAX_FACE_TRIES) throw new AppError(ErrorCode.FACE_TOO_MANY_TRIES);
    if (!(await this.faces.matches(user.id, face))) throw new AppError(ErrorCode.FACE_MISMATCH);
    await this.db.query(
      `UPDATE surprise_responses SET verified_at = coalesce(verified_at, now())
        WHERE check_id = $1 AND student_id = $2`,
      [row.id, user.id],
    );
    this.realtime.notifyUsers([s.lecturerId], 'surprise');
    return this.toJson(row, s, user);
  }
}
