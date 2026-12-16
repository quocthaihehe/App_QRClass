-- Migration 001: Initial QRClass Attendance Schema
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  code TEXT NOT NULL,
  role TEXT NOT NULL CHECK(role IN ('student', 'lecturer')),
  department TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS courses (
  code TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  lecturer_id TEXT NOT NULL REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS enrollments (
  course_code TEXT NOT NULL REFERENCES courses(code) ON DELETE CASCADE,
  student_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  PRIMARY KEY (course_code, student_id)
);

CREATE TABLE IF NOT EXISTS class_sessions (
  id TEXT PRIMARY KEY,
  course_code TEXT NOT NULL REFERENCES courses(code),
  course_name TEXT NOT NULL,
  room TEXT NOT NULL,
  lecturer_id TEXT NOT NULL REFERENCES users(id),
  lecturer_name TEXT NOT NULL,
  start_time TEXT NOT NULL,
  end_time TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS attendance_sessions (
  session_id TEXT PRIMARY KEY REFERENCES class_sessions(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'not_open' CHECK(status IN ('not_open', 'open', 'closed')),
  opened_by TEXT REFERENCES users(id),
  opened_at TEXT,
  closed_at TEXT,
  current_slot INTEGER,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS qr_tokens (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id TEXT NOT NULL REFERENCES class_sessions(id) ON DELETE CASCADE,
  slot INTEGER NOT NULL,
  nonce TEXT NOT NULL,
  token TEXT NOT NULL UNIQUE,
  issued_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  revoked INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_qr_tokens_session_active
  ON qr_tokens(session_id, revoked, expires_at);

CREATE TABLE IF NOT EXISTS devices (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_fingerprint TEXT NOT NULL,
  platform TEXT NOT NULL DEFAULT 'unknown',
  registered_at TEXT NOT NULL,
  last_seen_at TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  UNIQUE(user_id, device_fingerprint)
);

CREATE TABLE IF NOT EXISTS attendance_records (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL REFERENCES class_sessions(id) ON DELETE CASCADE,
  student_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  student_name TEXT NOT NULL,
  course_code TEXT NOT NULL,
  course_name TEXT NOT NULL,
  room TEXT NOT NULL,
  session_start TEXT NOT NULL,
  checked_at TEXT NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('present', 'late')),
  manual INTEGER NOT NULL DEFAULT 0,
  device_id TEXT,
  qr_token_id INTEGER REFERENCES qr_tokens(id),
  lat REAL NOT NULL DEFAULT 10.8016,
  lng REAL NOT NULL DEFAULT 106.7147,
  UNIQUE(session_id, student_id)
);

CREATE INDEX IF NOT EXISTS idx_attendance_session
  ON attendance_records(session_id);

CREATE INDEX IF NOT EXISTS idx_attendance_student
  ON attendance_records(student_id);

CREATE TABLE IF NOT EXISTS leave_requests (
  id TEXT PRIMARY KEY,
  student_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  student_name TEXT NOT NULL,
  lecturer_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  session_id TEXT NOT NULL REFERENCES class_sessions(id) ON DELETE CASCADE,
  course_name TEXT NOT NULL,
  session_start TEXT NOT NULL,
  reason TEXT NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('pending', 'approved', 'rejected')),
  created_at TEXT NOT NULL,
  reviewed_at TEXT,
  note TEXT,
  attachments_json TEXT NOT NULL DEFAULT '[]'
);

CREATE TABLE IF NOT EXISTS face_registrations (
  user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  registered_at TEXT NOT NULL
);
