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
        // Tính theo đồng hồ của máy này, vì giờ điện thoại có thể lệch giờ server.
        expiresAt: DateTime.now().add(Duration(milliseconds: (j['validForMs'] as num).toInt())),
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
