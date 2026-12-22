import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/round_icon_button.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/device_changes_viewmodel.dart';

class DeviceChangesScreen extends StatelessWidget {
  const DeviceChangesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => DeviceChangesViewModel(ctx.read<AuthRepository>(), ctx.read<FaceRepository>()),
      child: const _DeviceChangesView(),
    );
  }
}

class _DeviceChangesView extends StatelessWidget {
  const _DeviceChangesView();

  Future<void> _review(BuildContext context, DeviceChangesViewModel vm, ChangeRequest r,
      {required bool approve}) async {
    final error = await vm.review(r, approve: approve);
    if (!context.mounted) return;
    showToast(
      context,
      error ??
          switch ((approve, r.kind)) {
            (false, _) => 'Đã từ chối yêu cầu của ${r.studentName}.',
            (_, ChangeKind.device) =>
              'Đã duyệt. ${r.studentName} dùng được máy mới, máy cũ bị chặn.',
            (_, ChangeKind.face) => 'Đã duyệt khuôn mặt mới của ${r.studentName}.',
          },
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DeviceChangesViewModel>();
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Quay lại',
                    onTap: () => context.pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Yêu cầu cần duyệt', style: AppText.display(28, c.text, spacing: -0.02)),
              const SizedBox(height: 4),
              Text(
                'Sinh viên muốn đổi điện thoại hoặc đổi khuôn mặt. Hãy gặp trực tiếp sinh viên trước khi duyệt.',
                style: AppText.body(14, c.muted, height: 1.4),
              ),
              const SizedBox(height: 18),
              if (vm.loading)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 3)),
                )
              else if (vm.error != null)
                LoadErrorView(message: vm.error!, onRetry: vm.load)
              else if (vm.items.isEmpty)
                const EmptyState(
                  icon: Icons.verified_user_outlined,
                  title: 'Không có yêu cầu nào',
                  message: 'Yêu cầu đổi điện thoại, đổi khuôn mặt của sinh viên lớp bạn sẽ hiện ở đây.',
                )
              else
                for (final r in vm.items) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.studentName, style: AppText.display(18, c.text)),
                        const SizedBox(height: 2),
                        Text(
                          '${r.studentCode} · gửi lúc ${hm(r.createdAt)} ${dm(r.createdAt)}',
                          style: AppText.mono(12, c.muted),
                        ),
                        const SizedBox(height: 10),
                        StatusChip(
                          label: r.kind == ChangeKind.device ? 'Đổi điện thoại' : 'Đổi khuôn mặt',
                          tone: ChipTone.accent,
                        ),
                        if (r.duplicateOf != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Giống khuôn mặt của ${r.duplicateOf}. Hãy kiểm tra trước khi duyệt, có thể là đăng ký hộ.',
                            style: AppText.body(13, c.danger, height: 1.4, weight: FontWeight.w600),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: AppButton(
                                label: 'Từ chối',
                                kind: AppButtonKind.secondary,
                                height: 44,
                                onTap: vm.busy.contains(r.id)
                                    ? null
                                    : () => _review(context, vm, r, approve: false),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppButton(
                                label: 'Duyệt',
                                height: 44,
                                loading: vm.busy.contains(r.id),
                                onTap: () => _review(context, vm, r, approve: true),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
