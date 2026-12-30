import 'dart:async';

import '../../Models/ApiResponse.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Repository/SurpriseRepository.dart';
import '../../Utils/AppActivity.dart';
import '../Common/LoadService.dart';

class ActiveSurpriseService extends LoadService {
  SurpriseRepository _surpriseRepository;
  AttendanceRepository _attendanceRepository;
  Timer? _timer;

  SurpriseCheckModel? check;

  ActiveSurpriseService({
    required bool isStudent,
    required SurpriseRepository surpriseRepository,
    required AttendanceRepository attendanceRepository,
  })  : _surpriseRepository = surpriseRepository,
        _attendanceRepository = attendanceRepository {
    if (!isStudent) return;
    _surpriseRepository.changes.addListener(load);
    AppActivity.foreground.addListener(_refresh);
    // Mất kết nối trực tiếp thì tự hỏi server 10 giây một lần
    _timer = Timer.periodic(Duration(seconds: 10), (timer) {
      if (!_attendanceRepository.liveConnected.value) _refresh();
    });
    load();
  }

  void _refresh() {
    if (AppActivity.foreground.value) load();
  }

  @override
  Future<void> fetch() async {
    ApiResponse<List<SurpriseCheckModel>> response = await _surpriseRepository.getMyChecks();
    if (!response.status) return loadFail(response.message);
    check = response.data!.firstOrNull;
    loadSuccess();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _surpriseRepository.changes.removeListener(load);
    AppActivity.foreground.removeListener(_refresh);
    super.dispose();
  }
}
