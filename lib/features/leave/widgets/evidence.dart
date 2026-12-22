import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/motion/pressable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/repositories/repositories.dart';

const int kMaxEvidence = 3;

/// Chọn ảnh từ thư viện hoặc chụp mới, thu nhỏ còn tối đa 1600 điểm mỗi chiều.
/// Trả về null nếu người dùng huỷ, ném lỗi nếu app không được cấp quyền.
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
  final picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  return picked?.path;
}

/// Một ảnh minh chứng. [local] là ảnh vừa chọn trên máy, còn lại lấy qua [LeaveRepository]
/// vì ảnh trên server cần phiên đăng nhập.
class EvidenceImage extends StatefulWidget {
  const EvidenceImage({
    super.key,
    required this.path,
    required this.local,
    required this.fit,
    required this.cacheWidth,
  });

  final String path;
  final bool local;
  final BoxFit fit;

  /// Giải mã nhỏ lại: ảnh 12 MP gốc chiếm khoảng 48 MB bộ nhớ.
  final int cacheWidth;

  @override
  State<EvidenceImage> createState() => _EvidenceImageState();
}

class _EvidenceImageState extends State<EvidenceImage> {
  Future<Uint8List>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(EvidenceImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path || old.local != widget.local) _load();
  }

  void _load() {
    _data = widget.local ? null : context.read<LeaveRepository>().attachment(widget.path);
  }

  Widget _broken(BuildContext context) => ColoredBox(
        color: context.colors.bg,
        child: Center(child: Icon(Icons.broken_image_outlined, color: context.colors.muted)),
      );

  @override
  Widget build(BuildContext context) {
    if (widget.local) {
      return Image.file(
        File(widget.path),
        fit: widget.fit,
        cacheWidth: widget.cacheWidth,
        errorBuilder: (context, _, _) => _broken(context),
      );
    }
    return FutureBuilder<Uint8List>(
      future: _data,
      builder: (context, snap) {
        final data = snap.data;
        if (snap.hasError) return _broken(context);
        if (data == null) return ColoredBox(color: context.colors.bg);
        return Image.memory(
          data,
          fit: widget.fit,
          cacheWidth: widget.cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (context, _, _) => _broken(context),
        );
      },
    );
  }
}

/// Xem ảnh toàn màn hình, có thể phóng to bằng hai ngón.
void showEvidenceViewer(BuildContext context, List<String> paths, int index, {bool local = false}) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.88),
    builder: (ctx) => _EvidenceViewer(paths: paths, initial: index, local: local),
  );
}

class _EvidenceViewer extends StatefulWidget {
  const _EvidenceViewer({required this.paths, required this.initial, required this.local});

  final List<String> paths;
  final int initial;
  final bool local;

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
                  child: EvidenceImage(
                    path: widget.paths[i],
                    local: widget.local,
                    fit: BoxFit.contain,
                    cacheWidth: 1600,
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
                    label: 'Đóng',
                    child: Container(
                      width: 44,
                      height: 44,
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
    this.local = false,
  });

  final String path;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final double size;
  final bool local;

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
              label: 'Xem ảnh minh chứng',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: EvidenceImage(path: path, local: local, fit: BoxFit.cover, cacheWidth: 220),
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
                label: 'Bỏ ảnh này',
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
                    local: true,
                    onTap: () => showEvidenceViewer(context, paths, i, local: true),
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
