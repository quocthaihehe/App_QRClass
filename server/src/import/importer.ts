import { randomInt, randomUUID } from 'node:crypto';

import * as bcrypt from 'bcryptjs';

import { addDays, dateOnly, dayText } from '../common/time';
import { DbClient, DbService } from '../db/db.service';
import { CourseRow, ImportData, PersonRow, SlotRow } from './workbook';

interface DbUser {
  id: string;
  email: string;
  code: string;
  name: string;
  department: string;
  role: 'student' | 'lecturer';
}

export interface NewAccount {
  role: PersonRow['role'];
  name: string;
  code: string;
  login: string;
  password: string;
  courses: string[];
}

export interface Plan {
  errors: string[];
  warnings: string[];
  newPeople: PersonRow[];
  updatedPeople: { user: DbUser; row: PersonRow }[];
  newCourses: CourseRow[];
  updatedCourses: CourseRow[];
  added: { course: string; codes: string[] }[];
  removed: { course: string; names: string[] }[];
}

/** Bỏ các ký tự dễ đọc nhầm: 0 O, 1 l I. */
const LETTERS = 'abcdefghijkmnpqrstuvwxyz23456789';
const newPassword = () => Array.from({ length: 8 }, () => LETTERS[randomInt(LETTERS.length)]).join('');

const SAMPLE = `(email LIKE '%@qrclass.app' AND (id GLOB 'sv[0-9]*' OR id GLOB 'gv[0-9]*'))`;

const hhmm = (m: number) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
const day = (d: number) => (d === 7 ? 'Chủ nhật' : `Thứ ${d + 1}`);

/** So file với dữ liệu đang có để biết sẽ thêm, sửa, bớt gì. Chưa ghi gì cả. */
export async function planImport(db: DbService, data: ImportData): Promise<Plan> {
  const errors = [...data.errors];
  const warnings: string[] = [];
  const users = await db.query<DbUser>('SELECT id, email, code, name, department, role FROM users');
  const byCode = new Map(users.map((u) => [`${u.role}:${u.code.toUpperCase()}`, u]));
  const byEmail = new Map(users.map((u) => [u.email, u]));

  const newPeople: PersonRow[] = [];
  const updatedPeople: Plan['updatedPeople'] = [];
  for (const p of data.people) {
    const user = byCode.get(`${p.role}:${p.code}`);
    const owner = p.email ? byEmail.get(p.email) : undefined;
    if (owner && owner.id !== user?.id) {
      errors.push(`${p.where}: email ${p.email} đang thuộc tài khoản ${owner.name} (${owner.code}).`);
    }
    if (!user) newPeople.push(p);
    else if (
      p.password ||
      p.name !== user.name ||
      (p.email && p.email !== user.email) ||
      (p.department && p.department !== user.department)
    ) {
      updatedPeople.push({ user, row: p });
    }
  }

  const inFile = new Set(data.people.map((p) => `${p.role}:${p.code}`));
  const dbCourses = new Set(
    (await db.query<{ code: string }>('SELECT code FROM courses')).map((c) => c.code),
  );
  const newCourses: CourseRow[] = [];
  const updatedCourses: CourseRow[] = [];
  for (const c of data.courses) {
    if (c.lecturer && !inFile.has(`lecturer:${c.lecturer}`) && !byCode.has(`lecturer:${c.lecturer}`)) {
      errors.push(`${c.where}: chưa có giảng viên mã ${c.lecturer}. Thêm vào trang "GiangVien".`);
    }
    (dbCourses.has(c.code) ? updatedCourses : newCourses).push(c);
  }

  // Trùng phòng hoặc trùng giảng viên thường là gõ nhầm, nhưng có trường hợp học ghép nên chỉ nhắc.
  const all = data.courses.flatMap((c) => c.slots.map((s) => ({ c, s })));
  for (let i = 0; i < all.length; i++) {
    for (let j = i + 1; j < all.length; j++) {
      const [a, b] = [all[i], all[j]];
      if (!overlaps(a.s, b.s)) continue;
      const what =
        a.s.room === b.s.room ? `phòng ${a.s.room}`
        : a.c.lecturer === b.c.lecturer ? `giảng viên ${a.c.lecturer}`
        : null;
      if (what) {
        warnings.push(`${a.c.code} và ${b.c.code} cùng dùng ${what} lúc ${hhmm(Math.max(a.s.start, b.s.start))} ${day(a.s.weekday)}.`);
      }
    }
  }

  const known = new Set([...dbCourses, ...data.courses.map((c) => c.code)]);
  const added: Plan['added'] = [];
  const removed: Plan['removed'] = [];
  for (const [course, codes] of data.enrollments) {
    if (!known.has(course)) {
      errors.push(`${data.enrolledAt.get(course)}: chưa có môn mã ${course}. Thêm vào trang "MonHoc".`);
      continue;
    }
    const current = await db.query<{ code: string; name: string }>(
      `SELECT u.code, u.name FROM enrollments e JOIN users u ON u.id = e.student_id WHERE e.course_code = $1`,
      [course],
    );
    const now = new Set(current.map((u) => u.code.toUpperCase()));
    const more = [...codes].filter((c) => !now.has(c));
    const less = current.filter((u) => !codes.has(u.code.toUpperCase()));
    if (more.length > 0) added.push({ course, codes: more });
    if (less.length > 0) removed.push({ course, names: less.map((u) => u.name) });
  }
  return { errors, warnings, newPeople, updatedPeople, newCourses, updatedCourses, added, removed };
}

