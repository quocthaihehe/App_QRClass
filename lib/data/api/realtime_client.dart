import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/network/token_store.dart';
import '../models/attendance_record.dart';

/// Kết nối WebSocket tới /ws của server.
///
/// Giữ kết nối khi đã đăng nhập và app đang mở, để nhận bảng điểm danh trực tiếp và lời báo
/// "dữ liệu vừa đổi". Tự nối lại khi mất kết nối, kể cả khi đường truyền chết mà hệ điều hành
/// không báo: cứ 15 giây gửi "ping", quá lâu không nhận được gì thì nối lại.
class RealtimeClient {
  RealtimeClient({
    required this.uri,
    required this.tokens,
    WebSocketChannel Function(Uri uri)? connect,
  }) : _connect = connect ?? WebSocketChannel.connect;

  final Uri uri;
  final TokenStore tokens;
  final WebSocketChannel Function(Uri uri) _connect;

  /// Phát trong [changed] sau khi nối lại: lúc mất kết nối có thể đã lỡ nhiều thay đổi.
  static const syncTopic = 'sync';

  static const _pingEvery = Duration(seconds: 15);
  static const _deadAfter = Duration(seconds: 35);

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retryTimer;
  Timer? _pingTimer;
  DateTime _lastSeen = DateTime.now();
  int _retry = 0;
  bool _ready = false;
  bool _closed = false;
  bool _signedIn = false;
  bool _foreground = true;
  bool _wasOnline = false;

  final Map<String, StreamController<List<AttendanceRecord>>> _attendance = {};
  final _sessionState = StreamController<(String, bool)>.broadcast();
  final _changed = StreamController<String>.broadcast();

  /// Đã kết nối và server đã nhận phiên đăng nhập.
  final ValueNotifier<bool> online = ValueNotifier<bool>(false);

  /// (sessionId, isOpen) mỗi khi giảng viên mở hoặc đóng điểm danh.
  Stream<(String, bool)> get sessionState => _sessionState.stream;

  /// Phần dữ liệu vừa đổi: leave, surprise, requests, attendance hoặc [syncTopic].
  Stream<String> get changed => _changed.stream;

  bool get _wanted => !_closed && _foreground && (_signedIn || _attendance.isNotEmpty);

  void setSignedIn(bool value) {
    if (_signedIn == value) return;
    _signedIn = value;
    if (!value) {
      _wasOnline = false;
      _disconnect();
    }
    if (_wanted) _ensureConnected();
  }

  void setForeground(bool value) {
    if (_foreground == value) return;
    _foreground = value;
    if (_wanted) {
      retryNow();
    } else {
      _disconnect();
    }
  }

  /// Vừa có mạng lại: nối ngay, không đợi hết thời gian chờ.
  void retryNow() {
    if (!_wanted || online.value) return;
    _retry = 0;
    _disconnect();
    _ensureConnected();
  }

  Stream<List<AttendanceRecord>> watch(String sessionId) {
    final existing = _attendance[sessionId];
    if (existing != null) return existing.stream;
    late final StreamController<List<AttendanceRecord>> controller;
    controller = StreamController<List<AttendanceRecord>>.broadcast(
      onListen: () {
        if (_ready) {
          _send('watch', {'sessionId': sessionId});
        } else {
          // Khi nối xong sẽ gửi "watch" cho mọi buổi đang theo dõi.
          _ensureConnected();
        }
      },
      onCancel: () {
        _send('unwatch', {'sessionId': sessionId});
        _attendance.remove(sessionId);
        controller.close();
        if (!_wanted) _disconnect();
      },
    );
    _attendance[sessionId] = controller;
    return controller.stream;
  }

  void _ensureConnected() {
    if (_channel != null || !_wanted) return;
    _retryTimer?.cancel();
    _lastSeen = DateTime.now();
    final WebSocketChannel channel;
    try {
      channel = _connect(uri);
    } catch (_) {
      _scheduleRetry();
      return;
    }
    _channel = channel;
    _sub = channel.stream.listen(
      (raw) {
        if (identical(_channel, channel)) _onMessage(raw);
      },
      onError: (_) => _onDisconnected(channel),
      onDone: () => _onDisconnected(channel),
      cancelOnError: true,
    );
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(_pingEvery, (_) => _checkAlive());
    channel.ready.then((_) {
      if (!identical(_channel, channel)) return;
      _ready = true;
      _retry = 0;
      final token = tokens.token;
      if (token != null) _send('auth', {'token': token});
      for (final id in _attendance.keys) {
        _send('watch', {'sessionId': id});
      }
    }).catchError((_) => _onDisconnected(channel));
  }

  void _checkAlive() {
    final channel = _channel;
    if (channel == null) return;
    if (DateTime.now().difference(_lastSeen) > _deadAfter) {
      _onDisconnected(channel);
    } else if (_ready) {
      _send('ping', const {});
    }
  }

  void _send(String event, Map<String, dynamic> data) {
    final ch = _channel;
    if (ch == null || !_ready) return;
    try {
      ch.sink.add(jsonEncode({'event': event, 'data': data}));
    } catch (_) {
      // Kết nối đang đóng: lần nối lại sẽ gửi lại "watch".
    }
  }

  void _onMessage(dynamic raw) {
    _lastSeen = DateTime.now();
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final data = (msg['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final event = msg['event'];
    if (event == 'auth.ok') {
      online.value = true;
      if (_wasOnline) _changed.add(syncTopic);
      _wasOnline = true;
      return;
    }
    if (event == 'changed') {
      _changed.add(data['topic'] as String? ?? syncTopic);
      return;
    }
    final sessionId = data['sessionId'] as String?;
    if (sessionId == null) return;
    if (event == 'attendance') {
      final controller = _attendance[sessionId];
      if (controller == null || controller.isClosed) return;
      final records = (data['records'] as List? ?? const [])
          .map((e) => AttendanceRecord.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      controller.add(records);
    } else if (event == 'session.state') {
      _sessionState.add((sessionId, data['isOpen'] == true));
    }
  }

  void _onDisconnected(WebSocketChannel channel) {
    if (!identical(_channel, channel)) return;
    _disconnect();
    _scheduleRetry();
  }

  void _scheduleRetry() {
    if (!_wanted) return;
    _retry++;
    // Đang xem bảng trực tiếp thì nối lại nhanh, còn lại thì giãn ra cho đỡ tốn pin.
    final seconds = min(_retry, _attendance.isEmpty ? 15 : 3);
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: seconds), _ensureConnected);
  }

  void _disconnect() {
    _retryTimer?.cancel();
    _pingTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    final channel = _channel;
    _channel = null;
    _ready = false;
    if (!_closed) online.value = false;
    // Đóng một kết nối chưa mở xong thì có thể báo lỗi, bỏ qua được.
    channel?.sink.close().then((_) {}, onError: (_) {});
  }

  void dispose() {
    _closed = true;
    _disconnect();
    for (final c in _attendance.values) {
      c.close();
    }
    _attendance.clear();
    _sessionState.close();
    _changed.close();
    online.dispose();
  }
}
