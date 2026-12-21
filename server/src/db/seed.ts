import * as bcrypt from 'bcryptjs';

import { addDays, dateOnly } from '../common/time';
import { ScheduleService } from '../schedule/schedule.service';
import { DbService } from './db.service';

/**
 * Dữ liệu mẫu giống hệt bản mock trong app (lib/data/mock/mock_seed.dart),
 * để chuyển giữa Mock và API thì giao diện vẫn thấy cùng tài khoản, lịch và lịch sử.
 */
export const SEED_PASSWORD = '123456';
const DEPT = 'Khoa Công nghệ thông tin';

export const SEED_STUDENTS: [string, string, string, string][] = [
  ['sv1', 'Nguyễn Quốc Thái', 'sv@qrclass.app', '2280601234'],
  ['sv2', 'Trần Minh Anh', 'sv2@qrclass.app', '2280601301'],
  ['sv3', 'Lê Hoàng Phúc', 'sv3@qrclass.app', '2280601302'],
  ['sv4', 'Phạm Gia Hân', 'sv4@qrclass.app', '2280601303'],
  ['sv5', 'Võ Thanh Tùng', 'sv5@qrclass.app', '2280601304'],
  ['sv6', 'Đặng Khánh Linh', 'sv6@qrclass.app', '2280601305'],
  ['sv7', 'Bùi Anh Khoa', 'sv7@qrclass.app', '2280601306'],
  ['sv8', 'Ngô Thùy Dương', 'sv8@qrclass.app', '2280601307'],
  ['sv9', 'Huỳnh Đức Trí', 'sv9@qrclass.app', '2280601308'],
  ['sv10', 'Phan Bảo Ngọc', 'sv10@qrclass.app', '2280601309'],
  ['sv11', 'Đỗ Minh Quân', 'sv11@qrclass.app', '2280601310'],
  ['sv12', 'Lý Tuấn Kiệt', 'sv12@qrclass.app', '2280601311'],
];

const LECTURERS: [string, string, string, string][] = [
  ['gv1', 'Nguyễn Văn An', 'gv@qrclass.app', 'GV0123'],
  ['gv2', 'Trần Minh Khoa', 'gv2@qrclass.app', 'GV0124'],
  ['gv3', 'Lê Thu Hà', 'gv3@qrclass.app', 'GV0125'],
];

/** Tọa độ khuôn viên dùng chung với bản mock; bán kính phòng tính bằng mét. */
const CAMPUS_LAT = 10.8016;
const CAMPUS_LNG = 106.7147;
const ROOMS: [string, number, number, number][] = [
  ['A2-05.03', CAMPUS_LAT, CAMPUS_LNG, 80],
  ['A2-04.07', CAMPUS_LAT, CAMPUS_LNG, 80],
  ['B1-02.01', CAMPUS_LAT, CAMPUS_LNG, 80],
  ['C1-01.02', CAMPUS_LAT, CAMPUS_LNG, 80],
  ['D3-06.01', CAMPUS_LAT, CAMPUS_LNG, 80],
];

const COURSES: [string, string, string][] = [
  ['MOB301', 'Lập trình thiết bị di động', 'gv1'],
  ['SEC305', 'An toàn ứng dụng web', 'gv1'],
  ['NET302', 'Lập trình mạng máy tính', 'gv1'],
  ['DBS301', 'Cơ sở dữ liệu nâng cao', 'gv2'],
  ['ENG204', 'Tiếng Anh chuyên ngành', 'gv3'],
];

/** [thứ, giờ, phút, số phút, môn, phòng] */
const SLOTS: [number, number, number, number, string, string][] = [
  [1, 7, 0, 150, 'MOB301', 'A2-05.03'],
  [1, 12, 30, 120, 'SEC305', 'B1-02.01'],
  [2, 9, 30, 120, 'NET302', 'A2-04.07'],
  [3, 7, 0, 150, 'DBS301', 'C1-01.02'],
  [3, 14, 0, 120, 'ENG204', 'D3-06.01'],
  [4, 12, 30, 150, 'MOB301', 'A2-05.03'],
  [5, 7, 0, 120, 'NET302', 'A2-04.07'],
  [5, 9, 30, 120, 'SEC305', 'B1-02.01'],
  [6, 7, 0, 150, 'DBS301', 'C1-01.02'],
];

export async function seedIfEmpty(db: DbService, schedule: ScheduleService): Promise<boolean> {
  const existing = await db.one<{ n: string }>('SELECT count(*) AS n FROM users');
  if (existing && Number(existing.n) > 0) return false;

  const hash = await bcrypt.hash(SEED_PASSWORD, 10);
  await db.tx(async (c) => {
    for (const [id, name, email, code] of LECTURERS) {
      await c.query(
        `INSERT INTO users (id, email, password_hash, name, code, role, department)
         VALUES ($1, $2, $3, $4, $5, 'lecturer', $6)`,
        [id, email, hash, name, code, DEPT],
      );
    }
    for (const [id, name, email, code] of SEED_STUDENTS) {
      await c.query(
        `INSERT INTO users (id, email, password_hash, name, code, role, department)
         VALUES ($1, $2, $3, $4, $5, 'student', $6)`,
        [id, email, hash, name, code, DEPT],
      );
    }
    for (const [code, lat, lng, r] of ROOMS) {
      await c.query('INSERT INTO rooms (code, lat, lng, radius_m) VALUES ($1, $2, $3, $4)', [
        code,
        lat,
        lng,
        r,
      ]);
    }
    for (const [code, name, lecturer] of COURSES) {
      await c.query('INSERT INTO courses (code, name, lecturer_id) VALUES ($1, $2, $3)', [
        code,
        name,
        lecturer,
      ]);
      for (const [sid] of SEED_STUDENTS) {
        await c.query('INSERT INTO enrollments (course_code, student_id) VALUES ($1, $2)', [
          code,
          sid,
        ]);
      }
    }
    for (const [weekday, h, m, minutes, course, room] of SLOTS) {
      await c.query(
        `INSERT INTO course_slots (course_code, weekday, start_minute, duration_min, room_code)
         VALUES ($1, $2, $3, $4, $5)`,
        [course, weekday, h * 60 + m, minutes, room],
      );
    }
  });
  schedule.invalidateCache();

  // Lịch sử 14 ngày, cùng quy tắc với MockDatabase._seed để số liệu hai bên khớp nhau.
  const now = new Date();
  const today = dateOnly(now);
  let n = 0;
  await db.tx(async (c) => {
    for (let back = 14; back >= 1; back--) {
      const day = addDays(today, -back);
      for (const s of await schedule.forDay(day, now)) {
        let i = 0;
        for (const [sid] of SEED_STUDENTS) {
          i++;
          n++;
          const isMe = sid === 'sv1';
          const skip = isMe ? n % 7 === 0 : (i * 5 + s.start.getDate()) % 6 === 0;
          if (skip) continue;
          const late = n % 9 === 0;
          const checkedAt = new Date(s.start.getTime() + (late ? 18 : 3 + (i % 6)) * 60_000);
          await c.query(
            `INSERT INTO attendance (id, session_id, student_id, course_code, course_name, room,
                                     session_start, checked_at, status, manual, lat, lng)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, false, $10, $11)`,
            [
              `seed${n}`,
              s.id,
              sid,
              s.courseCode,
              s.courseName,
              s.room,
              s.start,
              checkedAt,
              late ? 'late' : 'present',
              CAMPUS_LAT,
              CAMPUS_LNG,
            ],
          );
        }
      }
    }
  });
  return true;
}
