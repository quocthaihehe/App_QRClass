import { randomUUID } from 'node:crypto';

import { Injectable } from '@nestjs/common';

import { UserRow } from '../auth/auth.service';
import { AppError, ErrorCode, optionalString, requireString } from '../common/errors';
import { DbService } from '../db/db.service';
import { ClassSession, ScheduleService } from '../schedule/schedule.service';

interface TeachingLeaveRow {
  id: string;
  lecturer_name: string;
  lecturer_code: string;
  department: string;
  session_id: string;
  course_code: string;
  course_name: string;
  room: string;
  start_at: Date;
  end_at: Date;
  makeup_at: Date;
  makeup_room: string;
  reason: string;
  phone: string;
  place: string;
  created_at: Date;
}

/** Nội dung giảng viên điền trong đơn */
export interface TeachingLeaveInput {
  sessionId: string;
  reason: string;
  makeupStart: Date;
  makeupRoom: string;
  phone: string;
  place: string;
}

export function parseTeachingLeave(body: unknown): TeachingLeaveInput {
  const reason = requireString(body, 'reason', 500);
  if (reason.length < 5) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, 'Lý do cần ít nhất 5 ký tự.');
  }
  const makeupStart = new Date(requireString(body, 'makeupStart', 40));
  if (Number.isNaN(makeupStart.getTime())) {
    throw new AppError(ErrorCode.VALIDATION_FAILED, 'Thời gian dạy bù chưa hợp lệ.');
  }
  return {
    sessionId: requireString(body, 'sessionId', 64),
    reason,
    makeupStart,
    makeupRoom: requireString(body, 'makeupRoom', 30),
    phone: optionalString(body, 'phone', 20),
    place: optionalString(body, 'place', 60),
  };
}

const SELECT = `
  SELECT t.*, u.name AS lecturer_name, u.code AS lecturer_code, u.department
    FROM teaching_leaves t
    JOIN users u ON u.id = t.lecturer_id`;

function toJson(r: TeachingLeaveRow) {
  return {
    id: r.id,
    lecturerName: r.lecturer_name,
    lecturerCode: r.lecturer_code,
    department: r.department,
    sessionId: r.session_id,
    courseCode: r.course_code,
    courseName: r.course_name,
    room: r.room,
    sessionStart: r.start_at.toISOString(),
    sessionEnd: r.end_at.toISOString(),
    makeupStart: r.makeup_at.toISOString(),
    makeupRoom: r.makeup_room,
    reason: r.reason,
    phone: r.phone,
    place: r.place,
    createdAt: r.created_at.toISOString(),
  };
}

/**
 * Đơn xin nghỉ dạy và dạy bù. App chưa có tài khoản của Khoa nên đơn chỉ được lưu
 * để giảng viên in ra nộp, không tự đổi lịch học hay điểm danh
 */
@Injectable()
export class TeachingLeaveService {
  constructor(
    private readonly db: DbService,
    private readonly schedule: ScheduleService,
  ) {}

  async listFor(user: UserRow) {
    const rows = await this.db.query<TeachingLeaveRow>(
      `${SELECT} WHERE t.lecturer_id = $1 ORDER BY t.created_at DESC LIMIT 200`,
      [user.id],
    );
    return rows.map(toJson);
  }

  async create(user: UserRow, input: TeachingLeaveInput) {
    const s = await this.schedule.byId(input.sessionId);
    if (!s || s.lecturerId !== user.id) throw new AppError(ErrorCode.SESSION_NOT_FOUND);
    if (new Date() >= s.end) {
      throw new AppError(ErrorCode.SESSION_ENDED, 'Buổi học đã kết thúc, không làm đơn được nữa.');
    }
    await this.checkMakeup(user, s, input.makeupStart);

    const id = `tl_${randomUUID()}`;
    await this.db.tx(async (c) => {
      const old = await c.query('SELECT 1 FROM teaching_leaves WHERE session_id = $1', [s.id]);
      if (old.rows.length > 0) throw new AppError(ErrorCode.LEAVE_EXISTS);
      await c.query(
        `INSERT INTO teaching_leaves (id, lecturer_id, session_id, course_code, course_name, room,
                                      start_at, end_at, makeup_at, makeup_room, reason, phone,
                                      place, created_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, now())`,
        [id, user.id, s.id, s.courseCode, s.courseName, s.room, s.start, s.end,
          input.makeupStart, input.makeupRoom, input.reason, input.phone, input.place],
      );
    });
    const row = await this.db.one<TeachingLeaveRow>(`${SELECT} WHERE t.id = $1`, [id]);
    return toJson(row!);
  }

  /** Buổi dạy bù phải ở tương lai và không trùng giờ một buổi khác của giảng viên */
  private async checkMakeup(user: UserRow, s: ClassSession, start: Date): Promise<void> {
    if (start <= new Date()) {
      throw new AppError(ErrorCode.VALIDATION_FAILED, 'Thời gian dạy bù phải ở sau hiện tại.');
    }
    const end = new Date(start.getTime() + s.end.getTime() - s.start.getTime());
    for (const other of await this.schedule.forUser(user, start, end)) {
      if (other.id !== s.id && start < other.end && other.start < end) {
        throw new AppError(
          ErrorCode.VALIDATION_FAILED,
          `Giờ dạy bù trùng với lớp ${other.courseName}. Hãy chọn giờ khác.`,
        );
      }
    }
  }

  async remove(user: UserRow, id: string) {
    const gone = await this.db.query(
      'DELETE FROM teaching_leaves WHERE id = $1 AND lecturer_id = $2 RETURNING id',
      [id, user.id],
    );
    if (gone.length === 0) throw new AppError(ErrorCode.LEAVE_NOT_FOUND);
    return { id };
  }
}
