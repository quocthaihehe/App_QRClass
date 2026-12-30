import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Attendance/NeedFaceDialog.dart';
import '../../Components/Common/AppButton.dart';
import '../../Components/Common/CountdownRing.dart';
import '../../Components/Common/RoundIconButton.dart';
import '../../Components/Common/StatusChip.dart';
import '../../Components/Face/FaceCapture.dart';
import '../../Models/UserModel.dart';
import '../../Services/Attendance/SurpriseVerifyService.dart';
import '../../Utils/Format.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class SurpriseVerifyView extends StatelessWidget {
  SurpriseVerifyView({super.key, required this.checkId, required this.user});

  final String checkId;
  final UserModel user;

  @override
  Widget build(BuildContext context) {
    FaceCapture faceCapture = context.read<FaceCapture>();
    return ChangeNotifierProvider(
      create: (providerContext) => SurpriseVerifyService(
        checkId: checkId,
        user: user,
        surpriseRepository: providerContext.read(),
        faceRepository: providerContext.read(),
        captureFace: (limit) => faceCapture.capture(context, limit: limit),
      ),
      child: SurpriseVerifyBody(),
    );
  }
}

class SurpriseVerifyBody extends StatefulWidget {
  SurpriseVerifyBody({super.key});

  @override
  State<SurpriseVerifyBody> createState() {
    return _SurpriseVerifyBody();
  }
}

class _SurpriseVerifyBody extends State<SurpriseVerifyBody> {
  late SurpriseVerifyService verifyService = context.read<SurpriseVerifyService>();
  bool dialogOpen = false;

  @override
  void initState() {
    super.initState();
    verifyService.addListener(checkNeedFace);
  }

  @override
  void dispose() {
    verifyService.removeListener(checkNeedFace);
    super.dispose();
  }

  Future<void> checkNeedFace() async {
    if (verifyService.phase != SurpriseVerifyPhase.needFace || dialogOpen) return;
    dialogOpen = true;
    bool agreed = await showNeedFaceDialog(
      context,
      'Điểm danh bất ngờ yêu cầu xác thực khuôn mặt trong 60 giây. Hãy đăng ký rồi quay lại đây.',
    );
    dialogOpen = false;
    if (!mounted) return;
    verifyService.dismissNeedFace();
    if (agreed) context.push('/face');
  }

  bool get done {
    return verifyService.phase == SurpriseVerifyPhase.success;
  }

  bool get expired {
    return verifyService.phase == SurpriseVerifyPhase.expired;
  }

  bool get verifying {
    return verifyService.phase == SurpriseVerifyPhase.verifying;
  }

  Color getColor() {
    AppColors c = context.colors;
    if (done) return c.success;
    if (expired) return c.danger;
    return c.accent;
  }

  String getSubtitle() {
    if (verifyService.check != null) {
      return '${verifyService.check!.courseName} · Phòng ${verifyService.check!.room}';
    }
    if (verifyService.error != '') return 'Chưa tải được thông tin';
    return 'Đang tải thông tin...';
  }

  String getTitle() {
    if (done) return 'Đã xác thực khuôn mặt';
    if (expired) return 'Đã hết 60 giây xác thực';
    if (verifying) return 'Đang đối chiếu khuôn mặt...';
    return 'Giảng viên yêu cầu xác thực có mặt giữa giờ';
  }

  String getHint() {
    if (done) {
      return 'Kết quả đã được gửi trực tiếp đến giảng viên ${verifyService.check!.lecturerName}.';
    }
    if (expired) return 'Liên hệ giảng viên nếu bạn gặp sự cố khi xác thực.';
    return 'Hoàn tất xác thực khuôn mặt trước khi đồng hồ về 00:00.';
  }

  Widget topBar() {
    return Row(
      children: [
        RoundIconButton.onDark(
          icon: Icons.arrow_back_rounded,
          label: 'Quay lại',
          onTap: () => context.pop(),
        ),
        Spacer(),
        if (verifyService.check != null) statusChip(),
      ],
    );
  }

  Widget statusChip() {
    if (done) return StatusChip(label: 'Đã xác thực', tone: ChipTone.success);
    if (expired) return StatusChip(label: 'Hết giờ', tone: ChipTone.danger);
    return StatusChip(label: 'Còn ${verifyService.secondsLeft}s', tone: ChipTone.warning);
  }

  Widget ringContent() {
    if (verifying) {
      return CircularProgressIndicator(strokeWidth: 3.5, color: context.colors.accent);
    }
    IconData icon = Icons.face_retouching_natural_rounded;
    String time = mmss(Duration(seconds: verifyService.secondsLeft));
    if (expired) icon = Icons.timer_off_outlined;
    if (done) {
      icon = Icons.verified_user_rounded;
      time = hms(verifyService.verifiedAt!);
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 62, color: getColor()),
        SizedBox(height: 10),
        Text(time, style: AppText.mono(26, ScanColors.text, weight: FontWeight.w600)),
      ],
    );
  }

  Widget countdown() {
    double progress = 0;
    if (verifyService.check != null) {
      progress = verifyService.secondsLeft / verifyService.check!.durationSeconds;
    }
    if (done) progress = 1;
    if (expired) progress = 0;
    return CountdownRing(
      progress: progress,
      color: getColor(),
      track: ScanColors.frame,
      size: Parameter.width * 0.6,
      stroke: 10,
      child: Container(
        width: Parameter.width * 0.48,
        height: Parameter.width * 0.48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: ScanColors.frame, shape: BoxShape.circle),
        child: ringContent(),
      ),
    );
  }

  Widget bottomButton() {
    if (done || expired) {
      return AppButton(
        label: 'Quay lại',
        kind: done ? AppButtonKind.primary : AppButtonKind.secondary,
        onTap: () => context.pop(),
      );
    }
    if (verifyService.check == null) {
      bool loading = verifyService.phase == SurpriseVerifyPhase.loading;
      return AppButton(
        label: 'Thử lại',
        icon: Icons.refresh_rounded,
        onTap: loading ? null : verifyService.load,
      );
    }
    return AppButton(
      label: 'Xác thực khuôn mặt ngay',
      icon: Icons.face_rounded,
      loading: verifying,
      onTap: verifyService.verify,
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<SurpriseVerifyService>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: ScanColors.bg,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                topBar(),
                SizedBox(height: 18),
                Text(
                  'Điểm danh bất ngờ',
                  style: AppText.display(28, ScanColors.text, spacing: -0.02),
                ),
                SizedBox(height: 4),
                Text(getSubtitle(), style: AppText.body(14, ScanColors.muted)),
                Spacer(),
                Center(child: countdown()),
                SizedBox(height: 28),
                Center(
                  child: Text(
                    getTitle(),
                    textAlign: TextAlign.center,
                    style: AppText.display(22, ScanColors.text, spacing: -0.01),
                  ),
                ),
                SizedBox(height: 8),
                Center(
                  child: Text(
                    getHint(),
                    textAlign: TextAlign.center,
                    style: AppText.body(14, ScanColors.muted, height: 1.45),
                  ),
                ),
                if (verifyService.error != '')
                  Container(
                    margin: EdgeInsets.only(top: 12),
                    alignment: Alignment.center,
                    child: Text(
                      verifyService.error,
                      textAlign: TextAlign.center,
                      style: AppText.body(14, context.colors.danger, weight: FontWeight.w600),
                    ),
                  ),
                Spacer(),
                bottomButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
