import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';
import 'EvidenceImage.dart';

const int maxEvidence = 3;

Future<String?> pickEvidence(BuildContext context) async {
  ImageSource? source = await showModalBottomSheet<ImageSource>(
    context: context,
    useRootNavigator: true,
    builder: (context) => EvidenceSourceSheet(),
  );
  if (source == null) return null;

  XFile? photo = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  if (photo == null) return null;
  return photo.path;
}

/// Đọc ảnh trong máy thành base64 để gửi server. Ảnh đã bị xóa thì trả null
Future<List<String>?> readEvidence(List<String> paths) async {
  List<String> images = [];
  try {
    for (String path in paths) {
      images.add(base64Encode(await File(path).readAsBytes()));
    }
  } on FileSystemException {
    return null;
  }
  return images;
}

class EvidenceSourceSheet extends StatelessWidget {
  EvidenceSourceSheet({super.key});

  Widget sourceItem(BuildContext context, IconData icon, String title, ImageSource source) {
    AppColors c = context.colors;
    return Pressable(
      onTap: () => Navigator.of(context).pop(source),
      scale: 0.98,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(18)),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: c.accent, size: 22),
            ),
            SizedBox(width: 14),
            Expanded(
              child: Text(title, style: AppText.body(15, c.text, weight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Thêm ảnh minh chứng', style: AppText.display(20, context.colors.text)),
          SizedBox(height: 14),
          sourceItem(context, Icons.photo_library_outlined, 'Chọn từ thư viện', ImageSource.gallery),
          SizedBox(height: 10),
          sourceItem(context, Icons.photo_camera_outlined, 'Chụp ảnh mới', ImageSource.camera),
        ],
      ),
    );
  }
}

class EvidencePicker extends StatelessWidget {
  EvidencePicker({
    super.key,
    required this.paths,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> paths;
  final void Function() onAdd;
  final void Function(int index) onRemove;

  Widget addButton(AppColors c) {
    return Pressable(
      onTap: onAdd,
      scale: 0.94,
      child: Container(
        width: 72,
        height: 72,
        margin: EdgeInsets.only(top: 3, right: 12),
        decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined, color: c.accent, size: 24),
            SizedBox(height: 3),
            Text('Thêm ảnh', style: AppText.body(11, c.accent, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ảnh minh chứng (không bắt buộc)',
                style: AppText.body(14, c.text, weight: FontWeight.w600),
              ),
            ),
            SizedBox(width: 8),
            Text('${paths.length}/$maxEvidence', style: AppText.mono(12, c.muted)),
          ],
        ),
        SizedBox(height: 10),
        SizedBox(
          height: 78,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              if (paths.length < maxEvidence) addButton(c),
              for (int i = 0; i < paths.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: 3, right: 12),
                  child: EvidenceThumb(
                    path: paths[i],
                    size: 72,
                    onServer: false,
                    onTap: () => showEvidenceViewer(context, paths, i, onServer: false),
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
