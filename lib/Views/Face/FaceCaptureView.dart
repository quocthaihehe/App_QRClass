import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../Components/Common/Pressable.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../../Components/Common/AppButton.dart';
import '../../Components/Common/QrCameraView.dart';
import '../../Utils/Face/FaceEngine.dart';
import '../../Utils/Face/FaceGuide.dart';
import '../../Utils/Face/FaceMath.dart';
import '../../Utils/Face/PreviewFit.dart';

/// Màn chụp khuôn mặt, tự chụp khi đạt. Ảnh không lưu ra file. Phát triển từ phần của Phúc (dev5)
class FaceCaptureView extends StatefulWidget {
  FaceCaptureView({super.key, required this.register, this.limit});

  final bool register;
  final Duration? limit;

  @override
  State<FaceCaptureView> createState() => _FaceCaptureViewState();
}

class _FaceCaptureViewState extends State<FaceCaptureView> with WidgetsBindingObserver {
  late FaceGuide _guide = FaceGuide(register: widget.register);
  ValueNotifier<(String, double, bool)> _status = ValueNotifier(('Đang mở camera', 0, false));
  Size _screen = Size.zero;

  ValueNotifier<int?> _secondsLeft = ValueNotifier(null);
  Stopwatch _clock = Stopwatch()..start();

  Future<FaceEngine>? _engine;
  CameraController? _camera;
  Timer? _timer;
  String? _error;
  bool _opening = false;
  bool _busy = false;
  bool _leaving = false;
  bool _disposed = false;

  int _sensorTurns = 0;
  int _probe = 0;
  int _misses = 0;
  bool _turnsKnown = false;

