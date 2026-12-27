import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/attendees_viewmodel.dart';

class AttendeesScreen extends StatelessWidget {
  const AttendeesScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => AttendeesViewModel(
        sessionId: sessionId,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
      ),
      child: const _AttendeesView(),
    );
  }
}

class _AttendeesView extends StatelessWidget {
  const _AttendeesView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AttendeesViewModel>();
    final c = context.colors;
    final s = vm.session;
    final total = vm.rows.length;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                Pressable(
                  onTap: () => context.pop(),
                  scale: 0.9,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                    child: Icon(Icons.arrow_back_rounded, color: c.text, size: 22),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Danh sách điểm danh', style: AppText.display(28, c.text, spacing: -0.02)),
            const SizedBox(height: 4),
            Text(
              s == null ? '' : '${s.courseName} · ${dm(s.start)} · ${hm(s.start)}',
              style: AppText.body(15, c.muted),
            ),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CountdownRing(
                    progress: total == 0 ? 0 : vm.presentCount / total,
                    color: c.accent,
                    track: c.line,
                    size: 56,
                    stroke: 6,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${vm.presentCount}/$total có mặt',
                          style: AppText.display(22, c.text, weight: FontWeight.w800),
                        ),
                        Text('Chạm vào một dòng để chỉnh tay.', style: AppText.body(13, c.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (vm.loading)
              const SizedBox(height: 120)
            else if (vm.rows.isEmpty)
              const EmptyState(icon: Icons.groups_2_outlined, title: 'Chưa có danh sách lớp')
            else
              for (final row in vm.rows) ...[
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: () => _edit(context, vm, row),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
                        child: Text(
                          row.student.initials,
                          style: AppText.display(13, c.accent),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.student.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(15, c.text, weight: FontWeight.w600),
                            ),
                            Text(row.student.code, style: AppText.mono(12, c.muted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          StatusChip(
                            label: !row.present
                                ? 'Vắng'
                                : (row.record!.status == AttendanceStatus.late ? 'Trễ' : 'Có mặt'),
                            tone: !row.present
                                ? ChipTone.danger
                                : (row.record!.status == AttendanceStatus.late
                                    ? ChipTone.warning
                                    : ChipTone.success),
                          ),
                          if (row.record != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              hms(row.record!.checkedAt),
                              style: AppText.mono(11, c.muted),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 10),
            AppButton(
              label: 'Giả lập thêm 1 sinh viên quét',
              icon: Icons.person_add_alt_1_rounded,
              kind: AppButtonKind.secondary,
              onTap: () async {
                String message;
                try {
                  final who = await vm.simulateOne();
                  message = who == null ? 'Cả lớp đã có mặt' : '${who.name} vừa điểm danh';
                } catch (e) {
                  message = e.toString();
                }
                if (context.mounted) showToast(context, message);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setPresent(
    BuildContext context,
    AttendeesViewModel vm,
    AttendeeRow row,
    bool present,
  ) async {
    try {
      await vm.setPresent(row.student, present);
    } on AttendanceException catch (e) {
      if (context.mounted) showToast(context, e.message);
    }
  }

  Future<void> _edit(BuildContext context, AttendeesViewModel vm, AttendeeRow row) {
    final c = context.colors;
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row.student.name, style: AppText.display(20, c.text)),
            const SizedBox(height: 4),
            Text(row.student.code, style: AppText.mono(13, c.muted)),
            const SizedBox(height: 18),
            if (row.present)
              AppButton(
                label: 'Bỏ đánh dấu có mặt',
                kind: AppButtonKind.danger,
                onTap: () {
                  _setPresent(context, vm, row, false);
                  Navigator.of(ctx).pop();
                },
              )
            else
              AppButton(
                label: 'Đánh dấu có mặt',
                onTap: () {
                  _setPresent(context, vm, row, true);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}
