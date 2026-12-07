import 'dart:convert';

import 'package:crypto/crypto.dart';

enum QrCheck { valid, expired, invalid }

/// Mã QR đổi mỗi 60 giây. Định dạng: QRC1|sessionId|slot|chữ ký (12 ký tự hex).
/// Bản thật sẽ ký ở server; ở đây ký bằng khoá cố định để chạy offline.
class QrTokenService {
  QrTokenService._();

  static const int slotSeconds = 60;
  static const String _secret = 'qrclass-demo-secret-v1';

  static int _epoch(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

  static int slotOf(DateTime t) => _epoch(t) ~/ slotSeconds;

  /// Số giây còn lại của mã hiện tại (từ 1 đến 60).
  static int secondsLeft(DateTime t) => slotSeconds - _epoch(t) % slotSeconds;

  static String _sign(String sessionId, int slot) {
    final h = Hmac(sha256, utf8.encode(_secret));
    return h.convert(utf8.encode('$sessionId:$slot')).toString().substring(0, 12);
  }

  static String issue(String sessionId, DateTime now) {
    final slot = slotOf(now);
    return 'QRC1|$sessionId|$slot|${_sign(sessionId, slot)}';
  }

  static QrCheck validate(String token, String sessionId, DateTime now) {
    final parts = token.split('|');
    if (parts.length != 4 || parts[0] != 'QRC1' || parts[1] != sessionId) {
      return QrCheck.invalid;
    }
    final slot = int.tryParse(parts[2]);
    if (slot == null || parts[3] != _sign(sessionId, slot)) return QrCheck.invalid;
    final current = slotOf(now);
    if (slot == current) return QrCheck.valid;
    // Cho phép mã cũ thêm 5 giây đầu của chu kỳ mới (độ trễ mạng).
    if (slot == current - 1 && _epoch(now) % slotSeconds < 5) return QrCheck.valid;
    return QrCheck.expired;
  }
}
