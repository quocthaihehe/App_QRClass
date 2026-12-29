import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/qr_morph_grid.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../data/models/app_user.dart';
import '../../face/data/face_capture.dart';
import '../viewmodel/scan_viewmodel.dart';

/// Màn điểm danh của sinh viên: quét mã QR rồi chụp khuôn mặt.
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ScanViewModel(user, context.read(), context.read(), context.read()),
      child: const _ScanView(),
    );
  }
}

class _ScanView extends StatelessWidget {
  const _ScanView();

  /// Toàn bộ các bước khi bấm nút "Quét mã QR".
  Future<void> _start(BuildContext context, ScanViewModel vm) async {
    // Bước 1: mở camera quét mã. Đóng camera thì token là null
    final token = await showDialog<String>(
      context: context,
      builder: (_) => const Dialog.fullscreen(child: _QrCamera()),
    );
    if (token == null || !context.mounted) return;

    // Bước 2: kiểm tra mã, chụp khuôn mặt và gửi lên máy chủ
    await vm.checkIn(token, () async => context.mounted ? captureFace(context) : null);

    // Bước 3: chưa đăng ký khuôn mặt thì mời đăng ký
    if (vm.phase == ScanPhase.needFace && context.mounted) {
      final register = await _askRegisterFace(context);
      vm.reset();
      if (register == true && context.mounted) context.push('/face');
    }
  }

  /// Hộp thoại mời đăng ký khuôn mặt. Trả về true nếu chọn "Đăng ký ngay".
  Future<bool?> _askRegisterFace(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chưa đăng ký khuôn mặt'),
        content: const Text(
          'Cần đăng ký khuôn mặt mới điểm danh được. Đăng ký xong, bạn quét lại mã QR. '
          'Nếu không đăng ký được, hãy nhờ giảng viên điểm danh tay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Để sau'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đăng ký ngay'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScanViewModel>();
    final session = vm.session;
    final success = vm.phase == ScanPhase.success;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // chữ trắng trên thanh trạng thái vì nền tối
      child: ColoredBox(
        color: ScanColors.bg,
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BackCircleButton(dark: true),
                const SizedBox(height: 18),
                // Tiêu đề và tên buổi học đang diễn ra
                Text('Điểm danh', style: AppText.display(32, ScanColors.text, spacing: -0.02)),
                const SizedBox(height: 4),
                Text(
                  session == null
                      ? 'Hiện không có lớp đang diễn ra'
                      : '${session.courseName} · ${session.room}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, ScanColors.muted),
                ),
                const SizedBox(height: 28),

                // Khung trang trí, thành dấu tick khi điểm danh xong
                Center(
                  child: _Frame(verifying: vm.phase == ScanPhase.verifying, success: success),
                ),
                const SizedBox(height: 24),

                // Kết quả, hoặc phần hướng dẫn và nút quét
                if (success) _SuccessCard(vm: vm) else ..._scanControls(context, vm),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Lời hướng dẫn, thông báo lỗi và nút quét mã.
  List<Widget> _scanControls(BuildContext context, ScanViewModel vm) {
    return [
      if (vm.error != null) ...[
        Center(
          child: Text(
            vm.error!,
            textAlign: TextAlign.center,
            style: AppText.body(14, context.colors.danger, weight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 20),
      ],
      AppButton(
        label: 'Quét mã QR',
        icon: Icons.qr_code_scanner_rounded,
        loading: vm.phase == ScanPhase.verifying,
        onTap: () => _start(context, vm),
      ),
      const SizedBox(height: 12),
      Text(
        'Quét mã giảng viên đang hiển thị, sau đó chụp khuôn mặt để xác minh.',
        textAlign: TextAlign.center,
        style: AppText.body(12, ScanColors.muted, height: 1.4),
      ),
    ];
  }
}

/// Camera quét mã QR. Quét được mã nào thì đóng lại và trả về nội dung mã đó.
class _QrCamera extends StatefulWidget {
  const _QrCamera();

  @override
  State<_QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<_QrCamera> {
  bool _found = false; // camera có thể đọc một mã nhiều lần, chỉ lấy lần đầu

  void _onDetect(BarcodeCapture capture) {
    final value = capture.barcodes.firstOrNull?.rawValue; // nội dung mã
    if (_found || value == null) return;
    _found = true;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quét mã QR'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: MobileScanner(onDetect: _onDetect), // tự bật và tắt camera
    );
  }
}

/// Khung vuông ở giữa màn hình, có lưới ô vuông chuyển động.
class _Frame extends StatelessWidget {
  const _Frame({required this.verifying, required this.success});

  final bool verifying; // đang xác minh thì phủ lớp chờ lên trên
  final bool success; // thành công thì lưới xếp thành dấu tick

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 310,
      height: 310,
      decoration: BoxDecoration(
        color: ScanColors.frame,
        borderRadius: BorderRadius.circular(36),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Bốn góc khung
          CustomPaint(
            size: const Size(310, 310),
            painter: _BracketPainter(success ? c.accent : ScanColors.text),
          ),
          QrMorphGrid(
            success: success,
            baseColor: ScanColors.text,
            accent: c.accent,
          ),
          // Lớp phủ có vòng xoay khi đang xác minh
          if (verifying)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ScanColors.frame.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(36),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(strokeWidth: 3.5, color: c.accent),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Đang xác minh',
                      style: AppText.body(15, ScanColors.text, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Vẽ bốn góc vuông bo tròn quanh khung.
class _BracketPainter extends CustomPainter {
  _BracketPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 22.0; // cách mép khung
    const len = 34.0; // chiều dài mỗi cạnh góc
    const r = 14.0; // độ bo tròn
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    // Hình của góc trên bên trái
    final path = Path()
      ..moveTo(inset, inset + len)
      ..lineTo(inset, inset + r)
      ..arcToPoint(const Offset(inset + r, inset), radius: const Radius.circular(r))
      ..lineTo(inset + len, inset);
    // Vẽ 4 lần, mỗi lần xoay khung vẽ thêm 90 độ quanh tâm
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.rotate(i * math.pi / 2);
      canvas.translate(-size.width / 2, -size.height / 2);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BracketPainter old) => old.color != color;
}

/// Thẻ kết quả khi điểm danh thành công.
class _SuccessCard extends StatelessWidget {
  const _SuccessCard({required this.vm});

  final ScanViewModel vm;

  @override
  Widget build(BuildContext context) {
    final record = vm.result!;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ScanColors.frame,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tiêu đề và nhãn đúng giờ hoặc đi trễ
          Row(
            children: [
              Text('Đã có mặt', style: AppText.display(24, ScanColors.text)),
              const Spacer(),
              StatusChip(
                label: record.isLate ? 'Đi trễ' : 'Đúng giờ',
                tone: record.isLate ? ChipTone.warning : ChipTone.success,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Giờ điểm danh, tên môn và phòng
          Text(
            hms(record.checkedAt),
            style: AppText.mono(30, context.colors.accent, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            '${record.session.courseName} · ${record.session.room}',
            style: AppText.body(14, ScanColors.muted),
          ),
          const SizedBox(height: 18),
          AppButton(label: 'Xong', onTap: vm.reset),
        ],
      ),
    );
  }
}
