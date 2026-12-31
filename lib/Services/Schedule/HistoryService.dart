import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Repository/AttendanceRepository.dart';
import '../../Utils/Changes.dart';

class HistoryService {
  AttendanceRepository attendanceRepository;

  HistoryService(this.attendanceRepository);

  Changes get changes {
    return attendanceRepository.changes;
  }

  Future<ApiResponse<List<AttendanceModel>>> getHistory() {
    return attendanceRepository.getMyAttendance();
  }

  int count(List<AttendanceModel> records, AttendanceStatus status) {
    int total = 0;
    for (AttendanceModel record in records) {
      if (record.status == status && !record.isDemo) total++;
    }
    return total;
  }
}
