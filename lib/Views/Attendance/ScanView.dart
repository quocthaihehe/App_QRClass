import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Attendance/NeedFaceDialog.dart';
import '../../Components/Attendance/ScanErrorCard.dart';
import '../../Components/Attendance/ScanFrame.dart';
import '../../Components/Attendance/ScanSuccessCard.dart';
import '../../Components/Common/QrCameraView.dart';
import '../../Components/Face/FaceCapture.dart';
import '../../Services/Attendance/ScanService.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class ScanView extends StatelessWidget {
  ScanView({super.key});

  @override
  Widget build(BuildContext context) {
    FaceCapture faceCapture = context.read<FaceCapture>();
    return ChangeNotifierProvider(
      create: (providerContext) => ScanService(
        scheduleRepository: providerContext.read(),
        attendanceRepository: providerContext.read(),
        network: providerContext.read(),
        captureFace: (limit) => faceCapture.capture(context, limit: limit),
      ),
      child: ScanBody(),
    );
  }
}

class ScanBody extends StatefulWidget {
  ScanBody({super.key});

  @override
  State<ScanBody> createState() {
    return _ScanBody();
  }
}

class _ScanBody extends State<ScanBody> {
  late ScanService scanService = context.read<ScanService>();

  bool visible = false;
  bool dialogOpen = false;

  @override
  void initState() {
    super.initState();
    scanService.addListener(checkNeedFace);
  }

  @override
  void dispose() {
    scanService.removeListener(checkNeedFace);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    bool nowVisible = TickerMode.valuesOf(context).enabled;
    if (nowVisible && !visible) scanService.refresh();
    visible = nowVisible;
  }

  Future<void> checkNeedFace() async {
    if (scanService.phase != ScanPhase.needFace || dialogOpen) return;
    dialogOpen = true;
    bool agreed = await showNeedFaceDialog(
      context,
      'Điểm danh cần xác thực khuôn mặt để tránh điểm danh hộ. Đăng ký một lần, mất chưa tới một phút, rồi quét lại mã.',
    );
    dialogOpen = false;
    if (!mounted) return;
    scanService.reset();
    if (agreed) context.push('/face');
  }

  void onDetect(String raw) {
    HapticFeedback.mediumImpact();
    scanService.onScanned(raw);
  }

  Widget camera() {
    return QrCameraView(
      size: Parameter.width * 0.77,
      active: visible && scanService.phase == ScanPhase.idle,
      onDetect: onDetect,
    );
  }

  Widget resultArea() {
    if (scanService.phase == ScanPhase.success) {
      return ScanSuccessCard(record: scanService.result!, onDone: scanService.reset);
    }
    if (scanService.phase == ScanPhase.error) {
      return ScanErrorCard(scanService: scanService);
    }
    String hint = 'Đưa mã QR trên màn chiếu vào khung.';
    if (scanService.phase == ScanPhase.verifying) {
      hint = 'Đang gửi lượt điểm danh, giữ yên máy.';
    }
    return Text(
      hint,
      textAlign: TextAlign.center,
      style: AppText.body(15, ScanColors.muted),
    );
  }

  String getSubtitle() {
    if (scanService.session == null) return 'Quét mã đang chiếu trong lớp';
    return '${scanService.session!.courseName} · ${scanService.session!.room}';
  }

  @override
  Widget build(BuildContext context) {
    context.watch<ScanService>();
    bool success = scanService.phase == ScanPhase.success;
    bool failed = scanService.phase == ScanPhase.error;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: ColoredBox(
        color: ScanColors.bg,
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Điểm danh', style: AppText.display(32, ScanColors.text, spacing: -0.02)),
                SizedBox(height: 4),
                Text(
                  getSubtitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, ScanColors.muted),
                ),
                SizedBox(height: 28),
                Center(
                  child: ScanFrame(
                    camera: success || failed ? null : camera(),
                    verifying: scanService.phase == ScanPhase.verifying,
                    success: success,
                  ),
                ),
                SizedBox(height: 24),
                resultArea(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
