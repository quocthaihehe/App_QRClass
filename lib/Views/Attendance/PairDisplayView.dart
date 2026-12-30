import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../Components/Common/AppButton.dart';
import '../../Components/Common/QrCameraView.dart';
import '../../Components/Common/RoundIconButton.dart';
import '../../Components/Common/Toast.dart';
import '../../Services/Attendance/PairDisplayService.dart';
import '../../Utils/Parameter.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';

class PairDisplayView extends StatelessWidget {
  PairDisplayView({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PairDisplayService(
        sessionId: sessionId,
        attendanceRepository: context.read(),
      ),
      child: PairDisplayBody(),
    );
  }
}

class PairDisplayBody extends StatefulWidget {
  PairDisplayBody({super.key});

  @override
  State<PairDisplayBody> createState() {
    return _PairDisplayBody();
  }
}

class _PairDisplayBody extends State<PairDisplayBody> {
  late PairDisplayService pairService = context.read<PairDisplayService>();
  TextEditingController codeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    pairService.addListener(checkDone);
  }

  @override
  void dispose() {
    pairService.removeListener(checkDone);
    codeController.dispose();
    super.dispose();
  }

  void checkDone() {
    if (pairService.phase != PairPhase.done) return;
    HapticFeedback.mediumImpact();
    showToast(context, 'Đã ghép màn chiếu. Mở điểm danh để mã hiện lên màn chiếu.');
    context.pop();
  }

  Widget resultArea() {
    AppColors c = context.colors;
    if (pairService.phase == PairPhase.sending) {
      return Center(child: CircularProgressIndicator(color: c.accent, strokeWidth: 3));
    }
    if (pairService.phase == PairPhase.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            pairService.error,
            textAlign: TextAlign.center,
            style: AppText.body(14, c.danger, weight: FontWeight.w600),
          ),
          SizedBox(height: 12),
          AppButton(label: 'Quét lại', kind: AppButtonKind.secondary, onTap: pairService.retry),
        ],
      );
    }
    return SizedBox.shrink();
  }

  Widget codeRow() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppText.mono(22, ScanColors.text, weight: FontWeight.w600),
            decoration: InputDecoration(
              counterText: '',
              hintText: '000000',
              hintStyle: AppText.mono(22, ScanColors.muted.withValues(alpha: 0.4)),
              filled: true,
              fillColor: ScanColors.frame,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
            onSubmitted: pairService.submit,
          ),
        ),
        SizedBox(width: 10),
        SizedBox(
          width: Parameter.width * 0.27,
          child: AppButton(
            label: 'Ghép',
            loading: pairService.phase == PairPhase.sending,
            onTap: () => pairService.submit(codeController.text),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<PairDisplayService>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: ScanColors.bg,
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  RoundIconButton.onDark(
                    icon: Icons.arrow_back_rounded,
                    label: 'Quay lại',
                    onTap: () => context.pop(),
                  ),
                ],
              ),
              SizedBox(height: 18),
              Text('Ghép màn chiếu', style: AppText.display(30, ScanColors.text, spacing: -0.02)),
              SizedBox(height: 6),
              Text(
                'Trên laptop, mở ${Parameter.baseUrl}/present rồi quét mã ghép hiện trên đó.',
                style: AppText.body(14, ScanColors.muted, height: 1.4),
              ),
              SizedBox(height: 22),
              Center(
                child: QrCameraView(
                  size: Parameter.width * 0.77,
                  active: pairService.phase == PairPhase.scanning,
                  onDetect: pairService.submit,
                ),
              ),
              SizedBox(height: 18),
              resultArea(),
              SizedBox(height: 22),
              Text(
                'Hoặc nhập 6 chữ số trên màn chiếu',
                style: AppText.body(13, ScanColors.muted, weight: FontWeight.w600),
              ),
              SizedBox(height: 10),
              codeRow(),
            ],
          ),
        ),
      ),
    );
  }
}
