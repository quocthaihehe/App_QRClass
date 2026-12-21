import { Inject, Injectable } from '@nestjs/common';

import { APP_CONFIG, AppConfig } from '../config';
import { addDays, dateOnly, dayKey, isoWeekday, sameDay, two } from '../common/time';
import { DbService } from '../db/db.service';

export interface ClassSession {
  id: string;
  courseCode: string;
  courseName: string;
  room: string;
  roomLat: number;
  roomLng: number;
  roomRadiusM: number;
  lecturerId: string;
  lecturerName: string;
  start: Date;
  end: Date;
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
  lat: number;
  lng: number;
  radius_m: number;
}

/** Môn dùng cho buổi thực hành tự thêm vào hôm nay khi không có buổi nào đang diễn ra. */
export const DEMO_COURSE = 'MOB301';
const DEMO_MINUTES = 90;

export function isOngoing(s: ClassSession, now: Date): boolean {
  return now >= s.start && now < s.end;
}

/**
 * Buổi học không lưu thành bảng: được tính từ thời khóa biểu tuần (course_slots)
 * với id dạng MÃMÔN-yyyyMMdd-HHmm, giống hệt cách bản mock trong app đang làm.
 * Trạng thái mở/đóng của từng buổi nằm trong bảng session_state.
 */
@Injectable()
export class ScheduleService {
  private slotsCache: { at: number; rows: SlotRow[] } | null = null;

  constructor(
    private readonly db: DbService,
    @Inject(APP_CONFIG) private readonly config: AppConfig,
  ) {}

  private async slots(): Promise<SlotRow[]> {
    if (this.slotsCache && Date.now() - this.slotsCache.at < 30_000) {
      return this.slotsCache.rows;
    }
    const rows = await this.db.query<SlotRow>(
      `SELECT s.course_code, c.name AS course_name, c.lecturer_id, u.name AS lecturer_name,
              s.weekday, s.start_minute, s.duration_min, s.room_code, r.lat, r.lng, r.radius_m
         FROM course_slots s
         JOIN courses c ON c.code = s.course_code
         JOIN users u ON u.id = c.lecturer_id
         JOIN rooms r ON r.code = s.room_code
        ORDER BY s.weekday, s.start_minute`,
    );
    this.slotsCache = { at: Date.now(), rows };
    return rows;
  }

  invalidateCache(): void {
    this.slotsCache = null;
  }

  private make(day: Date, startMinute: number, minutes: number, slot: SlotRow): ClassSession {
    const h = Math.floor(startMinute / 60);
    const m = startMinute % 60;
    const start = new Date(day.getFullYear(), day.getMonth(), day.getDate(), h, m);
    return {
      id: `${slot.course_code}-${dayKey(day)}-${two(h)}${two(m)}`,
      courseCode: slot.course_code,
      courseName: slot.course_name,
      room: slot.room_code,
      roomLat: slot.lat,
      roomLng: slot.lng,
      roomRadiusM: slot.radius_m,
      lecturerId: slot.lecturer_id,
      lecturerName: slot.lecturer_name,
      start,
      end: new Date(start.getTime() + minutes * 60_000),
    };
  }

  private demoSlot(rows: SlotRow[]): SlotRow | undefined {
    return rows.find((r) => r.course_code === DEMO_COURSE);
  }

  /** Tất cả buổi trong ngày [day], chưa lọc theo người dùng. */
  async forDay(day: Date, now: Date): Promise<ClassSession[]> {
    const d = dateOnly(day);
    const rows = await this.slots();
    const out = rows
      .filter((r) => r.weekday === isoWeekday(d))
      .map((r) => this.make(d, r.start_minute, r.duration_min, r));
    if (this.config.demoSession && sameDay(d, now) && !out.some((s) => isOngoing(s, now))) {
      const demo = this.demoSlot(rows);
      if (demo) out.push(this.make(d, now.getHours() * 60, DEMO_MINUTES, demo));
    }
    out.sort((a, b) => a.start.getTime() - b.start.getTime());
    return out;
  }

  /** Dựng lại buổi học từ id. Trả null nếu id sai định dạng hoặc không khớp lịch. */
  async byId(id: string): Promise<ClassSession | null> {
    const m = /^([A-Z0-9]+)-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})$/.exec(id);
    if (!m) return null;
    const day = new Date(Number(m[2]), Number(m[3]) - 1, Number(m[4]));
    const hh = Number(m[5]);
    const mm = Number(m[6]);
    if (Number.isNaN(day.getTime()) || hh > 23 || mm > 59) return null;
    const rows = await this.slots();
    const minute = hh * 60 + mm;
    const slot = rows.find(
      (r) => r.course_code === m[1] && r.weekday === isoWeekday(day) && r.start_minute === minute,
    );
    if (slot) return this.make(day, minute, slot.duration_min, slot);
    if (this.config.demoSession && m[1] === DEMO_COURSE && mm === 0) {
      const demo = this.demoSlot(rows);
      if (demo) return this.make(day, minute, DEMO_MINUTES, demo);
    }
    return null;
  }

  /** Các buổi trong khoảng [from, to] (tính cả hai đầu) mà người dùng có liên quan. */
  async forUser(
    user: { id: string; role: string },
    from: Date,
    to: Date,
    now: Date,
  ): Promise<ClassSession[]> {
    const courses = await this.coursesOf(user);
    const out: ClassSession[] = [];
    for (let d = dateOnly(from); d <= to; d = addDays(d, 1)) {
      for (const s of await this.forDay(d, now)) {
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
  };
}
