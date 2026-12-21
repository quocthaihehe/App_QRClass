import 'dart:math' as math;

/// Cùng quy tắc với server (server/src/geo/geo.ts). Sửa một bên thì sửa cả bên kia.
///
/// Bản API nhận khoảng cách và vùng từ server; hàm ở đây dùng cho bản Mock
/// và để vẽ bản đồ khi giảng viên kéo thử bán kính.
class Geo {
  Geo._();

  /// Vị trí giảng viên sai số lớn hơn mức này thì không dùng làm tâm.
  static const anchorMaxAccuracyM = 50.0;

  /// Sai số của sinh viên được cộng vào bán kính, nhưng không quá mức này.
  static const toleranceCapM = 30.0;

  static const radiusMinM = 20;
  static const radiusMaxM = 300;

  static const _earthRadiusM = 6371008.8;

  static double distanceM(double aLat, double aLng, double bLat, double bLng) {
    const rad = math.pi / 180;
    final dLat = (bLat - aLat) * rad;
    final dLng = (bLng - aLng) * rad;
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(aLat * rad) * math.cos(bLat * rad) * math.pow(math.sin(dLng / 2), 2);
    return 2 * _earthRadiusM * math.asin(math.min(1, math.sqrt(h)));
  }

  static int clampRadius(num r) => r.clamp(radiusMinM, radiusMaxM).round();

  static GeoResult classify({
    required double? lat,
    required double? lng,
    required double? accuracyM,
    required bool isMock,
    required double fenceLat,
    required double fenceLng,
    required int radiusM,
  }) {
    if (lat == null || lng == null) return const GeoResult(null, GeoZone.unknown);
    final d = distanceM(fenceLat, fenceLng, lat, lng);
    if (isMock) return GeoResult(d.round(), GeoZone.mock);
    final tolerance = math.min(math.max(accuracyM ?? 0, 0), toleranceCapM);
    return GeoResult(d.round(), d - tolerance <= radiusM ? GeoZone.inside : GeoZone.outside);
  }
}

/// inside: trong vòng (xanh); outside: ngoài vòng (đỏ); mock: vị trí giả lập (đỏ);
/// unknown: thiếu tọa độ, ví dụ lượt giảng viên sửa tay.
enum GeoZone { inside, outside, mock, unknown }

extension GeoZoneX on GeoZone {
  /// Lượt cần giảng viên xem lại (hiện đỏ trên bản đồ).
  bool get flagged => this == GeoZone.outside || this == GeoZone.mock;

  String get label => switch (this) {
        GeoZone.inside => 'Trong vòng',
        GeoZone.outside => 'Ngoài vòng',
        GeoZone.mock => 'Vị trí giả lập',
        GeoZone.unknown => 'Không có vị trí',
      };

  static GeoZone parse(Object? raw) =>
      GeoZone.values.where((z) => z.name == raw).firstOrNull ?? GeoZone.unknown;
}

class GeoResult {
  const GeoResult(this.distanceM, this.zone);
  final int? distanceM;
  final GeoZone zone;
}
