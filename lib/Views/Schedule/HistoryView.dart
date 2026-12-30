import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppCard.dart';
import '../../Components/Common/BackButtonRow.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Schedule/HistoryCard.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/AttendanceModel.dart';
import '../../Services/Schedule/HistoryService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class HistoryView extends StatefulWidget {
  HistoryView({super.key});

  @override
  State<HistoryView> createState() {
    return _HistoryView();
  }
}

class _HistoryView extends State<HistoryView> {
  late HistoryService historyService = context.read<HistoryService>();
  List<AttendanceModel> records = [];
  bool loading = true;
  bool hasData = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    historyService.changes.addListener(loadData);
    loadData();
  }

  @override
  void dispose() {
    historyService.changes.removeListener(loadData);
    super.dispose();
  }

  Future<void> loadData() async {
    ApiResponse<List<AttendanceModel>> response = await historyService.getHistory();
    if (!mounted) return;
    setState(() {
      loading = false;
      if (response.status) {
        hasData = true;
        records = response.data!;
        error = '';
      } else {
        error = response.message;
      }
    });
  }

  Widget statBox(AttendanceStatus status, String label, Color color) {
    AppColors c = context.colors;
    return Expanded(
      child: AppCard(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        radius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${historyService.count(records, status)}',
              style: AppText.display(26, color, weight: FontWeight.w800, spacing: -0.03),
            ),
            SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, style: AppText.body(13, c.muted)),
            ),
          ],
        ),
      ),
    );
  }

  Widget statRow() {
    AppColors c = context.colors;
    return Container(
      margin: EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          statBox(AttendanceStatus.present, 'Đúng giờ', c.success),
          SizedBox(width: 8),
          statBox(AttendanceStatus.late, 'Đi trễ', c.warning),
          SizedBox(width: 8),
          statBox(AttendanceStatus.excused, 'Có phép', c.accent),
          SizedBox(width: 8),
          statBox(AttendanceStatus.absent, 'Vắng', c.danger),
        ],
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
              Text('Lịch sử điểm danh', style: AppText.display(28, c.text, spacing: -0.02)),
              SizedBox(height: 18),
              if (loading) LoadingView(),
              if (!loading && !hasData) LoadErrorView(message: error, onRetry: loadData),
              if (hasData && error != '') StaleNotice(message: error, onRetry: loadData),
              if (hasData) statRow(),
              if (hasData && records.isEmpty)
                EmptyState(
                  icon: Icons.history_rounded,
                  title: 'Chưa có lần điểm danh nào',
                  message: 'Kết quả từng buổi, kể cả buổi vắng, sẽ hiện ở đây.',
                ),
              for (int i = 0; i < records.length; i++) HistoryCard(record: records[i]),
            ],
          ),
        ),
      ),
    );
  }
}
