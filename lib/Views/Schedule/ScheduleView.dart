import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/NavScrollListener.dart';
import '../../Components/Common/Pressable.dart';
import '../../Components/Common/RoundIconButton.dart';
import '../../Components/Home/SessionTile.dart';
import '../../Components/Schedule/SessionDetailSheet.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/ScheduleModel.dart';
import '../../Models/SessionModel.dart';
import '../../Models/UserModel.dart';
import '../../Services/Schedule/ScheduleService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class ScheduleView extends StatefulWidget {
  ScheduleView({super.key, required this.user});

  final UserModel user;

  @override
  State<ScheduleView> createState() {
    return _ScheduleView();
  }
}

class _ScheduleView extends State<ScheduleView> {
  late ScheduleService scheduleService = context.read<ScheduleService>();
  DateTime weekStart = mondayOf(DateTime.now());
  ScheduleModel schedule = ScheduleModel();
  bool loading = true;
  bool hasData = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    scheduleService.changes.addListener(loadData);
    loadData();
  }

  @override
  void dispose() {
    scheduleService.changes.removeListener(loadData);
    super.dispose();
  }

  Future<void> loadData() async {
    DateTime monday = weekStart;
    ApiResponse<ScheduleModel> response = await scheduleService.getWeek(widget.user, monday);
    // Đang tải mà đã chuyển tuần khác thì bỏ kết quả này
    if (!mounted || monday != weekStart) return;
    setState(() {
      loading = false;
      if (response.status) {
        hasData = true;
        schedule = response.data!;
        error = '';
      } else {
        error = response.message;
      }
    });
  }

  void goToWeek(DateTime monday) {
    setState(() {
      weekStart = monday;
      schedule = ScheduleModel();
      loading = true;
      hasData = false;
      error = '';
    });
    loadData();
  }

  void previousClick() {
    goToWeek(addDays(weekStart, -7));
  }

  void nextClick() {
    goToWeek(addDays(weekStart, 7));
  }

  void thisWeekClick() {
    goToWeek(mondayOf(DateTime.now()));
  }

  void sessionClick(SessionModel session) {
    showSessionDetail(context, session, widget.user);
  }

  List<SessionModel> getSessionsOn(DateTime day) {
    List<SessionModel> result = [];
    for (SessionModel session in schedule.sessions) {
      if (sameDay(session.start, day)) result.add(session);
    }
    return result;
  }

  Widget weekBar() {
    AppColors c = context.colors;
    bool isThisWeek = sameDay(weekStart, mondayOf(DateTime.now()));
    return Row(
      children: [
        RoundIconButton(
          icon: Icons.chevron_left_rounded,
          label: 'Tuần trước',
          onTap: previousClick,
        ),
        SizedBox(width: 8),
        RoundIconButton(
          icon: Icons.chevron_right_rounded,
          label: 'Tuần sau',
          onTap: nextClick,
        ),
        SizedBox(width: 14),
        Expanded(
          child: Text(
            '${dm(weekStart)} - ${dm(addDays(weekStart, 6))}',
            style: AppText.mono(14, c.text, weight: FontWeight.w600),
          ),
        ),
        if (!isThisWeek)
          Pressable(
            onTap: thisWeekClick,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(99)),
              child: Text('Tuần này', style: AppText.body(13, c.accent, weight: FontWeight.w600)),
            ),
          ),
      ],
    );
  }

  Widget dayTitle(DateTime day) {
    AppColors c = context.colors;
    bool isToday = sameDay(day, DateTime.now());
    return Row(
      children: [
        Text(weekdayName(day), style: AppText.display(17, isToday ? c.accent : c.text)),
        SizedBox(width: 8),
        Text(dm(day), style: AppText.mono(13, c.muted)),
        SizedBox(width: 8),
        if (isToday)
          Text('Hôm nay', style: AppText.body(12, c.accent, weight: FontWeight.w600)),
      ],
    );
  }

  Widget dayBlock(DateTime day) {
    List<SessionModel> sessions = getSessionsOn(day);
    if (sessions.isEmpty) return SizedBox.shrink();
    return Column(
      children: [
        dayTitle(day),
        SizedBox(height: 10),
        for (int i = 0; i < sessions.length; i++)
          Container(
            margin: EdgeInsets.only(bottom: 10),
            child: SessionTile(
              session: sessions[i],
              isStudent: widget.user.isStudent,
              status: schedule.statuses[sessions[i].id],
              count: schedule.counts[sessions[i].id],
              onTap: () => sessionClick(sessions[i]),
            ),
          ),
        SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: RefreshIndicator(
          onRefresh: loadData,
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 16, 20, 140),
            children: [
              Text('Lịch học', style: AppText.display(32, c.text, spacing: -0.02)),
              SizedBox(height: 14),
              weekBar(),
              SizedBox(height: 20),
              if (loading) LoadingView(),
              if (!loading && !hasData) LoadErrorView(message: error, onRetry: loadData),
              if (hasData && error != '') StaleNotice(message: error, onRetry: loadData),
              if (hasData && schedule.sessions.isEmpty)
                EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'Tuần này không có lớp',
                  message: 'Dùng hai nút mũi tên để xem tuần khác.',
                ),
              for (int i = 0; i < 7; i++) dayBlock(addDays(weekStart, i)),
            ],
          ),
        ),
      ),
    );
  }
}