  static const List<int> _probeOrder = [0, 1, 0, 3, 0, 2];
  int get _turns => (_sensorTurns + _probeOrder[_probe]) % 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Duration? limit = widget.limit;
    if (limit != null) {
      void tick() {
        int left = (limit - _clock.elapsed).inSeconds;
        _secondsLeft.value = left < 0 ? 0 : left;
        if (left <= 0) unawaited(_leave(null));
      }

      tick();
      _timer = Timer.periodic(Duration(seconds: 1), (_) => tick());
    }
    unawaited(_open());
  }

  Future<void> _open() async {
    if (_opening || _camera != null || _leaving) return;
    _opening = true;
    if (_error != null) setState(() => _error = null);
    CameraController? camera;
    try {
      // Đợi màn quét QR tắt camera trước
      await WidgetsBinding.instance.endOfFrame;
      await QrCameraView.released.timeout(Duration(seconds: 3), onTimeout: () {});
      Future<FaceEngine> engine = _engine ??= FaceEngine.open()..ignore();
      List<CameraDescription> cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('NoCamera', '');
      CameraDescription front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      CameraController create() => CameraController(
            front,
            ResolutionPreset.medium,
            enableAudio: false,
            imageFormatGroup: ImageFormatGroup.yuv420,
          );
      camera = create();
      try {
        await camera.initialize();
      } on CameraException catch (e) {
        if (e.code.startsWith('CameraAccess')) rethrow;
        // Có máy tắt camera chậm, đợi rồi thử lại một lần
        await _release(camera);
        await Future<void>.delayed(Duration(milliseconds: 500));
        camera = create();
        await camera.initialize();
      }
      await engine;
      if (!mounted || _leaving) {
        await _release(camera);
        return;
      }
      _sensorTurns = front.sensorOrientation ~/ 90 % 4;
      await camera.startImageStream(_onFrame);
      _camera = camera;
      if (!mounted || _leaving) {
        await _closeCamera();
        return;
      }
      setState(() {});
      _showGuide();
    } catch (e) {
      debugPrint('Mở camera khuôn mặt thất bại: $e');
      if (camera != null) await _release(camera);
      if (mounted && !_leaving) setState(() => _error = _describe(e));
    } finally {
      _opening = false;
    }
  }

  void _showGuide() => _status.value = (
        _guide.hint,
        _guide.progress,
        _guide.step == FaceStep.turn || _guide.step == FaceStep.turnBack,
      );

  String _describe(Object e) {
    if (e is CameraException) {
      if (e.code.startsWith('CameraAccess')) {
        return 'Chưa có quyền camera. Vào Cài đặt > Ứng dụng > QRClass > Quyền, bật Camera rồi thử lại.';
      }
      if (e.code == 'NoCamera') return 'Máy này không có camera.';
      return 'Không mở được camera. Đóng ứng dụng khác đang dùng camera rồi thử lại.';
    }
    _engine = null;
    return 'Không khởi động được bộ nhận diện khuôn mặt trên máy này.';
  }

  Future<void> _onFrame(CameraImage image) async {
    // Đang xử lý khung trước thì bỏ qua khung này
    if (_busy || _leaving || image.planes.length != 3) return;
    _busy = true;
    try {
      FaceEngine? engine = await _engine;
      if (engine == null || _leaving) return;
      Plane y = image.planes[0];
      Plane u = image.planes[1];
      Plane v = image.planes[2];
      YuvFrame frame = YuvFrame(
        width: image.width,
        height: image.height,
        y: y.bytes,
        u: u.bytes,
        v: v.bytes,
        yStride: y.bytesPerRow,
        uvStride: u.bytesPerRow,
        uvPixelStride: u.bytesPerPixel ?? 1,
      );
      FaceReading reading = await engine.analyze(frame, _turns);
      if (!mounted || _leaving) return;
      if (!_turnsKnown) {
        await _findTurns(engine, frame, reading);
        return;
      }
      FaceStep before = _guide.step;
      _guide.add(reading, _clock.elapsed, centered: _isCentered(reading));
      _showGuide();
      if (_guide.step != before) unawaited(HapticFeedback.mediumImpact());
      Float32List? result = _guide.result;
      if (result != null) unawaited(_leave(result));
    } catch (e) {
      debugPrint('Phân tích khung hình thất bại: $e');
    } finally {
      _busy = false;
    }
  }

  bool _isCentered(FaceReading r) {
    if (r.faces.length != 1 || _screen.isEmpty) return true;
    DetectedFace face = r.faces.single;
    Rect oval = _ovalFor(_screen);
    return isInsideOval(
      faceX: face.centerX,
      faceY: face.centerY,
      frameWidth: r.width,
      frameHeight: r.height,
      screenWidth: _screen.width,
      screenHeight: _screen.height,
      ovalWidth: oval.width,
      ovalHeight: oval.height,
      ovalCenterY: oval.center.dy,
    );
  }

  Future<void> _findTurns(FaceEngine engine, YuvFrame frame, FaceReading reading) async {
    double scoreOf(FaceReading r) =>
        r.faces.where((f) => f.isUpright).fold(0.0, (best, f) => f.score > best ? f.score : best);
    double score = scoreOf(reading);
    if (score > 0.75) {
      FaceReading flipped = await engine.analyze(frame, (_turns + 2) % 4);
      if (scoreOf(flipped) > score) _sensorTurns += 2;
      _turnsKnown = true;
    } else if (++_misses >= 5) {
      _misses = 0;
      _probe = (_probe + 1) % _probeOrder.length;
    }
  }

  Future<void> _closeCamera() async {
    CameraController? camera = _camera;
    if (camera == null) return;
    _camera = null;
    if (mounted && !_disposed) setState(() {});
    await _release(camera);
  }

  Future<void> _release(CameraController camera) async {
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
    } catch (e) {
      debugPrint('Dừng camera: $e');
    }
    try {
      await camera.dispose();
    } catch (e) {
      debugPrint('Nhả camera: $e');
    }
  }

  Future<void> _leave(List<double>? result) async {
    if (_leaving) return;
    _leaving = true;
    _timer?.cancel();
    while (_opening) {
      await Future<void>.delayed(Duration(milliseconds: 30));
    }
    await _closeCamera();
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_open());
    } else if (state == AppLifecycleState.paused) {
      unawaited(_closeCamera());
    }
  }

  @override
  void dispose() {
    _leaving = true;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(_closeCamera());
    unawaited(_engine?.then((e) => e.close()).catchError((Object _) {}));
    _status.dispose();
    _secondsLeft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    CameraController? camera = _camera;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave(null));
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: ScanColors.bg,
          body: LayoutBuilder(
            builder: (context, box) {
              _screen = box.biggest;
              Rect oval = _ovalFor(_screen);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (_error == null) ...[
                    if (camera != null) _Preview(camera: camera),
                    RepaintBoundary(child: CustomPaint(painter: _MaskPainter(oval))),
                    CustomPaint(painter: _ProgressPainter(oval, _status, context.colors.accent)),
                    if (camera == null)
                      Positioned.fromRect(
                        rect: oval,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    _TurnArrows(oval: oval, status: _status),
                    Positioned(
                      left: 24,
                      right: 24,
                      top: oval.bottom + 36,
                      child: _Hint(status: _status),
                    ),
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: MediaQuery.paddingOf(context).bottom + 20,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.lock_outline_rounded, size: 15, color: ScanColors.muted),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Ảnh không được lưu và không gửi đi',
                              style: AppText.body(13, ScanColors.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 28),
                      child: _Problem(message: _error!, onRetry: _open),
                    ),
                  Positioned(
                    left: 16,
                    right: 20,
                    top: MediaQuery.paddingOf(context).top + 10,
                    child: _header(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Rect _ovalFor(Size size) {
    double ratio = 1.32;
    double width = math.min(size.width * 0.76, size.height * 0.52 / ratio);
    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.44),
      width: width,
      height: width * ratio,
    );
  }

  Widget _header() {
    return Row(
      children: [
        Pressable(
          onTap: () => _leave(null),
          scale: 0.9,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
            child: Icon(Icons.close_rounded, color: ScanColors.text, size: 22),
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.register ? 'Đăng ký khuôn mặt' : 'Xác thực khuôn mặt',
            style: AppText.display(19, ScanColors.text),
          ),
        ),
        ValueListenableBuilder<int?>(
          valueListenable: _secondsLeft,
          builder: (_, s, _) => s == null
              ? SizedBox.shrink()
              : Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Color(0x66000000),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('Còn ${s}s', style: AppText.mono(14, ScanColors.text)),
                ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  _Preview({required this.camera});

  final CameraController camera;

  @override
  Widget build(BuildContext context) {
    Size? size = camera.value.previewSize;
    if (size == null) return CameraPreview(camera);
    // Camera tính theo chiều ngang nên phải đổi rộng với cao
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: size.height, height: size.width, child: CameraPreview(camera)),
    );
  }
}

class _MaskPainter extends CustomPainter {
  _MaskPainter(this.oval);

  Rect oval;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(oval),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ScanColors.bg,
            ScanColors.bg,
            ScanColors.bg.withValues(alpha: 0.7),
            ScanColors.bg.withValues(alpha: 0.7),
            ScanColors.bg,
            ScanColors.bg,
          ],
          stops: [0, 0.13, 0.3, 0.6, 0.86, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.drawOval(
      oval.inflate(9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = Color(0x40FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_MaskPainter old) => old.oval != oval;
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.oval, this.status, this.color) : super(repaint: status);

  Rect oval;
  ValueNotifier<(String, double, bool)> status;
  Color color;

  @override
  void paint(Canvas canvas, Size size) {
    double progress = status.value.$2;
    if (progress <= 0) return;
    canvas.drawArc(
      oval.inflate(9),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.oval != oval || old.color != color;
}

class _TurnArrows extends StatelessWidget {
  _TurnArrows({required this.oval, required this.status});

  final Rect oval;
  final ValueNotifier<(String, double, bool)> status;

  @override
  Widget build(BuildContext context) {
    Color color = context.colors.accent;
    return Positioned.fromRect(
      rect: oval,
      child: ValueListenableBuilder<(String, double, bool)>(
        valueListenable: status,
        builder: (_, s, _) => s.$3
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(Icons.keyboard_double_arrow_left_rounded, size: 44, color: color),
                  Icon(Icons.keyboard_double_arrow_right_rounded, size: 44, color: color),
                ],
              )
            : SizedBox.shrink(),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  _Hint({required this.status});

  final ValueNotifier<(String, double, bool)> status;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<(String, double, bool)>(
      valueListenable: status,
      builder: (_, s, _) => Semantics(
        liveRegion: true,
        child: Text(
          s.$1,
          textAlign: TextAlign.center,
          style: AppText.display(24, ScanColors.text, spacing: -0.02, height: 1.2),
        ),
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  _Problem({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.no_photography_outlined, color: ScanColors.text, size: 44),
        SizedBox(height: 16),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.body(15, ScanColors.muted, height: 1.45),
        ),
        SizedBox(height: 22),
        AppButton(label: 'Thử lại', kind: AppButtonKind.secondary, onTap: onRetry),
      ],
    );
  }
}
