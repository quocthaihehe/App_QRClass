import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import 'AppButton.dart';

class QrCameraView extends StatefulWidget {
  QrCameraView({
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

  /// Hoàn thành khi camera đã tắt. Màn chụp mặt phải đợi vì dùng chung camera
  static Future<void> get released => _releasing;
  static Future<void> _releasing = Future<void>.value();

  @override
  State<QrCameraView> createState() => _QrCameraViewState();
}

class _QrCameraViewState extends State<QrCameraView> with WidgetsBindingObserver {
  static const String _rationaleKey = 'qrclass.camera.rationale_seen';

  MobileScannerController _controller = MobileScannerController(
    autoStart: false,
    formats: [BarcodeFormat.qrCode],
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
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _rationaleSeen = prefs.getBool(_rationaleKey) ?? false);
    _sync();
  }

  Future<void> _acceptRationale() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rationaleKey, true);
    if (!mounted) return;
    setState(() => _rationaleSeen = true);
    _sync();
  }

  /// Người dùng vừa bấm từ chối quyền camera
  bool get _permissionDenied {
    MobileScannerException? error = _controller.value.error;
    return error != null && error.errorCode == MobileScannerErrorCode.permissionDenied;
  }

  bool get _shouldRun => widget.active && _rationaleSeen == true;

  void _sync() {
    if (_starting) return;
    QrCameraView._releasing = _apply();
  }

  Future<void> _apply() async {
    bool running = _controller.value.isRunning;
    try {
      if (_shouldRun && !running) {
        _starting = true;
        await _controller.start();
      } else if (!_shouldRun && running) {
        await _controller.stop();
      }
    } catch (_) {
    } finally {
      _starting = false;
    }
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
      // Đóng hộp xin quyền cũng tính là quay lại app, tự mở lại camera ở đây sẽ xin quyền lặp mãi
      // Đã từ chối thì chờ người dùng bấm "Thử lại"
      if (_permissionDenied) return;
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
    for (Barcode b in capture.barcodes) {
      String? raw = b.rawValue;
      if (raw != null && raw.isNotEmpty) {
        widget.onDetect(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: ColoredBox(
          color: ScanColors.frame,
          child: _rationaleSeen == null
              ? SizedBox.shrink()
              : _rationaleSeen == false
                  ? _Rationale(onAccept: _acceptRationale)
                  : ValueListenableBuilder<MobileScannerState>(
                      valueListenable: _controller,
                      builder: (context, state, _) {
                        MobileScannerException? err = state.error;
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

/// Phần chữ và nút nằm trong khung camera, dùng cho cả lúc xin phép và lúc báo lỗi
class _CameraNotice extends StatelessWidget {
  _CameraNotice({
    required this.icon,
    required this.title,
    required this.message,
    required this.button,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget button;

  /// Biểu tượng, tiêu đề và lời giải thích
  Widget content(double width) {
    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: ScanColors.text, size: 40),
          SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.display(20, ScanColors.text),
          ),
          SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.body(13, ScanColors.muted, height: 1.4),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        children: [
          // Khung vuông có chiều cao cố định, máy để cỡ chữ lớn thì thu phần chữ lại cho vừa
          // Nút nằm ngoài phần thu nhỏ nên luôn hiện đủ và bấm được
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => FittedBox(
                fit: BoxFit.scaleDown,
                child: content(box.maxWidth),
              ),
            ),
          ),
          SizedBox(height: 14),
          button,
        ],
      ),
    );
  }
}

/// Lần đầu quét: giải thích vì sao cần camera rồi mới xin quyền
class _Rationale extends StatelessWidget {
  _Rationale({required this.onAccept});

  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    return _CameraNotice(
      icon: Icons.photo_camera_outlined,
      title: 'Cho phép dùng camera',
      message: 'Camera chỉ dùng để đọc mã QR trên màn chiếu. App không chụp hay lưu ảnh nào ở bước này.',
      button: AppButton(
        label: 'Bật camera',
        icon: Icons.qr_code_scanner_rounded,
        height: 46,
        onTap: onAccept,
      ),
    );
  }
}

/// Không mở được camera: bị từ chối quyền, hoặc camera đang bận
class _CameraError extends StatelessWidget {
  _CameraError({required this.error, required this.onRetry});

  final MobileScannerException error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    IconData icon = Icons.videocam_off_outlined;
    String title = 'Không mở được camera';
    String message = 'Camera đang bận hoặc máy không có camera sau.';
    if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
      icon = Icons.no_photography_outlined;
      title = 'Chưa có quyền camera';
      message = 'Bật Camera ở Cài đặt > Ứng dụng > QRClass > Quyền rồi bấm "Thử lại".';
    }
    return _CameraNotice(
      icon: icon,
      title: title,
      message: message,
      button: AppButton(
        label: 'Thử lại',
        height: 46,
        kind: AppButtonKind.secondary,
        onTap: onRetry,
      ),
    );
  }
}

class _TorchButton extends StatelessWidget {
  _TorchButton({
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
    if (!available) return SizedBox.shrink();
    return Material(
      color: on ? accent : Colors.black.withValues(alpha: 0.45),
      shape: CircleBorder(),
      child: IconButton(
        tooltip: on ? 'Tắt đèn' : 'Bật đèn',
        onPressed: onTap,
        icon: Icon(on ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: Colors.white),
      ),
    );
  }
}
