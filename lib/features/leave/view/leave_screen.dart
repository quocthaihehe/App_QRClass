import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/load_error.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/leave_viewmodel.dart';
import '../widgets/leave_card.dart';
import '../widgets/leave_form_sheet.dart';
import '../widgets/reject_sheet.dart';

class LeaveScreen extends StatelessWidget {
  const LeaveScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => LeaveViewModel(user: user, leaves: ctx.read<LeaveRepository>()),
      child: const _LeaveView(),
    );
  }
}

class _LeaveView extends StatelessWidget {
  const _LeaveView();

  Future<void> _approve(BuildContext context, LeaveViewModel vm, LeaveRequest r) async {
    final error = await vm.review(r, approved: true);
    if (context.mounted) showToast(context, error ?? 'Đã duyệt đơn của ${r.studentName}');
  }

  Future<void> _reject(BuildContext context, LeaveViewModel vm, LeaveRequest r) async {
    final note = await showRejectSheet(context, r);
    if (note == null) return;
    final error = await vm.review(r, approved: false, note: note);
    if (context.mounted) showToast(context, error ?? 'Đã từ chối đơn của ${r.studentName}');
  }

  Future<void> _cancel(BuildContext context, LeaveViewModel vm, LeaveRequest r) async {
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Rút đơn này?', style: AppText.display(20, c.text)),
        content: Text(
          'Đơn nghỉ môn ${r.courseName} sẽ bị xóa, giảng viên không còn thấy nữa.',
          style: AppText.body(14, c.muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Giữ lại', style: AppText.body(14, c.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Rút đơn', style: AppText.body(14, c.danger, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final error = await vm.cancel(r);
    if (context.mounted) showToast(context, error ?? 'Đã rút đơn');
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LeaveViewModel>();
    final c = context.colors;
    final items = vm.visible;

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: RefreshIndicator(
          onRefresh: vm.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      vm.isStudent ? 'Nghỉ phép' : 'Duyệt đơn',
                      style: AppText.display(32, c.text, spacing: -0.02),
                    ),
                  ),
                  if (vm.isStudent)
                    Pressable(
                      onTap: () => showLeaveFormSheet(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        decoration: BoxDecoration(
                          color: c.accent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded, size: 18, color: c.onAccent),
                            const SizedBox(width: 4),
                            Text(
                              'Tạo đơn',
                              style: AppText.body(14, c.onAccent, weight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (!vm.isStudent) ...[
                _Segmented(
                  leftLabel: 'Chờ duyệt (${vm.pending.length})',
                  rightLabel: 'Đã xử lý',
                  leftSelected: vm.showPending,
                  onChanged: vm.setTab,
                ),
                const SizedBox(height: 16),
              ],
              if (vm.hasData && vm.loadError != null)
                StaleNotice(message: vm.loadError!, onRetry: vm.load),
              if (vm.loading)
                const LoadingView()
              else if (!vm.hasData)
                LoadErrorView(message: vm.loadError ?? '', onRetry: vm.load)
              else if (items.isEmpty)
                EmptyState(
                  icon: Icons.mark_email_read_outlined,
                  title: vm.isStudent
                      ? 'Chưa có đơn nào'
                      : (vm.showPending ? 'Không còn đơn chờ duyệt' : 'Chưa xử lý đơn nào'),
                  message: vm.isStudent ? 'Bấm "Tạo đơn" khi cần xin nghỉ một buổi học.' : null,
                )
              else
                for (final r in items) ...[
                  LeaveCard(
                    request: r,
                    showStudent: !vm.isStudent,
                    busy: vm.busy.contains(r.id),
                    onApprove: vm.isStudent ? null : () => _approve(context, vm, r),
                    onReject: vm.isStudent ? null : () => _reject(context, vm, r),
                    onCancel: vm.isStudent ? () => _cancel(context, vm, r) : null,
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

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.leftLabel,
    required this.rightLabel,
    required this.leftSelected,
    required this.onChanged,
  });

  final String leftLabel;
  final String rightLabel;
  final bool leftSelected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget seg(String label, bool selected, bool value) => Expanded(
          child: Pressable(
            onTap: () => onChanged(value),
            scale: 0.97,
            child: Container(
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? c.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                label,
                style: AppText.body(14, selected ? c.onAccent : c.muted, weight: FontWeight.w600),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [seg(leftLabel, leftSelected, true), seg(rightLabel, !leftSelected, false)]),
    );
  }
}
