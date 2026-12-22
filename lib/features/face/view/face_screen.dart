import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/round_icon_button.dart';
import '../../../data/models/app_user.dart';
import '../../../data/repositories/repositories.dart';
import '../face_capture.dart';
import '../viewmodel/face_viewmodel.dart';

class FaceScreen extends StatelessWidget {
  const FaceScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => FaceViewModel(user: user, face: ctx.read<FaceRepository>()),
      child: const _FaceView(),
    );
  }
}

class _FaceView extends StatelessWidget {
  const _FaceView();

  Future<void> _capture(BuildContext context, FaceViewModel vm) async {
    final face = await context.read<FaceCapture>().capture(context, register: true);
    if (face != null) await vm.save(face);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FaceViewModel>();
    final c = context.colors;
    final status = vm.status;
    final done = status?.registered ?? false;
    final pending = status?.changePending ?? false;

    final String title = switch ((vm.busy, done, pending)) {
      (true, _, _) => status == null ? 'Đang tải' : 'Đang lưu khuôn mặt',
      (_, _, true) => 'Đang chờ duyệt',
      (_, true, _) => 'Đã đăng ký khuôn mặt',
      _ => 'Đăng ký khuôn mặt',
    };
    final String hint = pending && !done
        ? 'Khuôn mặt này giống với một tài khoản khác nên giảng viên cần xem lại. Bạn chưa điểm danh được cho tới khi được duyệt.'
        : pending
            ? 'Giảng viên cần duyệt khuôn mặt mới. Trong lúc chờ, bạn vẫn điểm danh bằng khuôn mặt cũ.'
        : done
            ? 'Mỗi lần điểm danh sẽ được đối chiếu với khuôn mặt này. Đăng ký lại thì phải chờ giảng viên duyệt.'
            : 'Ở chỗ đủ sáng, bỏ khẩu trang, nhìn thẳng rồi quay đầu sang hai bên theo hướng dẫn. Ảnh không được lưu và không gửi đi.';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: ScanColors.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RoundIconButton.onDark(
                    icon: Icons.arrow_back_rounded,
                    label: 'Quay lại',
                    onTap: () => context.pop(),
                  ),
                const Spacer(),
                Center(
                  child: SizedBox(
                    width: 270,
                    height: 270,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(270, 270),
                          painter: _StepRing(
                            doneSteps: done ? 3 : 0,
                            active: vm.busy,
                            color: c.accent,
                            track: ScanColors.frame,
                          ),
                        ),
                        Container(
                          width: 210,
                          height: 210,
                          decoration: const BoxDecoration(
                            color: ScanColors.frame,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            done ? Icons.check_rounded : Icons.face_retouching_natural_rounded,
                            size: done ? 96 : 88,
                            color: done ? c.accent : ScanColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Center(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppText.display(26, ScanColors.text, spacing: -0.02),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: AppText.body(14, ScanColors.muted, height: 1.45),
                  ),
                ),
                const Spacer(),
                if (vm.error != null) ...[
                  Center(
                    child: Text(
                      vm.error!,
                      textAlign: TextAlign.center,
                      style: AppText.body(14, c.danger),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (status == null)
                  AppButton(label: 'Thử lại', loading: vm.busy, onTap: vm.load)
                else ...[
                  if (done) ...[
                    AppButton(label: 'Xong', onTap: () => context.pop()),
                    const SizedBox(height: 10),
                  ],
                  AppButton(
                    label: done || pending ? 'Đăng ký lại' : 'Bắt đầu đăng ký',
                    kind: done || pending ? AppButtonKind.secondary : AppButtonKind.primary,
                    loading: vm.busy,
                    onTap: () => _capture(context, vm),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Vòng 3 cung, mỗi cung ứng với một bước. Cung đang làm sẽ chạy đầy dần.
class _StepRing extends CustomPainter {
  const _StepRing({
    required this.doneSteps,
    required this.active,
    required this.color,
    required this.track,
  });

  final int doneSteps;
  final bool active;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    const gap = 0.35;
    const sweep = (math.pi * 2 - gap * 3) / 3;
    for (var i = 0; i < 3; i++) {
      Color col;
      if (i < doneSteps) {
        col = color;
      } else if (i == doneSteps && active) {
        col = color.withValues(alpha: 0.5);
      } else {
        col = track;
      }
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = col;
      canvas.drawArc(rect, -math.pi / 2 + gap / 2 + i * (sweep + gap), sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(_StepRing old) =>
      old.doneSteps != doneSteps || old.active != active || old.color != color || old.track != track;
}
