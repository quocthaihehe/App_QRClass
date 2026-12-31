import 'package:flutter/foundation.dart';

import '../../Models/ApiResponse.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Utils/ErrorCodes.dart';
import '../../Utils/ErrorInfo.dart';
import '../../Utils/QrFormat.dart';

enum PairPhase { scanning, sending, done, error }

class PairDisplayService extends ChangeNotifier {
  String sessionId;
  AttendanceRepository _attendanceRepository;

  PairPhase phase = PairPhase.scanning;
  String error = '';
  bool _disposed = false;

  PairDisplayService({required this.sessionId, required AttendanceRepository attendanceRepository})
      : _attendanceRepository = attendanceRepository;

  Future<void> submit(String raw) async {
    if (phase == PairPhase.sending || phase == PairPhase.done) return;

    String? code = QrFormat.pairingCodeOf(raw);
    if (code == null) {
      _setPhase(PairPhase.error, wrongCodeMessage(raw));
      return;
    }

    _setPhase(PairPhase.sending, '');
    ApiResponse response = await _attendanceRepository.pairDisplay(sessionId, code);
    if (response.status) {
      _setPhase(PairPhase.done, '');
    } else if (response.code == ErrorCodes.pairingInvalid) {
      _setPhase(PairPhase.error, response.message);
    } else {
      _setPhase(PairPhase.error, describeError(response.code, message: response.message).message);
    }
  }

  String wrongCodeMessage(String raw) {
    if (QrFormat.looksLikeAttendance(raw.trim())) {
      return 'Đây là mã điểm danh. Hãy quét mã ghép hiện trên trang chiếu của laptop.';
    }
    return 'Mã ghép gồm 6 chữ số, hiện trên trang chiếu.';
  }

  void retry() {
    _setPhase(PairPhase.scanning, '');
  }

  void _setPhase(PairPhase value, String message) {
    if (_disposed) return;
    phase = value;
    error = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
