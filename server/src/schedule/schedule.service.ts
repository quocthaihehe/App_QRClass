import { Injectable } from '@nestjs/common';

import { addDays, dateOnly, dayKey, dayText, isoWeekday, two } from '../common/time';
import { DbService } from '../db/db.service';

export interface ClassSession {
  id: string;
  courseCode: string;
  courseName: string;
  room: string;
  lecturerId: string;
  lecturerName: string;
  start: Date;
  end: Date;
  /** Buổi mẫu để thử, không tính vào số buổi. Xem DemoService. */
  isDemo: boolean;
}

interface SlotRow {
  course_code: string;
  course_name: string;
  lecturer_id: string;
  lecturer_name: string;
  weekday: number;
  start_minute: number;
  duration_min: number;
  room_code: string;
  from_day: string | null;
  to_day: string | null;
}

/** Mã môn trong mã buổi học dạng MÃMÔN-yyyyMMdd-HHmm. Mã môn có thể chứa dấu gạch. */
export function courseOf(sessionId: string): string {
  return sessionId.replace(/-\d{8}-\d{4}$/, '');
}

/** Dòng lịch này có học vào ngày [d] không. */
function appliesOn(r: SlotRow, d: Date): boolean {
  const day = dayText(d);
  return r.weekday === isoWeekday(d) && (!r.from_day || r.from_day <= day) && (!r.to_day || day <= r.to_day);
}

export function isOngoing(s: ClassSession, now: Date): boolean {
  return now >= s.start && now < s.end;
}

/**
 * Buổi học không lưu thành bảng: được tính từ thời khóa biểu tuần (course_slots)
 * với id dạng MÃMÔN-yyyyMMdd-HHmm, giống cách bản mock trong app đang làm.
 * Riêng buổi mẫu thì nằm trong demo_sessions.
 * Trạng thái mở/đóng của từng buổi nằm trong bảng session_state.
 */
@Injectable()
export class ScheduleService {
  private slotsCache: { at: number; rows: SlotRow[] } | null = null;

  constructor(private readonly db: DbService) {}

  private async slots(): Promise<SlotRow[]> {
    if (this.slotsCache && Date.now() - this.slotsCache.at < 3_000) {
      return this.slotsCache.rows;
    }
    const rows = await this.db.query<SlotRow>(
      `SELECT s.course_code, c.name AS course_name, c.lecturer_id, u.name AS lecturer_name,
              s.weekday, s.start_minute, s.duration_min, s.room_code, s.from_day, s.to_day
         FROM course_slots s
         JOIN courses c ON c.code = s.course_code
         JOIN users u ON u.id = c.lecturer_id
        ORDER BY s.weekday, s.start_minute`,
    );
    this.slotsCache = { at: Date.now(), rows };
    return rows;
  }

  invalidateCache(): void {
    this.slotsCache = null;
  }

  private make(day: Date, startMinute: number, minutes: number, slot: SlotRow, isDemo = false): ClassSession {
    const h = Math.floor(startMinute / 60);
    const m = startMinute % 60;
    const start = new Date(day.getFullYear(), day.getMonth(), day.getDate(), h, m);
    return {
      id: `${slot.course_code}-${dayKey(day)}-${two(h)}${two(m)}`,
      courseCode: slot.course_code,
      // Ghi thẳng vào tên để màn nào cũng thấy đây là buổi mẫu.
      courseName: isDemo ? `Buổi mẫu: ${slot.course_name}` : slot.course_name,
      room: slot.room_code,
      lecturerId: slot.lecturer_id,
      lecturerName: slot.lecturer_name,
      start,
      end: new Date(start.getTime() + minutes * 60_000),
      isDemo,
    };
  }

  /** Các buổi mẫu đã tạo trong ngày. */
  private async demoSessions(day: Date): Promise<ClassSession[]> {
    const rows = await this.db.query<SlotRow>(
      `SELECT d.course_code, c.name AS course_name, c.lecturer_id, u.name AS lecturer_name,
              d.start_minute, d.minutes AS duration_min,
              coalesce((SELECT room_code FROM course_slots s WHERE s.course_code = d.course_code LIMIT 1), 'mẫu') AS room_code
         FROM demo_sessions d
         JOIN courses c ON c.code = d.course_code
         JOIN users u ON u.id = c.lecturer_id
        WHERE d.day = $1`,
      [dayKey(day)],
    );
    return rows.map((r) => this.make(day, r.start_minute, r.duration_min, r, true));
  }

  /** Tất cả buổi trong ngày [day], chưa lọc theo người dùng. */
  async forDay(day: Date): Promise<ClassSession[]> {
    const d = dateOnly(day);
    const rows = await this.slots();
    const out = rows
      .filter((r) => appliesOn(r, d))
      .map((r) => this.make(d, r.start_minute, r.duration_min, r));
    out.push(...(await this.demoSessions(d)));
    out.sort((a, b) => a.start.getTime() - b.start.getTime());
    return out;
  }

  /** Dựng lại buổi học từ id. Trả null nếu id sai định dạng hoặc không khớp lịch. */
  async byId(id: string): Promise<ClassSession | null> {
    const m = /^([A-Z0-9][A-Z0-9_.-]*)-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})$/.exec(id);
    if (!m) return null;
    const day = new Date(Number(m[2]), Number(m[3]) - 1, Number(m[4]));
    const hh = Number(m[5]);
    const mm = Number(m[6]);
    if (Number.isNaN(day.getTime()) || hh > 23 || mm > 59) return null;
    const rows = await this.slots();
    const minute = hh * 60 + mm;
    const slot = rows.find(
      (r) => r.course_code === m[1] && r.start_minute === minute && appliesOn(r, day),
    );
    if (slot) return this.make(day, minute, slot.duration_min, slot);
    return (await this.demoSessions(day)).find((s) => s.id === id) ?? null;
  }

  /** Các buổi trong khoảng [from, to] (tính cả hai đầu) mà người dùng có liên quan. */
  async forUser(
    user: { id: string; role: string },
    from: Date,
    to: Date,
  ): Promise<ClassSession[]> {
    const courses = await this.coursesOf(user);
    const out: ClassSession[] = [];
    for (let d = dateOnly(from); d <= to; d = addDays(d, 1)) {
      for (const s of await this.forDay(d)) {
        if (courses.has(s.courseCode)) out.push(s);
      }
    }
    return out;
  }

  async coursesOf(user: { id: string; role: string }): Promise<Set<string>> {
    const rows =
      user.role === 'lecturer'
        ? await this.db.query<{ code: string }>(
            'SELECT code FROM courses WHERE lecturer_id = $1',
            [user.id],
          )
        : await this.db.query<{ code: string }>(
            'SELECT course_code AS code FROM enrollments WHERE student_id = $1',
            [user.id],
          );
    return new Set(rows.map((r) => r.code));
  }
}

export function sessionToJson(s: ClassSession) {
  return {
    id: s.id,
    courseCode: s.courseCode,
    courseName: s.courseName,
    room: s.room,
    lecturerId: s.lecturerId,
    lecturerName: s.lecturerName,
    start: s.start.toISOString(),
    end: s.end.toISOString(),
    isDemo: s.isDemo,
  };
}
