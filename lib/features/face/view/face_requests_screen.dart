import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/app_user.dart';
import '../viewmodel/face_requests_viewmodel.dart';

/// Giảng viên duyệt yêu cầu đổi khuôn mặt của sinh viên.
class FaceRequestsScreen extends StatelessWidget {
  const FaceRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => FaceRequestsViewModel(context.read()),
      child: const _FaceRequestsView(),
    );
  }
}

class _FaceRequestsView extends StatelessWidget {
  const _FaceRequestsView();

  /// Đồng ý hoặc từ chối, xong thì hiện thông báo.
  void _review(BuildContext context, AppUser student, bool approved) {
    runWithToast(context, () async {
      await context.read<FaceRequestsViewModel>().review(student, approved: approved);
      return approved
          ? '${student.name} có thể đăng ký khuôn mặt mới'
          : 'Đã từ chối yêu cầu của ${student.name}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FaceRequestsViewModel>();
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: vm.load, // kéo xuống để tải lại
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(), // danh sách ngắn vẫn kéo được
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              const BackCircleButton(),
              const SizedBox(height: 18),
              Text('Yêu cầu đổi khuôn mặt', style: AppText.display(28, c.text, spacing: -0.02)),
              const SizedBox(height: 4),
              Text(
                'Đồng ý sẽ xóa khuôn mặt cũ. Hãy xác nhận đúng người trước khi duyệt.',
                style: AppText.body(14, c.muted, height: 1.4),
              ),
              const SizedBox(height: 18),
              if (vm.loading)
                const LoadingView()
              else if (vm.error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Không tải được yêu cầu',
                  message: vm.error,
                )
              else if (vm.students.isEmpty)
                const EmptyState(
                  icon: Icons.face_retouching_natural_rounded,
                  title: 'Không có yêu cầu nào',
                )
              else
                for (final student in vm.students) ...[
                  _requestCard(context, student),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }

  /// Thẻ của một sinh viên: tên, mã số và hai nút.
  Widget _requestCard(BuildContext context, AppUser student) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(student.name, style: AppText.display(16, c.text, weight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(student.code, style: AppText.mono(12, c.muted)),
          const SizedBox(height: 14),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: AppButton(
                  label: 'Từ chối',
                  height: 46,
                  kind: AppButtonKind.danger,
                  onTap: () => _review(context, student, false),
                ),
              ),
              Expanded(
                child: AppButton(
                  label: 'Đồng ý',
                  height: 46,
                  onTap: () => _review(context, student, true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