function overlaps(a: SlotRow, b: SlotRow): boolean {
  return (
    a.weekday === b.weekday &&
    a.start < b.start + b.minutes &&
    b.start < a.start + a.minutes &&
    (!a.toDay || !b.fromDay || b.fromDay <= a.toDay) &&
    (!b.toDay || !a.fromDay || a.fromDay <= b.toDay)
  );
}

/**
 * Ghi vào cơ sở dữ liệu trong một giao dịch: lỗi giữa chừng thì không có gì thay đổi.
 * [saveAccounts] được gọi trước khi chốt, để không bao giờ có tài khoản mà mất mật khẩu.
 */
export async function applyImport(
  db: DbService,
  data: ImportData,
  options: {
    removeSample?: boolean;
    now?: Date;
    onProgress?: (done: number, total: number) => void;
    saveAccounts?: (accounts: NewAccount[]) => void;
  } = {},
): Promise<{ accounts: NewAccount[]; plan: Plan }> {
  const plan = await planImport(db, data);
  if (plan.errors.length > 0) throw new Error(plan.errors.join('\n'));

  // Băm mật khẩu khá lâu nên làm trước, không giữ giao dịch khiến server đang chạy phải đợi.
  const secrets = new Map<PersonRow, { password: string; hash: string }>();
  const needHash = [
    ...plan.newPeople,
    ...plan.updatedPeople.filter((u) => u.row.password).map((u) => u.row),
  ];
  for (const p of needHash) {
    const password = p.password ?? newPassword();
    secrets.set(p, { password, hash: await bcrypt.hash(password, 10) });
    options.onProgress?.(secrets.size, needHash.length);
  }

  const today = dateOnly(options.now ?? new Date());
  const accounts: NewAccount[] = [];
  await db.tx(async (c) => {
    for (const p of plan.newPeople) {
      const { password, hash } = secrets.get(p)!;
      // Không có email thì đăng nhập bằng mã số.
      const login = p.email ?? p.code.toLowerCase();
      await c.query(
        `INSERT INTO users (id, email, password_hash, name, code, role, department)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [`u_${randomUUID()}`, login, hash, p.name, p.code, p.role, p.department ?? ''],
      );
      accounts.push({
        role: p.role, name: p.name, code: p.code, login: p.email ?? p.code, password,
        courses:
          p.role === 'student'
            ? [...data.enrollments].filter(([, codes]) => codes.has(p.code)).map(([k]) => k)
            : data.courses.filter((k) => k.lecturer === p.code).map((k) => k.code),
      });
    }
    for (const { user, row } of plan.updatedPeople) {
      await c.query(
        `UPDATE users SET name = $2, email = $3, department = $4,
                password_hash = coalesce($5, password_hash) WHERE id = $1`,
        [user.id, row.name, row.email ?? user.email, row.department ?? user.department, secrets.get(row)?.hash ?? null],
      );
    }

    const users = (await c.query<DbUser>('SELECT id, code, role FROM users')).rows;
    const idOf = new Map(users.map((u) => [`${u.role}:${u.code.toUpperCase()}`, u.id]));
    for (const course of data.courses) {
      await c.query(
        `INSERT INTO courses (code, name, lecturer_id) VALUES ($1, $2, $3)
         ON CONFLICT (code) DO UPDATE SET name = EXCLUDED.name, lecturer_id = EXCLUDED.lecturer_id`,
        [course.code, course.name, idOf.get(`lecturer:${course.lecturer}`)],
      );
      await writeSlots(c, course, today);
    }

    for (const [course, codes] of data.enrollments) {
      const ids = [...codes].map((code) => idOf.get(`student:${code}`));
      await c.query(
        `DELETE FROM enrollments WHERE course_code = $1
            AND student_id NOT IN (SELECT value FROM json_each($2))`,
        [course, JSON.stringify(ids)],
      );
      for (const id of ids) {
        await c.query(
          'INSERT INTO enrollments (course_code, student_id) VALUES ($1, $2) ON CONFLICT DO NOTHING',
          [course, id],
        );
      }
    }
    if (options.removeSample) await deleteSample(c);
    options.saveAccounts?.(accounts);
  });
  return { accounts, plan };
}

/**
 * Buổi học được tính từ thời khóa biểu, nên xóa một dòng cũ sẽ làm mất các buổi đã học.
 * Vì vậy lịch cũ được cho kết thúc vào hôm qua, lịch mới bắt đầu từ hôm nay.
 */
async function writeSlots(c: DbClient, course: CourseRow, today: Date): Promise<void> {
  const start = dayText(today);
  const yesterday = dayText(addDays(today, -1));
  const all = (
    await c.query<{ id: number; weekday: number; start_minute: number; duration_min: number; room_code: string; from_day: string | null; to_day: string | null }>(
      'SELECT * FROM course_slots WHERE course_code = $1',
      [course.code],
    )
  ).rows;
  const ended = (o: { to_day: string | null }) => o.to_day !== null && o.to_day < start;
  const old = all.filter((o) => !ended(o));
  const kept = new Set<number>();
  for (const s of course.slots) {
    await c.query('INSERT INTO rooms (code) VALUES ($1) ON CONFLICT DO NOTHING', [s.room]);
    const same = old.find(
      (o) =>
        !kept.has(o.id) && o.weekday === s.weekday && o.start_minute === s.start &&
        o.duration_min === s.minutes && o.room_code === s.room,
    );
    // Dòng lịch đã kết thúc mà nhập lại y hệt thì đã có sẵn, không ghi thêm lần nữa.
    if (
      s.toDay && s.toDay < start &&
      all.some(
        (o) =>
          o.weekday === s.weekday && o.start_minute === s.start && o.duration_min === s.minutes &&
          o.room_code === s.room && o.to_day === s.toDay && (!s.fromDay || o.from_day === s.fromDay),
      )
    ) {
      continue;
    }
    if (same) {
      kept.add(same.id);
      await c.query('UPDATE course_slots SET from_day = $2, to_day = $3 WHERE id = $1', [
        same.id, s.fromDay ?? same.from_day, s.toDay,
      ]);
      continue;
    }
    await c.query(
      `INSERT INTO course_slots (course_code, weekday, start_minute, duration_min, room_code, from_day, to_day)
       VALUES ($1, $2, $3, $4, $5, $6, $7)`,
      [course.code, s.weekday, s.start, s.minutes, s.room, s.fromDay ?? start, s.toDay],
    );
  }
  for (const o of old) {
    if (kept.has(o.id)) continue;
    if (o.from_day && o.from_day >= start) {
      await c.query('DELETE FROM course_slots WHERE id = $1', [o.id]);
    } else {
      await c.query('UPDATE course_slots SET to_day = $2 WHERE id = $1', [o.id, yesterday]);
    }
  }
}

export async function countSample(db: DbService): Promise<number> {
  const row = await db.one<{ n: number }>(`SELECT count(*) AS n FROM users WHERE ${SAMPLE}`);
  return row?.n ?? 0;
}

/** Xóa tài khoản mẫu (mật khẩu ai cũng biết), các môn của họ và mọi dữ liệu đi kèm. */
async function deleteSample(c: DbClient): Promise<void> {
  const people = `SELECT id FROM users WHERE ${SAMPLE}`;
  const courses = `SELECT code FROM courses WHERE lecturer_id IN (${people})`;
  const inCourse = (column: string) =>
    `EXISTS (SELECT 1 FROM courses k WHERE k.lecturer_id IN (${people}) AND ${column} LIKE k.code || '-________-____')`;
  for (const sql of [
    `DELETE FROM surprise_responses WHERE student_id IN (${people})
        OR check_id IN (SELECT id FROM surprise_checks WHERE lecturer_id IN (${people}) OR ${inCourse('session_id')})`,
    `DELETE FROM surprise_checks WHERE lecturer_id IN (${people}) OR ${inCourse('session_id')}`,
    `DELETE FROM leave_requests WHERE student_id IN (${people}) OR course_code IN (${courses})`,
    `UPDATE leave_requests SET reviewed_by = NULL WHERE reviewed_by IN (${people})`,
    `DELETE FROM checkin_tickets WHERE student_id IN (${people}) OR ${inCourse('session_id')}`,
    `DELETE FROM attendance WHERE student_id IN (${people}) OR course_code IN (${courses})`,
    `UPDATE attendance SET edited_by_id = NULL WHERE edited_by_id IN (${people})`,
    `DELETE FROM faces WHERE user_id IN (${people})`,
    `DELETE FROM face_change_requests WHERE user_id IN (${people})`,
    `UPDATE face_change_requests SET reviewed_by = NULL WHERE reviewed_by IN (${people})`,
    `UPDATE face_change_requests SET duplicate_of = NULL WHERE duplicate_of IN (${people})`,
    `DELETE FROM device_change_requests WHERE user_id IN (${people})`,
    `UPDATE device_change_requests SET reviewed_by = NULL WHERE reviewed_by IN (${people})`,
    `DELETE FROM session_state WHERE ${inCourse('session_id')}`,
    `DELETE FROM display_pairings WHERE ${inCourse('session_id')}`,
    `DELETE FROM enrollments WHERE student_id IN (${people}) OR course_code IN (${courses})`,
    `DELETE FROM course_slots WHERE course_code IN (${courses})`,
    `DELETE FROM courses WHERE lecturer_id IN (${people})`,
    `DELETE FROM users WHERE ${SAMPLE}`,
  ]) {
    await c.query(sql);
  }
}
