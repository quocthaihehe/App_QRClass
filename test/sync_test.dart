import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrclass/core/errors/app_error.dart';
import 'package:qrclass/core/network/token_store.dart';
import 'package:qrclass/core/utils/format.dart';
import 'package:qrclass/core/viewmodel/load_view_model.dart';
import 'package:qrclass/data/api/realtime_client.dart';
import 'support/mock_seed.dart';
import 'package:qrclass/data/models/app_user.dart';
import 'package:qrclass/data/models/attendance_record.dart';
import 'package:qrclass/data/models/class_session.dart';
import 'package:qrclass/data/models/surprise_check.dart';
import 'package:qrclass/data/repositories/repositories.dart';
import 'package:qrclass/features/history/viewmodel/history_viewmodel.dart';
import 'package:qrclass/features/home/viewmodel/home_viewmodel.dart';
import 'package:qrclass/features/schedule/viewmodel/schedule_viewmodel.dart';

const _offline = AttendanceException('x', code: ErrorCodes.networkOffline);

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

class _Counter extends LoadViewModel {
  int calls = 0;
  int value = 0;
  Completer<void>? gate;
  Object? error;

  @override
  Future<bool> fetch() async {
    calls++;
    await gate?.future;
    if (error != null) throw error!;
    value++;
    return true;
  }

  void restart() => startOver();
}

ClassSession _session(DateTime day, {String course = 'MOB301'}) => ClassSession(
      id: '$course-${dayKey(day)}-0700',
      courseCode: course,
      courseName: 'Lập trình thiết bị di động',
      room: 'A2-05.03',
      lecturerId: 'gv1',
      lecturerName: 'Nguyễn Văn An',
      start: DateTime(day.year, day.month, day.day, 7),
      end: DateTime(day.year, day.month, day.day, 9, 30),
    );

class _Schedule implements ScheduleRepository {
  bool offline = false;

  /// Chặn câu trả lời của tuần bắt đầu bằng ngày này cho tới khi được thả.
  final Map<DateTime, Completer<void>> slow = {};

  @override
  final Listenable changes = ValueNotifier<int>(0);

  @override
  Future<List<ClassSession>> sessionsBetween(DateTime from, DateTime to, AppUser user) async {
    await slow[from]?.future;
    if (offline) throw _offline;
    return [_session(from), _session(addDays(from, 2))];
  }

  @override
  Future<List<ClassSession>> sessionsOn(DateTime day, AppUser user) async {
    if (offline) throw _offline;
    return [_session(day)];
  }

  @override
  Future<ClassSession?> ongoing(AppUser user, DateTime now) async => null;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Attendance implements AttendanceRepository {
  bool offline = false;
  int requests = 0;
  List<AttendanceRecord> records = [];

  @override
  final Listenable changes = ValueNotifier<int>(0);

  @override
  Future<List<AttendanceRecord>> forStudent(String studentId) async {
    requests++;
    if (offline) throw _offline;
    return records;
  }

  @override
  Future<Map<String, SessionCount>> counts(List<String> ids) async {
    requests++;
    return {for (final id in ids) id: (attended: 1, roster: 12)};
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Server WebSocket thật trên máy, đủ để thử việc nối, mất và nối lại.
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
      final vm = _Counter()..error = _offline;
      await vm.load();
      expect(vm.hasData, isFalse);
      expect(vm.loading, isFalse);
      expect(vm.loadError, contains('Không kết nối được máy chủ'));

      vm.error = null;
      await vm.load();
      expect(vm.hasData, isTrue);
      expect(vm.loadError, isNull);

      vm.error = _offline;
      await vm.load();
      expect(vm.hasData, isTrue);
      expect(vm.value, 1);
      expect(vm.loadError, isNotNull);
    });

    test('nhiều lệnh tải dồn dập chỉ thành hai lần gọi server', () async {
      final vm = _Counter()..gate = Completer<void>();
      final all = [for (var i = 0; i < 20; i++) vm.load()];
      vm.gate!.complete();
      await Future.wait(all);
      expect(vm.calls, 2);
    });

    test('đóng màn hình trong lúc đang tải thì không báo lỗi', () async {
      final vm = _Counter()..gate = Completer<void>();
      final loading = vm.load();
      vm.dispose();
      vm.gate!.complete();
      await loading;
      expect(vm.disposed, isTrue);
    });
  });

  group('Màn hình khi mất mạng', () {
    test('trang chủ và lịch sử không nói "không có gì" khi thật ra chưa tải được', () async {
      final schedule = _Schedule()..offline = true;
      final attendance = _Attendance()..offline = true;
      final home = HomeViewModel(user: MockSeed.student, schedule: schedule, attendance: attendance);
      final history = HistoryViewModel(user: MockSeed.student, attendance: attendance);
      await settle();
      expect(home.hasData, isFalse);
      expect(home.loadError, isNotNull);
      expect(history.hasData, isFalse);

      schedule.offline = attendance.offline = false;
      await home.load();
      await history.load();
      expect(home.hasData, isTrue);
      expect(home.sessions.length, 1);
      expect(history.hasData, isTrue);
      home.dispose();
      history.dispose();
    });
  });

  group('Lịch tuần', () {
    test('cả tuần chỉ tốn một lần hỏi số liệu điểm danh', () async {
      final attendance = _Attendance();
      final vm = ScheduleViewModel(user: MockSeed.lecturer, schedule: _Schedule(), attendance: attendance);
      await settle();
      expect(vm.days.length, 2);
      expect(vm.counts.length, 2);
      expect(attendance.requests, 1);
      vm.dispose();
    });

    test('chuyển tuần nhanh: câu trả lời đến muộn của tuần cũ bị bỏ', () async {
      final schedule = _Schedule();
      final vm = ScheduleViewModel(user: MockSeed.student, schedule: schedule, attendance: _Attendance());
      await settle();
      final next = addDays(vm.weekStart, 7);
      schedule.slow[next] = Completer<void>();
      vm.shiftWeek(1);
      expect(vm.days, isEmpty);
      vm.shiftWeek(1);
      schedule.slow[next]!.complete();
      await settle();
      expect(vm.hasData, isTrue);
      expect(vm.days.first.key, addDays(next, 7));
      vm.dispose();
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
      // Nối lại thì đồng bộ toàn bộ, vì lúc nằm nền có thể đã lỡ thay đổi.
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
        final c = SurpriseCheck.fromServer(json(42000, now.add(skew)));
        expect(c.isActive(now), isTrue);
        expect(c.secondsLeft(DateTime.now()), 42);
        expect(c.durationSeconds, 60);
        expect(SurpriseCheck.fromServer(json(0, now.add(skew))).isActive(DateTime.now()), isFalse);
      }
    });
  });
}
