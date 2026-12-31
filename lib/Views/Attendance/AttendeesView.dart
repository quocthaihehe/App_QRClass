import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Attendance/EditStatusSheet.dart';
import '../../Components/Attendance/FilterStrip.dart';
import '../../Components/Attendance/LiveBadge.dart';
import '../../Components/Attendance/StudentRowCard.dart';
import '../../Components/Attendance/SummaryCard.dart';
import '../../Components/Attendance/SurpriseCard.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/RoundIconButton.dart';
import '../../Components/Common/Toast.dart';
import '../../Models/AttendanceModel.dart';
import '../../Models/SessionModel.dart';
import '../../Services/Attendance/AttendeesService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class AttendeesView extends StatelessWidget {
  AttendeesView({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AttendeesService(
        sessionId: sessionId,
        scheduleRepository: context.read(),
        attendanceRepository: context.read(),
        surpriseRepository: context.read(),
      ),
      child: AttendeesBody(),
    );
  }
}

class AttendeesBody extends StatefulWidget {
  AttendeesBody({super.key});

  @override
  State<AttendeesBody> createState() {
    return _AttendeesBody();
  }
}

class _AttendeesBody extends State<AttendeesBody> {
  late AttendeesService attendeesService = context.read<AttendeesService>();

  Future<void> studentClick(AttendeeRow row) async {
    AttendanceStatus? status = await showEditStatusSheet(context, row);
    if (status == null || !mounted) return;
    String error = await attendeesService.setStatus(row.student, status);
    if (!mounted) return;
    if (error == '') {
      showToast(context, '${row.student.firstName}: ${statusLabel(status)} · Đã lưu người sửa');
    } else {
      showToast(context, error);
    }
  }

  Future<void> surpriseClick() async {
    String error = await attendeesService.sendSurpriseCheck();
    if (!mounted) return;
    if (error == '') {
      showToast(context, 'Đã gửi yêu cầu xác thực khuôn mặt (60 giây)');
    } else {
      showToast(context, error);
    }
  }

  String getSubtitle() {
    SessionModel? session = attendeesService.session;
    if (session == null) return '';
    return '${session.courseName} · ${dm(session.start)} · ${hm(session.start)}';
  }

  Widget topBar() {
    return Row(
      children: [
        RoundIconButton(
          icon: Icons.arrow_back_rounded,
          label: 'Quay lại',
          onTap: () => context.pop(),
        ),
        Spacer(),
        LiveBadge(
          isOpen: attendeesService.isOpen,
          connected: attendeesService.liveConnected,
          lastSyncedAt: attendeesService.lastSyncedAt,
        ),
      ],
    );
  }

  Widget summary() {
    return Column(
      children: [
        SummaryCard(service: attendeesService),
        SizedBox(height: 12),
        SurpriseCard(service: attendeesService, onSend: surpriseClick),
        SizedBox(height: 14),
        FilterStrip(service: attendeesService),
        SizedBox(height: 14),
      ],
    );
  }

  Widget emptyText() {
    if (attendeesService.rows.isEmpty) {
      return EmptyState(icon: Icons.groups_2_outlined, title: 'Chưa có danh sách lớp');
    }
    return EmptyState(icon: Icons.groups_2_outlined, title: 'Không có sinh viên ở mục này');
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    context.watch<AttendeesService>();
    List<AttendeeRow> rows = attendeesService.filteredRows;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            topBar(),
            SizedBox(height: 18),
            Text(
              'Bảng điểm danh trực tiếp',
              style: AppText.display(28, c.text, spacing: -0.02),
            ),
            SizedBox(height: 4),
            Text(getSubtitle(), style: AppText.body(15, c.muted)),
            SizedBox(height: 16),
            if (attendeesService.loading) LoadingView(),
            if (!attendeesService.loading && !attendeesService.hasData)
              LoadErrorView(message: attendeesService.loadError, onRetry: attendeesService.load),
            if (attendeesService.hasData && attendeesService.loadError != '')
              StaleNotice(message: attendeesService.loadError, onRetry: attendeesService.load),
            if (attendeesService.hasData) summary(),
            if (attendeesService.hasData && rows.isEmpty) emptyText(),
            for (int i = 0; i < rows.length; i++)
              Container(
                margin: EdgeInsets.only(bottom: 8),
                child: StudentRowCard(
                  row: rows[i],
                  hasSurprise: attendeesService.surpriseCheck != null,
                  onTap: () => studentClick(rows[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
