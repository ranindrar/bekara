import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'money.dart';

// Gradien tipe dompet = identitas tipe, bukan tema. Semua ujung dijaga
// kontras >= 3.0 terhadap teks putih.
const _walletGradients = <String, List<Color>>{
  'BANK': [Color(0xFF2F6FB0), Color(0xFF1F4F86)],
  'BANK_ACCOUNT': [Color(0xFF2F6FB0), Color(0xFF1F4F86)],
  'CASH': [Color(0xFF3E8A4F), Color(0xFF2A6A3A)],
  'E_WALLET': [Color(0xFF7A5CC2), Color(0xFF5A3FA0)],
  'SAVING': [Color(0xFFB36A12), Color(0xFF8A4E0A)],
};
const _walletFallback = [Color(0xFF5A6572), Color(0xFF3F4852)];

List<Color> walletGradientFor(String type) =>
    _walletGradients[type.toUpperCase()] ?? _walletFallback;

/// Kartu dompet bergradien per tipe; [WalletCard.add] untuk kartu putus-putus.
class WalletCard extends StatelessWidget {
  const WalletCard({
    super.key,
    required this.name,
    required this.type,
    required this.balance,
    required this.icon,
    this.subtitle,
    this.onTap,
    this.width = 172,
  }) : _add = false;

  const WalletCard.add({super.key, required this.onTap, this.width = 172})
    : name = 'Tambah dompet',
      type = '',
      balance = null,
      icon = Icons.add,
      subtitle = null,
      _add = true;

  final String name;
  final String type;
  final Object? balance;
  final IconData icon;
  final String? subtitle;
  final VoidCallback? onTap;
  final double width;
  final bool _add;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = BorderRadius.circular(p.radiusWallet);
    if (_add) {
      return SizedBox(
        width: width,
        child: Semantics(
          button: true,
          label: 'Tambah dompet',
          excludeSemantics: true,
          child: CustomPaint(
            foregroundPainter: _DashedBorder(p.muted, r),
            child: InkWell(
              borderRadius: r,
              onTap: onTap,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_circle_outline, color: p.muted, size: 26),
                    const SizedBox(height: 6),
                    Text(
                      'Tambah dompet',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final g = walletGradientFor(type);
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: g,
          ),
          boxShadow: p.shadowCard,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: r,
          child: InkWell(
            borderRadius: r,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 20, color: Colors.white),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xCCFFFFFF),
                          ),
                        ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: MoneyText(
                          balance,
                          style: const TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.color, this.radius);

  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(radius.toRRect(Offset.zero & size).deflate(0.75));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius;
}
