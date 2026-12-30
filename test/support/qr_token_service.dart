import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:qrclass/Models/QrTicketModel.dart';
import 'package:qrclass/Utils/QrFormat.dart';

enum QrCheck { valid, expired, invalid }

/// Ký và kiểm tra mã QR trong test, giống cách server làm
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

  /// Số giây còn lại của mã hiện tại (từ 1 đến [slotSeconds])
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

  static QrTicketModel ticket(String sessionId, DateTime now) {
    final slot = slotOf(now);
    final ticket = QrTicketModel();
    ticket.token = issue(sessionId, now);
    ticket.slotSeconds = slotSeconds;
    ticket.expiresAt = DateTime.fromMillisecondsSinceEpoch((slot + 1) * slotSeconds * 1000);
    return ticket;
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
    // Cho phép mã của chu kỳ trước thêm vài giây (độ trễ mạng, thời gian quét)
    if (slot == current - 1 && _epoch(now) % slotSeconds < graceSeconds) return QrCheck.valid;
    return QrCheck.expired;
  }
}
