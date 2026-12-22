import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_camera_view.dart';
import '../engine/face_engine.dart';
import '../engine/face_guide.dart';
import '../engine/face_math.dart';
import '../engine/preview_fit.dart';

/// Màn chụp khuôn mặt: tự lấy khung hình khi đạt yêu cầu, không cần bấm nút chụp.
/// Khung hình chỉ nằm trong bộ nhớ, không ghi ra file.
///
/// Phát triển từ phần chụp khuôn mặt của Phúc (nhánh dev5).
class FaceCaptureScreen extends StatefulWidget {
  const FaceCaptureScreen({super.key, required this.register, this.limit});

  final bool register;
  final Duration? limit;

  @override
  State<FaceCaptureScreen> createState() => _FaceCaptureScreenState();
}

class _FaceCaptureScreenState extends State<FaceCaptureScreen> with WidgetsBindingObserver {
  late final FaceGuide _guide = FaceGuide(register: widget.register);
  /// Câu hướng dẫn, phần đã xong (0 đến 1), và có đang chờ quay đầu không.
  final ValueNotifier<(String, double, bool)> _status = ValueNotifier(('Đang mở camera', 0, false));
  Size _screen = Size.zero;

  final ValueNotifier<int?> _secondsLeft = ValueNotifier(null);
  final Stopwatch _clock = Stopwatch()..start();

  Future<FaceEngine>? _engine;
  CameraController? _camera;
  Timer? _timer;
  String? _error;
  bool _opening = false;
  bool _busy = false;
  bool _leaving = false;
  bool _disposed = false;

  /// Số lần xoay 90 độ để ảnh đứng thẳng, tính theo cảm biến. Chưa thấy mặt thì thử thêm
  /// các chiều khác, vì camera của máy ảo hay báo sai hướng. Thấy rồi thì giữ nguyên.
  int _sensorTurns = 0;
  int _probe = 0;
  int _misses = 0;
  bool _turnsKnown = false;

  static const _probeOrder = [0, 1, 0, 3, 0, 2];
  int get _turns => (_sensorTurns + _probeOrder[_probe]) % 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final limit = widget.limit;
    if (limit != null) {
      void tick() {
        final left = (limit - _clock.elapsed).inSeconds;
        _secondsLeft.value = left < 0 ? 0 : left;
        if (left <= 0) unawaited(_leave(null));
      }

      tick();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
    unawaited(_open());
  }

