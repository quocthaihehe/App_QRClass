import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

enum QrCheck { valid, expired, invalid }

/// Mã QR đang chiếu của một buổi: nội dung mã và thời điểm hết hạn.
class QrTicket {
  const QrTicket({
    required this.token,
    required this.slotSeconds,
    required this.expiresAt,
  });

  factory QrTicket.fromJson(Map<String, dynamic> j) => QrTicket(
        token: j['token'] as String,
        slotSeconds: (j['slotSeconds'] as num).toInt(),
        expiresAt: DateTime.parse(j['expiresAt'] as String).toLocal(),
      );

  final String token;
  final int slotSeconds;
  final DateTime expiresAt;

  int secondsLeft(DateTime now) {
    final ms = expiresAt.difference(now).inMilliseconds;
    if (ms <= 0) return 0;
    return (ms / 1000).ceil();
  }
}

/// Định dạng mã dùng chung với server: QRC2|sessionId|slot|chữ ký (22 ký tự base64url).
class QrFormat {
  QrFormat._();

  static const prefix = 'QRC2';

  /// Nội dung QR ghép trang chiếu: QRCP|6 chữ số.
  static const pairPrefix = 'QRCP';

  static bool looksLikeAttendance(String raw) => raw.startsWith('$prefix|');

  /// Lấy id buổi học trong mã, trả null nếu không đúng dạng.
  static String? sessionIdOf(String raw) {
    final parts = raw.split('|');
    if (parts.length != 4 || parts[0] != prefix || parts[1].isEmpty) return null;
    return parts[1];
  }

  /// Lấy 6 chữ số từ QR ghép hoặc từ chuỗi người dùng nhập.
  static String? pairingCodeOf(String raw) {
    final text = raw.trim();
    final body = text.startsWith('$pairPrefix|') ? text.substring(pairPrefix.length + 1) : text;
    return RegExp(r'^\d{6}$').hasMatch(body) ? body : null;
  }
}

/// Ký và kiểm tra mã QR cho chế độ Mock (chạy không có server).
///
/// Khóa ký được sinh ngẫu nhiên mỗi lần mở app và chỉ nằm trong bộ nhớ,
/// nên dịch ngược APK không lấy được khóa. Khi chạy với server, app không ký gì:
/// mã do server ký bằng khóa riêng của từng buổi.
class QrTokenService {
  QrTokenService._();

  static const int slotSeconds = 20;
  static const int graceSeconds = 5;

  static final String _secret = _randomSecret();

  static String _randomSecret() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(32, (_) => r.nextInt(256)));
  }

  static int _epoch(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

  static int slotOf(DateTime t) => _epoch(t) ~/ slotSeconds;

  /// Số giây còn lại của mã hiện tại (từ 1 đến [slotSeconds]).
  static int secondsLeft(DateTime t) => slotSeconds - _epoch(t) % slotSeconds;

  static String _sign(String sessionId, int slot) {
    final h = Hmac(sha256, utf8.encode(_secret));
    final digest = h.convert(utf8.encode('$sessionId:$slot')).bytes;
    return base64Url.encode(digest).replaceAll('=', '').substring(0, 22);
  }

  static String issue(String sessionId, DateTime now) {
    final slot = slotOf(now);
    return '${QrFormat.prefix}|$sessionId|$slot|${_sign(sessionId, slot)}';
  }

  static QrTicket ticket(String sessionId, DateTime now) {
    final slot = slotOf(now);
    return QrTicket(
      token: issue(sessionId, now),
      slotSeconds: slotSeconds,
      expiresAt: DateTime.fromMillisecondsSinceEpoch((slot + 1) * slotSeconds * 1000),
    );
  }

  static QrCheck validate(String token, String sessionId, DateTime now) {
    final parts = token.split('|');
    if (parts.length != 4 || parts[0] != QrFormat.prefix || parts[1] != sessionId) {
      return QrCheck.invalid;
    }
    final slot = int.tryParse(parts[2]);
    if (slot == null || parts[3] != _sign(sessionId, slot)) return QrCheck.invalid;
    final current = slotOf(now);
    if (slot == current) return QrCheck.valid;
    // Cho phép mã của chu kỳ trước thêm vài giây (độ trễ mạng, thời gian quét).
    if (slot == current - 1 && _epoch(now) % slotSeconds < graceSeconds) return QrCheck.valid;
    return QrCheck.expired;
  }
}
