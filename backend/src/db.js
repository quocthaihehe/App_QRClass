'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const { hashPassword } = require('./security');

const WEEKLY_SLOTS = [
  { weekday: 1, hour: 7, minute: 0, minutes: 150, code: 'MOB301', name: 'Lập trình thiết bị di động', room: 'A2-05.03', lecturerId: 'gv1' },
  { weekday: 1, hour: 12, minute: 30, minutes: 120, code: 'SEC305', name: 'An toàn ứng dụng web', room: 'B1-02.01', lecturerId: 'gv1' },
  { weekday: 2, hour: 9, minute: 30, minutes: 120, code: 'NET302', name: 'Lập trình mạng máy tính', room: 'A2-04.07', lecturerId: 'gv1' },
  { weekday: 3, hour: 7, minute: 0, minutes: 150, code: 'DBS301', name: 'Cơ sở dữ liệu nâng cao', room: 'C1-01.02', lecturerId: 'gv2' },
  { weekday: 3, hour: 14, minute: 0, minutes: 120, code: 'ENG204', name: 'Tiếng Anh chuyên ngành', room: 'D3-06.01', lecturerId: 'gv3' },
  { weekday: 4, hour: 12, minute: 30, minutes: 150, code: 'MOB301', name: 'Lập trình thiết bị di động', room: 'A2-05.03', lecturerId: 'gv1' },
  { weekday: 5, hour: 7, minute: 0, minutes: 120, code: 'NET302', name: 'Lập trình mạng máy tính', room: 'A2-04.07', lecturerId: 'gv1' },
  { weekday: 5, hour: 9, minute: 30, minutes: 120, code: 'SEC305', name: 'An toàn ứng dụng web', room: 'B1-02.01', lecturerId: 'gv1' },
  { weekday: 6, hour: 7, minute: 0, minutes: 150, code: 'DBS301', name: 'Cơ sở dữ liệu nâng cao', room: 'C1-01.02', lecturerId: 'gv2' },
];

const DEMO_SLOT = {
  weekday: 0,
  hour: 0,
  minute: 0,
  minutes: 90,
  code: 'MOB301',
  name: 'Lập trình thiết bị di động',
  room: 'A2-05.03',
  lecturerId: 'gv1',
};

const LECTURER_NAMES = {
  gv1: 'Nguyễn Văn An',
  gv2: 'Trần Minh Khoa',
  gv3: 'Lê Thu Hà',
};

function two(n) {
  return String(n).padStart(2, '0');
}

function dateOnly(d) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

function addDays(d, days) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + days);
}

function dayKey(d) {
  return `${d.getFullYear()}${two(d.getMonth() + 1)}${two(d.getDate())}`;
}

function sameDay(a, b) {
  return (
    a.getFullYear() === b.getFullYear() &&
    a.getMonth() === b.getMonth() &&
    a.getDate() === b.getDate()
  );
}

// JS getDay(): 0=Sun..6=Sat -> ISO weekday 1=Mon..7=Sun
function isoWeekday(d) {
  const w = d.getDay();
  return w === 0 ? 7 : w;
}

function makeSession(day, hour, minute, minutes, slot) {
  const start = new Date(day.getFullYear(), day.getMonth(), day.getDate(), hour, minute);
  const end = new Date(start.getTime() + minutes * 60000);
  return {
    id: `${slot.code}-${dayKey(day)}-${two(hour)}${two(minute)}`,
    course_code: slot.code,
    course_name: slot.name,
    room: slot.room,
    lecturer_id: slot.lecturerId,
    lecturer_name: LECTURER_NAMES[slot.lecturerId] || '',
    start_time: start.toISOString(),
    end_time: end.toISOString(),
    _startDate: start,
    _endDate: end,
  };
}

function openDatabase(dbPath) {
  if (dbPath !== ':memory:') {
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }
  const db = new DatabaseSync(dbPath);
  const migrationSql = fs.readFileSync(
    path.join(__dirname, '..', 'migrations', '001_init.sql'),
    'utf8'
  );
  db.exec(migrationSql);

  const countUsers = db.prepare('SELECT COUNT(*) AS cnt FROM users').get().cnt;
  if (countUsers === 0) {
    seedDatabase(db);
  }
  return db;
}

