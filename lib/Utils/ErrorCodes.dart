/// Mã lỗi server trả trong trường code, bảng đầy đủ ở docs/api/error-codes.md
class ErrorCodes {
  static const String validationFailed = 'VALIDATION_FAILED';
  static const String notFound = 'NOT_FOUND';
  static const String serverError = 'SERVER_ERROR';

  static const String authInvalidCredentials = 'AUTH_INVALID_CREDENTIALS';
  static const String authRequired = 'AUTH_REQUIRED';
  static const String authForbidden = 'AUTH_FORBIDDEN';
  static const String authTooManyTries = 'AUTH_TOO_MANY_TRIES';

  static const String deviceRequired = 'DEVICE_REQUIRED';
  static const String deviceMismatch = 'DEVICE_MISMATCH';
  static const String deviceChangePending = 'DEVICE_CHANGE_PENDING';
  static const String deviceChangeNotFound = 'DEVICE_CHANGE_NOT_FOUND';

  static const String sessionNotFound = 'SESSION_NOT_FOUND';
  static const String sessionNotOpen = 'SESSION_NOT_OPEN';
  static const String sessionEnded = 'SESSION_ENDED';
  static const String notEnrolled = 'NOT_ENROLLED';

  static const String qrInvalid = 'QR_INVALID';
  static const String qrExpired = 'QR_EXPIRED';
  static const String alreadyCheckedIn = 'ALREADY_CHECKED_IN';
  static const String checkinExpired = 'CHECKIN_EXPIRED';
  static const String markedAbsent = 'MARKED_ABSENT';

  static const String faceNotRegistered = 'FACE_NOT_REGISTERED';
  static const String faceMismatch = 'FACE_MISMATCH';
  static const String faceTooManyTries = 'FACE_TOO_MANY_TRIES';
  static const String faceChangeNotFound = 'FACE_CHANGE_NOT_FOUND';

  static const String pairingInvalid = 'PAIRING_INVALID';

  static const String leaveExists = 'LEAVE_EXISTS';
  static const String leaveNotFound = 'LEAVE_NOT_FOUND';

  static const String surpriseNotFound = 'SURPRISE_NOT_FOUND';
  static const String surpriseExpired = 'SURPRISE_EXPIRED';

  static const String networkOffline = 'NETWORK_OFFLINE';
  static const String networkTimeout = 'NETWORK_TIMEOUT';
  static const String faceCancelled = 'FACE_CANCELLED';
  static const String unknown = 'UNKNOWN';
}
