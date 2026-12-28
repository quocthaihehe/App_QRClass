import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Ảnh logo lưu dạng chữ base64 trong assets, chỉ đọc một lần.
final Future<Uint8List> _logoBytes =
    rootBundle.loadString('assets/app_logo.b64').then(base64Decode);

/// Logo và chữ "qrclass".
class QrLogo extends StatelessWidget {
  const QrLogo({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // FutureBuilder: chờ đọc xong ảnh rồi mới hiện
        FutureBuilder<Uint8List>(
          future: _logoBytes,
          builder: (context, snapshot) => SizedBox(
            width: size,
            height: size,
            child: snapshot.hasData
                ? Image.memory(
                    snapshot.data!,
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    semanticLabel: 'Logo QRClass',
                  )
                : const SizedBox.shrink(),
          ),
        ),
        const SizedBox(width: 9),
        Text('qrclass', style: AppText.display(19, c.text, spacing: -0.02)),
      ],
    );
  }
}
