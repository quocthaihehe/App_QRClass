import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppButton.dart';
import '../../Components/Common/RoundIconButton.dart';
import '../../Components/Face/FaceCapture.dart';
import '../../Components/Face/StepRing.dart';
import '../../Models/ApiResponse.dart';
import '../../Models/FaceStatusModel.dart';
import '../../Services/Face/FaceService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class FaceView extends StatefulWidget {
  FaceView({super.key});

  @override
  State<FaceView> createState() {
    return _FaceView();
  }
}

class _FaceView extends State<FaceView> {
  late FaceService faceService = context.read<FaceService>();

  FaceStatusModel? status;
  bool busy = true;
  String error = '';

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    setState(() {
      busy = true;
      error = '';
    });
    showStatus(await faceService.getStatus());
  }

  Future<void> registerClick() async {
    List<double>? face = await context.read<FaceCapture>().capture(context, register: true);
    if (face == null || !mounted) return;
    setState(() {
      busy = true;
      error = '';
    });
    showStatus(await faceService.register(face));
  }

  void showStatus(ApiResponse<FaceStatusModel> response) {
    if (!mounted) return;
    setState(() {
      busy = false;
      if (response.status) {
        status = response.data;
      } else {
        error = response.message;
      }
    });
  }

  bool get registered {
    return status != null && status!.registered;
  }

  bool get changePending {
    return status != null && status!.changePending;
  }

  String getTitle() {
    if (busy && status == null) return 'Đang tải';
    if (busy) return 'Đang lưu khuôn mặt';
    if (changePending) return 'Đang chờ duyệt';
    if (registered) return 'Đã đăng ký khuôn mặt';
    return 'Đăng ký khuôn mặt';
  }

  String getHint() {
    if (changePending && !registered) {
      return 'Khuôn mặt này giống với một tài khoản khác nên giảng viên cần xem lại. Bạn chưa điểm danh được cho tới khi được duyệt.';
    }
    if (changePending) {
      return 'Giảng viên cần duyệt khuôn mặt mới. Trong lúc chờ, bạn vẫn điểm danh bằng khuôn mặt cũ.';
    }
    if (registered) {
      return 'Mỗi lần điểm danh sẽ được đối chiếu với khuôn mặt này. Đăng ký lại thì phải chờ giảng viên duyệt.';
    }
    return 'Ở chỗ đủ sáng, bỏ khẩu trang, nhìn thẳng rồi quay đầu sang hai bên theo hướng dẫn. Ảnh không được lưu và không gửi đi.';
  }

  Widget faceRing() {
    AppColors c = context.colors;
    return SizedBox(
      width: 270,
      height: 270,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(270, 270),
            painter: StepRing(
              doneSteps: registered ? 3 : 0,
              active: busy,
              color: c.accent,
              track: ScanColors.frame,
            ),
          ),
          Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(color: ScanColors.frame, shape: BoxShape.circle),
            child: Icon(
              registered ? Icons.check_rounded : Icons.face_retouching_natural_rounded,
              size: registered ? 96 : 88,
              color: registered ? c.accent : ScanColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget buttons() {
    if (status == null) {
      return AppButton(label: 'Thử lại', loading: busy, onTap: loadData);
    }
    if (!registered && !changePending) {
      return AppButton(label: 'Bắt đầu đăng ký', loading: busy, onTap: registerClick);
    }
    return Column(
      children: [
        if (registered)
          Container(
            margin: EdgeInsets.only(bottom: 10),
            child: AppButton(label: 'Xong', onTap: () => context.pop()),
          ),
        AppButton(
          label: 'Đăng ký lại',
          kind: AppButtonKind.secondary,
          loading: busy,
          onTap: registerClick,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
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
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: RoundIconButton.onDark(
                    icon: Icons.arrow_back_rounded,
                    label: 'Quay lại',
                    onTap: () => context.pop(),
                  ),
                ),
                Spacer(),
                faceRing(),
                SizedBox(height: 32),
                Text(
                  getTitle(),
                  textAlign: TextAlign.center,
                  style: AppText.display(26, ScanColors.text, spacing: -0.02),
                ),
                SizedBox(height: 8),
                Text(
                  getHint(),
                  textAlign: TextAlign.center,
                  style: AppText.body(14, ScanColors.muted, height: 1.45),
                ),
                Spacer(),
                if (error != '')
                  Container(
                    margin: EdgeInsets.only(bottom: 14),
                    child: Text(
                      error,
                      textAlign: TextAlign.center,
                      style: AppText.body(14, c.danger),
                    ),
                  ),
                buttons(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
