import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/attendance_record.dart';
import '../../../data/models/attendance_session_info.dart';
import '../../../data/models/class_session.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/session_qr_viewmodel.dart';

class SessionQrScreen extends StatelessWidget {
  const SessionQrScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => SessionQrViewModel(
        user: user,
        schedule: ctx.read<ScheduleRepository>(),
        attendance: ctx.read<AttendanceRepository>(),
      ),
      child: const _SessionQrView(),
    );
  }
}

class _SessionQrView extends StatelessWidget {
  const _SessionQrView();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SessionQrViewModel>();
    final c = context.colors;
    final s = vm.selected;

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            return RefreshIndicator(
              onRefresh: vm.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ĐIỂM DANH BẰNG QR',
                              style: AppText.display(28, c.text, spacing: -0.02),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s == null
                                  ? 'Chưa có buổi học nào trong lịch'
                                  : '${s.courseName} (${s.courseCode})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(15, c.muted, weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      if (s != null) _SessionStatusBadge(status: vm.sessionStatus),
                    ],
                  ),
                  if (vm.sessions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 46,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: vm.sessions.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final item = vm.sessions[i];
                          final on = item.id == s?.id;
                          return Pressable(
                            onTap: () => vm.select(item),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: on ? c.accent : c.card,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: on ? c.accent : c.line),
                              ),
                              child: Text(
                                '${dm(item.start)} · ${hm(item.start)} · ${item.courseCode}',
                                style: AppText.body(
                                  13,
                                  on ? c.onAccent : c.text,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (vm.error != null) ...[
                    const SizedBox(height: 14),
                    _BannerAlert(
                      icon: Icons.error_outline_rounded,
                      color: c.danger,
                      message: vm.error!,
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (vm.loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 80),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (s == null)
                    const EmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'Không có buổi học nào',
                      message: 'Khi có lịch giảng dạy, mã QR của buổi học sẽ xuất hiện ở đây.',
                    )
                  else if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: _QrMainPanel(vm: vm, session: s)),
                        const SizedBox(width: 18),
                        Expanded(flex: 5, child: _LiveAttendancePanel(vm: vm, session: s)),
                      ],
                    )
                  else ...[
                    _QrMainPanel(vm: vm, session: s),
                    const SizedBox(height: 16),
                    _LiveAttendancePanel(vm: vm, session: s),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SessionStatusBadge extends StatelessWidget {
  const _SessionStatusBadge({required this.status});

  final AttendanceSessionStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status) {
      AttendanceSessionStatus.notOpen => ChipTone.neutral,
      AttendanceSessionStatus.open => ChipTone.success,
      AttendanceSessionStatus.closed => ChipTone.danger,
    };
    return StatusChip(label: status.label, tone: tone);
  }
}

class _BannerAlert extends StatelessWidget {
  const _BannerAlert({
    required this.icon,
    required this.color,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppText.body(13, color, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _QrMainPanel extends StatelessWidget {
  const _QrMainPanel({required this.vm, required this.session});

  final SessionQrViewModel vm;
  final ClassSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.soft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.class_outlined, color: c.accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${session.courseCode} · Phòng ${session.room}',
                      style: AppText.body(14, c.text, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${dmy(session.start)} · ${hm(session.start)} – ${hm(session.end)}',
                      style: AppText.body(13, c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (vm.isOpen)
          _OpenQrCard(vm: vm)
        else
          _InactiveQrCard(vm: vm, isClosed: vm.isClosed),
      ],
    );
  }
}

class _OpenQrCard extends StatelessWidget {
  const _OpenQrCard({required this.vm});

  final SessionQrViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final expiring = vm.isExpiringSoon;
    final timerColor = expiring ? c.warning : c.accent;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: ScanColors.qrPaper,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          if (vm.qrNotice != null) ...[
            _BannerAlert(
              icon: Icons.autorenew_rounded,
              color: c.success,
              message: vm.qrNotice!,
            ),
            const SizedBox(height: 14),
          ] else if (expiring) ...[
            _BannerAlert(
              icon: Icons.timer_outlined,
              color: c.warning,
              message: 'Mã QR sắp hết hạn (${vm.secondsLeft}s). Đang chuẩn bị mã mới...',
            ),
            const SizedBox(height: 14),
          ],
          LayoutBuilder(
            builder: (context, box) {
              final qrSize = box.maxWidth.clamp(220.0, 320.0);
              if (vm.token.isEmpty) {
                return SizedBox(
                  height: qrSize,
                  child: const Center(child: CircularProgressIndicator()),
                );
              }
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ScanColors.qrPaper,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: ScanColors.qrInk.withValues(alpha: 0.08),
                    width: 2,
                  ),
                ),
                child: QrImageView(
                  data: vm.token,
                  size: qrSize,
                  backgroundColor: ScanColors.qrPaper,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: ScanColors.qrInk,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: ScanColors.qrInk,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: vm.progress,
              minHeight: 8,
              backgroundColor: ScanColors.qrInk.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation<Color>(timerColor),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              CountdownRing(
                progress: vm.progress,
                color: timerColor,
                track: ScanColors.qrInk.withValues(alpha: 0.08),
                size: 50,
                stroke: 5,
                child: Text(
                  '${vm.secondsLeft}',
                  style: AppText.mono(14, ScanColors.qrInk, weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hết hạn sau ${vm.countdownText}',
                      style: AppText.mono(18, ScanColors.qrInk, weight: FontWeight.w700),
                    ),
                    Text(
                      'Tự động đổi mã mới sau mỗi 60 giây',
                      style: AppText.body(13, ScanColors.qrInk.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Làm mới QR ngay',
                onPressed: vm.forceRefreshQr,
                icon: Icon(Icons.refresh_rounded, color: c.accent),
              ),
            ],
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Đóng điểm danh',
            kind: AppButtonKind.danger,
            icon: Icons.lock_outline_rounded,
            loading: vm.busy,
            onTap: vm.closeAttendance,
          ),
        ],
      ),
    );
  }
}

class _InactiveQrCard extends StatelessWidget {
  const _InactiveQrCard({required this.vm, required this.isClosed});

