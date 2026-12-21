import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

final Future<Uint8List> _logoBytes =
    rootBundle.loadString('assets/app_logo.b64').then(base64Decode);

class QrLogo extends StatelessWidget {
  const QrLogo({super.key, this.size = 26, this.showWord = true});

  final double size;
  final bool showWord;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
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
        if (showWord) ...[
          const SizedBox(width: 9),
          Text('qrclass', style: AppText.display(19, c.text, spacing: -0.02)),
        ],
      ],
    );
  }
}
