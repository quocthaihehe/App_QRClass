import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/location/geo.dart';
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
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/attendees_viewmodel.dart';

class AttendeesScreen extends StatelessWidget {
  const AttendeesScreen({
    super.key,
    required this.sessionId,
    required this.lecturer,
  });

  final String sessionId;
  final AppUser lecturer;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => AttendeesViewModel(
        sessionId: sessionId,
        lecturer: lecturer,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
        surpriseChecks: ctx.read<SurpriseCheckRepository>(),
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
    final total = vm.totalCount;
    final visible = vm.filteredRows;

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
                const SizedBox(width: 8),
                Pressable(
                  onTap: () => context.push('/session/${vm.sessionId}/map'),
                  scale: 0.9,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                    child: Icon(Icons.map_outlined, color: c.accent, size: 21),
                  ),
                ),
                const Spacer(),
                _LiveBadge(
                  active: vm.autoLiveStream || vm.isOpen,
                  autoFeed: vm.autoLiveStream,
                  lastSyncedAt: vm.lastSyncedAt,
                  onToggle: vm.toggleAutoLiveStream,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Bảng điểm danh trực tiếp',
                style: AppText.display(28, c.text, spacing: -0.02)),
            const SizedBox(height: 4),
            Text(
              s == null ? '' : '${s.courseName} · ${dm(s.start)} · ${hm(s.start)}',
              style: AppText.body(15, c.muted),
            ),
            const SizedBox(height: 16),
            _SummaryCard(vm: vm, total: total),
            const SizedBox(height: 12),
            _SurpriseCard(vm: vm),
            const SizedBox(height: 14),
            _FilterStrip(vm: vm),
            const SizedBox(height: 14),
            if (vm.loading)
              const SizedBox(height: 120)
            else if (visible.isEmpty)
              EmptyState(
                icon: Icons.groups_2_outlined,
                title: vm.rows.isEmpty
                    ? 'Chưa có danh sách lớp'
                    : 'Không có sinh viên ở mục này',
              )
            else
              for (final row in visible) ...[
                _StudentRowCard(
                  row: row,
                  hasSurprise: vm.surpriseCheck != null,
                  onTap: () => _edit(context, vm, row),
                ),
                const SizedBox(height: 8),
              ],
            const SizedBox(height: 10),
            // Chỉ có ở chế độ dữ liệu mẫu; với server, lượt quét đến từ điện thoại sinh viên.
            if (context.read<AppConfig>().useMock)
              AppButton(
                label: 'Giả lập 1 sinh viên quét (WebSocket)',
                icon: Icons.person_add_alt_1_rounded,
                kind: AppButtonKind.secondary,
                onTap: () async {
                  final who = await vm.simulateOne();
                  if (context.mounted) {
                    showToast(
                      context,
                      who == null ? 'Cả lớp đã có mặt' : '${who.name} vừa điểm danh',
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, AttendeesViewModel vm, AttendeeRow row) {
    final c = context.colors;
    final rec = row.record;
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row.student.name, style: AppText.display(20, c.text)),
                      const SizedBox(height: 2),
                      Text(row.student.code, style: AppText.mono(13, c.muted)),
                    ],
                  ),
                ),
                _statusChip(row.effectiveStatus),
              ],
            ),
            if (rec != null && rec.isEdited) ...[
              const SizedBox(height: 10),
              Text(
                'Sửa gần nhất bởi ${rec.editedByName} lúc ${hms(rec.editedAt!)} · ${dm(rec.editedAt!)}',
                style: AppText.body(12, c.muted),
              ),
            ],
            const SizedBox(height: 18),
            Text('Chạm để đổi trạng thái',
                style: AppText.body(13, c.muted, weight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                _QuickStatusBtn(
                  label: 'Có mặt',
                  icon: Icons.check_circle_outline_rounded,
                  color: c.success,
                  selected: row.effectiveStatus == AttendanceStatus.present,
                  onTap: () async {
                    await vm.setStatus(row.student, AttendanceStatus.present);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      showToast(context,
                          '${row.student.firstName}: Có mặt · Đã lưu người sửa');
                    }
                  },
                ),
                const SizedBox(width: 8),
                _QuickStatusBtn(
                  label: 'Vắng',
                  icon: Icons.cancel_outlined,
                  color: c.danger,
                  selected: row.effectiveStatus == AttendanceStatus.absent,
                  onTap: () async {
                    await vm.setStatus(row.student, AttendanceStatus.absent);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      showToast(
                          context, '${row.student.firstName}: Vắng · Đã lưu người sửa');
                    }
                  },
                ),
                const SizedBox(width: 8),
                _QuickStatusBtn(
                  label: 'Có phép',
                  icon: Icons.assignment_turned_in_outlined,
                  color: c.accent,
                  selected: row.effectiveStatus == AttendanceStatus.excused,
                  onTap: () async {
                    await vm.setStatus(row.student, AttendanceStatus.excused);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (context.mounted) {
                      showToast(context,
                          '${row.student.firstName}: Có phép · Đã lưu người sửa');
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({
    required this.active,
    required this.autoFeed,
    required this.lastSyncedAt,
    required this.onToggle,
  });

  final bool active;
  final bool autoFeed;
  final DateTime? lastSyncedAt;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dotColor = autoFeed ? c.success : (active ? c.accent : c.muted);
    return Pressable(
      onTap: onToggle,
      scale: 0.95,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: autoFeed ? c.success.withValues(alpha: 0.4) : c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Text(
              autoFeed
                  ? 'Đang đẩy quét ~2s'
                  : (lastSyncedAt == null
                      ? 'Trực tiếp (~2s)'
                      : 'Trực tiếp · ${hms(lastSyncedAt!)}'),
              style: AppText.mono(11, c.text, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.vm, required this.total});

  final AttendeesViewModel vm;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              CountdownRing(
                progress: total == 0 ? 0 : vm.attendedCount / total,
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
                      '${vm.attendedCount}/$total có mặt',
                      style: AppText.display(22, c.text, weight: FontWeight.w800),
                    ),
                    Text(
                      'Chạm sinh viên để sửa nhanh · Cập nhật trực tiếp',
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _MiniCount(label: 'Có mặt', count: vm.onTimeCount, color: c.success),
              const SizedBox(width: 8),
              _MiniCount(label: 'Trễ', count: vm.lateCount, color: c.warning),
              const SizedBox(width: 8),
              _MiniCount(label: 'Có phép', count: vm.excusedCount, color: c.accent),
              const SizedBox(width: 8),
              _MiniCount(label: 'Vắng', count: vm.absentCount, color: c.danger),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniCount extends StatelessWidget {
  const _MiniCount({required this.label, required this.count, required this.color});

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text('$count', style: AppText.display(17, color, weight: FontWeight.w800)),
            const SizedBox(height: 1),
            Text(label, style: AppText.body(11, c.muted, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _SurpriseCard extends StatelessWidget {
  const _SurpriseCard({required this.vm});

  final AttendeesViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final check = vm.surpriseCheck;
    final active = vm.isSurpriseActive;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.bolt_rounded, color: c.accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Điểm danh bất ngờ',
                        style: AppText.display(16, c.text, weight: FontWeight.w700)),
                    Text(
                      check == null
                          ? 'Yêu cầu cả lớp xác thực khuôn mặt trong 60 giây'
                          : (active
                              ? '${vm.surpriseVerifiedCount}/${vm.totalCount} sinh viên đã xác thực mặt'
                              : 'Đợt gần nhất: ${vm.surpriseVerifiedCount}/${vm.totalCount} đã xác thực'),
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
              if (active && check != null)
                CountdownRing(
                  progress: vm.surpriseSecondsLeft / check.durationSeconds,
                  color: c.accent,
                  track: c.line,
                  size: 46,
                  stroke: 5,
                  child: Text(
                    '${vm.surpriseSecondsLeft}',
                    style: AppText.mono(12, c.text, weight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: active ? 'Đang chạy (${vm.surpriseSecondsLeft}s)' : 'Gửi giữa giờ (60s)',
                  icon: Icons.notifications_active_outlined,
                  height: 44,
                  onTap: active
                      ? null
                      : () async {
                          await vm.triggerSurpriseCheck();
                          if (context.mounted) {
                            showToast(context,
                                'Đã gửi yêu cầu xác thực khuôn mặt (60 giây)');
                          }
                        },
                ),
              ),
              if (active) ...[
                const SizedBox(width: 8),
                Pressable(
                  onTap: () async {
                    final resp = await vm.simulateSurpriseVerification();
                    if (context.mounted) {
                      showToast(
                        context,
                        resp == null
                            ? 'Tất cả sinh viên đã xác thực'
                            : '${resp.studentName} đã xác thực mặt',
                      );
                    }
                  },
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.soft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '+1 SV',
                      style: AppText.body(13, c.accent, weight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterStrip extends StatelessWidget {
  const _FilterStrip({required this.vm});

  final AttendeesViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = [
      (AttendeeFilter.all, 'Tất cả (${vm.totalCount})'),
      (AttendeeFilter.present, 'Có mặt (${vm.onTimeCount})'),
      (AttendeeFilter.late, 'Trễ (${vm.lateCount})'),
      (AttendeeFilter.excused, 'Có phép (${vm.excusedCount})'),
      (AttendeeFilter.absent, 'Vắng (${vm.absentCount})'),
    ];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (f, label) = items[i];
          final on = vm.filter == f;
          return Pressable(
            onTap: () => vm.setFilter(f),
            scale: 0.95,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? c.accent : c.card,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                label,
                style: AppText.body(
                  12,
                  on ? c.onAccent : c.text,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StudentRowCard extends StatelessWidget {
  const _StudentRowCard({
    required this.row,
    required this.hasSurprise,
    required this.onTap,
  });

  final AttendeeRow row;
  final bool hasSurprise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rec = row.record;
    final surp = row.surpriseResponse;

    String? subtitle;
    if (rec != null && rec.revoked) {
      subtitle = 'Đã gỡ điểm danh · ${rec.distanceM ?? '?'} m';
    } else if (rec != null && rec.isEdited) {
      subtitle = 'Sửa bởi ${rec.editedByName} · ${hms(rec.editedAt!)}';
    } else if (rec != null && rec.isAttended && rec.zone.flagged) {
      subtitle = '${rec.zone.label} · cách ${rec.distanceM ?? '?'} m';
    } else if (rec != null) {
      subtitle = 'Quét lúc ${hms(rec.checkedAt)}'
          '${rec.distanceM == null ? '' : ' · ${rec.distanceM} m'}';
    }
    final flaggedLine = rec != null && !rec.revoked && rec.isAttended && rec.zone.flagged;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: row.isJustArrived
            ? Border.all(color: c.accent, width: 1.5)
            : null,
      ),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
              child: Text(row.student.initials, style: AppText.display(13, c.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          row.student.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(15, c.text, weight: FontWeight.w600),
                        ),
                      ),
                      if (row.isJustArrived) ...[
                        const SizedBox(width: 6),
                        const StatusChip(label: 'Vừa quét', tone: ChipTone.accent),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(row.student.code, style: AppText.mono(12, c.muted)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(11, flaggedLine ? c.danger : c.muted),
                    ),
                  ],
                  if (hasSurprise) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          surp != null && surp.faceMatched
                              ? Icons.verified_user_rounded
                              : Icons.hourglass_bottom_rounded,
                          size: 13,
                          color: surp != null && surp.faceMatched ? c.success : c.warning,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            surp != null && surp.faceMatched
                                ? 'Xác thực mặt · ${hms(surp.verifiedAt)}'
                                : 'Chưa xác thực mặt',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(
                              11,
                              surp != null && surp.faceMatched ? c.success : c.warning,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            _statusChip(row.effectiveStatus),
          ],
        ),
      ),
    );
  }
}

class _QuickStatusBtn extends StatelessWidget {
  const _QuickStatusBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Pressable(
        onTap: onTap,
        scale: 0.95,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.16) : c.bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? color : c.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? color : c.muted, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                style: AppText.body(
                  13,
                  selected ? color : c.text,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

StatusChip _statusChip(AttendanceStatus status) {
  return StatusChip(
    label: status.label,
    tone: switch (status) {
      AttendanceStatus.present => ChipTone.success,
      AttendanceStatus.late => ChipTone.warning,
      AttendanceStatus.excused => ChipTone.accent,
      AttendanceStatus.absent => ChipTone.danger,
    },
  );
}
