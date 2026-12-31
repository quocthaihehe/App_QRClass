import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/Models/ApiResponse.dart';
import 'package:qrclass/Models/AttendanceModel.dart';
import 'package:qrclass/Models/ScheduleModel.dart';
import 'package:qrclass/Models/SessionCountModel.dart';
import 'package:qrclass/Models/SessionModel.dart';
import 'package:qrclass/Models/SurpriseCheckModel.dart';
import 'package:qrclass/Repository/AttendanceRepository.dart';
import 'package:qrclass/Repository/ScheduleRepository.dart';
import 'package:qrclass/Services/Common/LoadService.dart';
import 'package:qrclass/Services/Home/HomeService.dart';
import 'package:qrclass/Services/Schedule/HistoryService.dart';
import 'package:qrclass/Services/Schedule/ScheduleService.dart';
import 'package:qrclass/Utils/Changes.dart';
import 'package:qrclass/Utils/ErrorCodes.dart';
import 'package:qrclass/Utils/Format.dart';
import 'package:qrclass/Utils/Network/RealtimeClient.dart';
import 'package:qrclass/Utils/Network/TokenStore.dart';

import 'support/mock_seed.dart';

ApiResponse<T> offline<T>() =>
    ApiResponse(status: false, code: ErrorCodes.networkOffline, message: 'Không có mạng');

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

class CounterService extends LoadService {
  int calls = 0;
  int value = 0;
  Completer<void>? gate;
  String error = '';

  @override
  Future<void> fetch() async {
    calls++;
    await gate?.future;
    if (error != '') return loadFail(error);
    value++;
    loadSuccess();
  }
}

class FakeSchedule implements ScheduleRepository {
  bool isOffline = false;

  /// Chặn câu trả lời của ngày này cho tới khi được thả
  final Map<DateTime, Completer<void>> slow = {};

  @override
  final Changes changes = Changes();

  @override
  Future<ApiResponse<List<SessionModel>>> getSessions(DateTime from, DateTime to) async {
    if (isOffline) return offline();
    DateTime first = from.add(const Duration(hours: 7));
    return ApiResponse(
      status: true,
      data: [createSession(first), createSession(first.add(const Duration(days: 2)))],
    );
  }

  @override
  Future<ApiResponse<List<SessionModel>>> getSessionsOn(DateTime day) async {
    await slow[dateOnly(day)]?.future;
    if (isOffline) return offline();
    return ApiResponse(
      status: true,
      data: [createSession(dateOnly(day).add(const Duration(hours: 7)))],
    );
  }

