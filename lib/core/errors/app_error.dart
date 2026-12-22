import 'package:flutter/material.dart';

/// Bảng mã lỗi dùng chung với server (docs/api/error-codes.md).
/// Thêm mã mới thì sửa cả server/src/common/errors.ts và file markdown.
class ErrorCodes {
  ErrorCodes._();

  static const validationFailed = 'VALIDATION_FAILED';
  static const notFound = 'NOT_FOUND';
  static const serverError = 'SERVER_ERROR';

  static const authInvalidCredentials = 'AUTH_INVALID_CREDENTIALS';
  static const authRequired = 'AUTH_REQUIRED';
  static const authForbidden = 'AUTH_FORBIDDEN';
  static const authTooManyTries = 'AUTH_TOO_MANY_TRIES';

  static const deviceRequired = 'DEVICE_REQUIRED';
  static const deviceMismatch = 'DEVICE_MISMATCH';
  static const deviceChangePending = 'DEVICE_CHANGE_PENDING';
  static const deviceChangeNotFound = 'DEVICE_CHANGE_NOT_FOUND';

  static const sessionNotFound = 'SESSION_NOT_FOUND';
  static const sessionNotOpen = 'SESSION_NOT_OPEN';
  static const sessionEnded = 'SESSION_ENDED';
  static const notEnrolled = 'NOT_ENROLLED';

  static const qrInvalid = 'QR_INVALID';
  static const qrExpired = 'QR_EXPIRED';
  static const alreadyCheckedIn = 'ALREADY_CHECKED_IN';
  static const checkinExpired = 'CHECKIN_EXPIRED';
  static const markedAbsent = 'MARKED_ABSENT';

  static const faceNotRegistered = 'FACE_NOT_REGISTERED';
  static const faceMismatch = 'FACE_MISMATCH';
  static const faceTooManyTries = 'FACE_TOO_MANY_TRIES';
  static const faceChangeNotFound = 'FACE_CHANGE_NOT_FOUND';

  static const pairingInvalid = 'PAIRING_INVALID';

  static const leaveExists = 'LEAVE_EXISTS';
  static const leaveNotFound = 'LEAVE_NOT_FOUND';

  static const surpriseNotFound = 'SURPRISE_NOT_FOUND';
  static const surpriseExpired = 'SURPRISE_EXPIRED';

  /// Chỉ có ở phía app.
  static const networkOffline = 'NETWORK_OFFLINE';
  static const networkTimeout = 'NETWORK_TIMEOUT';
  static const faceCancelled = 'FACE_CANCELLED';
  static const unknown = 'UNKNOWN';
}

/// Lỗi chung của mọi repository, [code] theo bảng mã lỗi ở trên.
class RepositoryException implements Exception {
  const RepositoryException(this.message, {this.code = ErrorCodes.unknown});

  final String message;
  final String code;

  @override
  String toString() => message;
}

/// Câu báo khi tải danh sách hay lưu thay đổi bị lỗi, khác câu dành cho lúc đang điểm danh.
String describeLoadError(RepositoryException e) => switch (e.code) {
      ErrorCodes.networkOffline => 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.',
      ErrorCodes.networkTimeout => 'Máy chủ phản hồi chậm, hãy thử lại.',
      _ => e.message,
    };

/// Cách hiển thị một mã lỗi trên màn kết quả: tiêu đề, câu giải thích, việc nên làm.
class ErrorInfo {
  const ErrorInfo({
    required this.title,
    required this.message,
    required this.icon,
    this.action = 'Quét lại',
    this.retryable = true,
  });

  final String title;
  final String message;
  final IconData icon;

  /// Nhãn nút chính trên màn kết quả.
  final String action;

  /// Có nên cho quét lại ngay không.
  final bool retryable;
}

