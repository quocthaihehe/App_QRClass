import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';

/// Khung camera đọc QR, dùng cho màn điểm danh của sinh viên và màn ghép trang chiếu
/// của giảng viên.
///
/// Lần đầu dùng sẽ hiện thẻ giải thích vì sao cần camera trước khi Android hỏi quyền.
/// Camera chỉ chạy khi [active] là true, và tự tắt khi app chạy nền.
class QrCameraView extends StatefulWidget {
  const QrCameraView({
    super.key,
    required this.onDetect,
    this.active = true,
    this.size = 310,
    this.radius = 36,
  });

  final void Function(String raw) onDetect;
  final bool active;
  final double size;
  final double radius;

  /// Hoàn thành khi camera đã được nhả. Màn khác muốn mở camera thì phải đợi,
  /// vì mỗi lần dừng, plugin quét QR đóng luôn camera của cả app.
  static Future<void> get released => _releasing;
  static Future<void> _releasing = Future<void>.value();

  @override
  State<QrCameraView> createState() => _QrCameraViewState();
}

class _QrCameraViewState extends State<QrCameraView> with WidgetsBindingObserver {
  static const _rationaleKey = 'qrclass.camera.rationale_seen';

  final MobileScannerController _controller = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool? _rationaleSeen;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadRationale();
  }

  Future<void> _loadRationale() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _rationaleSeen = prefs.getBool(_rationaleKey) ?? false);
    _sync();
  }

  Future<void> _acceptRationale() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rationaleKey, true);
    if (!mounted) return;
    setState(() => _rationaleSeen = true);
    _sync();
  }

  bool get _shouldRun => widget.active && _rationaleSeen == true;

  /// Bật hoặc tắt camera cho khớp với trạng thái màn hình.
  void _sync() {
    if (_starting) return;
    QrCameraView._releasing = _apply();
  }

  Future<void> _apply() async {
    final running = _controller.value.isRunning;
    try {
      if (_shouldRun && !running) {
        _starting = true;
        await _controller.start();
      } else if (!_shouldRun && running) {
        await _controller.stop();
      }
    } catch (_) {
      // Lỗi (thường là bị từ chối quyền) được hiện qua _controller.value.error.
    } finally {
      _starting = false;
    }
    // Trong lúc camera đang mở mà màn hình đã đổi trạng thái (quét được mã, chuyển tab) thì tắt ngay.
    if (mounted && !_shouldRun && _controller.value.isRunning) {
      await _controller.stop().catchError((Object _) {});
    }
  }

  @override
  void didUpdateWidget(covariant QrCameraView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sync();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      QrCameraView._releasing = _controller.stop().catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    QrCameraView._releasing = _controller.dispose().catchError((Object _) {});
    super.dispose();
  }

  void _handle(BarcodeCapture capture) {
    if (!widget.active) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw != null && raw.isNotEmpty) {
        widget.onDetect(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: ColoredBox(
          color: ScanColors.frame,
          child: _rationaleSeen == null
              ? const SizedBox.shrink()
              : _rationaleSeen == false
                  ? _Rationale(onAccept: _acceptRationale)
                  : ValueListenableBuilder<MobileScannerState>(
                      valueListenable: _controller,
                      builder: (context, state, _) {
                        final err = state.error;
                        if (err != null) return _CameraError(error: err, onRetry: _sync);
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            MobileScanner(
                              controller: _controller,
                              onDetect: _handle,
                              fit: BoxFit.cover,
                            ),
                            Positioned(
                              right: 14,
                              bottom: 14,
                              child: _TorchButton(
                                on: state.torchState == TorchState.on,
                                available: state.torchState != TorchState.unavailable,
                                accent: c.accent,
                                onTap: () => _controller.toggleTorch(),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
        ),
      ),
    );
  }
}

class _Rationale extends StatelessWidget {
  const _Rationale({required this.onAccept});

  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.photo_camera_outlined, color: ScanColors.text, size: 40),
          const SizedBox(height: 14),
          Text(
            'Cho phép dùng camera',
            textAlign: TextAlign.center,
            style: AppText.display(20, ScanColors.text),
          ),
          const SizedBox(height: 8),
          Text(
            'Camera chỉ dùng để đọc mã QR trên màn chiếu. App không chụp hay lưu ảnh nào ở bước này.',
            textAlign: TextAlign.center,
            style: AppText.body(13, ScanColors.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          AppButton(label: 'Bật camera', icon: Icons.qr_code_scanner_rounded, height: 46, onTap: onAccept),
        ],
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onRetry});

  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            denied ? Icons.no_photography_outlined : Icons.videocam_off_outlined,
            color: ScanColors.text,
            size: 40,
          ),
          const SizedBox(height: 14),
          Text(
            denied ? 'Chưa có quyền camera' : 'Không mở được camera',
            textAlign: TextAlign.center,
            style: AppText.display(20, ScanColors.text),
          ),
          const SizedBox(height: 8),
          Text(
            denied
                ? 'Vào Cài đặt > Ứng dụng > QRClass > Quyền, bật Camera rồi quay lại.'
                : 'Camera đang bận hoặc máy không có camera sau.',
            textAlign: TextAlign.center,
            style: AppText.body(13, ScanColors.muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          AppButton(label: 'Thử lại', height: 46, kind: AppButtonKind.secondary, onTap: onRetry),
        ],
      ),
    );
  }
}

class _TorchButton extends StatelessWidget {
  const _TorchButton({
    required this.on,
    required this.available,
    required this.accent,
    required this.onTap,
  });

  final bool on;
  final bool available;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!available) return const SizedBox.shrink();
    return Material(
      color: on ? accent : Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: on ? 'Tắt đèn' : 'Bật đèn',
        onPressed: onTap,
        icon: Icon(on ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: Colors.white),
      ),
    );
  }
}
