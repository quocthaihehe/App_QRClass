import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

const int kMaxEvidence = 3;

/// Chọn ảnh từ thư viện hoặc chụp mới, rồi chép vào thư mục riêng của app
/// để ảnh không biến mất khi bộ nhớ đệm bị dọn. Trả về null nếu người dùng huỷ.
Future<String?> pickEvidence(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) {
      final c = ctx.colors;
      Widget row(IconData icon, String title, ImageSource s) => Pressable(
            onTap: () => Navigator.of(ctx).pop(s),
            scale: 0.98,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.soft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, color: c.accent, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: AppText.body(15, c.text, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Thêm ảnh minh chứng', style: AppText.display(20, c.text)),
            const SizedBox(height: 14),
            row(Icons.photo_library_outlined, 'Chọn từ thư viện', ImageSource.gallery),
            const SizedBox(height: 10),
            row(Icons.photo_camera_outlined, 'Chụp ảnh mới', ImageSource.camera),
          ],
        ),
      );
    },
  );
  if (source == null) return null;
  try {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}${Platform.pathSeparator}evidence');
    if (!await folder.exists()) await folder.create(recursive: true);
    final name = 'ev_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final saved = await File(picked.path).copy('${folder.path}${Platform.pathSeparator}$name');
    return saved.path;
  } catch (_) {
    return null;
  }
}

/// Xem ảnh toàn màn hình, có thể phóng to bằng hai ngón.
void showEvidenceViewer(BuildContext context, List<String> paths, int index) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.88),
    builder: (ctx) => _EvidenceViewer(paths: paths, initial: index),
  );
}

class _EvidenceViewer extends StatefulWidget {
  const _EvidenceViewer({required this.paths, required this.initial});

  final List<String> paths;
  final int initial;

  @override
  State<_EvidenceViewer> createState() => _EvidenceViewerState();
}

class _EvidenceViewerState extends State<_EvidenceViewer> {
  late final PageController _page = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          PageView.builder(
            controller: _page,
            itemCount: widget.paths.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: InteractiveViewer(
                maxScale: 4,
                child: Center(
                  child: Image.file(
                    File(widget.paths[i]),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white54,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Pressable(
                    onTap: () => Navigator.of(context).pop(),
                    scale: 0.9,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: Color(0x33FFFFFF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                    ),
                  ),
                  const Spacer(),
                  if (widget.paths.length > 1)
                    Text(
                      '${_index + 1}/${widget.paths.length}',
                      style: AppText.mono(14, Colors.white),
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

/// Ô ảnh nhỏ dùng chung: [onTap] mở ảnh, [onRemove] (nếu có) hiện nút xoá ở góc.
class EvidenceThumb extends StatelessWidget {
  const EvidenceThumb({
    super.key,
    required this.path,
    required this.onTap,
    this.onRemove,
    this.size = 72,
  });

  final String path;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Pressable(
              onTap: onTap,
              scale: 0.95,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  cacheWidth: 220,
                  errorBuilder: (_, __, ___) => Container(
                    color: c.bg,
                    child: Icon(Icons.broken_image_outlined, color: c.muted),
                  ),
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: -6,
              right: -6,
              child: Pressable(
                onTap: onRemove,
                scale: 0.85,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: c.text,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.card, width: 2),
                  ),
                  child: Icon(Icons.close_rounded, size: 14, color: c.card),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hàng ô "+" và các ảnh đã chọn, nằm trong form tạo đơn.
class EvidencePicker extends StatelessWidget {
  const EvidencePicker({
    super.key,
    required this.paths,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> paths;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final canAdd = paths.length < kMaxEvidence;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Ảnh minh chứng', style: AppText.body(14, c.text, weight: FontWeight.w600)),
            const SizedBox(width: 8),
            Text('không bắt buộc', style: AppText.body(12, c.muted)),
            const Spacer(),
            Text('${paths.length}/$kMaxEvidence', style: AppText.mono(12, c.muted)),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 78,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              if (canAdd)
                Pressable(
                  onTap: onAdd,
                  scale: 0.94,
                  child: Container(
                    width: 72,
                    height: 72,
                    margin: const EdgeInsets.only(top: 3, right: 12),
                    decoration: BoxDecoration(
                      color: c.soft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, color: c.accent, size: 24),
                        const SizedBox(height: 3),
                        Text(
                          'Thêm ảnh',
                          style: AppText.body(11, c.accent, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              for (var i = 0; i < paths.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 3, right: 12),
                  child: EvidenceThumb(
                    path: paths[i],
                    onTap: () => showEvidenceViewer(context, paths, i),
                    onRemove: () => onRemove(i),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
