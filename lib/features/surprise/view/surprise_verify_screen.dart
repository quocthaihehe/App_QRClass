import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/surprise_check.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/surprise_verify_viewmodel.dart';

class SurpriseVerifyScreen extends StatelessWidget {
  const SurpriseVerifyScreen({super.key, required this.checkId, required this.user});

  final String checkId;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => SurpriseVerifyViewModel(
        checkId: checkId,
        user: user,
        surpriseChecks: ctx.read<SurpriseCheckRepository>(),
        face: ctx.read<FaceRepository>(),
      ),
      child: const _SurpriseVerifyView(),
    );
  }
}

class _SurpriseVerifyView extends StatefulWidget {
  const _SurpriseVerifyView();

  @override
  State<_SurpriseVerifyView> createState() => _SurpriseVerifyViewState();
}

class _SurpriseVerifyViewState extends State<_SurpriseVerifyView> {
  bool _dialogOpen = false;

  void _askFace(SurpriseVerifyViewModel vm) {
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
            'Điểm danh bất ngờ yêu cầu xác thực khuôn mặt trong 60 giây. Bạn có thể đăng ký ngay hoặc bỏ qua để chạy thử.',
            style: AppText.body(14, ScanColors.muted, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Bỏ qua (thử)', style: AppText.body(14, ScanColors.muted)),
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
        vm.dismissNeedFace();
        if (mounted) context.push('/face');
      } else if (choice == false) {
        vm.verify(skipFace: true);
      } else {
        vm.dismissNeedFace();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SurpriseVerifyViewModel>();
    final c = context.colors;
    if (vm.phase == SurpriseVerifyPhase.needFace) _askFace(vm);

    final check = vm.check;
    final done = vm.phase == SurpriseVerifyPhase.success;
    final expired = vm.phase == SurpriseVerifyPhase.expired;
    final verifying = vm.phase == SurpriseVerifyPhase.verifying;
    final duration = check?.durationSeconds ?? SurpriseCheck.defaultDurationSeconds;
    final progress = duration <= 0 ? 0.0 : (vm.secondsLeft / duration).clamp(0.0, 1.0);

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
                Row(
                  children: [
                    Pressable(
                      onTap: () => context.pop(),
                      scale: 0.9,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: ScanColors.frame,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back_rounded,
                            color: ScanColors.text, size: 22),
                      ),
                    ),
                    const Spacer(),
                    if (check != null)
                      StatusChip(
                        label: done
                            ? 'Đã xác thực'
                            : (expired ? 'Hết giờ' : 'Còn ${vm.secondsLeft}s'),
                        tone: done
                            ? ChipTone.success
                            : (expired ? ChipTone.danger : ChipTone.warning),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Điểm danh bất ngờ',
                  style: AppText.display(28, ScanColors.text, spacing: -0.02),
                ),
                const SizedBox(height: 4),
                Text(
                  check == null
                      ? 'Đang tải thông tin...'
                      : '${check.courseName} · Phòng ${check.room}',
                  style: AppText.body(14, ScanColors.muted),
                ),
                const Spacer(),
                Center(
                  child: SizedBox(
                    width: 240,
                    height: 240,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CountdownRing(
                          progress: done ? 1.0 : (expired ? 0.0 : progress),
                          color: done
                              ? c.success
                              : (expired ? c.danger : c.accent),
                          track: ScanColors.frame,
                          size: 240,
                          stroke: 10,
                        ),
                        Container(
                          width: 192,
                          height: 192,
                          decoration: const BoxDecoration(
                            color: ScanColors.frame,
                            shape: BoxShape.circle,
                          ),
                          child: verifying
                              ? Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3.5,
                                    color: c.accent,
                                  ),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      done
                                          ? Icons.verified_user_rounded
                                          : (expired
                                              ? Icons.timer_off_outlined
                                              : Icons.face_retouching_natural_rounded),
                                      size: 62,
                                      color: done
                                          ? c.success
                                          : (expired ? c.danger : c.accent),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      done
                                          ? (vm.verifiedAt != null
                                              ? hms(vm.verifiedAt!)
                                              : 'Hoàn tất')
                                          : vm.countdownText,
                                      style: AppText.mono(
                                        26,
                                        ScanColors.text,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Center(
                  child: Text(
                    done
                        ? 'Đã xác thực khuôn mặt'
                        : expired
                            ? 'Đã hết 60 giây xác thực'
                            : verifying
                                ? 'Đang đối chiếu khuôn mặt...'
                                : 'Giảng viên yêu cầu xác thực có mặt giữa giờ',
                    textAlign: TextAlign.center,
                    style: AppText.display(22, ScanColors.text, spacing: -0.01),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    done
                        ? 'Kết quả đã được gửi trực tiếp đến giảng viên ${check?.lecturerName ?? ''}.'
                        : expired
                            ? 'Liên hệ giảng viên nếu bạn gặp sự cố khi xác thực.'
                            : 'Hoàn tất xác thực khuôn mặt trước khi đồng hồ về 00:00.',
                    textAlign: TextAlign.center,
                    style: AppText.body(14, ScanColors.muted, height: 1.45),
                  ),
                ),
                if (vm.error != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      vm.error!,
                      textAlign: TextAlign.center,
                      style: AppText.body(14, c.danger, weight: FontWeight.w600),
                    ),
                  ),
                ],
                const Spacer(),
                if (done || expired)
                  AppButton(
                    label: 'Quay lại',
                    kind: done ? AppButtonKind.primary : AppButtonKind.secondary,
                    onTap: () => context.pop(),
                  )
                else
                  AppButton(
                    label: verifying ? 'Đang xác thực...' : 'Xác thực khuôn mặt ngay',
                    icon: Icons.face_rounded,
                    loading: verifying,
                    onTap: vm.phase == SurpriseVerifyPhase.loading ? null : vm.verify,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
