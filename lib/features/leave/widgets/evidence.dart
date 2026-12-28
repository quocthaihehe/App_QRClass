import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/small_buttons.dart';
import '../../../data/remote/demo_api.dart';

/// Mỗi đơn có tối đa 3 ảnh minh chứng.
const int maxEvidence = 3;

/// Lấy ảnh từ [path]: địa chỉ http thì tải từ máy chủ, còn lại là ảnh trên điện thoại.
ImageProvider _image(String path) {
  if (path.startsWith('http')) {
    return NetworkImage(path, headers: DemoApi.instance.authHeaders);
  }
  return FileImage(File(path));
}

/// Hỏi lấy ảnh từ đâu, rồi mở thư viện hoặc camera.
/// Trả về đường dẫn ảnh, hoặc null nếu người dùng hủy.
Future<String?> pickEvidence(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    useRootNavigator: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Chọn từ thư viện'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Chụp ảnh mới'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    // Thu nhỏ ảnh để gửi nhanh và không vượt quá 3 MB
    final photo = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    return photo?.path;
  } catch (_) {
    return null; // ví dụ người dùng không cho phép dùng camera
  }
}

/// Mở ảnh toàn màn hình, phóng to được bằng hai ngón tay.
void _showFullImage(BuildContext context, String path) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 4, // phóng to tối đa 4 lần
              child: Image(
                image: _image(path),
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined, color: Colors.white),
              ),
            ),
          ),
          // Nút đóng
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: RoundButton(
                icon: Icons.close_rounded,
                background: Colors.white24,
                color: Colors.white,
                onTap: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Ảnh nhỏ, chạm vào để xem lớn. Có [onRemove] thì hiện nút xóa ở góc.
class EvidenceThumb extends StatelessWidget {
  const EvidenceThumb({super.key, required this.path, this.onRemove, this.size = 72});

  final String path;
  final VoidCallback? onRemove;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      clipBehavior: Clip.none, // cho nút xóa nằm lấn ra ngoài góc ảnh
      children: [
        Pressable(
          onTap: () => _showFullImage(context, path),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image(
              image: ResizeImage(_image(path), width: 220), // đọc ảnh cỡ nhỏ cho nhẹ máy
              width: size,
              height: size,
              fit: BoxFit.cover,
              // Ảnh lỗi thì hiện biểu tượng ảnh vỡ
              errorBuilder: (_, _, _) => Container(
                width: size,
                height: size,
                color: c.bg,
                child: Icon(Icons.broken_image_outlined, color: c.muted),
              ),
            ),
          ),
        ),
        // Nút xóa
        if (onRemove != null)
          Positioned(
            top: -6,
            right: -6,
            child: Pressable(
              onTap: onRemove,
              child: CircleAvatar(
                radius: 12,
                backgroundColor: c.text,
                child: Icon(Icons.close_rounded, size: 14, color: c.card),
              ),
            ),
          ),
      ],
    );
  }
}

/// Phần chọn ảnh trong form: nút "Thêm ảnh" và các ảnh đã chọn.
class EvidencePicker extends StatelessWidget {
  const EvidencePicker({
    super.key,
    required this.paths,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> paths; // các ảnh đã chọn
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tiêu đề và số ảnh đã chọn
        Row(
          children: [
            Text('Ảnh minh chứng', style: AppText.body(14, c.text, weight: FontWeight.w600)),
            const SizedBox(width: 8),
            Expanded(child: Text('không bắt buộc', style: AppText.body(12, c.muted))),
            Text('${paths.length}/$maxEvidence', style: AppText.mono(12, c.muted)),
          ],
        ),
        const SizedBox(height: 14),
        // Hàng ảnh, tự xuống dòng khi hết chỗ
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            // Đủ 3 ảnh thì ẩn nút thêm
            if (paths.length < maxEvidence)
              Pressable(
                onTap: onAdd,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: c.soft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined, color: c.accent, size: 24),
                      const SizedBox(height: 3),
                      Text('Thêm ảnh',
                          style: AppText.body(11, c.accent, weight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            for (final path in paths) EvidenceThumb(path: path, onRemove: () => onRemove(path)),
          ],
        ),
      ],
    );
  }
}
