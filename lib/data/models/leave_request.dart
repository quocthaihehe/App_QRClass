/// Trạng thái đơn: chờ duyệt, đã duyệt, bị từ chối.
enum LeaveStatus { pending, approved, rejected }

/// Một đơn xin nghỉ học.
class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.studentName,
    required this.sessionId,
    required this.courseName,
    required this.sessionStart,
    required this.reason,
    required this.status,
    required this.createdAt,
    required this.studentId,
    this.reviewedAt,
    this.note,
    this.attachments = const [],
  });

  final String id; // mã đơn
  final String studentId; // id người gửi
  final String studentName; // tên ghi trong đơn
  final String sessionId; // buổi học xin nghỉ
  final String courseName; // tên môn
  final DateTime sessionStart; // giờ bắt đầu buổi học
  final String reason; // lý do
  final LeaveStatus status; // trạng thái duyệt
  final DateTime createdAt; // lúc gửi đơn
  final DateTime? reviewedAt; // lúc giảng viên duyệt; null là chưa duyệt
  final String? note; // lời nhắn của giảng viên
  final List<String> attachments; // địa chỉ các ảnh minh chứng

  bool get isPending => status == LeaveStatus.pending;
  bool get isApproved => status == LeaveStatus.approved;

  /// Tạo đơn từ dữ liệu JSON của máy chủ.
  /// [imageUrl] đổi id ảnh thành địa chỉ tải ảnh.
  factory LeaveRequest.fromJson(Map<String, dynamic> json, String Function(String id) imageUrl) {
    final reviewedAt = json['reviewedAt'];
    return LeaveRequest(
      id: json['id'],
      studentId: json['studentId'],
      studentName: json['studentName'],
      sessionId: json['sessionId'],
      courseName: json['courseName'],
      // Máy chủ gửi giờ quốc tế, toLocal() đổi sang giờ của điện thoại
      sessionStart: DateTime.parse(json['sessionStart']).toLocal(),
      reason: json['reason'],
      status: LeaveStatus.values.byName(json['status']), // chữ "pending" -> LeaveStatus.pending
      createdAt: DateTime.parse(json['createdAt']).toLocal(),
      reviewedAt: reviewedAt == null ? null : DateTime.parse(reviewedAt).toLocal(),
      note: json['note'],
      attachments: [for (final id in json['attachments']) imageUrl(id)],
    );
  }
}
