import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/BackButtonRow.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/Toast.dart';
import '../../Components/Profile/ChangeRequestCard.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/ChangeRequestModel.dart';
import '../../Services/Profile/DeviceChangesService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class DeviceChangesView extends StatefulWidget {
  DeviceChangesView({super.key});

  @override
  State<DeviceChangesView> createState() {
    return _DeviceChangesView();
  }
}

class _DeviceChangesView extends State<DeviceChangesView> {
  late DeviceChangesService deviceChangesService = context.read<DeviceChangesService>();
  List<ChangeRequestModel> requests = [];
  bool loading = true;
  String error = '';

  String busyId = '';

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    ApiResponse<List<ChangeRequestModel>> response = await deviceChangesService.getRequests();
    if (!mounted) return;
    setState(() {
      loading = false;
      if (response.status) {
        requests = response.data!;
        error = '';
      } else {
        error = response.message;
      }
    });
  }

  Future<void> approveClick(ChangeRequestModel request) async {
    if (busyId != '') return;
    setState(() => busyId = request.id);
    ApiResponse response = await deviceChangesService.approve(request);
    if (request.kind == ChangeKind.device) {
      showResult(request, response, 'Đã duyệt. ${request.studentName} dùng được máy mới, máy cũ bị chặn.');
    } else {
      showResult(request, response, 'Đã duyệt khuôn mặt mới của ${request.studentName}.');
    }
  }

  Future<void> rejectClick(ChangeRequestModel request) async {
    if (busyId != '') return;
    setState(() => busyId = request.id);
    ApiResponse response = await deviceChangesService.reject(request);
    showResult(request, response, 'Đã từ chối yêu cầu của ${request.studentName}.');
  }

  void showResult(ChangeRequestModel request, ApiResponse response, String successMessage) {
    if (!mounted) return;
    setState(() {
      busyId = '';
      if (response.status) requests.remove(request);
    });
    showToast(context, response.status ? successMessage : response.message);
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
              Text('Yêu cầu cần duyệt', style: AppText.display(28, c.text, spacing: -0.02)),
              SizedBox(height: 4),
              Text(
                'Sinh viên muốn đổi điện thoại hoặc đổi khuôn mặt. Hãy gặp trực tiếp sinh viên trước khi duyệt.',
                style: AppText.body(14, c.muted, height: 1.4),
              ),
              SizedBox(height: 18),
              if (loading) LoadingView(),
              if (error != '') LoadErrorView(message: error, onRetry: loadData),
              if (!loading && error == '' && requests.isEmpty)
                EmptyState(
                  icon: Icons.verified_user_outlined,
                  title: 'Không có yêu cầu nào',
                  message: 'Yêu cầu đổi điện thoại, đổi khuôn mặt của sinh viên lớp bạn sẽ hiện ở đây.',
                ),
              if (error == '')
                for (int i = 0; i < requests.length; i++)
                  Container(
                    margin: EdgeInsets.only(bottom: 12),
                    child: ChangeRequestCard(
                      request: requests[i],
                      busy: busyId == requests[i].id,
                      onApprove: () => approveClick(requests[i]),
                      onReject: () => rejectClick(requests[i]),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
