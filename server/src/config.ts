import { resolve } from 'node:path';

/** Cấu hình đọc từ biến môi trường. Xem .env.example. */
export interface AppConfig {
  port: number;
  /** File SQLite. Đường dẫn tương đối tính từ thư mục server. */
  databasePath: string;
  jwtSecret: string;
  jwtExpiresIn: string;
  /** Độ dài một chu kỳ mã QR, tính bằng giây. */
  qrSlotSeconds: number;
  /** Số giây vẫn nhận mã của chu kỳ trước, bù độ trễ mạng. */
  qrGraceSeconds: number;
  /** Từ lúc quét mã, sinh viên có bao nhiêu giây để xác thực khuôn mặt. */
  checkinTtlSeconds: number;
  /** Độ giống tối thiểu (0 đến 1) để coi là cùng một người. Xem docs/khuon-mat.md. */
  faceThreshold: number;
  /** Khóa AES-256 mã hóa dữ liệu khuôn mặt trong cơ sở dữ liệu. */
  faceKey: Buffer;
  /** Quét sau giờ bắt đầu bao nhiêu phút thì tính là trễ. */
  lateAfterMinutes: number;
  /** Mã giảng viên được có buổi mẫu khi không có lớp nào đang diễn ra. Trống là tắt. */
  demoLecturer: string;
  /** Tạo dữ liệu mẫu khi cơ sở dữ liệu còn trống. */
  seedOnStart: boolean;
  /** Mã ghép trang chiếu hết hạn sau bao nhiêu giây nếu chưa được ghép. */
  pairingTtlSeconds: number;
}

function int(name: string, fallback: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  const v = Number.parseInt(raw, 10);
  if (Number.isNaN(v)) throw new Error(`${name} phải là số nguyên`);
  return v;
}

function ratio(name: string, fallback: number): number {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  const v = Number(raw);
  if (!(v > 0 && v < 1)) throw new Error(`${name} phải là số trong khoảng 0 đến 1`);
  return v;
}

function bool(name: string, fallback: boolean): boolean {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  return raw === '1' || raw.toLowerCase() === 'true';
}

export function loadConfig(): AppConfig {
  // Lịch học tính theo giờ Việt Nam, kể cả khi máy chạy server đặt múi giờ khác.
  process.env.TZ ||= 'Asia/Ho_Chi_Minh';
  const jwtSecret = process.env.JWT_SECRET ?? '';
  if (jwtSecret.length < 16) {
    throw new Error('JWT_SECRET phải có ít nhất 16 ký tự');
  }
  const faceKey = Buffer.from(process.env.FACE_KEY ?? '', 'base64url');
  if (faceKey.length !== 32) {
    throw new Error('Thiếu FACE_KEY trong server/.env. Chạy "npm run setup" để tạo.');
  }
  return {
    port: int('PORT', 3000),
    databasePath:
      process.env.DATABASE_PATH === ':memory:'
        ? ':memory:'
        : resolve(__dirname, '..', process.env.DATABASE_PATH || 'data/qrclass.db'),
    jwtSecret,
    jwtExpiresIn: process.env.JWT_EXPIRES_IN ?? '7d',
    qrSlotSeconds: int('QR_SLOT_SECONDS', 20),
    qrGraceSeconds: int('QR_GRACE_SECONDS', 5),
    checkinTtlSeconds: int('CHECKIN_TTL_SECONDS', 60),
    faceThreshold: ratio('FACE_THRESHOLD', 0.45),
    faceKey,
    lateAfterMinutes: int('LATE_AFTER_MINUTES', 15),
    demoLecturer: (process.env.DEMO_LECTURER ?? '').trim(),
    seedOnStart: bool('SEED_ON_START', true),
    pairingTtlSeconds: int('PAIRING_TTL_SECONDS', 600),
  };
}

export const APP_CONFIG = Symbol('APP_CONFIG');
