/// Tâm và bán kính của buổi điểm danh.
enum AnchorSource { lecturer, room }

class Geofence {
  const Geofence({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.source,
    required this.radiusM,
  });

  final double lat;
  final double lng;

  /// Sai số của vị trí giảng viên lúc đặt tâm. Tâm là phòng học thì null.
  final double? accuracyM;
  final AnchorSource source;
  final int radiusM;

  String get sourceLabel =>
      source == AnchorSource.lecturer ? 'Vị trí giảng viên' : 'Tọa độ phòng học';

  Geofence copyWith({int? radiusM}) => Geofence(
        lat: lat,
        lng: lng,
        accuracyM: accuracyM,
        source: source,
        radiusM: radiusM ?? this.radiusM,
      );

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'accuracyM': accuracyM,
        'source': source.name,
        'radiusM': radiusM,
      };

  factory Geofence.fromJson(Map<String, dynamic> j) => Geofence(
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        accuracyM: (j['accuracyM'] as num?)?.toDouble(),
        source: j['source'] == 'lecturer' ? AnchorSource.lecturer : AnchorSource.room,
        radiusM: (j['radiusM'] as num).round(),
      );

  static Geofence? tryParse(Object? raw) =>
      raw is Map ? Geofence.fromJson(raw.cast<String, dynamic>()) : null;
}
