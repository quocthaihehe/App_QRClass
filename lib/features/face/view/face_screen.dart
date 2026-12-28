import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/small_buttons.dart';
import '../data/face_capture.dart';
import '../viewmodel/face_viewmodel.dart';

/// Sinh viên đăng ký khuôn mặt, hoặc xin đổi khuôn mặt đã đăng ký.
class FaceScreen extends StatelessWidget {
  const FaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => FaceViewModel(context.read()),
      child: const _FaceView(),
    );
  }
}

class _FaceView extends StatelessWidget {
  const _FaceView();

  /// Mở camera chụp khuôn mặt, chụp được thì gửi lên máy chủ.
  Future<void> _register(BuildContext context, FaceViewModel vm) async {
    final face = await captureFace(context);
    if (face != null) await vm.register(face);
  }

  /// Câu giải thích dưới tiêu đề.
  String _hint(FaceViewModel vm) {
    if (vm.phase != FacePhase.registered) {
      return 'Ảnh không được gửi lên máy chủ. App chỉ gửi dãy số đặc trưng của khuôn mặt, '
          'và máy chủ mã hóa dãy số này khi lưu.';
    }
    if (vm.changeRequested) {
      return 'Đã gửi yêu cầu đổi khuôn mặt. Khuôn mặt cũ vẫn dùng được đến khi giảng viên đồng ý.';
    }
    return 'Từ giờ mỗi lần điểm danh sẽ được đối chiếu với khuôn mặt này.';
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FaceViewModel>();
    final c = context.colors;
    final done = vm.phase == FacePhase.registered; // đã đăng ký
    final saving = vm.phase == FacePhase.capturing; // đang lưu

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // chữ trắng trên thanh trạng thái vì nền tối
      child: Scaffold(
        backgroundColor: ScanColors.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              children: [
                const BackCircleButton(dark: true),
                const Spacer(),

                // Hình tròn ở giữa: khuôn mặt, hoặc dấu tick khi đã đăng ký
                Stack(
                  alignment: Alignment.center,
                  children: [
                    CountdownRing(
                      progress: done ? 1 : 0,
                      color: c.accent,
                      track: ScanColors.frame,
                      size: 250,
                      stroke: 8,
                    ),
                    CircleAvatar(
                      radius: 100,
                      backgroundColor: ScanColors.frame,
                      child: Icon(
                        done ? Icons.check_rounded : Icons.face_retouching_natural_rounded,
                        size: 90,
                        color: done ? c.accent : ScanColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Tiêu đề và giải thích
                Text(
                  done ? 'Đã đăng ký khuôn mặt' : 'Đăng ký khuôn mặt',
                  textAlign: TextAlign.center,
                  style: AppText.display(26, ScanColors.text, spacing: -0.02),
                ),
                const SizedBox(height: 8),
                Text(
                  _hint(vm),
                  textAlign: TextAlign.center,
                  style: AppText.body(14, ScanColors.muted, height: 1.45),
                ),
                const Spacer(),

                // Thông báo lỗi
                if (vm.error != null) ...[
                  Text(
                    vm.error!,
                    textAlign: TextAlign.center,
                    style: AppText.body(13, c.danger, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                ],

                // Đã đăng ký: nút Xong và nút xin đổi. Chưa đăng ký: nút bắt đầu
                if (done) ...[
                  AppButton(label: 'Xong', onTap: () => context.pop()),
                  const SizedBox(height: 10),
                  AppButton(
                    label: vm.changeRequested ? 'Đang chờ giảng viên duyệt' : 'Xin đổi khuôn mặt',
                    kind: AppButtonKind.secondary,
                    onTap: vm.changeRequested ? null : vm.requestChange,
                  ),
                ] else
                  AppButton(
                    label: 'Bắt đầu đăng ký',
                    loading: saving,
                    // Chưa biết trạng thái (đang tải) thì chưa cho bấm
                    onTap: vm.phase == FacePhase.notRegistered ? () => _register(context, vm) : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
