import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Models/ApiResponse.dart';
import '../../Services/Leave/LeaveService.dart';
import '../../Utils/Theme/AppColors.dart';
import '../../Utils/Theme/AppTypography.dart';
import '../Common/Pressable.dart';

class EvidenceImage extends StatefulWidget {
  EvidenceImage({
    super.key,
    required this.path,
    required this.onServer,
    required this.fit,
    required this.cacheWidth,
  });

  final String path;
  final bool onServer;
  final BoxFit fit;

  final int cacheWidth;

  @override
  State<EvidenceImage> createState() {
    return _EvidenceImage();
  }
}

class _EvidenceImage extends State<EvidenceImage> {
  Uint8List? image;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.onServer) loadData();
  }

  @override
  void didUpdateWidget(EvidenceImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onServer && oldWidget.path != widget.path) loadData();
  }

  Future<void> loadData() async {
    String path = widget.path;
    ApiResponse<Uint8List> response = await context.read<LeaveService>().getImage(path);
    if (!mounted || path != widget.path) return;
    setState(() {
      image = response.data;
      failed = !response.status;
    });
  }

  Widget brokenImage() {
    return ColoredBox(
      color: context.colors.bg,
      child: Center(child: Icon(Icons.broken_image_outlined, color: context.colors.muted)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.onServer) {
      return Image.file(
        File(widget.path),
        fit: widget.fit,
        cacheWidth: widget.cacheWidth,
        errorBuilder: (context, error, stack) => brokenImage(),
      );
    }
    if (failed) return brokenImage();
    if (image == null) return ColoredBox(color: context.colors.bg);
    return Image.memory(
      image!,
      fit: widget.fit,
      cacheWidth: widget.cacheWidth,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => brokenImage(),
    );
  }
}

class EvidenceThumb extends StatelessWidget {
  EvidenceThumb({
    super.key,
    required this.path,
    required this.size,
    required this.onServer,
    required this.onTap,
    this.onRemove,
  });

  final String path;
  final double size;
  final bool onServer;
  final void Function() onTap;
  final void Function()? onRemove;

  Widget removeButton(AppColors c) {
    return Pressable(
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
    );
  }

  @override
  Widget build(BuildContext context) {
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
                child: EvidenceImage(
                  path: path,
                  onServer: onServer,
                  fit: BoxFit.cover,
                  cacheWidth: 220,
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(top: -6, right: -6, child: removeButton(context.colors)),
        ],
      ),
    );
  }
}

void showEvidenceViewer(BuildContext context, List<String> paths, int index, {required bool onServer}) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.88),
    builder: (context) => EvidenceViewer(paths: paths, initial: index, onServer: onServer),
  );
}

class EvidenceViewer extends StatefulWidget {
  EvidenceViewer({
    super.key,
    required this.paths,
    required this.initial,
    required this.onServer,
  });

  final List<String> paths;
  final int initial;
  final bool onServer;

  @override
  State<EvidenceViewer> createState() {
    return _EvidenceViewer();
  }
}

class _EvidenceViewer extends State<EvidenceViewer> {
  late PageController pageController = PageController(initialPage: widget.initial);
  late int index = widget.initial;

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  void closeClick() {
    Navigator.of(context).pop();
  }

  Widget photoPage(String path) {
    return GestureDetector(
      onTap: closeClick,
      child: InteractiveViewer(
        maxScale: 4,
        child: Center(
          child: EvidenceImage(
            path: path,
            onServer: widget.onServer,
            fit: BoxFit.contain,
            cacheWidth: 1600,
          ),
        ),
      ),
    );
  }

  Widget topBar() {
    return Row(
      children: [
        Pressable(
          onTap: closeClick,
          scale: 0.9,
          label: 'Đóng',
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
            child: Icon(Icons.close_rounded, color: Colors.white, size: 22),
          ),
        ),
        Spacer(),
        if (widget.paths.length > 1)
          Text('${index + 1}/${widget.paths.length}', style: AppText.mono(14, Colors.white)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: Stack(
        children: [
          PageView(
            controller: pageController,
            onPageChanged: (value) => setState(() => index = value),
            children: [
              for (String path in widget.paths) photoPage(path),
            ],
          ),
          SafeArea(
            child: Padding(padding: EdgeInsets.all(16), child: topBar()),
          ),
        ],
      ),
    );
  }
}
