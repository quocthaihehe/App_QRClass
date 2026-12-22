import { Inject, Injectable } from '@nestjs/common';

import { UserRow } from '../auth/auth.service';
import { addDays, dateOnly, dayKey } from '../common/time';
import { APP_CONFIG, AppConfig } from '../config';
import { DbService } from '../db/db.service';
import { RealtimeService } from '../realtime/realtime.service';
import { isOngoing, ScheduleService } from './schedule.service';

/** Buổi mẫu dài 2 tiếng, ngắn hơn nếu sắp tới giờ lớp thật. */
const DEMO_MINUTES = 120;

/**
 * Buổi mẫu để thử điểm danh ngoài giờ học. Giảng viên DEMO_LECTURER mở app lúc không có lớp nào
 * đang diễn ra thì có ngay một buổi của môn họ dạy, sinh viên trong lớp quét được như buổi thật.
 * Buổi mẫu không tính vào số buổi hay lịch sử vắng, và bị xóa khi sang ngày khác.
 */
@Injectable()
export class DemoService {
  constructor(
    private readonly db: DbService,
    private readonly schedule: ScheduleService,
    private readonly realtime: RealtimeService,
    @Inject(APP_CONFIG) private readonly config: AppConfig,
  ) {}

  async ensure(user: UserRow, now = new Date()): Promise<void> {
    if (!this.config.demoLecturer || user.role !== 'lecturer' || user.code !== this.config.demoLecturer) return;
    const today = dateOnly(now);
    // Tính cả hôm qua, vì buổi mẫu mở lúc khuya có thể kéo qua nửa đêm.
    const sessions = await this.schedule.forUser(user, addDays(today, -1), today);
    if (sessions.some((s) => isOngoing(s, now))) return;

    const course = await this.db.one<{ code: string }>(
      `SELECT c.code FROM courses c JOIN enrollments e ON e.course_code = c.code
        WHERE c.lecturer_id = $1 GROUP BY c.code ORDER BY count(*) DESC, c.code LIMIT 1`,
      [user.id],
    );
    if (!course) return;
    const minuteOf = (d: Date) => d.getHours() * 60 + d.getMinutes();
    const minute = minuteOf(now);
    const next = sessions.find((s) => s.start > now);
    const minutes = Math.min(DEMO_MINUTES, next ? minuteOf(next.start) - minute : DEMO_MINUTES);

    const created = await this.db.tx(async (c) => {
      // Nhiều màn hình hỏi lịch cùng lúc thì chỉ một buổi được tạo.
      const running = await c.query(
        'SELECT 1 FROM demo_sessions WHERE day = $1 AND start_minute + minutes > $2',
        [dayKey(today), minute],
      );
      if (running.rows.length > 0) return false;
      await c.query(
        'INSERT INTO demo_sessions (day, start_minute, course_code, minutes) VALUES ($1, $2, $3, $4)',
        [dayKey(today), minute, course.code, minutes],
      );
      return true;
    });
    if (!created) return;
    await this.removeOld(today);
    const students = await this.db.query<{ student_id: string }>(
      'SELECT student_id FROM enrollments WHERE course_code = $1',
      [course.code],
    );
    this.realtime.notifyUsers([user.id, ...students.map((s) => s.student_id)], 'schedule');
  }

  /** Xóa buổi mẫu của những ngày trước cùng mọi dữ liệu của chúng. */
  private async removeOld(today: Date): Promise<void> {
    await this.db.tx(async (c) => {
      const old = `SELECT session_id FROM demo_ids WHERE day < $1`;
      for (const sql of [
        `DELETE FROM surprise_responses WHERE check_id IN (SELECT id FROM surprise_checks WHERE session_id IN (${old}))`,
        `DELETE FROM surprise_checks WHERE session_id IN (${old})`,
        `DELETE FROM leave_requests WHERE session_id IN (${old})`,
        `DELETE FROM checkin_tickets WHERE session_id IN (${old})`,
        `DELETE FROM attendance WHERE session_id IN (${old})`,
        `DELETE FROM session_state WHERE session_id IN (${old})`,
        `DELETE FROM display_pairings WHERE session_id IN (${old})`,
        'DELETE FROM demo_sessions WHERE day < $1',
      ]) {
        await c.query(sql, [dayKey(today)]);
      }
    });
  }
}
