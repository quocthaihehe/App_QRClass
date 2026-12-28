import 'dart:convert';
import 'dart:io';

import '../data_notifier.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../remote/demo_api.dart';

/// Đơn xin nghỉ học. Dữ liệu nằm trong bảng "leaves" trên máy chủ.
class LeaveRepository {
  LeaveRepository(this._notifier);

  static const _maxImageBytes = 3 * 1024 * 1024; // mỗi ảnh tối đa 3 MB

  final DataNotifier _notifier;
  final _api = DemoApi.instance;

  /// Lấy danh sách đơn. Máy chủ tự lọc: sinh viên nhận đơn của mình,
  /// giảng viên nhận đơn của các buổi mình dạy.
  Future<List<LeaveRequest>> all() async {
    final rows = await _api.request('GET', '/leaves');
    return [
      for (final row in rows)
        LeaveRequest.fromJson(row, (id) => _api.url('/leaves/attachments/$id')),
    ];
  }

  /// Sinh viên gửi đơn. [imagePaths] là đường dẫn các ảnh trên điện thoại.
  Future<void> create({
    required ClassSession session,
    required String studentName,
    required String reason,
    required List<String> imagePaths,
  }) async {
    final images = [for (final path in imagePaths) await _readImage(path)];
    await _api.request('POST', '/leaves', {
      'sessionId': session.id,
      'lecturerId': session.lecturerId,
      'studentName': studentName,
      'reason': reason,
      'images': images,
      ...session.toServer(), // kèm tên môn và giờ học
    });
    _notifier.changed();
  }

  /// Đọc ảnh và đổi sang chữ base64 để gửi được trong JSON.
  Future<String> _readImage(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      if (bytes.length > _maxImageBytes) {
        throw const AppException('Ảnh minh chứng vượt quá 3 MB, hãy chọn ảnh khác.');
      }
      return base64Encode(bytes);
    } on FileSystemException {
      throw const AppException('Không đọc được ảnh minh chứng, hãy chọn lại ảnh.');
    }
  }

  /// Giảng viên duyệt (approved = true) hoặc từ chối đơn, kèm lời nhắn.
  Future<void> review(String id, {required bool approved, required String note}) async {
    await _api.request('POST', '/leaves/review', {'id': id, 'approved': approved, 'note': note});
    _notifier.changed();
  }
}
