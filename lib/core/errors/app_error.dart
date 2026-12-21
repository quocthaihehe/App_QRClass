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
  static const locationRequired = 'LOCATION_REQUIRED';
  static const checkinRevoked = 'CHECKIN_REVOKED';

  static const pairingInvalid = 'PAIRING_INVALID';

  /// Chỉ có ở phía app.
  static const networkOffline = 'NETWORK_OFFLINE';
  static const networkTimeout = 'NETWORK_TIMEOUT';
  static const locationOff = 'LOCATION_OFF';
  static const locationDenied = 'LOCATION_DENIED';
  static const locationDeniedForever = 'LOCATION_DENIED_FOREVER';
  static const locationTimeout = 'LOCATION_TIMEOUT';

  /// Lỗi vị trí phía máy, xử lý bằng cách mở cài đặt hoặc thử lại.
  static bool isLocation(String? code) =>
      code == locationOff ||
      code == locationDenied ||
      code == locationDeniedForever ||
      code == locationTimeout ||
      code == locationRequired;
  static const unknown = 'UNKNOWN';
}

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
    case ErrorCodes.locationOff:
      return const ErrorInfo(
        title: 'Chưa bật vị trí',
        message: 'Điểm danh cần ghi lại vị trí của bạn. Bật vị trí (GPS) rồi quét lại.',
        icon: Icons.location_off_outlined,
        action: 'Bật vị trí',
      );
    case ErrorCodes.locationDenied:
    case ErrorCodes.locationRequired:
      return const ErrorInfo(
        title: 'Cần quyền vị trí',
        message: 'QRClass chỉ lấy vị trí lúc bạn gửi điểm danh, để giảng viên biết bạn có ở trong lớp.',
        icon: Icons.location_disabled_outlined,
        action: 'Cho phép và quét lại',
      );
    case ErrorCodes.locationDeniedForever:
      return const ErrorInfo(
        title: 'Quyền vị trí đang bị chặn',
        message: 'Bạn đã chặn quyền vị trí của QRClass. Mở Cài đặt, chọn Quyền, Vị trí, rồi cho phép khi dùng ứng dụng.',
        icon: Icons.location_disabled_outlined,
        action: 'Mở cài đặt',
      );
    case ErrorCodes.locationTimeout:
      return const ErrorInfo(
        title: 'Chưa lấy được vị trí',
        message: 'GPS chưa bắt được tín hiệu. Đứng gần cửa sổ hoặc ra hành lang rồi quét lại.',
        icon: Icons.gps_not_fixed_rounded,
      );
    case ErrorCodes.checkinRevoked:
      return const ErrorInfo(
        title: 'Lượt điểm danh đã bị gỡ',
        message: 'Giảng viên đã gỡ lượt điểm danh của bạn ở buổi này. Nếu có nhầm lẫn, hãy báo trực tiếp giảng viên.',
        icon: Icons.person_remove_outlined,
        action: 'Đóng',
        retryable: false,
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