function ensureSessionsForDate(db, targetDay, now = new Date()) {
  const d = dateOnly(targetDay);
  const wd = isoWeekday(d);
  const list = [];
  for (const s of WEEKLY_SLOTS) {
    if (s.weekday === wd) {
      list.push(makeSession(d, s.hour, s.minute, s.minutes, s));
    }
  }
  const hasOngoing = list.some((s) => now >= s._startDate && now < s._endDate);
  if (sameDay(d, now) && !hasOngoing) {
    list.push(makeSession(d, now.getHours(), 0, 90, DEMO_SLOT));
  }

  const insertSession = db.prepare(`
    INSERT OR IGNORE INTO class_sessions
      (id, course_code, course_name, room, lecturer_id, lecturer_name, start_time, end_time)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `);
  const insertAttSession = db.prepare(`
    INSERT OR IGNORE INTO attendance_sessions (session_id, status, updated_at)
    VALUES (?, 'not_open', ?)
  `);

  const nowIso = now.toISOString();
  for (const s of list) {
    insertSession.run(
      s.id,
      s.course_code,
      s.course_name,
      s.room,
      s.lecturer_id,
      s.lecturer_name,
      s.start_time,
      s.end_time
    );
    insertAttSession.run(s.id, nowIso);
  }
  return list;
}

