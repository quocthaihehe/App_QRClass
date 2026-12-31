import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppCard.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/NavScrollListener.dart';
import '../../Components/Common/Pressable.dart';
import '../../Components/Common/SegmentedBar.dart';
import '../../Components/Common/Toast.dart';
import '../../Components/Leave/CancelDialog.dart';
import '../../Components/Leave/LeaveCard.dart';
import '../../Components/Leave/LeaveFormSheet.dart';
import '../../Components/Leave/RejectSheet.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/LeaveModel.dart';
import '../../Models/UserModel.dart';
import '../../Services/Leave/LeaveService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class LeaveView extends StatefulWidget {
  LeaveView({super.key, required this.user});

  final UserModel user;

  @override
  State<LeaveView> createState() {
    return _LeaveView();
  }
}

class _LeaveView extends State<LeaveView> {
  late LeaveService leaveService = context.read<LeaveService>();
  List<LeaveModel> leaveList = [];
  bool loading = true;
  bool hasData = false;
  String error = '';

  String busyId = '';

  /// Giảng viên: 0 là chờ duyệt, 1 là đã xử lý
  int tab = 0;

  @override
  void initState() {
    super.initState();
    leaveService.changes.addListener(loadData);
    loadData();
  }

  @override
  void dispose() {
    leaveService.changes.removeListener(loadData);
    super.dispose();
  }

  Future<void> loadData() async {
    ApiResponse<List<LeaveModel>> response = await leaveService.getLeaves();
    if (!mounted) return;
    setState(() {
      loading = false;
      if (response.status) {
        hasData = true;
        leaveList = response.data!;
        error = '';
      } else {
        error = response.message;
      }
    });
  }

  List<LeaveModel> getLeavesByTab(int tab) {
    List<LeaveModel> result = [];
    for (LeaveModel leave in leaveList) {
      if (leave.isPending == (tab == 0)) result.add(leave);
    }
    return result;
  }

  void createClick() {
    showLeaveFormSheet(context);
  }

  Future<void> approveClick(LeaveModel leave) async {
    if (busyId != '') return;
    setState(() => busyId = leave.id);
    ApiResponse response = await leaveService.approveLeave(leave.id);
    showResult(response, 'Đã duyệt đơn của ${leave.studentName}');
  }

  Future<void> rejectClick(LeaveModel leave) async {
    if (busyId != '') return;
    String? note = await showRejectSheet(context, leave);
    if (note == null || !mounted) return;
    setState(() => busyId = leave.id);
    ApiResponse response = await leaveService.rejectLeave(leave.id, note);
    showResult(response, 'Đã từ chối đơn của ${leave.studentName}');
  }

  Future<void> cancelClick(LeaveModel leave) async {
    if (busyId != '') return;
    bool agreed = await showCancelDialog(
      context,
      title: 'Rút đơn này?',
      message: 'Đơn nghỉ môn ${leave.courseName} sẽ bị xóa, giảng viên không còn thấy nữa.',
      action: 'Rút đơn',
    );
    if (!agreed || !mounted) return;
    setState(() => busyId = leave.id);
    ApiResponse response = await leaveService.cancelLeave(leave.id);
    showResult(response, 'Đã rút đơn');
  }

  void showResult(ApiResponse response, String successMessage) {
    if (!mounted) return;
    setState(() => busyId = '');
    if (response.status) {
      showToast(context, successMessage);
    } else {
      showToast(context, response.message);
      // Đơn có thể đã được xử lý ở máy khác nên tải lại
      loadData();
    }
  }

  Widget createButton() {
    AppColors c = context.colors;
    return Pressable(
      onTap: createClick,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, size: 18, color: c.onAccent),
            SizedBox(width: 4),
            Text('Tạo đơn', style: AppText.body(14, c.onAccent, weight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  /// Lối vào đơn xin nghỉ dạy của chính giảng viên
  Widget teachingLeaveButton() {
    AppColors c = context.colors;
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      child: Pressable(
        onTap: () => context.push('/teaching-leaves'),
        child: AppCard(
          child: Row(
            children: [
              Icon(Icons.description_outlined, color: c.accent),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đơn xin nghỉ dạy của tôi',
                      style: AppText.body(15, c.text, weight: FontWeight.w600),
                    ),
                    SizedBox(height: 2),
                    Text('Tạo đơn, đăng ký dạy bù, in nộp Khoa', style: AppText.body(13, c.muted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget emptyText() {
    if (widget.user.isStudent) {
      return EmptyState(
        icon: Icons.mark_email_read_outlined,
        title: 'Chưa có đơn nào',
        message: 'Bấm "Tạo đơn" khi cần xin nghỉ một buổi học.',
      );
    }
    if (tab == 0) {
      return EmptyState(
        icon: Icons.mark_email_read_outlined,
        title: 'Không còn đơn chờ duyệt',
      );
    }
    return EmptyState(icon: Icons.mark_email_read_outlined, title: 'Chưa xử lý đơn nào');
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    bool isStudent = widget.user.isStudent;
    List<LeaveModel> items = leaveList;
    if (!isStudent) {
      items = getLeavesByTab(tab);
    }

    return SafeArea(
      bottom: false,
      child: NavScrollListener(
        child: RefreshIndicator(
          onRefresh: loadData,
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 16, 20, 140),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isStudent ? 'Nghỉ phép' : 'Duyệt đơn',
                      style: AppText.display(32, c.text, spacing: -0.02),
                    ),
                  ),
                  if (isStudent) createButton(),
                ],
              ),
              SizedBox(height: 16),
              if (!isStudent) teachingLeaveButton(),
              if (!isStudent)
                Container(
                  margin: EdgeInsets.only(bottom: 16),
                  child: SegmentedBar(
                    labels: ['Chờ duyệt (${getLeavesByTab(0).length})', 'Đã xử lý'],
                    selected: tab,
                    onChanged: (index) => setState(() => tab = index),
                  ),
                ),
              if (loading) LoadingView(),
              if (!loading && !hasData) LoadErrorView(message: error, onRetry: loadData),
              if (hasData && error != '') StaleNotice(message: error, onRetry: loadData),
              if (hasData && items.isEmpty) emptyText(),
              for (int i = 0; i < items.length; i++)
                Container(
                  margin: EdgeInsets.only(bottom: 12),
                  child: LeaveCard(
                    leave: items[i],
                    isStudent: isStudent,
                    busy: busyId == items[i].id,
                    onView: () => context.push('/leave-document/${items[i].id}'),
                    onApprove: () => approveClick(items[i]),
                    onReject: () => rejectClick(items[i]),
                    onCancel: () => cancelClick(items[i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
