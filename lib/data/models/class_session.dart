/// Một buổi học trong thời khóa biểu.
class ClassSession {
  const ClassSession({
    required this.id,
    required this.courseCode,
    required this.courseName,
    required this.room,
    required this.lecturerId,
    required this.lecturerName,
    required this.start,
    required this.end,
  });

  final String id; // mã buổi học, dạng MÃMÔN-yyyyMMdd-HHmm
  final String courseCode; // mã môn
  final String courseName; // tên môn
  final String room; // phòng học
  final String lecturerId; // id giảng viên
  final String lecturerName; // tên giảng viên
  final DateTime start; // giờ bắt đầu
  final DateTime end; // giờ kết thúc

  bool isUpcoming(DateTime now) => now.isBefore(start); // chưa bắt đầu
  bool hasEnded(DateTime now) => !now.isBefore(end); // đã kết thúc
  bool isOngoing(DateTime now) => !isUpcoming(now) && !hasEnded(now); // đang diễn ra

  /// Thời gian còn lại của buổi học.
  Duration remaining(DateTime now) => end.difference(now);

  /// Buổi học đã qua được bao nhiêu phần, từ 0 (mới bắt đầu) đến 1 (kết thúc).
  double progress(DateTime now) {
    final total = end.difference(start).inSeconds; // tổng số giây
    final passed = now.difference(start).inSeconds; // số giây đã qua
    return (passed / total).clamp(0.0, 1.0); // giữ kết quả trong khoảng 0..1
  }

  /// Thông tin buổi học gửi kèm lên máy chủ, vì lịch học chỉ nằm trong app.
  Map<String, dynamic> toServer() => {
        'courseName': courseName,
        'startsAt': start.toUtc().toIso8601String(), // máy chủ dùng giờ quốc tế (UTC)
        'endsAt': end.toUtc().toIso8601String(),
      };
}
