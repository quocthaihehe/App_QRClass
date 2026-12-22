/**
 * Mọi tính toán ngày giờ của buổi học dùng giờ địa phương của tiến trình.
 * Chạy server với TZ=Asia/Ho_Chi_Minh (config.ts đặt sẵn nếu chưa có).
 */
export const two = (n: number): string => String(n).padStart(2, '0');

export function dateOnly(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

export function addDays(d: Date, days: number): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + days);
}

export function sameDay(a: Date, b: Date): boolean {
  return (
    a.getFullYear() === b.getFullYear() &&
    a.getMonth() === b.getMonth() &&
    a.getDate() === b.getDate()
  );
}

/** yyyyMMdd theo giờ địa phương. */
export function dayKey(d: Date): string {
  return `${d.getFullYear()}${two(d.getMonth() + 1)}${two(d.getDate())}`;
}

/** yyyy-MM-dd theo giờ địa phương. */
export function dayText(d: Date): string {
  return `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())}`;
}

/** Thứ trong tuần theo quy ước Dart: 1 = thứ Hai ... 7 = Chủ nhật. */
export function isoWeekday(d: Date): number {
  const w = d.getDay();
  return w === 0 ? 7 : w;
}

/** Đọc ngày dạng yyyy-MM-dd thành Date lúc 00:00 giờ địa phương. */
export function parseDay(s: string): Date | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
  if (!m) return null;
  const d = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
  return Number.isNaN(d.getTime()) ? null : d;
}
