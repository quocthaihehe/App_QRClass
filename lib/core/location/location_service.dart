import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../errors/app_error.dart';

/// Một lần đọc vị trí của điện thoại.
class LocationFix {
  const LocationFix({
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.isMock,
    required this.at,
  });

  final double lat;
  final double lng;

  /// Sai số do điện thoại báo, tính bằng mét.
  final double accuracyM;

  /// Android báo vị trí đến từ ứng dụng giả lập.
  final bool isMock;
  final DateTime at;

  /// Thân request gửi kèm khi điểm danh hoặc khi giảng viên mở buổi.
  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        'accuracyM': accuracyM,
        'isMock': isMock,
      };
}

class LocationException implements Exception {
  const LocationException(this.code, [this.message]);
  final String code;
  final String? message;
  @override
  String toString() => message ?? code;
}

/// Lấy vị trí GPS. Lỗi luôn là [LocationException] với một mã trong [ErrorCodes].
abstract class LocationService {
  /// Đọc vị trí hiện tại, chờ tối đa [timeout].
  Future<LocationFix> current({Duration timeout = const Duration(seconds: 10)});

  /// Mở đúng trang cài đặt cho mã lỗi: bật GPS, hoặc cấp lại quyền đã bị chặn.
  Future<void> openSettingsFor(String code);
}

/// Vị trí thật qua gói geolocator.
class DeviceLocationService implements LocationService {
  /// Vị trí đọc gần nhất, dùng lại nếu GPS chưa trả kịp lần sau.
  LocationFix? _last;

  @override
  Future<LocationFix> current({Duration timeout = const Duration(seconds: 10)}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationException(ErrorCodes.locationOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationException(ErrorCodes.locationDeniedForever);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        throw const LocationException(ErrorCodes.locationDenied);
      }
      try {
        final p = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeout),
        );
        return _last = _fromPosition(p);
      } on TimeoutException {
        // Trong nhà GPS có thể chưa bắt được vệ tinh: dùng vị trí đọc trong 2 phút gần nhất.
        final cached = _last;
        if (cached != null && DateTime.now().difference(cached.at) < const Duration(minutes: 2)) {
          return cached;
        }
        final known = await Geolocator.getLastKnownPosition();
        if (known != null &&
            DateTime.now().difference(known.timestamp) < const Duration(minutes: 2)) {
          return _last = _fromPosition(known);
        }
        throw const LocationException(ErrorCodes.locationTimeout);
      }
    } on LocationException {
      rethrow;
    } on LocationServiceDisabledException {
      throw const LocationException(ErrorCodes.locationOff);
    } on PermissionDeniedException {
      throw const LocationException(ErrorCodes.locationDenied);
    } on MissingPluginException {
      // Chạy test hoặc nền tảng không có plugin.
      throw const LocationException(ErrorCodes.locationTimeout, 'Thiết bị không hỗ trợ định vị.');
    } on PlatformException catch (e) {
      throw LocationException(ErrorCodes.locationTimeout, e.message);
    }
  }

  @override
  Future<void> openSettingsFor(String code) async {
    try {
      if (code == ErrorCodes.locationOff) {
        await Geolocator.openLocationSettings();
      } else if (code == ErrorCodes.locationDeniedForever) {
        await Geolocator.openAppSettings();
      }
    } on MissingPluginException {
      // Không có trang cài đặt để mở.
    }
  }

  static LocationFix _fromPosition(Position p) => LocationFix(
        lat: p.latitude,
        lng: p.longitude,
        accuracyM: p.accuracy,
        isMock: p.isMocked,
        at: p.timestamp,
      );
}

/// Trả một vị trí cố định. Dùng trong test, hoặc ném [error] nếu có.
class FixedLocationService implements LocationService {
  FixedLocationService({
    this.lat = 10.8016,
    this.lng = 106.7147,
    this.accuracyM = 10,
    this.isMock = false,
    this.error,
  });

  double lat;
  double lng;
  double accuracyM;
  bool isMock;
  String? error;

  @override
  Future<LocationFix> current({Duration timeout = const Duration(seconds: 10)}) async {
    final e = error;
    if (e != null) throw LocationException(e);
    return LocationFix(lat: lat, lng: lng, accuracyM: accuracyM, isMock: isMock, at: DateTime.now());
  }

  @override
  Future<void> openSettingsFor(String code) async {}
}