function seedDatabase(db, now = new Date()) {
  const defaultHash = hashPassword('123456', 'qrclassseed2026');

  const users = [
    ['sv1', 'Nguyễn Quốc Thái', 'sv@qrclass.app', defaultHash, '2280601234', 'student', 'Khoa Công nghệ thông tin'],
    ['gv1', 'Nguyễn Văn An', 'gv@qrclass.app', defaultHash, 'GV0123', 'lecturer', 'Khoa Công nghệ thông tin'],
    ['gv2', 'Trần Minh Khoa', 'gv2@qrclass.app', defaultHash, 'GV0124', 'lecturer', 'Khoa Công nghệ thông tin'],
    ['gv3', 'Lê Thu Hà', 'gv3@qrclass.app', defaultHash, 'GV0125', 'lecturer', 'Khoa Ngoại ngữ'],
    ['sv2', 'Trần Minh Anh', 'sv2@qrclass.app', defaultHash, '2280601301', 'student', 'Khoa Công nghệ thông tin'],
    ['sv3', 'Lê Hoàng Phúc', 'sv3@qrclass.app', defaultHash, '2280601302', 'student', 'Khoa Công nghệ thông tin'],
    ['sv4', 'Phạm Gia Hân', 'sv4@qrclass.app', defaultHash, '2280601303', 'student', 'Khoa Công nghệ thông tin'],
    ['sv5', 'Võ Thanh Tùng', 'sv5@qrclass.app', defaultHash, '2280601304', 'student', 'Khoa Công nghệ thông tin'],
    ['sv6', 'Đặng Khánh Linh', 'sv6@qrclass.app', defaultHash, '2280601305', 'student', 'Khoa Công nghệ thông tin'],
    ['sv7', 'Bùi Anh Khoa', 'sv7@qrclass.app', defaultHash, '2280601306', 'student', 'Khoa Công nghệ thông tin'],
    ['sv8', 'Ngô Thùy Dương', 'sv8@qrclass.app', defaultHash, '2280601307', 'student', 'Khoa Công nghệ thông tin'],
    ['sv9', 'Huỳnh Đức Trí', 'sv9@qrclass.app', defaultHash, '2280601308', 'student', 'Khoa Công nghệ thông tin'],
    ['sv10', 'Phan Bảo Ngọc', 'sv10@qrclass.app', defaultHash, '2280601309', 'student', 'Khoa Công nghệ thông tin'],
    ['sv11', 'Đỗ Minh Quân', 'sv11@qrclass.app', defaultHash, '2280601310', 'student', 'Khoa Công nghệ thông tin'],
    ['sv12', 'Lý Tuấn Kiệt', 'sv12@qrclass.app', defaultHash, '2280601311', 'student', 'Khoa Công nghệ thông tin'],
    ['sv_other', 'Trương Minh Tâm', 'sv_other@qrclass.app', defaultHash, '2280609999', 'student', 'Khoa Kinh tế'],
  ];

  const insertUser = db.prepare(`
    INSERT INTO users (id, name, email, password_hash, code, role, department)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `);
  for (const u of users) insertUser.run(...u);

  const courses = [
    ['MOB301', 'Lập trình thiết bị di động', 'gv1'],
    ['SEC305', 'An toàn ứng dụng web', 'gv1'],
    ['NET302', 'Lập trình mạng máy tính', 'gv1'],
    ['DBS301', 'Cơ sở dữ liệu nâng cao', 'gv2'],
    ['ENG204', 'Tiếng Anh chuyên ngành', 'gv3'],
  ];
  const insertCourse = db.prepare(`INSERT INTO courses (code, name, lecturer_id) VALUES (?, ?, ?)`);
  for (const c of courses) insertCourse.run(...c);

  const rosterIds = ['sv1', 'sv2', 'sv3', 'sv4', 'sv5', 'sv6', 'sv7', 'sv8', 'sv9', 'sv10', 'sv11', 'sv12'];
  const insertEnroll = db.prepare(`INSERT INTO enrollments (course_code, student_id) VALUES (?, ?)`);
  for (const c of courses) {
    for (const sid of rosterIds) {
      insertEnroll.run(c[0], sid);
    }
  }
  // sv_other is only enrolled in ENG204, NOT in gv1's courses (MOB301, SEC305, NET302)
  insertEnroll.run('ENG204', 'sv_other');

  // Materialize sessions from -14 days to +7 days
  const today = dateOnly(now);
  for (let offset = -14; offset <= 7; offset++) {
    ensureSessionsForDate(db, addDays(today, offset), now);
  }

  // Seed historical attendance for past 14 days
  const insertAtt = db.prepare(`
    INSERT OR IGNORE INTO attendance_records
      (id, session_id, student_id, student_name, course_code, course_name, room, session_start, checked_at, status, manual, lat, lng)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 10.8016, 106.7147)
  `);

  const studentMap = Object.fromEntries(users.filter((u) => u[5] === 'student').map((u) => [u[0], u[1]]));
  let n = 0;
  for (let back = 14; back >= 1; back--) {
    const day = addDays(today, -back);
    const sessions = ensureSessionsForDate(db, day, now);
    for (const s of sessions) {
      let i = 0;
      for (const sid of rosterIds) {
        i++;
        n++;
        const isMe = sid === 'sv1';
        const skip = isMe ? n % 7 === 0 : (i * 5 + s._startDate.getDate()) % 6 === 0;
        if (skip) continue;
        const isLate = n % 9 === 0;
        const checkedAt = new Date(s._startDate.getTime() + (isLate ? 18 : 3 + (i % 6)) * 60000);
        insertAtt.run(
          `seed${n}`,
          s.id,
          sid,
          studentMap[sid],
          s.course_code,
          s.course_name,
          s.room,
          s.start_time,
          checkedAt.toISOString(),
          isLate ? 'late' : 'present'
        );
      }
    }
  }

  // Seed 2 leave requests
  const pastSessions = db
    .prepare(`SELECT * FROM class_sessions WHERE start_time < ? ORDER BY start_time DESC LIMIT 1`)
    .all(now.toISOString());
  const nextSessions = db
    .prepare(`SELECT * FROM class_sessions WHERE start_time > ? ORDER BY start_time ASC LIMIT 1`)
    .all(now.toISOString());

  const insertLeave = db.prepare(`
    INSERT INTO leave_requests
      (id, student_id, student_name, lecturer_id, session_id, course_name, session_start, reason, status, created_at, reviewed_at, note, attachments_json)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, '[]')
  `);

  if (pastSessions.length > 0) {
    const p = pastSessions[0];
    const pStart = new Date(p.start_time);
    insertLeave.run(
      'seed-leave-1',
      'sv1',
      'Nguyễn Quốc Thái',
      p.lecturer_id,
      p.id,
      p.course_name,
      p.start_time,
      'Đi khám bệnh theo lịch hẹn từ trước.',
      'approved',
      new Date(pStart.getTime() - 24 * 3600000).toISOString(),
      new Date(pStart.getTime() - 20 * 3600000).toISOString(),
      'Đã nhận, nhớ xem lại phần bài giảng.'
    );
  }

  if (nextSessions.length > 0) {
    const nx = nextSessions[0];
    insertLeave.run(
      'seed-leave-2',
      'sv1',
      'Nguyễn Quốc Thái',
      nx.lecturer_id,
      nx.id,
      nx.course_name,
      nx.start_time,
      'Trùng lịch thi giữa kỳ của môn khác.',
      'pending',
      new Date(now.getTime() - 3 * 3600000).toISOString(),
      null,
      null
    );
  }
}

function resetDatabase(db) {
  db.exec(`
    PRAGMA foreign_keys = OFF;
    DELETE FROM attendance_records;
    DELETE FROM qr_tokens;
    DELETE FROM attendance_sessions;
    DELETE FROM leave_requests;
    DELETE FROM face_registrations;
    DELETE FROM devices;
    DELETE FROM enrollments;
    DELETE FROM class_sessions;
    DELETE FROM courses;
    DELETE FROM users;
    PRAGMA foreign_keys = ON;
  `);
  seedDatabase(db);
}

module.exports = {
  openDatabase,
  ensureSessionsForDate,
  seedDatabase,
  resetDatabase,
  dateOnly,
  addDays,
};
