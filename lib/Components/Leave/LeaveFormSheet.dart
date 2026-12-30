import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/SessionModel.dart';
import '../../Services/Leave/LeaveService.dart';
import '../../Services/Schedule/ScheduleService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/EmptyState.dart';
import '../Common/LoadErrorView.dart';
import '../Common/Pressable.dart';
import '../Common/Toast.dart';
import 'Evidence.dart';

Future<void> showLeaveFormSheet(BuildContext context, {SessionModel? initial}) async {
  bool? sent = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (context) => LeaveFormSheet(initial: initial),
  );
  if (sent == true && context.mounted) {
    showToast(context, 'Đã gửi đơn nghỉ phép');
  }
}

class LeaveFormSheet extends StatefulWidget {
  LeaveFormSheet({super.key, this.initial});

  final SessionModel? initial;

  @override
  State<LeaveFormSheet> createState() {
    return _LeaveFormSheet();
  }
}

class _LeaveFormSheet extends State<LeaveFormSheet> {
  late ScheduleService scheduleService = context.read<ScheduleService>();
  late LeaveService leaveService = context.read<LeaveService>();
  TextEditingController reasonController = TextEditingController();

  List<SessionModel> sessions = [];
  SessionModel? selected;
  List<String> photos = [];
  bool loading = true;
  bool sending = false;
  String loadError = '';
  String error = '';

  @override
  void initState() {
    super.initState();
    selected = widget.initial;
    loadData();
  }

  @override
  void dispose() {
    reasonController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    setState(() {
      loading = true;
      loadError = '';
    });
    ApiResponse<List<SessionModel>> response = await scheduleService.getUpcoming(10);
    if (!mounted) return;
    setState(() {
      loading = false;
      if (response.status) sessions = response.data!;
      addInitial();
      // Lỗi nhưng đã chọn sẵn buổi thì vẫn viết đơn được
      if (!response.status && sessions.isEmpty) loadError = response.message;
    });
  }

  /// Buổi chọn sẵn có thể nằm ngoài 10 ngày tới nên thêm vào đầu danh sách
  void addInitial() {
    if (widget.initial == null) return;
    for (SessionModel session in sessions) {
      if (session.id == widget.initial!.id) return;
    }
    sessions.insert(0, widget.initial!);
  }

  void sessionClick(int index) {
    setState(() => selected = sessions[index]);
  }

  Future<void> addPhotoClick() async {
    FocusScope.of(context).unfocus();
    try {
      String? path = await pickEvidence(context);
      if (path == null || !mounted) return;
      setState(() => photos.add(path));
    } catch (e) {
      debugPrint('Không lấy được ảnh: $e');
      showError('Chưa lấy được ảnh. Kiểm tra quyền máy ảnh và thư viện ảnh của app.');
    }
  }

  void removePhotoClick(int index) {
    setState(() => photos.removeAt(index));
  }

  void showError(String message) {
    if (!mounted) return;
    setState(() {
      sending = false;
      error = message;
    });
  }

  Future<void> sendClick() async {
    String formError = leaveService.checkForm(selected, reasonController.text);
    if (formError != '') return showError(formError);

    setState(() {
      sending = true;
      error = '';
    });
    List<String>? images = await readEvidence(photos);
    if (images == null) return showError('Không đọc được ảnh minh chứng. Hãy bỏ ảnh rồi chọn lại.');

    ApiResponse response = await leaveService.createLeave(selected!, reasonController.text, images);
    if (!response.status) return showError(response.message);
    if (mounted) Navigator.of(context).pop(true);
  }

  Widget sessionItem(int index) {
    AppColors c = context.colors;
    SessionModel session = sessions[index];
    bool isSelected = selected != null && session.id == selected!.id;
    return Pressable(
      onTap: () => sessionClick(index),
      scale: 0.98,
      child: Container(
        margin: EdgeInsets.only(top: index == 0 ? 0 : 8),
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? c.soft : c.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? c.accent : Colors.transparent, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.courseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(15, c.text, weight: FontWeight.w600),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '${weekdayName(session.start)}, ${dm(session.start)} · ${hm(session.start)}',
                    style: AppText.body(13, c.muted),
                  ),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle_rounded, color: c.accent, size: 22),
          ],
        ),
      ),
    );
  }

  Widget sessionList() {
    if (loading) return LoadingView();
    if (loadError != '') return LoadErrorView(message: loadError, onRetry: loadData);
    if (sessions.isEmpty) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: 'Không có buổi học nào sắp tới',
        message: 'Trong 10 ngày tới bạn không có lớp.',
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: 230),
      child: ListView(
        shrinkWrap: true,
        children: [
          for (int i = 0; i < sessions.length; i++) sessionItem(i),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    // Bàn phím hiện lên thì đẩy form lên theo
    double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + keyboard),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Đơn xin nghỉ', style: AppText.display(22, c.text)),
            SizedBox(height: 4),
            Text('Chọn buổi học và ghi lý do.', style: AppText.body(14, c.muted)),
            SizedBox(height: 16),
            sessionList(),
            SizedBox(height: 14),
            TextField(
              controller: reasonController,
              minLines: 3,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.body(15, c.text),
              decoration: InputDecoration(hintText: 'Lý do xin nghỉ', fillColor: c.bg),
            ),
            SizedBox(height: 16),
            EvidencePicker(paths: photos, onAdd: addPhotoClick, onRemove: removePhotoClick),
            if (error != '')
              Container(
                margin: EdgeInsets.only(top: 10),
                child: Text(error, style: AppText.body(13, c.danger)),
              ),
            SizedBox(height: 16),
            AppButton(
              label: 'Gửi đơn',
              loading: sending,
              onTap: loading || sessions.isEmpty ? null : sendClick,
            ),
          ],
        ),
      ),
    );
  }
}
