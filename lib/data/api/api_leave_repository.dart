import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../models/app_user.dart';
import '../models/class_session.dart';
import '../models/leave_request.dart';
import '../repositories/repositories.dart';
import 'api_support.dart';

/// Đơn nghỉ lưu trên server: sinh viên gửi thì giảng viên của buổi đó thấy ngay.
class ApiLeaveRepository implements LeaveRepository {
  ApiLeaveRepository(this._api);

  final ApiClient _api;
  final _changes = Changes();

  /// Ảnh đã tải, giữ vài ảnh gần nhất để cuộn danh sách không phải tải lại.
  final Map<String, Uint8List> _images = {};
  static const _keepImages = 12;

  @override
  Listenable get changes => _changes;

  void refresh() => _changes.ping();

  /// Đổi tài khoản thì không giữ ảnh của người trước.
  void clear() => _images.clear();

  Future<List<LeaveRequest>> _list() => guard(
        () async => listOf(await _api.get('/leaves')).map(LeaveRequest.fromJson).toList(),
      );

  /// Server tự lọc theo người đang đăng nhập.
  @override
  Future<List<LeaveRequest>> forStudent(String studentId) => _list();

  @override
  Future<List<LeaveRequest>> forLecturer(String lecturerId) => _list();

  @override
  Future<LeaveRequest> create({
    required AppUser student,
    required ClassSession session,
    required String reason,
    List<String> attachments = const [],
  }) =>
      guard(() async {
        final images = [
          for (final path in attachments) base64Encode(await File(path).readAsBytes()),
        ];
        final made = LeaveRequest.fromJson(mapOf(await _api.post(
          '/leaves',
          {'sessionId': session.id, 'reason': reason.trim(), 'images': images},
          const Duration(seconds: 60),
        )));
        _changes.ping();
        return made;
      });

  @override
  Future<void> review(String id, {required bool approved, String? note}) => guard(() async {
        await _api.post('/leaves/$id/${approved ? 'approve' : 'reject'}', {'note': ?note});
        _changes.ping();
      });

  @override
  Future<void> cancel(String id) => guard(() async {
        await _api.delete('/leaves/$id');
        _changes.ping();
      });

  @override
  Future<Uint8List> attachment(String path) => guard(() async {
        final hit = _images[path];
        if (hit != null) return hit;
        final data = await _api.bytes(path);
        if (_images.length >= _keepImages) _images.remove(_images.keys.first);
        return _images[path] = data;
      });
}
