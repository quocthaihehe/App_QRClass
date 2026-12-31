import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Giữ màn hình sáng khi đang chiếu mã QR
class KeepAwake extends StatefulWidget {
  KeepAwake({super.key, required this.enabled});

  final bool enabled;

  @override
  State<KeepAwake> createState() {
    return _KeepAwake();
  }
}

class _KeepAwake extends State<KeepAwake> {
  @override
  void initState() {
    super.initState();
    _apply();
  }

  @override
  void didUpdateWidget(KeepAwake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _apply();
  }

  void _apply() {
    if (widget.enabled) {
      WakelockPlus.enable().ignore();
    } else {
      WakelockPlus.disable().ignore();
    }
  }

  @override
  void dispose() {
    if (widget.enabled) WakelockPlus.disable().ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.shrink();
  }
}
