import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppButton.dart';
import '../../Components/Common/BackButtonRow.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/Toast.dart';
import '../../Components/Leave/CancelDialog.dart';
import '../../Components/Leave/TeachingLeaveCard.dart';
import '../../Components/Leave/TeachingLeaveFormSheet.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/TeachingLeaveModel.dart';
import '../../Services/Leave/TeachingLeaveService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

/// Các đơn xin nghỉ dạy của giảng viên đang đăng nhập
class TeachingLeaveView extends StatefulWidget {
  TeachingLeaveView({super.key});

  @override
  State<TeachingLeaveView> createState() {
    return _TeachingLeaveView();
  }
}

class _TeachingLeaveView extends State<TeachingLeaveView> {
  late TeachingLeaveService leaveService = context.read<TeachingLeaveService>();
  List<TeachingLeaveModel> leaveList = [];
  bool loading = true;
  bool hasData = false;
  String error = '';

  String busyId = '';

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
    ApiResponse<List<TeachingLeaveModel>> response = await leaveService.getLeaves();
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

  Future<void> deleteClick(TeachingLeaveModel leave) async {
    if (busyId != '') return;
    bool agreed = await showCancelDialog(
      context,
      title: 'Xóa đơn này?',
      message: 'Đơn nghỉ dạy môn ${leave.courseName} sẽ bị xóa khỏi app. Bản đã in không bị ảnh hưởng.',
      action: 'Xóa đơn',
    );
    if (!agreed || !mounted) return;
    setState(() => busyId = leave.id);
    ApiResponse response = await leaveService.deleteLeave(leave.id);
    if (!mounted) return;
    setState(() => busyId = '');
    showToast(context, response.status ? 'Đã xóa đơn' : response.message);
  }

  Widget leaveCard(TeachingLeaveModel leave) {
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      child: TeachingLeaveCard(
        leave: leave,
        busy: busyId == leave.id,
        onView: () => context.push('/teaching-leaves/${leave.id}/document'),
        onDelete: () => deleteClick(leave),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: loadData,
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              BackButtonRow(),
              SizedBox(height: 18),
              Text('Đơn xin nghỉ dạy', style: AppText.display(28, c.text)),
              SizedBox(height: 6),
              Text(
                'App chỉ lưu và in đơn. Hãy ký rồi nộp cho Khoa để được duyệt.',
                style: AppText.body(14, c.muted, height: 1.4),
              ),
              SizedBox(height: 16),
              AppButton(
                label: 'Tạo đơn',
                icon: Icons.add_rounded,
                onTap: () => showTeachingLeaveFormSheet(context),
              ),
              SizedBox(height: 18),
              if (loading) LoadingView(),
              if (!loading && !hasData) LoadErrorView(message: error, onRetry: loadData),
              if (hasData && error != '') StaleNotice(message: error, onRetry: loadData),
              if (hasData && leaveList.isEmpty)
                EmptyState(icon: Icons.description_outlined, title: 'Chưa có đơn nào'),
              for (TeachingLeaveModel leave in leaveList) leaveCard(leave),
            ],
          ),
        ),
      ),
    );
  }
}
