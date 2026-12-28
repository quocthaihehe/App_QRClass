import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/toast.dart';
import '../viewmodel/attendees_viewmodel.dart';

/// Danh sách điểm danh của một buổi học (giảng viên).
class AttendeesScreen extends StatelessWidget {
  const AttendeesScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AttendeesViewModel(
        sessionId,
        context.read(),
        context.read(),
        context.read(),
        context.read(),
      ),
      child: const _AttendeesView(),
    );
  }
}

class _AttendeesView extends StatelessWidget {
  const _AttendeesView();

  /// Chạm vào một sinh viên: mở bảng để đánh dấu hoặc bỏ đánh dấu có mặt.
  void _edit(BuildContext context, AttendeesViewModel vm, AttendeeRow row) {
    final c = context.colors;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(row.student.name, style: AppText.display(20, c.text)),
            const SizedBox(height: 4),
            Text(row.student.code, style: AppText.mono(13, c.muted)),
            const SizedBox(height: 18),
            AppButton(
              label: row.present ? 'Bỏ đánh dấu có mặt' : 'Đánh dấu có mặt',
              kind: row.present ? AppButtonKind.danger : AppButtonKind.primary,
              onTap: () {
                Navigator.pop(sheetContext); // đóng bảng
                runWithToast(context, () async {
                  await vm.setPresent(row.student, !row.present); // đổi ngược trạng thái
                  return 'Đã cập nhật ${row.student.name}';
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AttendeesViewModel>();
    final c = context.colors;
    final session = vm.session;
    if (session == null) {
      return const Scaffold(
        body: SafeArea(
          child: EmptyState(icon: Icons.event_busy_outlined, title: 'Không tìm thấy buổi học'),
        ),
      );
    }
    final total = vm.rows.length;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const BackCircleButton(),
            const SizedBox(height: 18),
            Text('Danh sách điểm danh', style: AppText.display(28, c.text, spacing: -0.02)),
            const SizedBox(height: 4),
            Text(
              '${session.courseName} · ${dm(session.start)} · ${hm(session.start)}',
              style: AppText.body(15, c.muted),
            ),
            const SizedBox(height: 18),

            // Vòng tròn và số người có mặt
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CountdownRing(
                    progress: total == 0 ? 0 : vm.presentCount / total, // tránh chia cho 0
                    color: c.accent,
                    track: c.line,
                    size: 56,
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

            // Danh sách sinh viên
            if (vm.loading)
              const LoadingView()
            else if (vm.error != null)
              EmptyState(
                icon: Icons.cloud_off_rounded,
                title: 'Không tải được danh sách',
                message: vm.error,
              )
            else
              for (final row in vm.rows) ...[
                _AttendeeTile(row: row, onTap: () => _edit(context, vm, row)),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 10),

            // Nút chạy thử: cho một bạn bất kỳ có mặt
            AppButton(
              label: 'Giả lập thêm 1 sinh viên quét',
              icon: Icons.person_add_alt_1_rounded,
              kind: AppButtonKind.secondary,
              onTap: () => runWithToast(context, () async {
                final student = await vm.simulateOne();
                return student == null ? 'Cả lớp đã có mặt' : '${student.name} vừa điểm danh';
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Một dòng sinh viên: ảnh đại diện, tên, mã số và trạng thái.
class _AttendeeTile extends StatelessWidget {
  const _AttendeeTile({required this.row, required this.onTap});

  final AttendeeRow row;
  final VoidCallback onTap;

  /// Nhãn: có mặt, trễ, có phép hoặc vắng.
  StatusChip _chip() {
    final record = row.record;
    if (record != null && record.isLate) {
      return const StatusChip(label: 'Trễ', tone: ChipTone.warning);
    }
    if (record != null) return const StatusChip(label: 'Có mặt', tone: ChipTone.success);
    if (row.onLeave) return const StatusChip(label: 'Có phép', tone: ChipTone.accent);
    return const StatusChip(label: 'Vắng', tone: ChipTone.danger);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final student = row.student;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          // Ảnh đại diện bằng chữ
          CircleAvatar(
            radius: 20,
            backgroundColor: c.soft,
            child: Text(student.initials, style: AppText.display(13, c.accent)),
          ),
          const SizedBox(width: 12),
          // Tên và mã số
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, c.text, weight: FontWeight.w600),
                ),
                Text(student.code, style: AppText.mono(12, c.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Trạng thái và giờ điểm danh
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _chip(),
              if (row.record != null) ...[
                const SizedBox(height: 4),
                Text(hms(row.record!.checkedAt), style: AppText.mono(11, c.muted)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
