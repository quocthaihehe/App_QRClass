import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Models/ApiResponse.dart';
import '../../Models/PaperInfoModel.dart';
import '../../Models/SessionModel.dart';
import '../../Services/Leave/TeachingLeaveService.dart';
import '../../Services/Schedule/ScheduleService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/AppButton.dart';
import '../Common/Toast.dart';
import 'MakeupTimeFields.dart';
import 'PaperInfoFields.dart';
import 'SessionPicker.dart';

Future<void> showTeachingLeaveFormSheet(BuildContext context) async {
  bool? saved = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => TeachingLeaveFormSheet(),
  );
  if (saved == true && context.mounted) {
    showToast(context, 'Đã tạo đơn, bấm "Xem và in đơn" để nộp Khoa');
  }
}

/// Form đơn xin nghỉ dạy và dạy bù của giảng viên
class TeachingLeaveFormSheet extends StatefulWidget {
  TeachingLeaveFormSheet({super.key});

  @override
  State<TeachingLeaveFormSheet> createState() {
    return _TeachingLeaveFormSheet();
  }
}

class _TeachingLeaveFormSheet extends State<TeachingLeaveFormSheet> {
  late ScheduleService scheduleService = context.read<ScheduleService>();
  late TeachingLeaveService leaveService = context.read<TeachingLeaveService>();
  TextEditingController reasonController = TextEditingController();
  TextEditingController roomController = TextEditingController();
  TextEditingController phoneController = TextEditingController();
  TextEditingController placeController = TextEditingController();

  List<SessionModel> sessions = [];
  SessionModel? selected;
  DateTime? makeupDay;
  TimeOfDay? makeupTime;
  bool loading = true;
  bool sending = false;
  String loadError = '';
  String error = '';

  @override
  void initState() {
    super.initState();
    loadData();
    loadLastInfo();
  }

  @override
  void dispose() {
    reasonController.dispose();
    roomController.dispose();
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
      if (response.status) {
        sessions = response.data!;
      } else {
        loadError = response.message;
      }
    });
  }

  /// Điền sẵn thông tin của đơn trước, không ghi đè chỗ đã gõ
  Future<void> loadLastInfo() async {
    PaperInfoModel info = await leaveService.getLastInfo();
    if (!mounted) return;
    if (phoneController.text == '') phoneController.text = info.phone;
    if (placeController.text == '') placeController.text = info.place;
  }

  /// Ghép ngày và giờ đã chọn, chưa chọn đủ thì trả null
  DateTime? getMakeupStart() {
    if (makeupDay == null || makeupTime == null) return null;
    return DateTime(
      makeupDay!.year,
      makeupDay!.month,
      makeupDay!.day,
      makeupTime!.hour,
      makeupTime!.minute,
    );
  }

  void showError(String message) {
    if (!mounted) return;
    setState(() {
      sending = false;
      error = message;
    });
  }

  Future<void> sendClick() async {
    DateTime? makeupStart = getMakeupStart();
    String formError = leaveService.checkForm(
      selected,
      reasonController.text,
      makeupStart,
      roomController.text,
    );
    if (formError != '') return showError(formError);

    setState(() {
      sending = true;
      error = '';
    });
    PaperInfoModel info = PaperInfoModel();
    info.phone = phoneController.text.trim();
    info.place = placeController.text.trim();
    ApiResponse response = await leaveService.createLeave(
      selected!,
      reasonController.text,
      makeupStart!,
      roomController.text,
      info,
    );
    if (!response.status) return showError(response.message);
    if (mounted) Navigator.of(context).pop(true);
  }

  Widget label(AppColors c, String text) {
    return Text(text, style: AppText.body(14, c.text, weight: FontWeight.w600));
  }

  Widget makeupFields(AppColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label(c, 'Buổi dạy bù'),
        MakeupTimeFields(
          day: makeupDay,
          time: makeupTime,
          onDay: (day) => setState(() => makeupDay = day),
          onTime: (time) => setState(() => makeupTime = time),
        ),
        SizedBox(height: 10),
        TextField(
          controller: roomController,
          maxLength: 30,
          style: AppText.body(15, c.text),
          decoration: InputDecoration(hintText: 'Phòng dạy bù', fillColor: c.bg, counterText: ''),
        ),
      ],
    );
  }

  Widget reasonField(AppColors c) {
    return TextField(
      controller: reasonController,
      minLines: 3,
      maxLines: 4,
      maxLength: 500,
      textCapitalization: TextCapitalization.sentences,
      style: AppText.body(15, c.text),
      decoration: InputDecoration(hintText: 'Lý do xin nghỉ', fillColor: c.bg),
    );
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
            Text('Đơn xin nghỉ dạy và dạy bù', style: AppText.display(22, c.text)),
            SizedBox(height: 4),
            Text('Họ tên, mã số và khoa được điền sẵn trên đơn.', style: AppText.body(14, c.muted)),
            SizedBox(height: 16),
            label(c, 'Buổi xin nghỉ'),
            SizedBox(height: 10),
            SessionPicker(
              sessions: sessions,
              selected: selected,
              loading: loading,
              error: loadError,
              onRetry: loadData,
              onSelected: (session) => setState(() => selected = session),
            ),
            SizedBox(height: 14),
            reasonField(c),
            SizedBox(height: 10),
            makeupFields(c),
            SizedBox(height: 16),
            PaperInfoFields(phoneController: phoneController, placeController: placeController),
            if (error != '')
              Container(
                margin: EdgeInsets.only(top: 10),
                child: Text(error, style: AppText.body(13, c.danger)),
              ),
            SizedBox(height: 16),
            AppButton(
              label: 'Tạo đơn',
              loading: sending,
              onTap: loading || sessions.isEmpty ? null : sendClick,
            ),
          ],
        ),
      ),
    );
  }
}
