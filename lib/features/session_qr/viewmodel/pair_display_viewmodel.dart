import 'package:flutter/foundation.dart';

import '../../../core/errors/app_error.dart';
import '../../../data/models/qr_token.dart';
import '../../../data/repositories/repositories.dart';

enum PairPhase { scanning, sending, done, error }

/// Ghép trang chiếu trên laptop vào buổi học: quét QR ghép hoặc nhập 6 chữ số.
class PairDisplayViewModel extends ChangeNotifier {
  PairDisplayViewModel({required this.sessionId, required AttendanceRepository attendance})
      : _attendance = attendance;

  final String sessionId;
  final AttendanceRepository _attendance;
  bool _disposed = false;

  PairPhase phase = PairPhase.scanning;
  String? error;

  bool get scanning => phase == PairPhase.scanning;

  Future<void> submit(String raw) async {
    if (phase == PairPhase.sending || phase == PairPhase.done) return;
    final code = QrFormat.pairingCodeOf(raw);
    if (code == null) {
      _fail(QrFormat.looksLikeAttendance(raw.trim())
          ? 'Đây là mã điểm danh. Hãy quét mã ghép hiện trên trang chiếu của laptop.'
          : 'Mã ghép gồm 6 chữ số, hiện trên trang chiếu.');
      return;
    }
    phase = PairPhase.sending;
    error = null;
    notifyListeners();
    try {
      await _attendance.pairDisplay(sessionId, code);
      if (_disposed) return;
      phase = PairPhase.done;
      notifyListeners();
    } on AttendanceException catch (e) {
      _fail(e.code == ErrorCodes.pairingInvalid
          ? e.message
          : describeError(e.code, fallbackMessage: e.message).message);
    }
  }

  void _fail(String message) {
    if (_disposed) return;
    error = message;
    phase = PairPhase.error;
    notifyListeners();
  }

  void retry() {
    phase = PairPhase.scanning;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
