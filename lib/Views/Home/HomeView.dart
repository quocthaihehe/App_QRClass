import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Attendance/SurpriseBanner.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/NavScrollListener.dart';
import '../../Components/Common/QrLogo.dart';
import '../../Components/Common/RoundIconButton.dart';
import '../../Components/Common/SectionHeader.dart';
import '../../Components/Home/DayStrip.dart';
import '../../Components/Home/NotificationSheet.dart';
import '../../Components/Home/OngoingCard.dart';
import '../../Components/Home/SessionTile.dart';
import '../../Components/Schedule/SessionDetailSheet.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/SessionCountModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/SurpriseCheckModel.dart';
import '../../Models/UserModel.dart';
import '../../Services/Attendance/ActiveSurpriseService.dart';
import '../../Services/Home/HomeService.dart';
import '../../Services/Home/NotificationService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class HomeView extends StatelessWidget {
  HomeView({super.key, required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => HomeService(
            user: user,
            scheduleRepository: context.read(),
            attendanceRepository: context.read(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => NotificationService(
            user: user,
            leaveRepository: context.read(),
            surpriseRepository: context.read(),
            authRepository: context.read(),
            faceRepository: context.read(),
          ),
        ),
      ],
      child: HomeBody(),
    );
  }
}

class HomeBody extends StatelessWidget {
  HomeBody({super.key});

  Future<void> refresh(BuildContext context) async {
    HomeService homeService = context.read<HomeService>();
    NotificationService notificationService = context.read<NotificationService>();
    await (homeService.load(), notificationService.load()).wait;
  }

  Widget topBar(BuildContext context) {
    NotificationService notificationService = context.watch<NotificationService>();
    bool needsAction = notificationService.needsAction;
    return Row(
      children: [
        QrLogo(),
        Spacer(),
        RoundIconButton(
          icon: Icons.notifications_none_rounded,
          label: needsAction ? 'Thông báo, có việc cần xử lý' : 'Thông báo',
          badge: needsAction,
          onTap: () => showNotificationSheet(context, notificationService),
        ),
      ],
    );
  }

  Widget ongoingCard(BuildContext context, HomeService homeService, SessionModel session) {
    String buttonLabel = 'Mở mã QR của lớp';
    String subLabel = '';
    SessionCountModel? count = homeService.counts[session.id];
    if (count != null) {
      subLabel = '${count.attended}/${count.roster} có mặt';
    }
    if (homeService.user.isStudent) {
      buttonLabel = 'Quét mã của lớp';
      if (isAttendedStatus(homeService.statuses[session.id])) {
        buttonLabel = 'Đã điểm danh, xem lại';
        subLabel = 'Bạn đã có mặt';
      }
    }
    return Container(
      margin: EdgeInsets.only(bottom: 26),
      child: OngoingCard(
        session: session,
        buttonLabel: buttonLabel,
        subLabel: subLabel,
        onTap: () => context.go('/qr'),
      ),
    );
  }

  Widget emptyText(HomeService homeService) {
    if (homeService.isToday) {
      return EmptyState(
        icon: Icons.free_breakfast_outlined,
        title: 'Hết lớp rồi',
        message: 'Không còn buổi nào trong hôm nay.',
      );
    }
    return EmptyState(
      icon: Icons.free_breakfast_outlined,
      title: 'Ngày này không có lớp',
    );
  }

  Widget sessionItem(BuildContext context, HomeService homeService, SessionModel session) {
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      child: SessionTile(
        session: session,
        isStudent: homeService.user.isStudent,
        status: homeService.statuses[session.id],
        count: homeService.counts[session.id],
        onTap: () => showSessionDetail(context, session, homeService.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    HomeService homeService = context.watch<HomeService>();
    SurpriseCheckModel? check = context.watch<ActiveSurpriseService>().check;
    List<SessionModel> sessions = homeService.visibleSessions;
    DateTime now = DateTime.now();

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: RefreshIndicator(
          onRefresh: () => refresh(context),
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 12, 20, 140),
            children: [
              topBar(context),
              SizedBox(height: 22),
              Text(
                'Chào ${homeService.user.firstName}',
                style: AppText.display(32, c.text, spacing: -0.02),
              ),
              SizedBox(height: 4),
              Text('${weekdayName(now)}, ${dm(now)}', style: AppText.body(15, c.muted)),
              SizedBox(height: 18),
              DayStrip(
                days: homeService.weekDays,
                selectedDay: homeService.selectedDay,
                onSelect: homeService.selectDay,
              ),
              SizedBox(height: 20),
              if (homeService.hasData && homeService.loadError != '')
                StaleNotice(message: homeService.loadError, onRetry: homeService.load),
              if (check != null)
                Container(
                  margin: EdgeInsets.only(bottom: 16),
                  child: SurpriseBanner(
                    check: check,
                    onVerify: () => context.push('/surprise/${check.id}'),
                  ),
                ),
              if (homeService.ongoing != null)
                ongoingCard(context, homeService, homeService.ongoing!),
              SectionHeader(
                title: homeService.isToday
                    ? 'Còn lại hôm nay'
                    : 'Lịch ngày ${dm(homeService.selectedDay)}',
                action: 'Xem tuần',
                onAction: () => context.go('/schedule'),
              ),
              SizedBox(height: 12),
              if (homeService.loading) SizedBox(height: 80),
              if (!homeService.loading && !homeService.hasData)
                LoadErrorView(message: homeService.loadError, onRetry: homeService.load),
              if (homeService.hasData && sessions.isEmpty) emptyText(homeService),
              for (int i = 0; i < sessions.length; i++)
                sessionItem(context, homeService, sessions[i]),
            ],
          ),
        ),
      ),
    );
  }
}