  final SessionQrViewModel vm;
  final bool isClosed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      radius: 32,
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: (isClosed ? c.danger : c.accent).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(
              isClosed ? Icons.lock_clock_outlined : Icons.qr_code_2_rounded,
              color: isClosed ? c.danger : c.accent,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isClosed ? 'Buổi điểm danh đã đóng' : 'Chưa mở điểm danh',
            style: AppText.display(22, c.text),
          ),
          const SizedBox(height: 8),
          Text(
            isClosed
                ? 'Mọi yêu cầu điểm danh mới đều bị từ chối. Bạn có thể mở lại nếu cần.'
                : 'Nhấn "Mở điểm danh" để phát hành mã QR động 60 giây cho sinh viên quét.',
            textAlign: TextAlign.center,
            style: AppText.body(14, c.muted, height: 1.45),
          ),
          const SizedBox(height: 22),
          AppButton(
            label: isClosed ? 'Mở lại điểm danh' : 'Mở điểm danh',
            icon: Icons.play_arrow_rounded,
            loading: vm.busy,
            onTap: vm.openAttendance,
          ),
        ],
      ),
    );
  }
}

class _LiveAttendancePanel extends StatelessWidget {
  const _LiveAttendancePanel({required this.vm, required this.session});

  final SessionQrViewModel vm;
  final ClassSession session;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ratio = vm.rosterSize > 0 ? vm.attended / vm.rosterSize : 0.0;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sinh viên đã điểm danh', style: AppText.body(13, c.muted)),
                    const SizedBox(height: 2),
                    Text(
                      '${vm.attended} / ${vm.rosterSize}',
                      style: AppText.display(28, c.text, weight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              Pressable(
                onTap: () => context.push('/session/${session.id}/attendees'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.soft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Xem đầy đủ',
                    style: AppText.body(13, c.accent, weight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: c.line,
              valueColor: AlwaysStoppedAnimation<Color>(c.success),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Cập nhật trực tiếp',
            style: AppText.body(13, c.muted, weight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (vm.recentAttendees.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'Chưa có sinh viên nào điểm danh.',
                  style: AppText.body(14, c.muted),
                ),
              ),
            )
          else
            ...vm.recentAttendees.take(8).map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c.success.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.check_rounded, color: c.success, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.studentName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.body(14, c.text, weight: FontWeight.w600),
                              ),
                              Text(
                                r.manual ? 'Điểm danh thủ công' : 'Quét QR lúc ${hms(r.checkedAt)}',
                                style: AppText.body(12, c.muted),
                              ),
                            ],
                          ),
                        ),
                        StatusChip(
                          label: r.status == AttendanceStatus.late ? 'Trễ' : 'Có mặt',
                          tone: r.status == AttendanceStatus.late
                              ? ChipTone.warning
                              : ChipTone.success,
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}
