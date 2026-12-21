import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/core/config/app_config.dart';
import 'package:qrclass/core/errors/app_error.dart';
import 'package:qrclass/core/location/location_service.dart';
import 'package:qrclass/core/network/api_client.dart';
import 'package:qrclass/core/network/network_status.dart';
import 'package:qrclass/core/network/token_store.dart';
import 'package:qrclass/data/api/api_repositories.dart';
import 'package:qrclass/data/api/realtime_client.dart';
import 'package:qrclass/data/models/app_user.dart';
import 'package:qrclass/data/models/attendance_record.dart';
import 'package:qrclass/data/models/class_session.dart';
import 'package:qrclass/data/models/qr_token.dart';
import 'package:qrclass/data/repositories/repositories.dart';

/// Giả lập server: trả JSON theo đường dẫn, ghi lại request đã nhận.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final (int, Object?) Function(RequestOptions o) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _OfflineNetwork extends NetworkStatus {
  _OfflineNetwork() : super.alwaysOnline();
  @override
  bool get isOnline => false;
}

const _student = {
  'id': 'sv1',
  'name': 'Nguyễn Quốc Thái',
  'email': 'sv@qrclass.app',
  'code': '2280601234',
  'role': 'student',
  'department': 'Khoa CNTT',
};

ApiClient _client(_FakeAdapter adapter, TokenStore tokens, {NetworkStatus? network}) {
  final client = ApiClient(
    baseUrl: 'http://server.test',
    tokens: tokens,
    network: network ?? NetworkStatus.alwaysOnline(),
  );
  client.dio.httpClientAdapter = adapter;
  return client;
}

