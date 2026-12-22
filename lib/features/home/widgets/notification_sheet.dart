import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../viewmodel/notifications_viewmodel.dart';

Future<void> showNotificationSheet(BuildContext context, NotificationsViewModel vm) async {
  vm.load();
  final picked = await showModalBottomSheet<Note>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => _NotificationSheet(vm: vm),
  );
  if (picked?.route == null || !context.mounted) return;
  if (picked!.tab) {
    context.go(picked.route!);
  } else {
    context.push(picked.route!);
  }
}

class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet({required this.vm});

  final NotificationsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: ListenableBuilder(
        listenable: vm,
        builder: (context, _) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Text('Thông báo', style: AppText.display(22, c.text)),
            const SizedBox(height: 14),
            if (vm.loading)
              const LoadingView()
            else if (!vm.hasData)
              LoadErrorView(message: vm.loadError ?? '', onRetry: vm.load)
            else if (vm.notes.isEmpty)
              const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Chưa có thông báo mới',
                message: 'Kết quả duyệt đơn nghỉ và điểm danh bất ngờ sẽ hiện ở đây.',
              )
            else
              for (final n in vm.notes) ...[
                AppCard(
                  color: c.bg,
                  onTap: n.route == null ? null : () => Navigator.of(context).pop(n),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.title, style: AppText.body(14, c.text, height: 1.4)),
                      const SizedBox(height: 6),
                      Text(
                        n.time,
                        style: AppText.mono(
                          12,
                          n.needsAction ? c.accent : c.muted,
                          weight: n.needsAction ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}
