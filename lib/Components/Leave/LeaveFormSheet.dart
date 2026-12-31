import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/PaperInfoModel.dart';
import '../../Models/SessionModel.dart';
import '../../Services/Leave/LeaveService.dart';
import '../../Services/Schedule/ScheduleService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/Toast.dart';
import 'Evidence.dart';
import 'PaperInfoFields.dart';
import 'SessionPicker.dart';

Future<void> showLeaveFormSheet(BuildContext context, {SessionModel? initial}) async {
  bool? sent = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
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
  TextEditingController classController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController placeController = TextEditingController();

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
    loadLastInfo();
  }

  @override
  void dispose() {
    reasonController.dispose();
    classController.dispose();
    phoneController.dispose();
    placeController.dispose();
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

  /// Điền sẵn thông tin của đơn trước, không ghi đè chỗ đã gõ
  Future<void> loadLastInfo() async {
    PaperInfoModel info = await leaveService.getLastInfo();
    if (!mounted) return;
    if (classController.text == '') classController.text = info.className;
    if (phoneController.text == '') phoneController.text = info.phone;
    if (placeController.text == '') placeController.text = info.place;
  }

  /// Buổi chọn sẵn có thể nằm ngoài 10 ngày tới nên thêm vào đầu danh sách
  void addInitial() {
    if (widget.initial == null) return;
    for (SessionModel session in sessions) {
      if (session.id == widget.initial!.id) return;
    }
    sessions.insert(0, widget.initial!);
  }

  void sessionClick(SessionModel session) {
    setState(() => selected = session);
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

    PaperInfoModel info = PaperInfoModel();
    info.className = classController.text.trim();
    info.phone = phoneController.text.trim();
    info.place = placeController.text.trim();
    ApiResponse response = await leaveService.createLeave(
      selected!,
      reasonController.text,
      images,
      info,
    );
    if (!response.status) return showError(response.message);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    // Bàn phím hiện lên thì đẩy form lên theo
    double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // Chừa chỗ cho thanh điều hướng của Android
    double navigation = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + keyboard + navigation),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Đơn xin phép nghỉ học', style: AppText.display(22, c.text)),
            SizedBox(height: 4),
            Text('Họ tên, mã số và khoa được điền sẵn trên đơn.', style: AppText.body(14, c.muted)),
            SizedBox(height: 16),
            SessionPicker(
              sessions: sessions,
              selected: selected,
              loading: loading,
              error: loadError,
              onRetry: loadData,
              onSelected: sessionClick,
            ),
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
            PaperInfoFields(
              classController: classController,
              phoneController: phoneController,
              placeController: placeController,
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
