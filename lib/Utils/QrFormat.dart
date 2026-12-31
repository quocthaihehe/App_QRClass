/// Mã điểm danh có dạng QRC2|sessionId|slot|chữ ký
/// Mã ghép màn chiếu có dạng QRCP|6 chữ số
class QrFormat {
  static const String prefix = 'QRC2';
  static const String pairPrefix = 'QRCP';

  static bool looksLikeAttendance(String raw) {
    return raw.startsWith('$prefix|');
  }

  static String? sessionIdOf(String raw) {
    List<String> parts = raw.split('|');
    if (parts.length != 4 || parts[0] != prefix || parts[1] == '') return null;
    return parts[1];
  }

  static String? pairingCodeOf(String raw) {
    String text = raw.trim();
    if (text.startsWith('$pairPrefix|')) {
      text = text.substring(pairPrefix.length + 1);
    }
    if (!RegExp(r'^\d{6}$').hasMatch(text)) return null;
    return text;
  }
}
