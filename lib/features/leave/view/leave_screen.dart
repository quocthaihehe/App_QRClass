import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/leave_request.dart';
import '../viewmodel/leave_viewmodel.dart';
import '../widgets/leave_card.dart';
import '../widgets/leave_form_sheet.dart';

/// Màn đơn nghỉ: sinh viên xem và tạo đơn, giảng viên duyệt đơn.
class LeaveScreen extends StatelessWidget {
  const LeaveScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LeaveViewModel(user, context.read(), context.read()),
      child: const _LeaveView(),
    );
  }
}

class _LeaveView extends StatelessWidget {
  const _LeaveView();

  /// Giảng viên bấm Duyệt hoặc Từ chối, xong thì hiện thông báo.
  void _review(BuildContext context, LeaveViewModel vm, LeaveRequest request, bool approved) {
    runWithToast(context, () async {
      await vm.review(request, approved: approved);
      final action = approved ? 'Đã duyệt' : 'Đã từ chối';
      return '$action đơn của ${request.studentName}';
    });
  }

  /// Câu hiện khi danh sách trống.
  String _emptyTitle(LeaveViewModel vm) {
    if (vm.isStudent) return 'Chưa có đơn nào';
    return vm.showPending ? 'Không còn đơn chờ duyệt' : 'Chưa xử lý đơn nào';
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LeaveViewModel>();
    final c = context.colors;
    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            const BackCircleButton(),
            const SizedBox(height: 18),
            // Tiêu đề và nút tạo đơn của sinh viên
            Row(
              children: [
                Expanded(
                  child: Text(
                    vm.isStudent ? 'Nghỉ phép' : 'Duyệt đơn',
                    style: AppText.display(32, c.text, spacing: -0.02),
                  ),
                ),
                if (vm.isStudent)
                  PillButton(label: '+ Tạo đơn', onTap: () => showLeaveFormSheet(context)),
              ],
            ),
            const SizedBox(height: 16),

            // Hai thẻ của giảng viên
            if (!vm.isStudent) ...[
              SegmentedBar(
                labels: ['Chờ duyệt (${vm.pendingCount})', 'Đã xử lý'],
                selected: vm.showPending ? 0 : 1,
                onChanged: (i) => vm.setTab(i == 0),
              ),
              const SizedBox(height: 16),
            ],

            // Danh sách đơn
            if (vm.loading)
              const LoadingView()
            else if (vm.error != null)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Không tải được đơn nghỉ',
                message: vm.error,
              )
            else if (vm.visible.isEmpty)
              EmptyState(
                icon: Icons.mark_email_read_outlined,
                title: _emptyTitle(vm),
                message: vm.isStudent ? 'Bấm "Tạo đơn" khi cần xin nghỉ một buổi học.' : null,
              )
            else
              for (final request in vm.visible) ...[
                LeaveCard(
                  request: request,
                  forLecturer: !vm.isStudent,
                  onReview: (approved) => _review(context, vm, request, approved),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}
