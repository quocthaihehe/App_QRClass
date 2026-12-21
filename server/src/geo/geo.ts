/**
 * Vị trí điểm danh: chọn tâm (mốc) cho buổi học và xếp từng lượt quét vào trong hay ngoài vòng.
 *
 * Tâm ưu tiên vị trí điện thoại giảng viên lúc mở điểm danh, vì giảng viên đứng trong phòng.
 * Khi giảng viên không gửi vị trí, vị trí sai số lớn hoặc là vị trí giả lập thì dùng tọa độ phòng học.
 */

export interface GeoFix {
  lat: number;
  lng: number;
  /** Sai số GPS do điện thoại báo, tính bằng mét. */
  accuracyM: number | null;
  /** Điện thoại báo vị trí đến từ ứng dụng giả lập (Android). */
  isMock: boolean | null;
}

export type AnchorSource = 'lecturer' | 'room';

export interface Geofence {
  lat: number;
  lng: number;
  accuracyM: number | null;
  source: AnchorSource;
  radiusM: number;
}

/** inside: trong vòng; outside: ngoài vòng; mock: vị trí giả lập; unknown: thiếu tọa độ hoặc thiếu tâm. */
export type GeoZone = 'inside' | 'outside' | 'mock' | 'unknown';

/** Vị trí giảng viên sai số lớn hơn mức này thì không dùng làm tâm. */
export const ANCHOR_MAX_ACCURACY_M = 50;
/** Sai số của sinh viên được cộng vào bán kính, nhưng không quá mức này. */
export const TOLERANCE_CAP_M = 30;
export const RADIUS_MIN_M = 20;
export const RADIUS_MAX_M = 300;

const EARTH_RADIUS_M = 6_371_008.8;

export function isValidFix(lat: unknown, lng: unknown): boolean {
  return (
    typeof lat === 'number' &&
    typeof lng === 'number' &&
    Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    lat >= -90 &&
    lat <= 90 &&
    lng >= -180 &&
    lng <= 180
  );
}

/** Khoảng cách theo công thức haversine, tính bằng mét. */
export function distanceM(aLat: number, aLng: number, bLat: number, bLng: number): number {
  const rad = Math.PI / 180;
  const dLat = (bLat - aLat) * rad;
  const dLng = (bLng - aLng) * rad;
  const h =
    Math.sin(dLat / 2) ** 2 + Math.cos(aLat * rad) * Math.cos(bLat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * EARTH_RADIUS_M * Math.asin(Math.min(1, Math.sqrt(h)));
}

export function clampRadius(r: number): number {
  return Math.round(Math.min(RADIUS_MAX_M, Math.max(RADIUS_MIN_M, r)));
}

/** Vị trí giảng viên có đủ tin cậy để làm tâm không. */
export function usableAnchor(fix: GeoFix | null): boolean {
  if (!fix || !isValidFix(fix.lat, fix.lng)) return false;
  if (fix.isMock === true) return false;
  return fix.accuracyM !== null && fix.accuracyM >= 0 && fix.accuracyM <= ANCHOR_MAX_ACCURACY_M;
}

export function chooseAnchor(
  lecturer: GeoFix | null,
  room: { lat: number; lng: number; radiusM: number },
  radiusM?: number | null,
): Geofence {
  const radius = clampRadius(radiusM ?? room.radiusM);
  if (lecturer && usableAnchor(lecturer)) {
    return {
      lat: lecturer.lat,
      lng: lecturer.lng,
      accuracyM: lecturer.accuracyM,
      source: 'lecturer',
      radiusM: radius,
    };
  }
  return { lat: room.lat, lng: room.lng, accuracyM: null, source: 'room', radiusM: radius };
}

/**
 * Xếp một lượt quét vào vùng. Trong vòng khi khoảng cách trừ đi sai số của sinh viên
 * (tối đa [TOLERANCE_CAP_M]) không vượt bán kính, để GPS trong nhà lệch vài chục mét
 * không bị đánh dấu đỏ oan.
 */
export function classify(
  point: { lat: number | null; lng: number | null; accuracyM: number | null; isMock: boolean | null },
  fence: { lat: number; lng: number; radiusM: number } | null,
): { distanceM: number | null; zone: GeoZone } {
  if (!fence || !isValidFix(point.lat, point.lng)) return { distanceM: null, zone: 'unknown' };
  const d = distanceM(fence.lat, fence.lng, point.lat as number, point.lng as number);
  const rounded = Math.round(d);
  if (point.isMock === true) return { distanceM: rounded, zone: 'mock' };
  const tolerance = Math.min(Math.max(point.accuracyM ?? 0, 0), TOLERANCE_CAP_M);
  return { distanceM: rounded, zone: d - tolerance <= fence.radiusM ? 'inside' : 'outside' };
}
