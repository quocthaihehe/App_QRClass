import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/network_status.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_camera_view.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../../face/face_capture.dart';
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
        network: ctx.read<NetworkStatus>(),
        captureFace: (limit) => ctx.read<FaceCapture>().capture(context, limit: limit),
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
  bool _dialogOpen = false;
  bool _wasVisible = false;

  /// Mỗi lần mở thẻ này thì hỏi lại lớp đang học, vì màn hình được giữ sống khi sang thẻ khác.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_wasVisible) context.read<ScanViewModel>().refresh();
    _wasVisible = visible;
  }

  void _askFace(ScanViewModel vm) {
    if (_dialogOpen) return;
    _dialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final accent = context.colors.accent;
      final choice = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: ScanColors.frame,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            'Chưa đăng ký khuôn mặt',
            style: AppText.display(20, ScanColors.text),
          ),
          content: Text(
            'Điểm danh cần xác thực khuôn mặt để tránh điểm danh hộ. Đăng ký một lần, mất chưa tới một phút, rồi quét lại mã.',
            style: AppText.body(14, ScanColors.muted, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Để sau', style: AppText.body(14, ScanColors.muted)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                'Đăng ký ngay',
                style: AppText.body(14, accent, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
      _dialogOpen = false;
      if (!mounted) return;
      vm.reset();
      if (choice == true) unawaited(context.push('/face'));
    });
  }

  void _onDetect(ScanViewModel vm, String raw) {
    HapticFeedback.mediumImpact();
    vm.onScanned(raw);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScanViewModel>();
    // Tab không hiển thị (StatefulShellRoute giữ màn hình trong IndexedStack)
    // thì tắt camera.
    final visible = TickerMode.valuesOf(context).enabled;
    if (vm.phase == ScanPhase.needFace) _askFace(vm);

    final success = vm.phase == ScanPhase.success;
    final failed = vm.phase == ScanPhase.error;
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
                Text('Điểm danh', style: AppText.display(32, ScanColors.text, spacing: -0.02)),
                const SizedBox(height: 4),
                Text(
                  s == null ? 'Quét mã đang chiếu trong lớp' : '${s.courseName} · ${s.room}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, ScanColors.muted),
                ),
                const SizedBox(height: 28),
                Center(
                  child: _Frame(
                    verifying: vm.phase == ScanPhase.verifying,
                    success: success,
                    camera: success || failed
                        ? null
                        : QrCameraView(
                            active: visible && vm.scanning,
                            onDetect: (raw) => _onDetect(vm, raw),
                          ),
                  ),
                ),
                const SizedBox(height: 24),
                if (success)
                  _SuccessCard(vm: vm)
                else if (failed)
                  _ErrorCard(vm: vm)
                else
                  Column(
                    children: [
                      Text(
                        vm.phase == ScanPhase.verifying
                            ? 'Đang gửi lượt điểm danh, giữ yên máy.'
                            : 'Đưa mã QR trên màn chiếu vào khung.',
                        textAlign: TextAlign.center,
                        style: AppText.body(15, ScanColors.muted),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.verifying, required this.success, this.camera});

  final bool verifying;
  final bool success;

  /// Khung camera khi đang chờ quét; null thì hiện biểu tượng kết quả.
  final Widget? camera;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 310,
      height: 310,
      decoration: BoxDecoration(
        color: ScanColors.frame,
        borderRadius: BorderRadius.circular(36),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (camera != null)
            Positioned.fill(child: camera!)
          else
            Icon(
              success ? Icons.check_rounded : Icons.qr_code_2_rounded,
              size: 140,
              color: success ? c.accent : ScanColors.muted,
            ),
          IgnorePointer(
            child: CustomPaint(
              size: const Size(310, 310),
              painter: _BracketPainter(success ? c.accent : ScanColors.text),
            ),
          ),
          if (verifying)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ScanColors.frame.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(36),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(strokeWidth: 3.5, color: c.accent),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Đang xác thực',
                      style: AppText.body(15, ScanColors.text, weight: FontWeight.w600),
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
      ..strokeWidth = 3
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

/// Màn kết quả khi không điểm danh được: mỗi mã lỗi một tiêu đề và câu giải thích riêng.
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.vm});

  final ScanViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final info = vm.errorInfo;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ScanColors.frame,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.danger.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(info.icon, color: c.danger, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(info.title, style: AppText.display(20, ScanColors.text)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(info.message, style: AppText.body(14, ScanColors.muted, height: 1.45)),
          if (vm.errorCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Mã lỗi: ${vm.errorCode}',
                style: AppText.mono(11, ScanColors.muted.withValues(alpha: 0.7)),
              ),
            ),
          const SizedBox(height: 18),
          if (vm.canRetryFace) ...[
            AppButton(label: 'Chụp lại khuôn mặt', icon: Icons.face_rounded, onTap: vm.retryFace),
            const SizedBox(height: 10),
          ],
          AppButton(
            label: info.action,
            icon: info.retryable ? Icons.qr_code_scanner_rounded : null,
            kind: info.retryable && !vm.canRetryFace ? AppButtonKind.primary : AppButtonKind.secondary,
            onTap: vm.reset,
          ),
        ],
      ),
    );
  }
}

class _SuccessCard extends StatelessWidget {
  const _SuccessCard({required this.vm});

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
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Đã có mặt', style: AppText.display(24, ScanColors.text)),
              const Spacer(),
              if (r != null)
                StatusChip(
                  label: r.status == AttendanceStatus.present ? 'Đúng giờ' : 'Đi trễ',
                  tone: r.status == AttendanceStatus.present ? ChipTone.success : ChipTone.warning,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (r != null) ...[
            Text(hms(r.checkedAt), style: AppText.mono(30, c.accent, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              '${r.courseName} · ${r.room}',
              style: AppText.body(14, ScanColors.muted),
            ),
          ],
          const SizedBox(height: 18),
          AppButton(label: 'Xong', onTap: vm.reset),
        ],
      ),
    );
  }
}
