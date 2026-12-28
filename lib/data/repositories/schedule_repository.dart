import '../../core/utils/format.dart';
import '../mock/mock_seed.dart';
import '../models/app_user.dart';
import '../models/class_session.dart';

/// Lịch học. Hiện lấy từ dữ liệu mẫu trong app, chưa lấy từ máy chủ.
class ScheduleRepository {
  /// Các buổi trong ngày. Sinh viên thấy tất cả, giảng viên chỉ thấy buổi mình dạy.
  List<ClassSession> sessionsOn(DateTime day, AppUser user) {
    final all = MockSeed.forDay(day, DateTime.now());
    if (user.isStudent) return all;
    return all.where((s) => s.lecturerId == user.id).toList();
  }

  /// Buổi học đang diễn ra ngay lúc này, không có thì trả về null.
  ClassSession? ongoing(AppUser user) {
    final now = DateTime.now();
    for (final session in sessionsOn(now, user)) {
      if (session.isOngoing(now)) return session;
    }
    return null;
  }

  /// Các buổi chưa bắt đầu, từ hôm nay đến [days] ngày tới.
  List<ClassSession> upcoming(AppUser user, {required int days}) {
    final now = DateTime.now();
    final result = <ClassSession>[];
    for (var i = 0; i <= days; i++) {
      final sessions = sessionsOn(addDays(now, i), user);
      result.addAll(sessions.where((s) => s.isUpcoming(now)));
    }
    return result;
  }

  /// Tìm buổi học theo mã.
  ClassSession? byId(String id) => MockSeed.fromId(id);
}