  @override
  Future<ApiResponse<SessionModel>> getOngoing(DateTime now) async {
    if (isOffline) return offline();
    return ApiResponse(status: true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAttendance implements AttendanceRepository {
  bool isOffline = false;
  int requests = 0;
  List<AttendanceModel> records = [];

  @override
  final Changes changes = Changes();

  @override
  Future<ApiResponse<List<AttendanceModel>>> getMyAttendance() async {
    requests++;
    if (isOffline) return offline();
    return ApiResponse(status: true, data: records);
  }

  @override
  Future<ApiResponse<Map<String, SessionCountModel>>> getCounts(List<String> ids) async {
    requests++;
    if (isOffline) return offline();
    return ApiResponse(status: true, data: {for (final id in ids) id: SessionCountModel()});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Server WebSocket thật trên máy, đủ để thử việc nối, mất và nối lại
class _Server {
  _Server(this._http);

  final HttpServer _http;
  final List<WebSocket> sockets = [];
  final List<String> events = [];

  Uri get uri => Uri.parse('ws://127.0.0.1:${_http.port}/ws');

  static Future<_Server> start([int port = 0]) async {
    final server = _Server(await HttpServer.bind('127.0.0.1', port));
    server._http.listen((req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      server.sockets.add(ws);
      ws.listen((raw) {
        final event = (jsonDecode(raw as String) as Map)['event'] as String;
        server.events.add(event);
        if (event == 'auth') ws.add('{"event":"auth.ok","data":{"userId":"sv1"}}');
      });
    });
    return server;
  }

  void push(String topic) => sockets.last.add(jsonEncode({
        'event': 'changed',
        'data': {'topic': topic},
      }));

  Future<void> stop() async {
    for (final s in sockets) {
      await s.close();
    }
    await _http.close(force: true);
  }
}

Future<void> waitFor(bool Function() ok) async {
  for (var i = 0; i < 400 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(ok(), isTrue);
}

void main() {
  group('Tải dữ liệu', () {
    test('lỗi lần đầu thì báo lỗi, không coi là trống; lỗi lần sau thì giữ dữ liệu cũ', () async {
      final service = CounterService()..error = 'mất mạng';
      await service.load();
      expect(service.hasData, isFalse);
      expect(service.loading, isFalse);
      expect(service.loadError, 'mất mạng');

      service.error = '';
      await service.load();
      expect(service.hasData, isTrue);
      expect(service.loadError, '');

      service.error = 'mất mạng';
      await service.load();
      expect(service.hasData, isTrue);
      expect(service.value, 1);
      expect(service.loadError, 'mất mạng');
    });

    test('nhiều lệnh tải dồn dập chỉ thành hai lần gọi server', () async {
      final service = CounterService()..gate = Completer<void>();
      final all = [for (var i = 0; i < 20; i++) service.load()];
      service.gate!.complete();
      await Future.wait(all);
      expect(service.calls, 2);
      await service.load();
      expect(service.calls, 3);
    });

    test('đóng màn hình trong lúc đang tải thì không báo lỗi', () async {
      final service = CounterService()..gate = Completer<void>();
      final loading = service.load();
      service.dispose();
      service.gate!.complete();
      await loading;
      expect(service.disposed, isTrue);
    });
  });

  group('Trang chủ', () {
    HomeService createHome(FakeSchedule schedule, FakeAttendance attendance) => HomeService(
          user: MockSeed.student,
          scheduleRepository: schedule,
          attendanceRepository: attendance,
        );

    test('mất mạng thì báo lỗi, có mạng lại thì hiện lịch', () async {
      final schedule = FakeSchedule()..isOffline = true;
      final attendance = FakeAttendance()..isOffline = true;
      final home = createHome(schedule, attendance);
      await settle();
      expect(home.hasData, isFalse);
      expect(home.loadError, 'Không có mạng');

      schedule.isOffline = attendance.isOffline = false;
      await home.load();
      expect(home.hasData, isTrue);
      expect(home.sessions.length, 1);
      home.dispose();
    });

    test('đổi ngày nhanh: câu trả lời đến muộn của ngày cũ bị bỏ', () async {
      final schedule = FakeSchedule();
      final home = createHome(schedule, FakeAttendance());
      await settle();
      final tomorrow = addDays(DateTime.now(), 1);
      schedule.slow[dateOnly(tomorrow)] = Completer<void>();
      home.selectDay(tomorrow);
      expect(home.sessions, isEmpty);
      home.selectDay(addDays(tomorrow, 1));
      schedule.slow[dateOnly(tomorrow)]!.complete();
      await settle();
      expect(home.hasData, isTrue);
      expect(sameDay(home.sessions.first.start, addDays(tomorrow, 1)), isTrue);
      home.dispose();
    });
  });

  group('Lịch tuần và lịch sử', () {
    final monday = mondayOf(DateTime.now());

    test('cả tuần chỉ tốn một lần hỏi số liệu điểm danh', () async {
      final attendance = FakeAttendance();
      final service = ScheduleService(FakeSchedule(), attendance);
      ApiResponse<ScheduleModel> response = await service.getWeek(MockSeed.lecturer, monday);
      expect(response.data!.sessions.length, 2);
      expect(response.data!.counts.length, 2);
      expect(attendance.requests, 1);
    });

    test('một trong hai API lỗi thì báo lỗi, không hiện tuần trống', () async {
      final attendance = FakeAttendance()..isOffline = true;
      final service = ScheduleService(FakeSchedule(), attendance);
      final student = await service.getWeek(MockSeed.student, monday);
      final lecturer = await service.getWeek(MockSeed.lecturer, monday);
      expect(student.status, isFalse);
      expect(student.message, 'Không có mạng');
      expect(lecturer.status, isFalse);
    });

    test('đếm số buổi, bỏ qua buổi mẫu', () {
      AttendanceModel record(AttendanceStatus status, {bool isDemo = false}) {
        AttendanceModel result = AttendanceModel();
        result.status = status;
        result.isDemo = isDemo;
        return result;
      }

      final service = HistoryService(FakeAttendance());
      final records = [
        record(AttendanceStatus.late),
        record(AttendanceStatus.late, isDemo: true),
        record(AttendanceStatus.absent),
      ];
      expect(service.count(records, AttendanceStatus.late), 1);
      expect(service.count(records, AttendanceStatus.present), 0);
    });
  });

  group('Kết nối trực tiếp', () {
    test('chỉ nối khi đã đăng nhập và app đang mở; nhận lời báo đổi dữ liệu', () async {
      final server = await _Server.start();
      final rt = RealtimeClient(uri: server.uri, tokens: TokenStore.inMemory(token: 'jwt'));
      final topics = <String>[];
      rt.changed.listen(topics.add);
      await settle();
      expect(server.sockets, isEmpty);

      rt.setSignedIn(true);
      await waitFor(() => rt.online.value);
      server.push('surprise');
      await waitFor(() => topics.isNotEmpty);
      expect(topics, ['surprise']);

      rt.setForeground(false);
      expect(rt.online.value, isFalse);
      rt.setForeground(true);
      await waitFor(() => rt.online.value);
      // Nối lại thì đồng bộ toàn bộ, vì lúc nằm nền có thể đã lỡ thay đổi
      await waitFor(() => topics.length == 2);
      expect(topics.last, RealtimeClient.syncTopic);
      rt.dispose();
      await server.stop();
    });

    test('server khởi động lại thì tự nối lại và đăng ký lại buổi đang xem', () async {
      final server = await _Server.start();
      final port = server.uri.port;
      final rt = RealtimeClient(uri: server.uri, tokens: TokenStore.inMemory(token: 'jwt'))
        ..setSignedIn(true);
      final sub = rt.watch('MOB301-20261222-0700').listen((_) {});
      await waitFor(() => server.events.contains('watch'));
      expect(server.events.take(2).toList(), ['auth', 'watch']);
      await server.stop();
      await waitFor(() => !rt.online.value);

      final again = await _Server.start(port);
      await waitFor(() => rt.online.value && again.events.contains('watch'));
      await sub.cancel();
      rt.dispose();
      await again.stop();
    });
  });

  group('Điểm danh bất ngờ', () {
    Map<String, dynamic> json(int remainingMs, DateTime created) => {
          'id': 'sp_1',
          'sessionId': 'MOB301-20261222-0700',
          'courseCode': 'MOB301',
          'courseName': 'Lập trình thiết bị di động',
          'room': 'A2-05.03',
          'lecturerId': 'gv1',
          'lecturerName': 'Nguyễn Văn An',
          'createdAt': created.toUtc().toIso8601String(),
          'durationSeconds': 60,
          'remainingMs': remainingMs,
          'responses': <Object>[],
        };

    test('đếm ngược đúng dù giờ điện thoại lệch server 10 phút', () {
      final now = DateTime.now();
      for (final skew in [const Duration(minutes: 10), const Duration(minutes: -10)]) {
        final check = SurpriseCheckModel.fromJson(json(42000, now.add(skew)));
        expect(check.isActive(now), isTrue);
        expect(check.secondsLeft(DateTime.now()), 42);
        expect(check.durationSeconds, 60);
        final ended = SurpriseCheckModel.fromJson(json(0, now.add(skew)));
        expect(ended.isActive(DateTime.now()), isFalse);
        expect(ended.secondsLeft(DateTime.now()), 0);
      }
    });
  });
}
