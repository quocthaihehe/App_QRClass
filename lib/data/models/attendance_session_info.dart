enum AttendanceSessionStatus {
  notOpen,
  open,
  closed;

  static AttendanceSessionStatus fromApi(String? value) {
    switch (value) {
      case 'open':
        return AttendanceSessionStatus.open;
      case 'closed':
        return AttendanceSessionStatus.closed;
      default:
        return AttendanceSessionStatus.notOpen;
    }
  }

  String get label {
    switch (this) {
      case AttendanceSessionStatus.notOpen:
        return 'Chưa mở';
      case AttendanceSessionStatus.open:
        return 'Đang điểm danh';
      case AttendanceSessionStatus.closed:
        return 'Đã đóng';
    }
  }
}

class QrPayload {
  const QrPayload({
    required this.token,
    required this.slot,
    required this.issuedAt,
    required this.expiresAt,
    required this.secondsLeft,
    required this.rotated,
    required this.serverTime,
  });

  final String token;
  final int slot;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final int secondsLeft;
  final bool rotated;
  final DateTime serverTime;

  factory QrPayload.fromJson(Map<String, dynamic> j) => QrPayload(
        token: j['token'] as String,
        slot: (j['slot'] as num).toInt(),
        issuedAt: DateTime.parse(j['issuedAt'] as String),
        expiresAt: DateTime.parse(j['expiresAt'] as String),
        secondsLeft: (j['secondsLeft'] as num).toInt(),
        rotated: (j['rotated'] as bool?) ?? false,
        serverTime: j['serverTime'] != null
            ? DateTime.parse(j['serverTime'] as String)
            : DateTime.now(),
      );
}

class AttendanceSessionInfo {
  const AttendanceSessionInfo({
    required this.sessionId,
    required this.status,
    this.openedAt,
    this.closedAt,
    required this.attendedCount,
    required this.rosterSize,
    required this.serverTime,
  });

  final String sessionId;
  final AttendanceSessionStatus status;
  final DateTime? openedAt;
  final DateTime? closedAt;
  final int attendedCount;
  final int rosterSize;
  final DateTime serverTime;

  factory AttendanceSessionInfo.fromJson(Map<String, dynamic> j) => AttendanceSessionInfo(
        sessionId: j['sessionId'] as String,
        status: AttendanceSessionStatus.fromApi(j['status'] as String?),
        openedAt: j['openedAt'] != null ? DateTime.parse(j['openedAt'] as String) : null,
        closedAt: j['closedAt'] != null ? DateTime.parse(j['closedAt'] as String) : null,
        attendedCount: (j['attendedCount'] as num?)?.toInt() ?? 0,
        rosterSize: (j['rosterSize'] as num?)?.toInt() ?? 0,
        serverTime: j['serverTime'] != null
            ? DateTime.parse(j['serverTime'] as String)
            : DateTime.now(),
      );
}
