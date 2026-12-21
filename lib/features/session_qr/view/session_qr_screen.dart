import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/location/location_service.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/models/app_user.dart';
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
        surpriseChecks: ctx.read<SurpriseCheckRepository>(),
        location: ctx.read<LocationService>(),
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            Text('Mã điểm danh', style: AppText.display(32, c.text, spacing: -0.02)),
            const SizedBox(height: 4),
            Text(
              s == null ? 'Hôm nay bạn không có lớp' : '${s.courseName} · ${s.room}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(15, c.muted),
            ),
            if (vm.sessions.length > 1) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: vm.sessions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final item = vm.sessions[i];
                    final on = item.id == s?.id;
                    return Pressable(
                      onTap: () => vm.select(item),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on ? c.accent : c.card,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${hm(item.start)} · ${item.courseCode}',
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
            const SizedBox(height: 20),
            if (vm.loading)
              const SizedBox(height: 200)
            else if (s == null)
              const EmptyState(
                icon: Icons.event_busy_outlined,
                title: 'Không có buổi nào hôm nay',
                message: 'Khi có lớp, mã QR của buổi đó sẽ xuất hiện ở đây.',
              )
            else ...[
              _KeepAwake(enabled: vm.isOpen && TickerMode.valuesOf(context).enabled),
              _ProjectorCard(sessionId: s.id),
              const SizedBox(height: 14),
              vm.isOpen ? _OpenCard(vm: vm) : _ClosedCard(vm: vm),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Đã điểm danh (trực tiếp)',
                              style: AppText.body(13, c.muted)),
                          const SizedBox(height: 2),
                          Text(
                            '${vm.attended}/${vm.rosterSize}',
                            style: AppText.display(26, c.text, weight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    Pressable(
                      onTap: () => context.push('/session/${s.id}/map'),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
                        child: Icon(Icons.map_outlined, size: 20, color: c.accent),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pressable(
                      onTap: () => context.push('/session/${s.id}/attendees'),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        decoration: BoxDecoration(
                          color: c.soft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Bảng trực tiếp',
                          style: AppText.body(14, c.accent, weight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _SurpriseQuickCard(vm: vm),
              if (vm.isOpen) ...[
                const SizedBox(height: 14),
                AppButton(
                  label: 'Đóng điểm danh',
                  kind: AppButtonKind.danger,
                  loading: vm.busy,
                  onTap: () => _toggle(context, vm),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SurpriseQuickCard extends StatelessWidget {
  const _SurpriseQuickCard({required this.vm});

  final SessionQrViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final check = vm.surpriseCheck;
    final active = vm.isSurpriseActive;
    final verified = check?.responses.where((r) => r.faceMatched).length ?? 0;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Điểm danh bất ngờ (60s)',
                        style: AppText.display(16, c.text, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      check == null
                          ? 'Gửi giữa giờ để sinh viên xác thực mặt trong 60 giây'
                          : (active
                              ? '$verified/${vm.rosterSize} sinh viên đã xác thực'
                              : 'Đợt vừa rồi: $verified/${vm.rosterSize} đã xác thực'),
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
                  label: active
                      ? 'Đang đếm ngược (${vm.surpriseSecondsLeft}s)'
                      : 'Gửi điểm danh bất ngờ',
                  icon: Icons.bolt_rounded,
                  kind: active ? AppButtonKind.secondary : AppButtonKind.primary,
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
                    final r = await vm.simulateSurpriseResponse();
                    if (context.mounted) {
                      showToast(
                        context,
                        r == null
                            ? 'Cả lớp đã xác thực'
                            : '${r.studentName} đã xác thực mặt',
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

class _OpenCard extends StatelessWidget {
  const _OpenCard({required this.vm});

  final SessionQrViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ScanColors.qrPaper,
        borderRadius: BorderRadius.circular(36),
      ),
      child: Column(
        children: [
          if (vm.token.isNotEmpty)
            QrImageView(
              data: vm.token,
              size: 250,
              backgroundColor: ScanColors.qrPaper,
            )
          else
            const SizedBox(
              width: 250,
              height: 250,
              child: Center(child: CircularProgressIndicator(strokeWidth: 3)),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              CountdownRing(
                progress: vm.slotSeconds == 0 ? 0.0 : vm.secondsLeft / vm.slotSeconds,
                color: c.accent,
                track: ScanColors.qrInk.withValues(alpha: 0.08),
                size: 46,
                stroke: 5,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vm.countdownText,
                      style: AppText.mono(22, ScanColors.qrInk, weight: FontWeight.w600),
                    ),
                    Text(
                      'Mã dự phòng, tự đổi mỗi ${vm.slotSeconds} giây',
                      style: AppText.body(13, ScanColors.qrInk.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClosedCard extends StatelessWidget {
  const _ClosedCard({required this.vm});

  final SessionQrViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      radius: 36,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(22)),
            child: Icon(Icons.qr_code_2_rounded, color: c.accent, size: 34),
          ),
          const SizedBox(height: 16),
          Text('Chưa mở điểm danh', style: AppText.display(20, c.text)),
          const SizedBox(height: 6),
          Text(
            'Mở điểm danh để sinh mã QR. Sinh viên chỉ quét được khi mã còn hiệu lực.',
            textAlign: TextAlign.center,
            style: AppText.body(14, c.muted, height: 1.4),
          ),
          const SizedBox(height: 20),
          AppButton(label: 'Mở điểm danh', loading: vm.busy, onTap: () => _toggle(context, vm)),
        ],
      ),
    );
  }
}

Future<void> _toggle(BuildContext context, SessionQrViewModel vm) async {
  final error = await vm.toggleOpen();
  final message = error ?? vm.notice;
  if (message != null && context.mounted) showToast(context, message);
}

/// Giữ màn hình điện thoại sáng khi đang hiện mã QR dự phòng.
class _KeepAwake extends StatefulWidget {
  const _KeepAwake({required this.enabled});

  final bool enabled;

  @override
  State<_KeepAwake> createState() => _KeepAwakeState();
}

class _KeepAwakeState extends State<_KeepAwake> {
  @override
  void initState() {
    super.initState();
    _apply();
  }

  @override
  void didUpdateWidget(covariant _KeepAwake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _apply();
  }

  // Bỏ qua lỗi khi nền tảng không hỗ trợ (chạy test, máy ảo thiếu plugin).
  void _apply() {
    final call = widget.enabled ? WakelockPlus.enable() : WakelockPlus.disable();
    call.catchError((Object _) {});
  }

  @override
  void dispose() {
    if (widget.enabled) WakelockPlus.disable().catchError((Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Lối vào ghép trang chiếu: laptop mở `http://<máy chủ>/present` rồi giảng viên quét mã ghép.
class _ProjectorCard extends StatelessWidget {
  const _ProjectorCard({required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      onTap: () => context.push('/session/$sessionId/pair'),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.cast_rounded, color: c.accent, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ghép màn chiếu', style: AppText.display(16, c.text, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  'Chiếu mã qua laptop và máy chiếu cho cả lớp quét',
                  style: AppText.body(13, c.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}
