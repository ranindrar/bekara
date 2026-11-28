import 'package:flutter/material.dart';

import '../app/theme.dart';

const kBekaraMarkAsset = 'assets/brand/bekara_mark.png';

/// Simbol Bekara (rumah + "B" + keluarga), opsional dengan tulisan "Bekara".
///
/// Tidak bergantung pada [BekaraPalette], sehingga aman dipakai di
/// `MaterialApp` tanpa tema Bekara (mis. layar error bootstrap).
class BekaraLogo extends StatelessWidget {
  const BekaraLogo({super.key, this.size = 72, this.showWordmark = false});

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset(
      kBekaraMarkAsset,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Logo Bekara',
    );
    if (!showWordmark) return mark;

    final theme = Theme.of(context);
    final ink =
        theme.extension<BekaraPalette>()?.ink ?? theme.colorScheme.onSurface;
    return Semantics(
      label: 'Bekara',
      container: true,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          SizedBox(height: size * 0.15),
          Text(
            'Bekara',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size * 0.42,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}
