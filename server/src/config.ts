/** Cấu hình đọc từ biến môi trường. Xem .env.example. */
export interface AppConfig {
  port: number;
  databaseUrl: string;
  jwtSecret: string;
  jwtExpiresIn: string;
  /** Độ dài một chu kỳ mã QR, tính bằng giây. */
  qrSlotSeconds: number;
  /** Số giây vẫn nhận mã của chu kỳ trước, bù độ trễ mạng. */
  qrGraceSeconds: number;
  /** Quét sau giờ bắt đầu bao nhiêu phút thì tính là trễ. */
  lateAfterMinutes: number;
  /** Ngày hôm nay nếu không có buổi nào đang diễn ra thì thêm một buổi thực hành để thử. */
  demoSession: boolean;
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

function bool(name: string, fallback: boolean): boolean {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  return raw === '1' || raw.toLowerCase() === 'true';
}

export function loadConfig(): AppConfig {
  const jwtSecret = process.env.JWT_SECRET ?? '';
  if (jwtSecret.length < 16) {
    throw new Error('JWT_SECRET phải có ít nhất 16 ký tự');
  }
  return {
    port: int('PORT', 3000),
    databaseUrl:
      process.env.DATABASE_URL ?? 'postgres://qrclass:qrclass@localhost:5432/qrclass',
    jwtSecret,
    jwtExpiresIn: process.env.JWT_EXPIRES_IN ?? '7d',
    qrSlotSeconds: int('QR_SLOT_SECONDS', 20),
    qrGraceSeconds: int('QR_GRACE_SECONDS', 5),
    lateAfterMinutes: int('LATE_AFTER_MINUTES', 15),
    demoSession: bool('DEMO_SESSION', true),
    seedOnStart: bool('SEED_ON_START', true),
    pairingTtlSeconds: int('PAIRING_TTL_SECONDS', 600),
  };
}

export const APP_CONFIG = Symbol('APP_CONFIG');
