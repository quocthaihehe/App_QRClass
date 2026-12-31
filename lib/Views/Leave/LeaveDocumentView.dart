import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppButton.dart';
import '../../Components/Common/BackButtonRow.dart';
import '../../Components/Common/EmptyState.dart';
import '../../Components/Common/LoadErrorView.dart';
import '../../Components/Common/Toast.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/LeaveModel.dart';
import '../../Models/TeachingLeaveModel.dart';
import '../../Services/Leave/LeaveDocumentService.dart';
import '../../Services/Leave/LeaveService.dart';
import '../../Services/Leave/TeachingLeaveService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';

/// Xem đơn dạng PDF khổ A4, in hoặc chia sẻ. Dùng chung cho đơn nghỉ học và đơn nghỉ dạy
class LeaveDocumentView extends StatefulWidget {
  LeaveDocumentView({super.key, required this.leaveId, this.isTeaching = false});

  final String leaveId;
  final bool isTeaching;

  @override
  State<LeaveDocumentView> createState() {
    return _LeaveDocumentView();
  }
}

class _LeaveDocumentView extends State<LeaveDocumentView> {
  late LeaveDocumentService documentService = context.read<LeaveDocumentService>();
  late LeaveService leaveService = context.read<LeaveService>();
  late TeachingLeaveService teachingLeaveService = context.read<TeachingLeaveService>();

  Uint8List? bytes;
  String fileName = '';
  bool loading = true;
  String error = '';

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() {
      loading = true;
      error = '';
    });
    if (widget.isTeaching) {
      await loadTeachingLeave();
    } else {
      await loadLeave();
    }
    if (!mounted) return;
    setState(() => loading = false);
  }

  Future<void> loadLeave() async {
    ApiResponse<LeaveModel> response = await leaveService.getLeave(widget.leaveId);
    if (!response.status) {
      error = response.message;
      return;
    }
    LeaveModel leave = response.data!;
    bytes = await documentService.createStudentPdf(leave);
    fileName = 'don-xin-nghi-hoc-${dayParam(leave.sessionStart)}';
  }

  Future<void> loadTeachingLeave() async {
    ApiResponse<TeachingLeaveModel> response = await teachingLeaveService.getLeave(widget.leaveId);
    if (!response.status) {
      error = response.message;
      return;
    }
    TeachingLeaveModel leave = response.data!;
    bytes = await documentService.createLecturerPdf(leave);
    fileName = 'don-xin-nghi-day-${dayParam(leave.sessionStart)}';
  }

  Future<void> printClick() async {
    try {
      await documentService.printPdf(bytes!, fileName);
    } catch (e) {
      debugPrint('Không in được đơn: $e');
      if (mounted) showToast(context, 'Máy này chưa in được. Hãy chia sẻ file PDF để in ở máy khác.');
    }
  }

  Future<void> shareClick() async {
    try {
      await documentService.sharePdf(bytes!, fileName);
    } catch (e) {
      debugPrint('Không chia sẻ được đơn: $e');
      if (mounted) showToast(context, 'Chưa chia sẻ được file PDF. Hãy thử lại.');
    }
  }

  Widget preview(AppColors c) {
    return PdfPreview(
      build: (format) => bytes!,
      useActions: false,
      padding: EdgeInsets.fromLTRB(12, 12, 12, 12),
      scrollViewDecoration: BoxDecoration(color: c.bg),
      pdfPreviewPageDecoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: c.line),
      ),
      loadingWidget: LoadingView(),
      onError: (context, error) => LoadErrorView(
        message: 'Không hiện được bản xem trước. Bạn vẫn chia sẻ được file PDF.',
        onRetry: loadData,
      ),
    );
  }

  Widget buttons() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: AppButton(label: 'Chia sẻ', kind: AppButtonKind.secondary, onTap: shareClick),
          ),
          SizedBox(width: 10),
          Expanded(child: AppButton(label: 'In đơn', onTap: printClick)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 8), child: BackButtonRow()),
            if (loading) Expanded(child: Center(child: LoadingView())),
            if (!loading && error != '')
              Expanded(
                child: Center(child: LoadErrorView(message: error, onRetry: loadData)),
              ),
            if (!loading && error == '') Expanded(child: preview(c)),
            if (!loading && error == '') buttons(),
          ],
        ),
      ),
    );
  }
}
