import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/Models/ApiResponse.dart';
import 'package:qrclass/Models/AttendanceModel.dart';
import 'package:qrclass/Models/QrTicketModel.dart';
import 'package:qrclass/Models/UserModel.dart';
import 'package:qrclass/Repository/AttendanceRepository.dart';
import 'package:qrclass/Repository/AuthRepository.dart';
import 'package:qrclass/Models/LeaveModel.dart';
import 'package:qrclass/Repository/LeaveRepository.dart';
import 'package:qrclass/Repository/ScheduleRepository.dart';
import 'package:qrclass/Services/Leave/LeaveService.dart';
import 'package:qrclass/Utils/ErrorCodes.dart';
import 'package:qrclass/Utils/ErrorInfo.dart';
import 'package:qrclass/Utils/Network/ApiClient.dart';
import 'package:qrclass/Utils/Network/NetworkStatus.dart';
import 'package:qrclass/Utils/Network/RealtimeClient.dart';
import 'package:qrclass/Utils/Network/ServerSettings.dart';
import 'package:qrclass/Utils/Network/TokenStore.dart';
import 'package:qrclass/Utils/Parameter.dart';
import 'package:qrclass/Utils/QrFormat.dart';

import 'support/mock_seed.dart';
import 'support/qr_token_service.dart';

