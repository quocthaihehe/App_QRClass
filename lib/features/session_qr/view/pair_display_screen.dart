import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_camera_view.dart';
import '../../../core/widgets/toast.dart';
import '../../../data/repositories/repositories.dart';
import '../viewmodel/pair_display_viewmodel.dart';

/// Giảng viên quét mã ghép trên trang chiếu (laptop cắm máy chiếu) để server
/// đẩy mã QR điểm danh lên màn chiếu.
class PairDisplayScreen extends StatelessWidget {
  const PairDisplayScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => PairDisplayViewModel(
        sessionId: sessionId,
        attendance: ctx.read<AttendanceRepository>(),
      ),
      child: const _PairView(),
    );
  }
}

class _PairView extends StatefulWidget {
  const _PairView();

  @override
  State<_PairView> createState() => _PairViewState();
}

class _PairViewState extends State<_PairView> {
  final _code = TextEditingController();
  bool _closing = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _maybeClose(PairDisplayViewModel vm) {
    if (vm.phase != PairPhase.done || _closing) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      showToast(context, 'Đã ghép màn chiếu. Mở điểm danh để mã hiện lên màn chiếu.');
      context.pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PairDisplayViewModel>();
    final c = context.colors;
    final config = context.read<AppConfig>();
    _maybeClose(vm);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: ScanColors.bg,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  Pressable(
                    onTap: () => context.pop(),
                    scale: 0.9,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(color: ScanColors.frame, shape: BoxShape.circle),
                      child: const Icon(Icons.arrow_back_rounded, color: ScanColors.text, size: 22),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Ghép màn chiếu', style: AppText.display(30, ScanColors.text, spacing: -0.02)),
              const SizedBox(height: 6),
              Text(
                config.useMock
                    ? 'Màn chiếu cần chạy app với server. Bản dữ liệu mẫu chỉ dùng được mã dự phòng trên điện thoại.'
                    : 'Trên laptop, mở ${config.apiBaseUrl}/present rồi quét mã ghép hiện trên đó.',
                style: AppText.body(14, ScanColors.muted, height: 1.4),
              ),
              const SizedBox(height: 22),
              Center(
                child: QrCameraView(
                  active: vm.scanning && !config.useMock,
                  onDetect: vm.submit,
                ),
              ),
              const SizedBox(height: 18),
              if (vm.phase == PairPhase.sending)
                Center(child: CircularProgressIndicator(color: c.accent, strokeWidth: 3))
              else if (vm.phase == PairPhase.error && vm.error != null) ...[
                Text(
                  vm.error!,
                  textAlign: TextAlign.center,
                  style: AppText.body(14, c.danger, weight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                AppButton(label: 'Quét lại', kind: AppButtonKind.secondary, onTap: vm.retry),
              ],
              const SizedBox(height: 22),
              Text(
                'Hoặc nhập 6 chữ số trên màn chiếu',
                style: AppText.body(13, ScanColors.muted, weight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _code,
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
                      onSubmitted: vm.submit,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: AppButton(
                      label: 'Ghép',
                      loading: vm.phase == PairPhase.sending,
                      onTap: config.useMock ? null : () => vm.submit(_code.text),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
