import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/qr_timer.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/nav_scroll_listener.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/class_session.dart';
import '../viewmodel/session_qr_viewmodel.dart';

/// Màn mã QR của giảng viên: mở điểm danh và chiếu mã cho sinh viên quét.
class SessionQrScreen extends StatelessWidget {
  const SessionQrScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          SessionQrViewModel(user, context.read(), context.read(), context.read()),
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
    final session = vm.selected;
    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            const BackCircleButton(),
            const SizedBox(height: 18),

            // Tiêu đề và tên buổi học
            Text('Mã điểm danh', style: AppText.display(32, c.text, spacing: -0.02)),
            const SizedBox(height: 4),
            Text(
              session == null
                  ? 'Hôm nay bạn không có lớp'
                  : '${session.courseName} · ${session.room}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(15, c.muted),
            ),

            // Hôm nay dạy nhiều buổi thì cho chọn buổi
            if (vm.sessions.length > 1) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final item in vm.sessions) _sessionOption(c, vm, item)],
              ),
            ],
            const SizedBox(height: 20),

            // Lỗi kết nối, nếu có
            if (vm.error != null) ...[
              Text(vm.error!, style: AppText.body(13, c.danger)),
              const SizedBox(height: 12),
            ],

            if (vm.loading)
              const LoadingView()
            else if (session == null)
              const EmptyState(
                icon: Icons.event_busy_outlined,
                title: 'Không có buổi nào hôm nay',
                message: 'Khi có lớp, mã QR của buổi đó sẽ xuất hiện ở đây.',
              )
            else ...[
              // Mã QR khi đang mở, hoặc nút mở khi đang đóng
              vm.isOpen ? _OpenCard(vm: vm) : _ClosedCard(vm: vm),
              const SizedBox(height: 14),
              _countCard(context, vm, session),
              if (vm.isOpen) ...[
                const SizedBox(height: 14),
                AppButton(
                  label: 'Đóng điểm danh',
                  kind: AppButtonKind.danger,
                  onTap: vm.toggleOpen,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Nút chọn một buổi học, buổi đang chọn có màu nhấn.
  Widget _sessionOption(AppColors c, SessionQrViewModel vm, ClassSession session) {
    final selected = session.id == vm.selected?.id;
    return Pressable(
      onTap: () => vm.select(session),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.card,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          '${hm(session.start)} · ${session.courseCode}',
          style: AppText.body(13, selected ? c.onAccent : c.text, weight: FontWeight.w600),
        ),
      ),
    );
  }

  /// Thẻ số sinh viên đã điểm danh.
  Widget _countCard(BuildContext context, SessionQrViewModel vm, ClassSession session) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đã điểm danh', style: AppText.body(13, c.muted)),
                const SizedBox(height: 2),
                Text(
                  '${vm.attended}/${vm.rosterSize}',
                  style: AppText.display(26, c.text, weight: FontWeight.w800),
                ),
              ],
            ),
          ),
          PillButton(
            label: 'Xem danh sách',
            onTap: () => context.push('/session/${session.id}/attendees'),
          ),
        ],
      ),
    );
  }
}

/// Thẻ hiện mã QR và đồng hồ đếm ngược, khi đang mở điểm danh.
class _OpenCard extends StatelessWidget {
  const _OpenCard({required this.vm});

  final SessionQrViewModel vm;

  @override
  Widget build(BuildContext context) {
    const ink = ScanColors.qrInk;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ScanColors.qrPaper, // luôn nền trắng để camera dễ đọc
        borderRadius: BorderRadius.circular(36),
      ),
      child: Column(
        children: [
          // Mã QR; chưa lấy được mã thì hiện vòng xoay
          if (vm.token.isEmpty)
            const LoadingView()
          else
            QrImageView(data: vm.token, size: 250, backgroundColor: ScanColors.qrPaper),
          const SizedBox(height: 8),
          // Thời gian còn lại của mã
          Row(
            children: [
              CountdownRing(
                progress: vm.secondsLeft / qrSeconds,
                color: context.colors.accent,
                track: ink.withValues(alpha: 0.08),
                size: 46,
                stroke: 5,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mmss(Duration(seconds: vm.secondsLeft)),
                      style: AppText.mono(22, ink, weight: FontWeight.w600),
                    ),
                    Text(
                      'Mã tự đổi mỗi $qrSeconds giây',
                      style: AppText.body(13, ink.withValues(alpha: 0.6)),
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

/// Thẻ mời mở điểm danh, khi đang đóng.
class _ClosedCard extends StatelessWidget {
  const _ClosedCard({required this.vm});

  final SessionQrViewModel vm;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 36,
      child: Column(
        children: [
          const EmptyState(
            icon: Icons.qr_code_2_rounded,
            title: 'Chưa mở điểm danh',
            message: 'Mở điểm danh để sinh mã QR. Sinh viên chỉ quét được khi mã còn hiệu lực.',
          ),
          AppButton(label: 'Mở điểm danh', onTap: vm.toggleOpen),
        ],
      ),
    );
  }
}
