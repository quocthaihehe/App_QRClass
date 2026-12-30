import 'package:flutter/material.dart';

import 'ErrorCodes.dart';

class ErrorInfo {
  ErrorInfo({
    required this.title,
    required this.message,
    required this.icon,
    this.action = 'Quét lại',
    this.retryable = true,
  });

  String title;
  String message;
  IconData icon;

  String action;

  bool retryable;
}

/// Câu báo cho màn quét mã. Mã lạ thì dùng [message] của server
ErrorInfo describeError(String code, {String message = ''}) {
  if (message == '') {
    message = 'Có lỗi xảy ra, thử lại sau.';
  }
  switch (code) {
    case ErrorCodes.qrExpired:
      return ErrorInfo(
        title: 'Mã đã hết hạn',
        message: 'Mã QR đổi theo chu kỳ. Hãy quét mã đang chiếu trên màn hình, không dùng ảnh chụp lại.',
        icon: Icons.timer_off_outlined,
      );
    case ErrorCodes.qrInvalid:
      return ErrorInfo(
        title: 'Mã QR không hợp lệ',
        message: 'Đây không phải mã điểm danh QRClass, hoặc mã đã bị sửa.',
        icon: Icons.qr_code_2_rounded,
      );
    case ErrorCodes.sessionNotOpen:
      return ErrorInfo(
        title: 'Chưa mở điểm danh',
        message: 'Giảng viên chưa mở hoặc đã đóng điểm danh cho buổi này.',
        icon: Icons.lock_clock_outlined,
        action: 'Thử lại',
      );
    case ErrorCodes.sessionEnded:
      return ErrorInfo(
        title: 'Buổi học đã kết thúc',
        message: 'Không thể điểm danh sau giờ kết thúc. Nếu có lý do, hãy báo giảng viên sửa tay.',
        icon: Icons.event_busy_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.sessionNotFound:
      return ErrorInfo(
        title: 'Không tìm thấy buổi học',
        message: 'Mã này thuộc một buổi học không có trong lịch.',
        icon: Icons.search_off_rounded,
      );
    case ErrorCodes.notEnrolled:
      return ErrorInfo(
        title: 'Bạn không có tên trong lớp',
        message: 'Mã này thuộc một lớp khác. Kiểm tra lại lớp đang học.',
        icon: Icons.group_off_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.alreadyCheckedIn:
      return ErrorInfo(
        title: 'Bạn đã điểm danh rồi',
        message: 'Lượt điểm danh của buổi này đã được ghi nhận trước đó.',
        icon: Icons.task_alt_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.markedAbsent:
      return ErrorInfo(
        title: 'Bạn đã bị ghi vắng',
        message: 'Giảng viên đã ghi bạn vắng buổi này. Hãy gặp giảng viên nếu cần sửa.',
        icon: Icons.person_off_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.checkinExpired:
      return ErrorInfo(
        title: 'Quá thời gian xác thực',
        message: 'Sau khi quét mã, bạn có 60 giây để xác thực khuôn mặt. Hãy quét lại mã đang chiếu.',
        icon: Icons.hourglass_disabled_rounded,
      );
    case ErrorCodes.faceCancelled:
      return ErrorInfo(
        title: 'Chưa xác thực khuôn mặt',
        message: 'Lượt này chưa được ghi nhận vì chưa xong bước khuôn mặt.',
        icon: Icons.face_retouching_off_rounded,
      );
    case ErrorCodes.faceNotRegistered:
      return ErrorInfo(
        title: 'Chưa đăng ký khuôn mặt',
        message: 'Vào Hồ sơ, chọn Khuôn mặt để đăng ký, rồi quét lại mã.',
        icon: Icons.face_retouching_natural_rounded,
      );
    case ErrorCodes.faceMismatch:
      return ErrorInfo(
        title: 'Khuôn mặt không khớp',
        message: 'Đứng chỗ đủ sáng, bỏ khẩu trang và nhìn thẳng vào camera rồi thử lại.',
        icon: Icons.no_accounts_rounded,
      );
    case ErrorCodes.faceTooManyTries:
      return ErrorInfo(
        title: 'Sai khuôn mặt quá nhiều lần',
        message: 'Hãy quét lại mã, hoặc nhờ giảng viên điểm danh tay.',
        icon: Icons.gpp_bad_outlined,
      );
    case ErrorCodes.deviceMismatch:
      return ErrorInfo(
        title: 'Sai điện thoại',
        message: 'Tài khoản đã gắn với một điện thoại khác. Chỉ máy đã gắn mới điểm danh được.',
        icon: Icons.phonelink_lock_outlined,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.deviceChangePending:
      return ErrorInfo(
        title: 'Đang chờ duyệt đổi máy',
        message: 'Giảng viên chưa duyệt yêu cầu đổi điện thoại của bạn.',
        icon: Icons.hourglass_top_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.networkOffline:
      return ErrorInfo(
        title: 'Không có mạng',
        message: 'Điểm danh cần mạng để gửi ngay trong lúc mã còn hiệu lực. Bật WiFi hoặc 4G rồi quét lại.',
        icon: Icons.wifi_off_rounded,
      );
    case ErrorCodes.networkTimeout:
      return ErrorInfo(
        title: 'Máy chủ phản hồi chậm',
        message: 'Đã thử lại nhưng chưa gửi được. Kiểm tra mạng rồi quét lại.',
        icon: Icons.cloud_off_rounded,
      );
    case ErrorCodes.authRequired:
      return ErrorInfo(
        title: 'Phiên đăng nhập đã hết',
        message: 'Hãy đăng nhập lại để tiếp tục.',
        icon: Icons.login_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.authForbidden:
      return ErrorInfo(
        title: 'Không có quyền',
        message: 'Tài khoản này không làm được thao tác đó.',
        icon: Icons.block_rounded,
        action: 'Đóng',
        retryable: false,
      );
    case ErrorCodes.pairingInvalid:
      return ErrorInfo(
        title: 'Mã ghép không đúng',
        message: 'Mã ghép sai, đã dùng hoặc đã hết hạn. Tải lại trang chiếu để lấy mã mới.',
        icon: Icons.cast_connected_rounded,
      );
    default:
      return ErrorInfo(
        title: 'Chưa điểm danh được',
        message: message,
        icon: Icons.error_outline_rounded,
      );
  }
}