ErrorInfo describeError(String code, {String? fallbackMessage}) {
  switch (code) {
    case ErrorCodes.qrExpired:
      return const ErrorInfo(
        title: 'Mã đã hết hạn',
        message: 'Mã QR đổi theo chu kỳ. Hãy quét mã đang chiếu trên màn hình, không dùng ảnh chụp lại.',
        icon: Icons.timer_off_outlined,
      );
    case ErrorCodes.qrInvalid:
      return const ErrorInfo(
        title: 'Mã QR không hợp lệ',
        message: 'Đây không phải mã điểm danh QRClass, hoặc mã đã bị sửa.',
        icon: Icons.qr_code_2_rounded,
      );
    case ErrorCodes.sessionNotOpen:
      return const ErrorInfo(
        title: 'Chưa mở điểm danh',
        message: 'Giảng viên chưa mở hoặc đã đóng điểm danh cho buổi này.',
        icon: Icons.lock_clock_outlined,
        action: 'Thử lại',
      );
    case ErrorCodes.sessionEnded:
      return const ErrorInfo(
        title: 'Buổi học đã kết thúc',
        message: 'Không thể điểm danh sau giờ kết thúc. Nếu có lý do, hãy báo giảng viên sửa tay.',
        icon: Icons.event_busy_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.sessionNotFound:
      return const ErrorInfo(
        title: 'Không tìm thấy buổi học',
        message: 'Mã này thuộc một buổi học không có trong lịch.',
        icon: Icons.search_off_rounded,
      );
    case ErrorCodes.notEnrolled:
      return const ErrorInfo(
        title: 'Bạn không có tên trong lớp',
        message: 'Mã này thuộc một lớp khác. Kiểm tra lại lớp đang học.',
        icon: Icons.group_off_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.alreadyCheckedIn:
      return const ErrorInfo(
        title: 'Bạn đã điểm danh rồi',
        message: 'Lượt điểm danh của buổi này đã được ghi nhận trước đó.',
        icon: Icons.task_alt_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.markedAbsent:
      return const ErrorInfo(
        title: 'Bạn đã bị ghi vắng',
        message: 'Giảng viên đã ghi bạn vắng buổi này. Hãy gặp giảng viên nếu cần sửa.',
        icon: Icons.person_off_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.checkinExpired:
      return const ErrorInfo(
        title: 'Quá thời gian xác thực',
        message: 'Sau khi quét mã, bạn có 60 giây để xác thực khuôn mặt. Hãy quét lại mã đang chiếu.',
        icon: Icons.hourglass_disabled_rounded,
      );
    case ErrorCodes.faceCancelled:
      return const ErrorInfo(
        title: 'Chưa xác thực khuôn mặt',
        message: 'Lượt này chưa được ghi nhận vì chưa xong bước khuôn mặt.',
        icon: Icons.face_retouching_off_rounded,
      );
    case ErrorCodes.faceNotRegistered:
      return const ErrorInfo(
        title: 'Chưa đăng ký khuôn mặt',
        message: 'Vào Hồ sơ, chọn Khuôn mặt để đăng ký, rồi quét lại mã.',
        icon: Icons.face_retouching_natural_rounded,
      );
    case ErrorCodes.faceMismatch:
      return const ErrorInfo(
        title: 'Khuôn mặt không khớp',
        message: 'Đứng chỗ đủ sáng, bỏ khẩu trang và nhìn thẳng vào camera rồi thử lại.',
        icon: Icons.no_accounts_rounded,
      );
    case ErrorCodes.faceTooManyTries:
      return const ErrorInfo(
        title: 'Sai khuôn mặt quá nhiều lần',
        message: 'Hãy quét lại mã, hoặc nhờ giảng viên điểm danh tay.',
        icon: Icons.gpp_bad_outlined,
      );
    case ErrorCodes.deviceMismatch:
      return const ErrorInfo(
        title: 'Sai điện thoại',
        message: 'Tài khoản đã gắn với một điện thoại khác. Chỉ máy đã gắn mới điểm danh được.',
        icon: Icons.phonelink_lock_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.deviceChangePending:
      return const ErrorInfo(
        title: 'Đang chờ duyệt đổi máy',
        message: 'Giảng viên chưa duyệt yêu cầu đổi điện thoại của bạn.',
        icon: Icons.hourglass_top_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.networkOffline:
      return const ErrorInfo(
        title: 'Không có mạng',
        message: 'Điểm danh cần mạng để gửi ngay trong lúc mã còn hiệu lực. Bật WiFi hoặc 4G rồi quét lại.',
        icon: Icons.wifi_off_rounded,
      );
    case ErrorCodes.networkTimeout:
      return const ErrorInfo(
        title: 'Máy chủ phản hồi chậm',
        message: 'Đã thử lại nhưng chưa gửi được. Kiểm tra mạng rồi quét lại.',
        icon: Icons.cloud_off_rounded,
      );
    case ErrorCodes.authRequired:
      return const ErrorInfo(
        title: 'Phiên đăng nhập đã hết',
        message: 'Hãy đăng nhập lại để tiếp tục.',
        icon: Icons.login_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.authForbidden:
      return const ErrorInfo(
        title: 'Không có quyền',
        message: 'Tài khoản này không làm được thao tác đó.',
        icon: Icons.block_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.pairingInvalid:
      return const ErrorInfo(
        title: 'Mã ghép không đúng',
        message: 'Mã ghép sai, đã dùng hoặc đã hết hạn. Tải lại trang chiếu để lấy mã mới.',
        icon: Icons.cast_connected_rounded,
      );
    default:
      return ErrorInfo(
        title: 'Chưa điểm danh được',
        message: fallbackMessage ?? 'Có lỗi xảy ra, thử lại sau.',
        icon: Icons.error_outline_rounded,
      );
  }
}