/// Giả lập server: trả nội dung theo đường dẫn, ghi lại yêu cầu đã nhận
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final (int, Object?) Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = handler(options);
    final isHtml = body is String;
    return ResponseBody.fromString(
      isHtml ? body : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [isHtml ? 'text/html' : Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> good(Object? data) => {'status': true, 'message': '', 'code': '', 'data': data};

Map<String, dynamic> bad(String code, String message) =>
    {'status': false, 'message': message, 'code': code, 'data': null};

const student = {
  'id': 'sv1',
  'name': 'Nguyễn Quốc Thái',
  'email': 'sv@qrclass.app',
  'code': '2280601234',
  'role': 'student',
  'department': 'Khoa CNTT',
};

const session = {
  'id': 'MOB301-20261216-1230',
  'courseCode': 'MOB301',
  'courseName': 'Lập trình thiết bị di động',
  'room': 'A2-05.03',
  'lecturerId': 'gv1',
  'lecturerName': 'Nguyễn Văn An',
  'start': '2026-12-16T05:30:00.000Z',
  'end': '2026-12-16T08:00:00.000Z',
};

const record = {
  'id': 'att_1',
  'sessionId': 'MOB301-20261216-1230',
  'studentId': 'sv1',
  'studentName': 'Nguyễn Quốc Thái',
  'courseCode': 'MOB301',
  'courseName': 'Lập trình thiết bị di động',
  'room': 'A2-05.03',
  'sessionStart': '2026-12-16T05:30:00.000Z',
  'checkedAt': '2026-12-16T05:33:00.000Z',
  'status': 'present',
  'manual': false,
  'editedById': null,
  'editedByName': null,
  'editedAt': null,
};

ApiClient createClient(FakeAdapter adapter, {TokenStore? tokens, NetworkStatus? network}) {
  final client = ApiClient(
    tokens: tokens ?? TokenStore.inMemory(token: 'jwt'),
    network: network ?? NetworkStatus(),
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
        ErrorCodes.checkinExpired,
        ErrorCodes.faceNotRegistered,
        ErrorCodes.faceMismatch,
        ErrorCodes.faceTooManyTries,
        ErrorCodes.faceCancelled,
        ErrorCodes.deviceMismatch,
        ErrorCodes.deviceChangePending,
        ErrorCodes.networkOffline,
        ErrorCodes.networkTimeout,
        ErrorCodes.authRequired,
        ErrorCodes.authForbidden,
        ErrorCodes.pairingInvalid,
      ];
      final titles = codes.map((code) => describeError(code).title).toSet();
      expect(titles.length, codes.length, reason: 'mỗi mã một tiêu đề khác nhau');
      expect(titles, isNot(contains(describeError('CHUA_BIET').title)));
    });

    test('mã lạ thì dùng câu của server', () {
      expect(describeError('CHUA_BIET', message: 'abc').message, 'abc');
      expect(describeError('CHUA_BIET').message, 'Có lỗi xảy ra, thử lại sau.');
    });
  });

  // Các trường hợp thầy nêu ở buổi 6
  group('Khung status, message, data', () {
    Future<ApiResponse> call(int statusCode, Object? body) =>
        createClient(FakeAdapter((_) => (statusCode, body))).post('/x');

    test('status = true', () async {
      ApiResponse response = await call(200, good([1, 2]));
      expect(response.status, isTrue);
      expect(response.message, '');
      expect(response.data, [1, 2]);
    });

    test('status = true, có message', () async {
      ApiResponse response = await call(200, {'status': true, 'message': 'Đã lưu', 'data': null});
      expect(response.status, isTrue);
      expect(response.message, 'Đã lưu');
    });

    test('status = false, có message thì giữ câu của server', () async {
      ApiResponse response = await call(410, bad('QR_EXPIRED', 'Mã QR đã hết hạn.'));
      expect(response.status, isFalse);
      expect(response.message, 'Mã QR đã hết hạn.');
      expect(response.code, ErrorCodes.qrExpired);
    });

    test('status = false mà mã HTTP là 200 vẫn hiểu là lỗi', () async {
      ApiResponse response = await call(200, {'status': false, 'message': 'Hết chỗ'});
      expect(response.status, isFalse);
      expect(response.message, 'Hết chỗ');
    });

    test('status = false, không có message thì có câu mặc định', () async {
      expect((await call(200, {'status': false})).message, 'Có lỗi xảy ra');
      expect((await call(403, {'status': false})).message, 'Bạn không có quyền làm việc này');
      expect((await call(404, {'status': false})).message, 'Không tìm thấy dữ liệu');
      expect((await call(401, {'status': false})).message, 'Bạn cần đăng nhập lại');
    });

    test('402, 405, 500, trang HTML, nội dung trống đều không làm app văng', () async {
      for (final body in ['<html>500</html>', '', null, [], 5]) {
        for (final code in [200, 402, 405, 500, 502]) {
          ApiResponse response = await call(code, body);
          expect(response.status, isFalse);
          expect(response.message, isNot(''));
          expect(response.code, ErrorCodes.unknown);
        }
      }
    });

    test('danh sách mà data là null thì coi như trống', () async {
      final client = createClient(FakeAdapter((_) => (200, good(null))));
      final leaves = await LeaveRepository(client).getLeaves();
      expect(leaves.status, isTrue);
      expect(leaves.data, isEmpty);
      final day = DateTime(2026, 12, 16);
      expect((await ScheduleRepository(client).getSessions(day, day)).data, isEmpty);
    });

    test('một đối tượng mà data là null thì báo lỗi', () async {
      final client = createClient(FakeAdapter((_) => (200, good(null))));
      final response = await ScheduleRepository(client).getSession('x');
      expect(response.status, isFalse);
      expect(response.message, 'Có lỗi xảy ra');
    });
  });

  group('ApiClient', () {
    test('gắn token và mã thiết bị vào mọi yêu cầu', () async {
      final adapter = FakeAdapter((_) => (200, good(null)));
      final tokens = TokenStore.inMemory(deviceId: 'dev-1', token: 'jwt-abc');
      await createClient(adapter, tokens: tokens).get('/health');
      final headers = adapter.requests.single.headers;
      expect(headers['Authorization'], 'Bearer jwt-abc');
      expect(headers['X-Device-Id'], 'dev-1');
    });

    test('Connectivity báo mất mạng thì không gửi yêu cầu', () async {
      final adapter = FakeAdapter((_) => (200, good(null)));
      final network = NetworkStatus();
      network.isOnline = false;
      ApiResponse response = await createClient(adapter, network: network).post('/checkins');
      expect(response.status, isFalse);
      expect(response.code, ErrorCodes.networkOffline);
      expect(adapter.requests, isEmpty);
    });

    test('không tới được server: GET thử lại 2 lần, POST thì không', () async {
      final adapter = FakeAdapter((options) => throw DioException.connectionError(
            requestOptions: options,
            reason: 'mất mạng',
          ));
      final client = createClient(adapter);
      ApiResponse response = await client.get('/sessions');
      expect(response.code, ErrorCodes.networkOffline);
      expect(response.message, contains('Không kết nối được máy chủ'));
      expect(adapter.requests.length, 3);
      await client.post('/checkins');
      expect(adapter.requests.length, 4);
    });

    test('hết giờ chờ', () async {
      final adapter = FakeAdapter((options) => throw DioException.receiveTimeout(
            requestOptions: options,
            timeout: const Duration(seconds: 1),
          ));
      ApiResponse response = await createClient(adapter).post('/x');
      expect(response.code, ErrorCodes.networkTimeout);
    });

    test('hết phiên thì báo để đăng xuất, sai mật khẩu thì không', () async {
      var expired = 0;
      var code = 'AUTH_REQUIRED';
      final client = createClient(FakeAdapter((_) => (401, bad(code, 'x'))));
      client.onSessionExpired = () => expired++;
      await client.get('/me');
      expect(expired, 1);
      code = 'AUTH_INVALID_CREDENTIALS';
      await client.post('/auth/login');
      expect(expired, 1);
    });
  });

  group('Repository gọi API', () {
    test('đăng nhập gửi mã thiết bị và lưu phiên', () async {
      final adapter = FakeAdapter((options) {
        expect(options.path, '/auth/login');
        expect((options.data as Map)['deviceId'], 'dev-9');
        return (200, good({'accessToken': 'jwt', 'user': student}));
      });
      final tokens = TokenStore.inMemory(deviceId: 'dev-9');
      final repository = AuthRepository(createClient(adapter, tokens: tokens), tokens);
      final response = await repository.login('sv@qrclass.app', '123456');
      expect(response.data!.id, 'sv1');
      expect(tokens.token, 'jwt');
      expect(repository.currentUser!.role, UserRole.student);
      await repository.logout();
      expect(repository.currentUser, isNull);
    });

    test('máy khác bị chặn thì trả mã DEVICE_MISMATCH, không lưu phiên', () async {
      final tokens = TokenStore.inMemory();
      final client = createClient(
        FakeAdapter((_) => (403, bad('DEVICE_MISMATCH', 'Tài khoản đã gắn với máy khác.'))),
        tokens: tokens,
      );
      final response = await AuthRepository(client, tokens).login('sv@qrclass.app', '123456');
      expect(response.code, ErrorCodes.deviceMismatch);
      expect(tokens.token, isNull);
    });

    AttendanceRepository attendance(FakeAdapter adapter) {
      final tokens = TokenStore.inMemory(token: 'jwt');
      return AttendanceRepository(
        createClient(adapter, tokens: tokens),
        RealtimeClient(uri: Uri.parse('ws://server.test/ws'), tokens: tokens),
      );
    }

    final token = 'QRC2|MOB301-20261216-1230|1|${'a' * 22}';

    test('điểm danh gồm hai bước: gửi mã lấy lượt quét, rồi gửi khuôn mặt', () async {
      final adapter = FakeAdapter((options) {
        final data = options.data as Map;
        if (options.path == '/checkins/scan') {
          expect(data['token'], token);
          return (200, good({'ticket': 'ci_1', 'seconds': 60, 'session': session}));
        }
        expect(options.path, '/checkins');
        expect(data['ticket'], 'ci_1');
        expect(data['face'], [0.6, 0.8]);
        return (201, good(record));
      });
      final repository = attendance(adapter);
      final pass = (await repository.scan(token)).data!;
      expect(pass.session.id, session['id']);
      expect(pass.timeLeft(DateTime.now()).inSeconds, inInclusiveRange(55, 60));
      final result = await repository.checkIn(pass.ticket, [0.6, 0.8]);
      expect(result.data!.status, AttendanceStatus.present);
    });

    test('điểm danh trùng trả mã ALREADY_CHECKED_IN', () async {
      final adapter = FakeAdapter(
        (_) => (409, bad('ALREADY_CHECKED_IN', 'Bạn đã điểm danh buổi này rồi.')),
      );
      final response = await attendance(adapter).scan(token);
      expect(response.status, isFalse);
      expect(response.code, ErrorCodes.alreadyCheckedIn);
    });

    test('lịch được giữ 30 giây, hỏng mạng thì dùng lịch cũ, đăng xuất thì xóa', () async {
      var online = true;
      final adapter = FakeAdapter((options) {
        if (!online) {
          throw DioException.receiveTimeout(
            requestOptions: options,
            timeout: const Duration(seconds: 1),
          );
        }
        return (200, good([session]));
      });
      final repository = ScheduleRepository(createClient(adapter));
      final day = DateTime(2026, 12, 16);
      await repository.getSessions(day, day);
      await repository.getSessions(day, day);
      expect(adapter.requests.length, 1);

      repository.refresh();
      online = false;
      final old = await repository.getSessions(day, day);
      expect(adapter.requests.length, 4);
      expect(old.status, isTrue);
      expect(old.data!.single.id, session['id']);

      repository.clear();
      expect((await repository.getSessions(day, day)).status, isFalse);
    });
  });

  group('Đơn nghỉ', () {
    test('server bản cũ chưa trả thông tin in đơn thì vẫn đọc được danh sách', () async {
      final old = {
        'id': 'lv_1',
        'studentId': 'sv1',
        'studentName': 'A',
        'lecturerId': 'gv1',
        'sessionId': 'MOB301-20261230-0700',
        'courseName': 'Lập trình',
        'sessionStart': '2026-12-30T00:00:00.000Z',
        'reason': 'bị ốm nặng',
        'status': 'pending',
        'createdAt': '2026-12-29T00:00:00.000Z',
      };
      final client = createClient(FakeAdapter((_) => (200, good([old]))));
      LeaveModel leave = (await LeaveRepository(client).getLeaves()).data!.single;
      expect(leave.reason, 'bị ốm nặng');
      expect(leave.studentCode, '');
    });

    test('kiểm tra form trước khi gửi', () {
      final service = LeaveService(LeaveRepository(createClient(FakeAdapter((_) => (200, good(null))))));
      final selected = createSession(DateTime(2026, 12, 30, 7));
      expect(service.checkForm(null, 'bị ốm nặng'), 'Hãy chọn buổi học muốn xin nghỉ.');
      expect(service.checkForm(selected, ' ốm  '), 'Lý do cần ít nhất 5 ký tự.');
      expect(service.checkForm(selected, 'bị ốm nặng'), '');
    });
  });

  group('Mã QR và cấu hình', () {
    test('đọc id buổi và mã ghép', () {
      expect(QrFormat.sessionIdOf('QRC2|MOB301-20261216-1230|5|${'x' * 22}'), 'MOB301-20261216-1230');
      expect(QrFormat.sessionIdOf('QRC1|A|1|b'), isNull);
      expect(QrFormat.pairingCodeOf('QRCP|482915'), '482915');
      expect(QrFormat.pairingCodeOf(' 482915 '), '482915');
      expect(QrFormat.pairingCodeOf('48291'), isNull);
    });

    test('hạn của mã tính theo đồng hồ điện thoại, giờ server lệch cũng không sao', () {
      final ticket = QrTicketModel.fromJson({
        'token': 'QRC2|x|1|y',
        'slotSeconds': 20,
        'expiresAt': '2020-01-01T00:00:00.000Z',
        'validForMs': 12000,
      });
      expect(ticket.secondsLeft(DateTime.now()), 12);
    });

    test('mã hết hạn đúng cuối chu kỳ', () {
      final now = DateTime.fromMillisecondsSinceEpoch(1700000003000);
      final ticket = QrTokenService.ticket('MOB301-20261216-1230', now);
      expect(ticket.secondsLeft(now), lessThanOrEqualTo(QrTokenService.slotSeconds));
      expect(QrTokenService.validate(ticket.token, 'MOB301-20261216-1230', now), QrCheck.valid);
      final later = ticket.expiresAt.add(const Duration(seconds: 10));
      expect(QrTokenService.validate(ticket.token, 'MOB301-20261216-1230', later), QrCheck.expired);
    });

    test('địa chỉ WebSocket suy ra từ địa chỉ server', () {
      // Không truyền --dart-define thì nối server trên laptop
      expect(Parameter.baseUrl, 'http://10.0.2.2:3000');
      Parameter.baseUrl = 'http://192.168.1.10:3000';
      expect(Parameter.webSocketUri().toString(), 'ws://192.168.1.10:3000/ws');
      Parameter.baseUrl = 'https://qr.example.com/';
      expect(Parameter.webSocketUri().toString(), 'wss://qr.example.com/ws');
      Parameter.baseUrl = Parameter.emulatorUrl;
    });

    test('chuẩn hóa địa chỉ máy chủ người dùng nhập', () {
      expect(ServerSettings.normalize(' 192.168.1.10 '), 'http://192.168.1.10:3000');
      expect(ServerSettings.normalize('192.168.1.10:8080/'), 'http://192.168.1.10:8080');
      expect(ServerSettings.normalize('http://10.0.2.2:3000'), 'http://10.0.2.2:3000');
      expect(ServerSettings.normalize('https://qr.example.com'), 'https://qr.example.com');
      expect(ServerSettings.normalize(''), isNull);
      expect(ServerSettings.normalize('192.168 1.10'), isNull);
      expect(ServerSettings.normalize('ftp://a'), isNull);
    });
  });

  group('Model', () {
    test('đọc lượt điểm danh sửa tay', () {
      final edited = AttendanceModel.fromJson({
        ...record,
        'status': 'excused',
        'manual': true,
        'editedByName': 'Nguyễn Văn An',
        'editedAt': '2026-12-16T05:41:00.000Z',
      });
      expect(edited.status, AttendanceStatus.excused);
      expect(edited.isEdited, isTrue);
      expect(AttendanceModel.fromJson(record).isEdited, isFalse);
    });

    test('chữ viết tắt và tên gọi', () {
      final user = UserModel.fromJson(student);
      expect(user.initials, 'QT');
      expect(user.firstName, 'Thái');
      user.name = 'An';
      expect(user.initials, 'A');
      user.name = '';
      expect(user.initials, '?');
    });
  });
}