  Future<void> _open() async {
    if (_opening || _camera != null || _leaving) return;
    _opening = true;
    if (_error != null) setState(() => _error = null);
    CameraController? camera;
    try {
      // Hai plugin dùng chung camera của Android: phải đợi màn quét QR nhả ra trước.
      await WidgetsBinding.instance.endOfFrame;
      await QrCameraView.released.timeout(const Duration(seconds: 3), onTimeout: () {});
      final engine = _engine ??= FaceEngine.open()..ignore();
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('NoCamera', '');
      final front = cameras.firstWhere(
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
        // Có máy nhả camera sau chậm hơn, đợi một chút rồi mở lại một lần.
        await _release(camera);
        await Future<void>.delayed(const Duration(milliseconds: 500));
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
    // Lần sau thử nạp lại từ đầu.
    _engine = null;
    return 'Không khởi động được bộ nhận diện khuôn mặt trên máy này.';
  }

  Future<void> _onFrame(CameraImage image) async {
    // Máy chưa xử lý xong khung trước thì bỏ qua khung này, không để dồn lại.
    if (_busy || _leaving || image.planes.length != 3) return;
    _busy = true;
    try {
      final engine = await _engine;
      if (engine == null || _leaving) return;
      final [y, u, v] = image.planes;
      final frame = YuvFrame(
        width: image.width,
        height: image.height,
        y: y.bytes,
        u: u.bytes,
        v: v.bytes,
        yStride: y.bytesPerRow,
        uvStride: u.bytesPerRow,
        uvPixelStride: u.bytesPerPixel ?? 1,
      );
      final reading = await engine.analyze(frame, _turns);
      if (!mounted || _leaving) return;
      if (!_turnsKnown) {
        await _findTurns(engine, frame, reading);
        return;
      }
      final before = _guide.step;
      _guide.add(reading, _clock.elapsed, centered: _isCentered(reading));
      _showGuide();
      if (_guide.step != before) unawaited(HapticFeedback.mediumImpact());
      final result = _guide.result;
      if (result != null) unawaited(_leave(result));
    } catch (e) {
      debugPrint('Phân tích khung hình thất bại: $e');
    } finally {
      _busy = false;
    }
  }

  bool _isCentered(FaceReading r) {
    if (r.faces.length != 1 || _screen.isEmpty) return true;
    final face = r.faces.single;
    final oval = _ovalFor(_screen);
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

  /// Chốt chiều xoay ở khung hình đầu tiên thấy mặt. Model đôi khi vẫn nhận ra mặt lộn ngược,
  /// nên so với chiều ngược lại và lấy chiều chắc chắn hơn.
  Future<void> _findTurns(FaceEngine engine, YuvFrame frame, FaceReading reading) async {
    double scoreOf(FaceReading r) =>
        r.faces.where((f) => f.isUpright).fold(0.0, (best, f) => f.score > best ? f.score : best);
    final score = scoreOf(reading);
    if (score > 0.75) {
      final flipped = await engine.analyze(frame, (_turns + 2) % 4);
      if (scoreOf(flipped) > score) _sensorTurns += 2;
      _turnsKnown = true;
    } else if (++_misses >= 5) {
      _misses = 0;
      _probe = (_probe + 1) % _probeOrder.length;
    }
  }

  Future<void> _closeCamera() async {
    final camera = _camera;
    if (camera == null) return;
    _camera = null;
    if (mounted && !_disposed) setState(() {});
    await _release(camera);
  }

  /// Dừng và nhả camera. Lỗi lúc này (camera đã bị hệ thống thu hồi) thì bỏ qua.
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

  /// Nhả camera xong mới đóng màn hình, để màn quét QR mở lại được ngay.
  Future<void> _leave(List<double>? result) async {
    if (_leaving) return;
    _leaving = true;
    _timer?.cancel();
    while (_opening) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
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
    final camera = _camera;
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
              final oval = _ovalFor(_screen);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (_error == null) ...[
                    if (camera != null) _Preview(camera: camera),
                    // Lớp tối và khung oval đứng yên, chỉ vẽ một lần.
                    RepaintBoundary(child: CustomPaint(painter: _MaskPainter(oval))),
                    CustomPaint(painter: _ProgressPainter(oval, _status, context.colors.accent)),
                    if (camera == null)
                      Positioned.fromRect(
                        rect: oval,
                        child: const Center(child: CircularProgressIndicator()),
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
                          const Icon(Icons.lock_outline_rounded, size: 15, color: ScanColors.muted),
                          const SizedBox(width: 6),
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
                      padding: const EdgeInsets.symmetric(horizontal: 28),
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

  /// Khung oval cỡ khuôn mặt, nằm hơi cao để chừa chỗ cho câu hướng dẫn.
  static Rect _ovalFor(Size size) {
    const ratio = 1.32;
    final width = math.min(size.width * 0.76, size.height * 0.52 / ratio);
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
            decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
            child: const Icon(Icons.close_rounded, color: ScanColors.text, size: 22),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            widget.register ? 'Đăng ký khuôn mặt' : 'Xác thực khuôn mặt',
            style: AppText.display(19, ScanColors.text),
          ),
        ),
        ValueListenableBuilder<int?>(
          valueListenable: _secondsLeft,
          builder: (_, s, _) => s == null
              ? const SizedBox.shrink()
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0x66000000),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text('Còn ${s}s', style: AppText.mono(14, ScanColors.text)),
                ),
        ),
      ],
    );
  }
}

/// Hình camera đứng yên, canh giữa và phủ kín màn hình, giữ đúng tỉ lệ.
class _Preview extends StatelessWidget {
  const _Preview({required this.camera});

  final CameraController camera;

  @override
  Widget build(BuildContext context) {
    final size = camera.value.previewSize;
    if (size == null) return CameraPreview(camera);
    // App khóa màn hình dọc, còn kích thước camera tính theo chiều ngang nên phải đổi chỗ.
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: size.height, height: size.width, child: CameraPreview(camera)),
    );
  }
}

/// Phủ tối phần ngoài khung oval, đậm dần về mép trên và mép dưới.
/// Nhờ vậy dải đen mà camera máy ảo chèn vào không lộ thành vạch ngang.
class _MaskPainter extends CustomPainter {
  const _MaskPainter(this.oval);

  final Rect oval;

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
          stops: const [0, 0.13, 0.3, 0.6, 0.86, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.drawOval(
      oval.inflate(9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0x40FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_MaskPainter old) => old.oval != oval;
}

/// Vòng tiến độ chạy quanh khung oval. Chỉ vẽ lại khi có thêm một khung hình đạt.
class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.oval, this.status, this.color) : super(repaint: status);

  final Rect oval;
  final ValueNotifier<(String, double, bool)> status;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = status.value.$2;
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

/// Hai mũi tên bên trong mép khung, hiện khi cần quay đầu.
class _TurnArrows extends StatelessWidget {
  const _TurnArrows({required this.oval, required this.status});

  final Rect oval;
  final ValueNotifier<(String, double, bool)> status;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.accent;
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
            : const SizedBox.shrink(),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.status});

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
  const _Problem({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.no_photography_outlined, color: ScanColors.text, size: 44),
        const SizedBox(height: 16),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppText.body(15, ScanColors.muted, height: 1.45),
        ),
        const SizedBox(height: 22),
        AppButton(label: 'Thử lại', kind: AppButtonKind.secondary, onTap: onRetry),
      ],
    );
  }
}
