import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_morph_grid.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/scan_viewmodel.dart';

class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => ScanViewModel(
        user: user,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
      ),
      child: const _ScanView(),
    );
  }
}

class _ScanView extends StatefulWidget {
  const _ScanView();

  @override
  State<_ScanView> createState() => _ScanViewState();
}

class _ScanViewState extends State<_ScanView> {
  MobileScannerController? _scannerController;

  @override
  void dispose() {
    _scannerController?.dispose();
    super.dispose();
  }

  MobileScannerController _ensureController() {
    return _scannerController ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  Future<void> _openManualInput(BuildContext context, ScanViewModel vm) async {
    final ctrl = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ScanColors.frame,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Nhập mã QR thủ công',
          style: AppText.display(20, ScanColors.text),
        ),
        content: TextField(
          controller: ctrl,
          style: AppText.mono(13, ScanColors.text),
          decoration: InputDecoration(
            hintText: 'Dán chuỗi QRC1|...',
            hintStyle: AppText.body(13, ScanColors.muted),
            filled: true,
            fillColor: ScanColors.bg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Hủy', style: AppText.body(14, ScanColors.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(
              'Gửi điểm danh',
              style: AppText.body(14, context.colors.accent, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (submitted != null && submitted.trim().isNotEmpty) {
      await vm.submitToken(submitted);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScanViewModel>();
    final c = context.colors;
    final success = vm.phase == ScanPhase.success;
    final s = vm.session;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: ColoredBox(
        color: ScanColors.bg,
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'QUÉT MÃ QR ĐIỂM DANH',
                  style: AppText.display(26, ScanColors.text, spacing: -0.02),
                ),
                const SizedBox(height: 4),
                Text(
                  s == null ? 'Sẵn sàng quét mã lớp học' : '${s.courseName} · Phòng ${s.room}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, ScanColors.muted),
                ),
                const SizedBox(height: 24),
                Center(
                  child: _CameraOrMorphFrame(
                    vm: vm,
                    controller: vm.cameraActive ? _ensureController() : null,
                  ),
                ),
                const SizedBox(height: 22),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOut,
                  child: success
                      ? _SuccessCard(key: const ValueKey('ok'), vm: vm)
                      : _ControlsAndFeedback(
                          key: const ValueKey('ctrl'),
                          vm: vm,
                          accent: c.accent,
                          onToggleFlash: () => _scannerController?.toggleTorch(),
                          onSwitchCamera: () => _scannerController?.switchCamera(),
                          onManualInput: () => _openManualInput(context, vm),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraOrMorphFrame extends StatelessWidget {
  const _CameraOrMorphFrame({required this.vm, required this.controller});

  final ScanViewModel vm;
  final MobileScannerController? controller;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final success = vm.phase == ScanPhase.success;
    final verifying = vm.phase == ScanPhase.verifying;

    return Container(
      width: 310,
      height: 310,
      decoration: BoxDecoration(
        color: ScanColors.frame,
        borderRadius: BorderRadius.circular(36),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (vm.cameraActive && controller != null)
            MobileScanner(
              controller: controller!,
              onDetect: (capture) {
                for (final barcode in capture.barcodes) {
                  final val = barcode.rawValue;
                  if (val != null && val.isNotEmpty) {
                    vm.onQrDetected(val);
                    break;
                  }
                }
              },
              errorBuilder: (context, error, child) {
                final msg = switch (error.errorCode) {
                  MobileScannerErrorCode.permissionDenied =>
                    'Ứng dụng chưa được cấp quyền truy cập camera. Vui lòng bật quyền camera trong cài đặt trình duyệt hoặc thiết bị.',
                  MobileScannerErrorCode.unsupported =>
                    'Trình duyệt hoặc thiết bị này không hỗ trợ quét camera trực tiếp.',
                  _ => 'Không thể khởi động camera (${error.errorCode.name}).',
                };
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.videocam_off_rounded, color: c.danger, size: 42),
                      const SizedBox(height: 12),
                      Text(
                        msg,
                        textAlign: TextAlign.center,
                        style: AppText.body(13, ScanColors.text, height: 1.4),
                      ),
                    ],
                  ),
                );
              },
            )
          else
            QrMorphGrid(
              success: success,
              baseColor: ScanColors.text,
              accent: c.accent,
            ),
          IgnorePointer(
            child: CustomPaint(
              size: const Size(310, 310),
              painter: _BracketPainter(
                success
                    ? c.success
                    : vm.phase == ScanPhase.error
                        ? c.danger
                        : c.accent,
              ),
            ),
          ),
          if (verifying)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ScanColors.frame.withValues(alpha: 0.9),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 42,
                      height: 42,
                      child: CircularProgressIndicator(strokeWidth: 3.5, color: c.accent),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Đang xác thực với máy chủ...',
                      style: AppText.body(14, ScanColors.text, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ControlsAndFeedback extends StatelessWidget {
  const _ControlsAndFeedback({
    super.key,
    required this.vm,
    required this.accent,
    required this.onToggleFlash,
    required this.onSwitchCamera,
    required this.onManualInput,
  });

  final ScanViewModel vm;
  final Color accent;
  final VoidCallback onToggleFlash;
  final VoidCallback onSwitchCamera;
  final VoidCallback onManualInput;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      children: [
        Text(
          vm.cameraActive
              ? 'Đưa mã QR trên màn hình giảng viên vào chính giữa khung quét.'
              : 'Nhấn "Bật camera quét QR" để bắt đầu điểm danh.',
          textAlign: TextAlign.center,
          style: AppText.body(14, ScanColors.muted, height: 1.4),
        ),
        if (vm.phase == ScanPhase.error && vm.error != null) ...[
          const SizedBox(height: 14),
          _ErrorResultCard(
            code: vm.errorCode ?? 'ERROR',
            message: vm.error!,
            dangerColor: c.danger,
            warningColor: c.warning,
          ),
        ],
        const SizedBox(height: 18),
        if (vm.cameraActive) ...[
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Đèn flash',
                  kind: AppButtonKind.secondary,
                  icon: Icons.flash_on_rounded,
                  onTap: onToggleFlash,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'Đổi camera',
                  kind: AppButtonKind.secondary,
                  icon: Icons.cameraswitch_rounded,
                  onTap: onSwitchCamera,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'Tắt camera',
            kind: AppButtonKind.danger,
            icon: Icons.videocam_off_rounded,
            onTap: vm.stopCamera,
          ),
        ] else ...[
          AppButton(
            label: vm.phase == ScanPhase.error ? 'Quét lại mã QR' : 'Bật camera quét QR',
            icon: Icons.qr_code_scanner_rounded,
            loading: vm.phase == ScanPhase.verifying,
            onTap: vm.startCamera,
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onManualInput,
            icon: Icon(Icons.keyboard_alt_outlined, color: accent, size: 18),
            label: Text(
              'Nhập mã QR thủ công (khi thiết bị không có camera)',
              style: AppText.body(13, accent, weight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}

class _ErrorResultCard extends StatelessWidget {
  const _ErrorResultCard({
    required this.code,
    required this.message,
    required this.dangerColor,
    required this.warningColor,
  });

  final String code;
  final String message;
  final Color dangerColor;
  final Color warningColor;

  @override
  Widget build(BuildContext context) {
    final isWarning = code == 'QR_EXPIRED' || code == 'ALREADY_CHECKED_IN';
    final color = isWarning ? warningColor : dangerColor;
    final icon = switch (code) {
      'QR_EXPIRED' => Icons.timer_off_outlined,
      'ALREADY_CHECKED_IN' => Icons.verified_outlined,
      'SESSION_CLOSED' => Icons.lock_outline_rounded,
      'SESSION_NOT_OPEN' => Icons.hourglass_empty_rounded,
      'NOT_ENROLLED' => Icons.person_off_outlined,
      'INVALID_DEVICE' => Icons.phonelink_erase_outlined,
      'NETWORK_ERROR' => Icons.wifi_off_rounded,
      _ => Icons.error_outline_rounded,
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppText.body(14, ScanColors.text, weight: FontWeight.w600, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  _BracketPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 22.0;
    const len = 34.0;
    const r = 14.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = color;
    final path = Path()
      ..moveTo(inset, inset + len)
      ..lineTo(inset, inset + r)
      ..arcToPoint(const Offset(inset + r, inset), radius: const Radius.circular(r))
      ..lineTo(inset + len, inset);
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.rotate(i * math.pi / 2);
      canvas.translate(-size.width / 2, -size.height / 2);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BracketPainter old) => old.color != color;
}

class _SuccessCard extends StatelessWidget {
  const _SuccessCard({super.key, required this.vm});

  final ScanViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = vm.result;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ScanColors.frame,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: c.success.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, color: c.success, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Điểm danh thành công!',
                  style: AppText.display(22, ScanColors.text),
                ),
              ),
              if (r != null)
                StatusChip(
                  label: r.status == AttendanceStatus.present ? 'Đúng giờ' : 'Đi trễ',
                  tone: r.status == AttendanceStatus.present ? ChipTone.success : ChipTone.warning,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Chúc bạn có một buổi học tốt.',
            style: AppText.body(14, ScanColors.muted),
          ),
          const SizedBox(height: 12),
          if (r != null) ...[
            Text(hms(r.checkedAt), style: AppText.mono(28, c.accent, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              '${r.courseName} (${r.courseCode}) · Phòng ${r.room}',
              style: AppText.body(14, ScanColors.text, weight: FontWeight.w500),
            ),
          ],
          const SizedBox(height: 18),
          AppButton(label: 'Xong', onTap: vm.reset),
        ],
      ),
    );
  }
}
