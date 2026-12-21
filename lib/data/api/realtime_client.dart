import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/network/token_store.dart';
import '../models/attendance_record.dart';

/// Kết nối WebSocket tới /ws của server để nhận bảng điểm danh trực tiếp.
///
/// Mở kết nối khi có màn hình đang theo dõi một buổi, tự nối lại khi mất kết nối
/// (mất mạng, server khởi động lại) và gửi lại "auth" + "watch".
class RealtimeClient {
  RealtimeClient({required this.uri, required this.tokens});

  final Uri uri;
  final TokenStore tokens;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retryTimer;
  int _retry = 0;
  bool _closed = false;

  final Map<String, StreamController<List<AttendanceRecord>>> _attendance = {};
  final _sessionState = StreamController<(String, bool)>.broadcast();

  /// (sessionId, isOpen) mỗi khi giảng viên mở hoặc đóng điểm danh.
  Stream<(String, bool)> get sessionState => _sessionState.stream;

  bool get connected => _channel != null;

  Stream<List<AttendanceRecord>> watch(String sessionId) {
    final existing = _attendance[sessionId];
    if (existing != null) return existing.stream;
    late final StreamController<List<AttendanceRecord>> controller;
    controller = StreamController<List<AttendanceRecord>>.broadcast(
      onListen: () {
        _ensureConnected();
        _send('watch', {'sessionId': sessionId});
      },
      onCancel: () {
        _send('unwatch', {'sessionId': sessionId});
        _attendance.remove(sessionId);
        controller.close();
        if (_attendance.isEmpty) _disconnect();
      },
    );
    _attendance[sessionId] = controller;
    return controller.stream;
  }

  void _ensureConnected() {
    if (_channel != null || _closed) return;
    _retryTimer?.cancel();
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    _sub = channel.stream.listen(
      _onMessage,
      onError: (_) => _onDisconnected(),
      onDone: _onDisconnected,
      cancelOnError: true,
    );
    channel.ready.then((_) {
      _retry = 0;
      final token = tokens.token;
      if (token != null) _send('auth', {'token': token});
      for (final id in _attendance.keys) {
        _send('watch', {'sessionId': id});
      }
    }).catchError((_) => _onDisconnected());
  }

  void _send(String event, Map<String, dynamic> data) {
    final ch = _channel;
    if (ch == null) return;
    try {
      ch.sink.add(jsonEncode({'event': event, 'data': data}));
    } catch (_) {
      // Kết nối đang đóng: lần nối lại sẽ gửi lại "watch".
    }
  }

  void _onMessage(dynamic raw) {
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final data = (msg['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final event = msg['event'];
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

  void _onDisconnected() {
    _sub?.cancel();
    _sub = null;
    _channel = null;
    if (_closed || _attendance.isEmpty) return;
    _retry = (_retry + 1).clamp(1, 5);
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: _retry), _ensureConnected);
  }

  void _disconnect() {
    _retryTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    _closed = true;
    _disconnect();
    for (final c in _attendance.values) {
      c.close();
    }
    _attendance.clear();
    _sessionState.close();
  }
}
