import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter_litert/native.dart';

import 'face_engine.dart';
import 'face_guide.dart';
import 'face_math.dart';

const _detectorAsset = 'assets/models/face_detection_short_range.tflite';
const _vectorAsset = 'assets/models/intel0095_float32.tflite';

Future<FaceEngine> openFaceEngine() async {
  final models = await Future.wait([rootBundle.load(_detectorAsset), rootBundle.load(_vectorAsset)]);
  final inbox = ReceivePort();
  final isolate = await Isolate.spawn(
    _main,
    (
      inbox.sendPort,
      TransferableTypedData.fromList([models[0]]),
      TransferableTypedData.fromList([models[1]]),
    ),
    debugName: 'face-engine',
  );
  final engine = _NativeFaceEngine(isolate, inbox);
  try {
    await engine._ready.future;
  } catch (_) {
    engine._stop();
    rethrow;
  }
  return engine;
}

class _NativeFaceEngine implements FaceEngine {
  _NativeFaceEngine(this._isolate, this._inbox) {
    _inbox.listen((message) {
      switch (message) {
        case final SendPort port:
          _port = port;
          _ready.complete();
        case final FaceReading reading:
          _pending?.complete(reading);
          _pending = null;
        case (final String error,):
          if (!_ready.isCompleted) {
            _ready.completeError(StateError(error));
          } else {
            _pending?.completeError(StateError(error));
            _pending = null;
          }
        case null:
          _stop();
      }
    });
  }

  final Isolate _isolate;
  final ReceivePort _inbox;
  final _ready = Completer<void>();
  final _closed = Completer<void>();
  late final SendPort _port;
  Completer<FaceReading>? _pending;

  @override
  Future<FaceReading> analyze(YuvFrame f, int turns) {
    if (_pending != null || _closed.isCompleted) throw StateError('Bộ nhận diện đang bận.');
    final done = _pending = Completer<FaceReading>();
    _port.send((
      TransferableTypedData.fromList([f.y]),
      TransferableTypedData.fromList([f.u]),
      TransferableTypedData.fromList([f.v]),
      (f.width, f.height, f.yStride, f.uvStride, f.uvPixelStride, turns),
    ));
    return done.future;
  }

  /// Đợi luồng nhận diện tự trả bộ nhớ của model rồi mới dừng.
  @override
  Future<void> close() {
    if (!_closed.isCompleted) _port.send(null);
    return _closed.future.timeout(const Duration(seconds: 2), onTimeout: _stop);
  }

  void _stop() {
    if (_closed.isCompleted) return;
    _closed.complete();
    _inbox.close();
    _isolate.kill();
    _pending?.completeError(StateError('Đã đóng bộ nhận diện.'));
    _pending = null;
  }
}

void _main((SendPort, TransferableTypedData, TransferableTypedData) args) {
  final (out, detectorBytes, vectorBytes) = args;
  final _Model detector, vector;
  final TensorFloat32Views detectorIo, vectorIo;
  try {
    detector = _load(detectorBytes);
    vector = _load(vectorBytes);
    detectorIo = TensorFloat32Views.capture(detector.interpreter);
    vectorIo = TensorFloat32Views.capture(vector.interpreter);
  } catch (e) {
    out.send(('Không nạp được model khuôn mặt: $e',));
    return;
  }
  // Model tìm mặt có hai đầu ra: khung (896x16) và điểm (896). Nhận biết theo kích thước.
  final boxes = detectorIo.outputs.firstWhere((o) => o.length == 896 * 16);
  final scores = detectorIo.outputs.firstWhere((o) => o.length == 896);

  FaceReading analyze(YuvFrame f, int turns) {
    final toSensor = uprightToSensor(f, turns);
    final w = f.uprightWidth(turns), h = f.uprightHeight(turns);
    sampleRgb(
      f,
      BlazeFace.samplingToUpright(w, h).then(toSensor),
      BlazeFace.inputSize,
      detectorIo.inputs.single,
    );
    detector.interpreter.invoke();
    final faces = BlazeFace.decode(boxes, scores, BlazeFace.cropToUpright(w, h));
    if (faces.length != 1) return FaceReading(faces: faces, width: w, height: h);
    final input = vectorIo.inputs.single;
    sampleRgb(
      f,
      FaceVector.cropToUpright(faces.single.points).then(toSensor),
      FaceVector.inputSize,
      input,
    );
    final brightness = brightnessOf(input);
    vector.interpreter.invoke();
    return FaceReading(
      faces: faces,
      width: w,
      height: h,
      vector: FaceVector.normalize(vectorIo.outputs.single),
      brightness: brightness,
    );
  }

  final inbox = ReceivePort();
  inbox.listen((message) {
    if (message == null) {
      detector.close();
      vector.close();
      inbox.close();
      out.send(null);
      return;
    }
    final (y, u, v, (width, height, yStride, uvStride, uvPixelStride, turns)) = message
        as (TransferableTypedData, TransferableTypedData, TransferableTypedData, (int, int, int, int, int, int));
    try {
      out.send(analyze(
        YuvFrame(
          width: width,
          height: height,
          y: y.materialize().asUint8List(),
          u: u.materialize().asUint8List(),
          v: v.materialize().asUint8List(),
          yStride: yStride,
          uvStride: uvStride,
          uvPixelStride: uvPixelStride,
        ),
        turns,
      ));
    } catch (e) {
      out.send(('$e',));
    }
  });
  out.send(inbox.sendPort);
}

_Model _load(TransferableTypedData bytes) {
  // XNNPACK: tính bằng CPU nhanh hơn, có trên mọi máy Android.
  final (options, delegate) = InterpreterFactory.create(const PerformanceConfig(numThreads: 2));
  final interpreter = Interpreter.fromBuffer(bytes.materialize().asUint8List(), options: options)
    ..allocateTensors();
  return _Model(interpreter, delegate);
}

class _Model {
  const _Model(this.interpreter, this._delegate);

  final Interpreter interpreter;
  final Delegate? _delegate;

  void close() {
    interpreter.close();
    _delegate?.delete();
  }
}
