import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_morph_grid.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../../face/data/face_capture.dart';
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
        face: ctx.read<FaceRepository>(),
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

  Future<void> _scan(ScanViewModel vm) async {
    var found = false;
    final scanner = MobileScannerController();
    String? token;
    try {
      token = await showDialog<String>(
        context: context,
        builder: (ctx) => Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(title: const Text('Quét mã QR'),
              leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx))),
            body: MobileScanner(
              controller: scanner,
              onDetect: (capture) async {
                if (found || capture.barcodes.isEmpty) return;
                final value = capture.barcodes.first.rawValue;
                if (value == null) return;
                found = true;
                await scanner.stop();
                if (ctx.mounted) Navigator.pop(ctx, value);
              },
            ),
          ),
        ),
      );
    } finally {
      await scanner.dispose();
    }
    if (mounted && token != null) {
      await vm.scanToken(
        token,
        captureFace: () async {
          if (!mounted) return false;
          return await FaceCapture.instance.capture(context) != null;
        },
      );
    }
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
            'Tài khoản chưa có khuôn mặt. Bạn có thể đăng ký ngay hoặc dùng mã QR vừa quét để điểm danh.',
            style: AppText.body(14, ScanColors.muted, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Điểm danh bằng QR', style: AppText.body(14, ScanColors.muted)),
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
      if (choice == true) {
        vm.reset();
        if (mounted) context.push('/face');
      } else if (choice == false) {
        vm.continueWithQr();
      } else {
        vm.reset();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScanViewModel>();
    final c = context.colors;
    if (vm.phase == ScanPhase.needFace) _askFace(vm);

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
                Text('Điểm danh', style: AppText.display(32, ScanColors.text, spacing: -0.02)),
                const SizedBox(height: 4),
                Text(
                  s == null ? 'Hiện không có lớp đang diễn ra' : '${s.courseName} · ${s.room}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, ScanColors.muted),
                ),
                const SizedBox(height: 28),
                Center(
                  child: _Frame(
                    verifying: vm.phase == ScanPhase.verifying,
                    success: success,
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOut,
                  child: success
                      ? _SuccessCard(key: const ValueKey('ok'), vm: vm)
                      : Column(
                          key: const ValueKey('idle'),
                          children: [
                            Text(
                              vm.phase == ScanPhase.verifying
                                  ? 'Đang xác thực khuôn mặt, giữ yên máy.'
                                  : 'Đưa mã QR của giảng viên vào khung.',
                              textAlign: TextAlign.center,
                              style: AppText.body(15, ScanColors.muted),
                            ),
                            if (vm.phase == ScanPhase.error && vm.error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                vm.error!,
                                textAlign: TextAlign.center,
                                style: AppText.body(14, c.danger, weight: FontWeight.w600),
                              ),
                            ],
                            const SizedBox(height: 20),
                            AppButton(
                              label: 'Quét mã QR',
                              icon: Icons.qr_code_scanner_rounded,
                              loading: vm.phase == ScanPhase.verifying,
                              onTap: () => _scan(vm),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Quét mã giảng viên đang hiển thị. Nếu đã đăng ký, bạn sẽ chụp khuôn mặt để xác minh.',
                              textAlign: TextAlign.center,
                              style: AppText.body(12, ScanColors.muted, height: 1.4),
                            ),
                          ],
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

class _Frame extends StatelessWidget {
  const _Frame({required this.verifying, required this.success});

  final bool verifying;
  final bool success;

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
          CustomPaint(
            size: const Size(310, 310),
            painter: _BracketPainter(success ? c.accent : ScanColors.text),
          ),
          QrMorphGrid(
            success: success,
            baseColor: ScanColors.text,
            accent: c.accent,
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
                      'Xác thực khuôn mặt',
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