void main() {
  group('Bảng mã lỗi', () {
    test('mọi mã server trả về đều có câu báo riêng', () {
      const codes = [
        ErrorCodes.qrExpired,
        ErrorCodes.qrInvalid,
        ErrorCodes.sessionNotOpen,
        ErrorCodes.sessionEnded,
        ErrorCodes.sessionNotFound,
        ErrorCodes.notEnrolled,
        ErrorCodes.alreadyCheckedIn,
        ErrorCodes.deviceMismatch,
        ErrorCodes.deviceChangePending,
        ErrorCodes.networkOffline,
        ErrorCodes.networkTimeout,
        ErrorCodes.authRequired,
        ErrorCodes.authForbidden,
        ErrorCodes.pairingInvalid,
      ];
      final titles = codes.map((c) => describeError(c).title).toSet();
      expect(titles.length, codes.length, reason: 'mỗi mã một tiêu đề khác nhau');
      expect(titles, isNot(contains(describeError('CHUA_BIET').title)));
    });

    test('mã lạ thì dùng câu của server', () {
      expect(describeError('CHUA_BIET', fallbackMessage: 'abc').message, 'abc');
    });
  });

  group('Đổi lỗi Dio thành ApiException', () {
    RequestOptions ro() => RequestOptions(path: '/x');

    test('hết thời gian chờ', () {
      final e = mapDioError(DioException(requestOptions: ro(), type: DioExceptionType.receiveTimeout));
      expect(e.code, ErrorCodes.networkTimeout);
    });

    test('không kết nối được', () {
      final e = mapDioError(DioException(requestOptions: ro(), type: DioExceptionType.connectionError));
      expect(e.code, ErrorCodes.networkOffline);
    });

    test('đọc mã lỗi trong body', () {
      final e = mapDioError(DioException(
        requestOptions: ro(),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: ro(),
          statusCode: 410,
          data: {
            'error': {'code': 'QR_EXPIRED', 'message': 'Mã QR đã hết hạn.'}
          },
        ),
      ));
      expect(e.code, ErrorCodes.qrExpired);
      expect(e.statusCode, 410);
    });
  });

  group('ApiClient', () {
    test('gắn token và mã thiết bị vào mọi request', () async {
      final adapter = _FakeAdapter((_) => (200, {'ok': true}));
      final tokens = TokenStore.inMemory(deviceId: 'dev-1', token: 'jwt-abc');
      await _client(adapter, tokens).get('/health');
      final h = adapter.requests.single.headers;
      expect(h['Authorization'], 'Bearer jwt-abc');
      expect(h['X-Device-Id'], 'dev-1');
    });

    test('Connectivity báo mất mạng thì không gửi request', () async {
      final adapter = _FakeAdapter((_) => (200, {}));
      final client = _client(adapter, TokenStore.inMemory(), network: _OfflineNetwork());
      await expectLater(
        client.post('/checkins', {'token': 'x'}),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', ErrorCodes.networkOffline)),
      );
      expect(adapter.requests, isEmpty);
    });

    test('token hết hạn thì báo để đăng xuất', () async {
      var expired = 0;
      final adapter = _FakeAdapter((_) => (
            401,
            {
              'error': {'code': 'AUTH_REQUIRED', 'message': 'x'}
            }
          ));
      final client = ApiClient(
        baseUrl: 'http://server.test',
        tokens: TokenStore.inMemory(token: 'cu'),
        network: NetworkStatus.alwaysOnline(),
        onSessionExpired: () => expired++,
      )..dio.httpClientAdapter = adapter;
      await expectLater(client.get('/me'), throwsA(isA<ApiException>()));
      expect(expired, 1);
    });
  });

  group('Repository gọi API', () {
    test('đăng nhập gửi mã thiết bị và lưu phiên', () async {
      final adapter = _FakeAdapter((o) {
        expect(o.path, '/auth/login');
        expect((o.data as Map)['deviceId'], 'dev-9');
        return (200, {'accessToken': 'jwt', 'user': _student});
      });
      final tokens = TokenStore.inMemory(deviceId: 'dev-9');
      final repo = ApiAuthRepository(_client(adapter, tokens), tokens);
      final user = await repo.login('sv@qrclass.app', '123456');
      expect(user.id, 'sv1');
      expect(tokens.token, 'jwt');
      expect(repo.currentUser?.role, UserRole.student);
    });

    test('máy khác bị chặn trả AuthException với mã DEVICE_MISMATCH', () async {
      final adapter = _FakeAdapter((_) => (
            403,
            {
              'error': {'code': 'DEVICE_MISMATCH', 'message': 'Tài khoản đã gắn với máy khác.'}
            }
          ));
      final tokens = TokenStore.inMemory();
      final repo = ApiAuthRepository(_client(adapter, tokens), tokens);
      await expectLater(
        repo.login('sv@qrclass.app', '123456'),
        throwsA(isA<AuthException>().having((e) => e.code, 'code', ErrorCodes.deviceMismatch)),
      );
    });

    test('điểm danh trùng trả AttendanceException với mã ALREADY_CHECKED_IN', () async {
      final adapter = _FakeAdapter((o) {
        expect(o.path, '/checkins');
        expect((o.data as Map)['token'], startsWith('QRC2|'));
        return (
          409,
          {
            'error': {'code': 'ALREADY_CHECKED_IN', 'message': 'Bạn đã điểm danh buổi này rồi.'}
          }
        );
      });
      final tokens = TokenStore.inMemory(token: 'jwt', userJson: _student);
      final repo = ApiAttendanceRepository(
        _client(adapter, tokens),
        tokens,
        RealtimeClient(uri: Uri.parse('ws://server.test/ws'), tokens: tokens),
      );
      final session = ClassSession(
        id: 'MOB301-20261216-1230',
        courseCode: 'MOB301',
        courseName: 'Lập trình thiết bị di động',
        room: 'A2-05.03',
        lecturerId: 'gv1',
        lecturerName: 'Nguyễn Văn An',
        start: DateTime(2026, 12, 16, 12, 30),
        end: DateTime(2026, 12, 16, 15),
      );
      await expectLater(
        repo.checkIn(
          student: AppUser.fromJson(_student),
          session: session,
          token: 'QRC2|MOB301-20261216-1230|1|${'a' * 22}',
          location: LocationFix(lat: 10.8016, lng: 106.7147, accuracyM: 10, isMock: false, at: DateTime(2026)),
        ),
        throwsA(isA<AttendanceException>()
            .having((e) => e.code, 'code', ErrorCodes.alreadyCheckedIn)),
      );
    });
  });

  group('Mã QR và cấu hình', () {
    test('đọc id buổi và mã ghép', () {
      expect(QrFormat.sessionIdOf('QRC2|MOB301-20261216-1230|5|${'x' * 22}'),
          'MOB301-20261216-1230');
      expect(QrFormat.sessionIdOf('QRC1|A|1|b'), isNull);
      expect(QrFormat.pairingCodeOf('QRCP|482915'), '482915');
      expect(QrFormat.pairingCodeOf(' 482915 '), '482915');
      expect(QrFormat.pairingCodeOf('48291'), isNull);
    });

    test('mã mock hết hạn đúng cuối chu kỳ', () {
      final now = DateTime.fromMillisecondsSinceEpoch(1700000003000);
      final t = QrTokenService.ticket('MOB301-20261216-1230', now);
      expect(t.slotSeconds, QrTokenService.slotSeconds);
      expect(t.secondsLeft(now), lessThanOrEqualTo(QrTokenService.slotSeconds));
      expect(QrTokenService.validate(t.token, 'MOB301-20261216-1230', now), QrCheck.valid);
      expect(
        QrTokenService.validate(t.token, 'MOB301-20261216-1230', t.expiresAt.add(const Duration(seconds: 10))),
        QrCheck.expired,
      );
    });

    test('địa chỉ WebSocket suy ra từ API_BASE_URL', () {
      expect(const AppConfig(apiBaseUrl: 'http://192.168.1.10:3000').webSocketUri.toString(),
          'ws://192.168.1.10:3000/ws');
      expect(const AppConfig(apiBaseUrl: 'https://qr.example.com/').webSocketUri.toString(),
          'wss://qr.example.com/ws');
      expect(const AppConfig.mock().useMock, isTrue);
    });

    test('đọc lượt điểm danh sửa tay không có tọa độ', () {
      final r = AttendanceRecord.fromJson({
        'id': 'a',
        'sessionId': 's',
        'studentId': 'sv3',
        'studentName': 'Lê Hoàng Phúc',
        'courseCode': 'MOB301',
        'courseName': 'Lập trình thiết bị di động',
        'room': 'A2-05.03',
        'sessionStart': '2026-12-16T05:30:00.000Z',
        'checkedAt': '2026-12-16T05:40:00.000Z',
        'status': 'excused',
        'manual': true,
        'lat': null,
        'lng': null,
        'editedById': 'gv1',
        'editedByName': 'Nguyễn Văn An',
        'editedAt': '2026-12-16T05:41:00.000Z',
      });
      expect(r.status, AttendanceStatus.excused);
      expect(r.isEdited, isTrue);
      expect(r.lat, isNull);
    });
  });
}
