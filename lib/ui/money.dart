import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/theme.dart';

final NumberFormat _full = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

/// Format rupiah. [value] boleh num/String/null; tidak valid -> "Rp 0".
/// Mode [compact] memakai satuan rb/jt/M (maks 2 desimal, tanpa nol belakang).
String formatRupiah(Object? value, {bool compact = false}) {
  final n = value is num ? value : (num.tryParse('$value') ?? 0);
  if (!compact) return _full.format(n);
  final abs = n.abs();
  final sign = n < 0 ? '-' : '';
  String unit(double div, String suffix) {
    var s = (abs / div).toStringAsFixed(2);
    if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
    return '${sign}Rp ${s.replaceAll('.', ',')} $suffix';
  }

  if (abs >= 1e9) return unit(1e9, 'M');
  if (abs >= 1e6) return unit(1e6, 'jt');
  if (abs >= 1e3) return unit(1e3, 'rb');
  return _full.format(n);
}

enum MoneyTone { neutral, income, expense, number }

class MoneyText extends StatelessWidget {
  const MoneyText(
    this.value, {
    super.key,
    this.compact = false,
    this.tone = MoneyTone.neutral,
    this.style,
  });

  final Object? value;
  final bool compact;
  final MoneyTone tone;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = switch (tone) {
      MoneyTone.neutral => null,
      MoneyTone.income => p.income,
      MoneyTone.expense => p.expense,
      MoneyTone.number => p.number,
    };
    return Text(
      formatRupiah(value, compact: compact),
      style: (style ?? const TextStyle()).copyWith(
        color: color ?? style?.color,
        fontWeight: style?.fontWeight ?? FontWeight.w800,
      ),
    );
  }
}
