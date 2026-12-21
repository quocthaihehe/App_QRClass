/**
 * Lược đồ cơ sở dữ liệu. Mỗi phần tử là một lần thay đổi, chạy đúng một lần theo thứ tự.
 * Thêm thay đổi mới thì nối vào cuối mảng, không sửa phần đã có.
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
    device_bound_at TIMESTAMPTZ
  );

  CREATE TABLE device_change_requests (
    id            TEXT PRIMARY KEY,
    user_id       TEXT NOT NULL REFERENCES users(id),
    new_device_id TEXT NOT NULL,
    status        TEXT NOT NULL CHECK (status IN ('pending', 'approved', 'rejected')),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    reviewed_by   TEXT REFERENCES users(id),
    reviewed_at   TIMESTAMPTZ
  );
  CREATE INDEX device_change_requests_status ON device_change_requests(status);

  CREATE TABLE rooms (
    code     TEXT PRIMARY KEY,
    lat      DOUBLE PRECISION NOT NULL,
    lng      DOUBLE PRECISION NOT NULL,
    radius_m INTEGER NOT NULL
  );

  CREATE TABLE courses (
    code        TEXT PRIMARY KEY,
    name        TEXT NOT NULL,
    lecturer_id TEXT NOT NULL REFERENCES users(id)
  );

  CREATE TABLE course_slots (
    id           SERIAL PRIMARY KEY,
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
    is_open    BOOLEAN NOT NULL DEFAULT false,
    secret     TEXT NOT NULL,
    opened_at  TIMESTAMPTZ,
    closed_at  TIMESTAMPTZ
  );

  CREATE TABLE attendance (
    id             TEXT PRIMARY KEY,
    session_id     TEXT NOT NULL,
    student_id     TEXT NOT NULL REFERENCES users(id),
    course_code    TEXT NOT NULL,
    course_name    TEXT NOT NULL,
    room           TEXT NOT NULL,
    session_start  TIMESTAMPTZ NOT NULL,
    checked_at     TIMESTAMPTZ NOT NULL,
    status         TEXT NOT NULL CHECK (status IN ('present', 'late', 'absent', 'excused')),
    manual         BOOLEAN NOT NULL DEFAULT false,
    lat            DOUBLE PRECISION,
    lng            DOUBLE PRECISION,
    accuracy_m     DOUBLE PRECISION,
    is_mock        BOOLEAN,
    device_id      TEXT,
    edited_by_id   TEXT REFERENCES users(id),
    edited_by_name TEXT,
    edited_at      TIMESTAMPTZ,
    UNIQUE (session_id, student_id)
  );
  CREATE INDEX attendance_student ON attendance(student_id);

  CREATE TABLE display_pairings (
    id         TEXT PRIMARY KEY,
    code       TEXT NOT NULL,
    secret     TEXT NOT NULL,
    session_id TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at TIMESTAMPTZ NOT NULL,
    paired_at  TIMESTAMPTZ
  );
  CREATE INDEX display_pairings_code ON display_pairings(code);
  `,
  // 2: tâm vị trí của buổi (vị trí giảng viên hoặc phòng học) và lượt điểm danh bị giảng viên gỡ.
  `
  ALTER TABLE session_state
    ADD COLUMN anchor_lat        DOUBLE PRECISION,
    ADD COLUMN anchor_lng        DOUBLE PRECISION,
    ADD COLUMN anchor_accuracy_m DOUBLE PRECISION,
    ADD COLUMN anchor_source     TEXT CHECK (anchor_source IN ('lecturer', 'room')),
    ADD COLUMN radius_m          INTEGER;

  ALTER TABLE attendance
    ADD COLUMN revoked BOOLEAN NOT NULL DEFAULT false;
  `,
];
