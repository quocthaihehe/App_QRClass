/**
 * Lược đồ cơ sở dữ liệu SQLite. Ngày giờ là chuỗi ISO 8601 UTC, đúng/sai là 0/1
 * (DbService tự chuyển đổi). Mỗi phần tử là một lần thay đổi, chạy đúng một lần theo thứ tự.
 * Thêm thay đổi mới thì nối vào cuối mảng, không sửa phần đã có
 */
export const MIGRATIONS: string[] = [
  `
  CREATE TABLE users (
    id              TEXT PRIMARY KEY,
    email           TEXT NOT NULL UNIQUE,
    password_hash   TEXT NOT NULL,
    name            TEXT NOT NULL,
    code            TEXT NOT NULL,
    role            TEXT NOT NULL CHECK (role IN ('student', 'lecturer')),
    department      TEXT NOT NULL,
    device_id       TEXT,
    device_bound_at TEXT
  );

  CREATE TABLE device_change_requests (
    id            TEXT PRIMARY KEY,
    user_id       TEXT NOT NULL REFERENCES users(id),
    new_device_id TEXT NOT NULL,
    status        TEXT NOT NULL CHECK (status IN ('pending', 'approved', 'rejected')),
    created_at    TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    reviewed_by   TEXT REFERENCES users(id),
    reviewed_at   TEXT
  );
  CREATE INDEX device_change_requests_status ON device_change_requests(status);

  CREATE TABLE rooms (
    code TEXT PRIMARY KEY
  );

  CREATE TABLE courses (
    code        TEXT PRIMARY KEY,
    name        TEXT NOT NULL,
    lecturer_id TEXT NOT NULL REFERENCES users(id)
  );

  CREATE TABLE course_slots (
    id           INTEGER PRIMARY KEY,
    course_code  TEXT NOT NULL REFERENCES courses(code),
    weekday      INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
    start_minute INTEGER NOT NULL,
    duration_min INTEGER NOT NULL,
    room_code    TEXT NOT NULL REFERENCES rooms(code)
  );

  CREATE TABLE enrollments (
    course_code TEXT NOT NULL REFERENCES courses(code),
    student_id  TEXT NOT NULL REFERENCES users(id),
    PRIMARY KEY (course_code, student_id)
  );

  CREATE TABLE session_state (
    session_id TEXT PRIMARY KEY,
    is_open    INTEGER NOT NULL DEFAULT 0,
    secret     TEXT NOT NULL,
    opened_at  TEXT,
    closed_at  TEXT
  );

  CREATE TABLE attendance (
    id             TEXT PRIMARY KEY,
    session_id     TEXT NOT NULL,
    student_id     TEXT NOT NULL REFERENCES users(id),
    course_code    TEXT NOT NULL,
    course_name    TEXT NOT NULL,
    room           TEXT NOT NULL,
    session_start  TEXT NOT NULL,
    checked_at     TEXT NOT NULL,
    status         TEXT NOT NULL CHECK (status IN ('present', 'late', 'absent', 'excused')),
    manual         INTEGER NOT NULL DEFAULT 0,
    device_id      TEXT,
    edited_by_id   TEXT REFERENCES users(id),
    edited_by_name TEXT,
    edited_at      TEXT,
    UNIQUE (session_id, student_id)
  );
  CREATE INDEX attendance_student ON attendance(student_id);

  CREATE TABLE display_pairings (
    id         TEXT PRIMARY KEY,
    code       TEXT NOT NULL,
    secret     TEXT NOT NULL,
    session_id TEXT,
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
    expires_at TEXT NOT NULL,
    paired_at  TEXT
  );
  CREATE INDEX display_pairings_code ON display_pairings(code);
  `,
  `
  -- embedding: 256 số thực mã hóa AES-256-GCM. Không lưu ảnh khuôn mặt
  CREATE TABLE faces (
    user_id    TEXT PRIMARY KEY REFERENCES users(id),
    embedding  BLOB NOT NULL,
    model      TEXT NOT NULL,
    created_at TEXT NOT NULL
  );

  CREATE TABLE face_change_requests (
    id          TEXT PRIMARY KEY,
    user_id     TEXT NOT NULL REFERENCES users(id),
    embedding   BLOB,
    model       TEXT NOT NULL,
    status      TEXT NOT NULL CHECK (status IN ('pending', 'approved', 'rejected')),
    created_at  TEXT NOT NULL,
    reviewed_by TEXT REFERENCES users(id),
    reviewed_at TEXT
  );
  CREATE UNIQUE INDEX face_change_one_pending
    ON face_change_requests(user_id) WHERE status = 'pending';

  -- Lượt quét đã hợp lệ, đang chờ xác thực khuôn mặt
  CREATE TABLE checkin_tickets (
    id         TEXT PRIMARY KEY,
    session_id TEXT NOT NULL,
    student_id TEXT NOT NULL REFERENCES users(id),
    device_id  TEXT NOT NULL,
    scanned_at TEXT NOT NULL,
    expires_at TEXT NOT NULL,
    attempts   INTEGER NOT NULL DEFAULT 0,
    UNIQUE (session_id, student_id)
  );

  CREATE TABLE demo_sessions (
    day          TEXT NOT NULL,
    start_minute INTEGER NOT NULL,
    PRIMARY KEY (day, start_minute)
  );
  `,
  `
  CREATE TABLE leave_requests (
    id            TEXT PRIMARY KEY,
    student_id    TEXT NOT NULL REFERENCES users(id),
    session_id    TEXT NOT NULL,
    course_code   TEXT NOT NULL REFERENCES courses(code),
    course_name   TEXT NOT NULL,
    session_start TEXT NOT NULL,
    reason        TEXT NOT NULL,
    status        TEXT NOT NULL CHECK (status IN ('pending', 'approved', 'rejected')),
    note          TEXT,
    created_at    TEXT NOT NULL,
    reviewed_by   TEXT REFERENCES users(id),
    reviewed_at   TEXT
  );
  CREATE INDEX leave_requests_student ON leave_requests(student_id);
  CREATE INDEX leave_requests_course ON leave_requests(course_code);
  -- Mỗi buổi chỉ có một đơn đang chờ hoặc đã duyệt. Đơn bị từ chối thì gửi lại được
  CREATE UNIQUE INDEX leave_requests_one_active
    ON leave_requests(session_id, student_id) WHERE status IN ('pending', 'approved');

  CREATE TABLE leave_files (
    leave_id TEXT NOT NULL REFERENCES leave_requests(id) ON DELETE CASCADE,
    position INTEGER NOT NULL,
    mime     TEXT NOT NULL,
    data     BLOB NOT NULL,
    PRIMARY KEY (leave_id, position)
  );

  CREATE TABLE surprise_checks (
    id          TEXT PRIMARY KEY,
    session_id  TEXT NOT NULL,
    lecturer_id TEXT NOT NULL REFERENCES users(id),
    created_at  TEXT NOT NULL,
    expires_at  TEXT NOT NULL
  );
  CREATE INDEX surprise_checks_session ON surprise_checks(session_id);

  CREATE TABLE surprise_responses (
    check_id    TEXT NOT NULL REFERENCES surprise_checks(id),
    student_id  TEXT NOT NULL REFERENCES users(id),
    attempts    INTEGER NOT NULL DEFAULT 0,
    verified_at TEXT,
    PRIMARY KEY (check_id, student_id)
  );

  -- Khuôn mặt gửi lên giống với người khác thì ghi lại là ai để giảng viên xem khi duyệt
  ALTER TABLE face_change_requests ADD COLUMN duplicate_of TEXT REFERENCES users(id);
  `,
  `
  -- Ngày đầu và ngày cuối (yyyy-MM-dd) áp dụng dòng lịch này, trống là không giới hạn
  ALTER TABLE course_slots ADD COLUMN from_day TEXT;
  ALTER TABLE course_slots ADD COLUMN to_day TEXT;
  `,
  `
  -- Buổi mẫu thuộc môn nào và dài bao nhiêu phút
  ALTER TABLE demo_sessions ADD COLUMN course_code TEXT NOT NULL DEFAULT 'MOB301';
  ALTER TABLE demo_sessions ADD COLUMN minutes INTEGER NOT NULL DEFAULT 120;
  `,
  `
  -- Bỏ môn "Lớp thử" (LOPTHU) của bản trước
  DELETE FROM surprise_responses WHERE check_id IN (SELECT id FROM surprise_checks WHERE session_id LIKE 'LOPTHU-%');
  DELETE FROM surprise_checks WHERE session_id LIKE 'LOPTHU-%';
  DELETE FROM leave_requests WHERE course_code = 'LOPTHU';
  DELETE FROM checkin_tickets WHERE session_id LIKE 'LOPTHU-%';
  DELETE FROM attendance WHERE course_code = 'LOPTHU';
  DELETE FROM session_state WHERE session_id LIKE 'LOPTHU-%';
  DELETE FROM display_pairings WHERE session_id LIKE 'LOPTHU-%';
  DELETE FROM demo_sessions WHERE course_code = 'LOPTHU';
  DELETE FROM enrollments WHERE course_code = 'LOPTHU';
  DELETE FROM courses WHERE code = 'LOPTHU';

  -- Mã buổi học của từng buổi mẫu
  CREATE VIEW demo_ids AS
    SELECT day, course_code || '-' || day || '-' || printf('%02d%02d', start_minute / 60, start_minute % 60) AS session_id
      FROM demo_sessions;
  `,
  `
  -- Bảng ghi lại lỗi 500 của server để xem lại sau
  CREATE TABLE error_logs (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    created_at TEXT NOT NULL,
    method     TEXT NOT NULL,
    path       TEXT NOT NULL,
    user_id    TEXT,
    message    TEXT NOT NULL,
    detail     TEXT
  );
  `,
  `
  -- Đơn xin nghỉ dạy của giảng viên. App không có tài khoản Khoa nên không có trạng thái duyệt
  CREATE TABLE teaching_leaves (
    id            TEXT PRIMARY KEY,
    lecturer_id   TEXT NOT NULL REFERENCES users(id),
    session_id    TEXT NOT NULL UNIQUE,
    course_code   TEXT NOT NULL REFERENCES courses(code),
    course_name   TEXT NOT NULL,
    room          TEXT NOT NULL,
    session_start TEXT NOT NULL,
    reason        TEXT NOT NULL,
    makeup_plan   TEXT NOT NULL,
    created_at    TEXT NOT NULL
  );
  CREATE INDEX teaching_leaves_lecturer ON teaching_leaves(lecturer_id);
  `,
  `
  -- Thông tin in trên đơn xin nghỉ học. Đơn gửi từ bản cũ thì để trống
  ALTER TABLE leave_requests ADD COLUMN class_name TEXT NOT NULL DEFAULT '';
  ALTER TABLE leave_requests ADD COLUMN phone TEXT NOT NULL DEFAULT '';
  ALTER TABLE leave_requests ADD COLUMN place TEXT NOT NULL DEFAULT '';

  -- Làm lại bảng đơn nghỉ dạy của bản 8 để có buổi dạy bù. Bảng cũ chưa có đơn nào
  DROP TABLE teaching_leaves;

  -- Đơn xin nghỉ dạy và dạy bù của giảng viên. Mỗi buổi chỉ có một đơn
  CREATE TABLE teaching_leaves (
    id          TEXT PRIMARY KEY,
    lecturer_id TEXT NOT NULL REFERENCES users(id),
    session_id  TEXT NOT NULL UNIQUE,
    course_code TEXT NOT NULL REFERENCES courses(code),
    course_name TEXT NOT NULL,
    room        TEXT NOT NULL,
    start_at    TEXT NOT NULL,
    end_at      TEXT NOT NULL,
    makeup_at   TEXT NOT NULL,
    makeup_room TEXT NOT NULL,
    reason      TEXT NOT NULL,
    phone       TEXT NOT NULL,
    place       TEXT NOT NULL,
    created_at  TEXT NOT NULL
  );
  CREATE INDEX teaching_leaves_lecturer ON teaching_leaves(lecturer_id);
  `,
];
