import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Attendance/ClosedCard.dart';
import '../../Components/Attendance/KeepAwake.dart';
import '../../Components/Attendance/LiveCountCard.dart';
import '../../Components/Attendance/OpenCard.dart';
import '../../Components/Attendance/ProjectorCard.dart';
import '../../Components/Attendance/SurpriseRing.dart';
import '../../Components/Common/AppButton.dart';
import '../../Components/Common/AppCard.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/NavScrollListener.dart';
import '../../Components/Common/Pressable.dart';
import '../../Components/Common/Toast.dart';
import '../../Models/SessionModel.dart';
import '../../Services/Attendance/SessionQrService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class SessionQrView extends StatelessWidget {
  SessionQrView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SessionQrService(
        scheduleRepository: context.read(),
        attendanceRepository: context.read(),
        surpriseRepository: context.read(),
      ),
      child: SessionQrBody(),
    );
  }
}

class SessionQrBody extends StatefulWidget {
  SessionQrBody({super.key});

  @override
  State<SessionQrBody> createState() {
    return _SessionQrBody();
  }
}

class _SessionQrBody extends State<SessionQrBody> {
  late SessionQrService qrService = context.read<SessionQrService>();

  Future<void> toggleClick() async {
    String error = await qrService.toggleOpen();
    if (error != '' && mounted) showToast(context, error);
  }

  Future<void> surpriseClick() async {
    String error = await qrService.sendSurpriseCheck();
    if (!mounted) return;
    if (error == '') {
      showToast(context, 'Đã gửi yêu cầu xác thực khuôn mặt (60 giây)');
    } else {
      showToast(context, error);
    }
  }

  String getSubtitle() {
    if (qrService.selected != null) {
      return '${qrService.selected!.courseName} · ${qrService.selected!.room}';
    }
    if (qrService.hasData) return 'Hôm nay bạn không có lớp';
    return '';
  }

  Widget sessionStrip() {
    return Container(
      height: 44,
      margin: EdgeInsets.only(top: 16),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (int i = 0; i < qrService.sessions.length; i++) sessionItem(qrService.sessions[i]),
        ],
      ),
    );
  }

  Widget sessionItem(SessionModel session) {
    AppColors c = context.colors;
    bool isSelected = qrService.selected != null && session.id == qrService.selected!.id;
    return Container(
      margin: EdgeInsets.only(right: 8),
      child: Pressable(
        onTap: () => qrService.select(session),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? c.accent : c.card,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            '${hm(session.start)} · ${session.courseCode}',
            style: AppText.body(13, isSelected ? c.onAccent : c.text, weight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  String getSurpriseText() {
    if (qrService.surpriseCheck == null) {
      return 'Gửi giữa giờ để sinh viên xác thực mặt trong 60 giây';
    }
    String result = '${qrService.surpriseCheck!.verifiedCount}/${qrService.rosterSize}';
    if (qrService.isSurpriseActive) return '$result sinh viên đã xác thực';
    return 'Đợt vừa rồi: $result đã xác thực';
  }

  Widget surpriseButton() {
    if (qrService.isSurpriseActive) {
      return AppButton(
        label: 'Đang chờ sinh viên xác thực',
        icon: Icons.bolt_rounded,
        kind: AppButtonKind.secondary,
        height: 44,
        onTap: null,
      );
    }
    return AppButton(
      label: qrService.inClass ? 'Gửi điểm danh bất ngờ' : 'Chỉ gửi được trong giờ học',
      icon: Icons.bolt_rounded,
      height: 44,
      onTap: qrService.inClass ? surpriseClick : null,
    );
  }

  Widget surpriseCard() {
    AppColors c = context.colors;
    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Điểm danh bất ngờ (60s)',
                      style: AppText.display(16, c.text, weight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(getSurpriseText(), style: AppText.body(13, c.muted)),
                  ],
                ),
              ),
              if (qrService.isSurpriseActive)
                SurpriseRing(
                  secondsLeft: qrService.surpriseLeft,
                  durationSeconds: qrService.surpriseCheck!.durationSeconds,
                ),
            ],
          ),
          SizedBox(height: 12),
          surpriseButton(),
        ],
      ),
    );
  }

  Widget sessionBody(SessionModel session) {
    return Column(
      children: [
        KeepAwake(enabled: qrService.isOpen && qrService.visible),
        ProjectorCard(onTap: () => context.push('/session/${session.id}/pair')),
        SizedBox(height: 14),
        if (qrService.isOpen) OpenCard(qrService: qrService),
        if (!qrService.isOpen)
          ClosedCard(
            ended: session.hasEnded(DateTime.now()),
            busy: qrService.busy,
            onOpen: toggleClick,
          ),
        SizedBox(height: 14),
        LiveCountCard(
          attended: qrService.attended,
          total: qrService.rosterSize,
          onOpenList: () => context.push('/session/${session.id}/attendees'),
        ),
        SizedBox(height: 14),
        surpriseCard(),
        if (qrService.isOpen)
          Container(
            margin: EdgeInsets.only(top: 14),
            child: AppButton(
              label: 'Đóng điểm danh',
              kind: AppButtonKind.danger,
              loading: qrService.busy,
              onTap: toggleClick,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    context.watch<SessionQrService>();
    // Đang ở tab khác thì không xin mã mới
    qrService.visible = TickerMode.valuesOf(context).enabled;

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            Text('Mã điểm danh', style: AppText.display(32, c.text, spacing: -0.02)),
            SizedBox(height: 4),
            Text(
              getSubtitle(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(15, c.muted),
            ),
            if (qrService.sessions.length > 1) sessionStrip(),
            SizedBox(height: 20),
            if (qrService.loading) LoadingView(),
            if (!qrService.loading && !qrService.hasData)
              LoadErrorView(message: qrService.loadError, onRetry: qrService.load),
            if (qrService.hasData && qrService.loadError != '')
              StaleNotice(message: qrService.loadError, onRetry: qrService.load),
            if (qrService.hasData && qrService.selected == null)
              EmptyState(
                icon: Icons.event_busy_outlined,
                title: 'Không có buổi nào hôm nay',
                message: 'Khi có lớp, mã QR của buổi đó sẽ xuất hiện ở đây.',
              ),
            if (qrService.hasData && qrService.selected != null) sessionBody(qrService.selected!),
          ],
        ),
      ),
    );
  }
}
