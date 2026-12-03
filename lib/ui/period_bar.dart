import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'date_labels.dart';

/// Logika posisi bar periode (murni, mudah diuji).
class PeriodBarMath {
  const PeriodBarMath._();

  /// Posisi hari ini 0..1 di dalam [start]..[end] (inklusif), atau null bila
  /// [today] di luar rentang.
  static double? todayFraction(DateTime start, DateTime end, DateTime today) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final t = DateTime(today.year, today.month, today.day);
    if (t.isBefore(s) || t.isAfter(e)) return null;
    final total = e.difference(s).inDays + 1;
    return ((t.difference(s).inDays) + 0.5) / total;
  }

  /// Posisi penanda dijepit 8-92% agar gelembung tidak terpotong.
  static double? markerPosition(DateTime start, DateTime end, DateTime today) {
    final f = todayFraction(start, end, today);
    return f?.clamp(0.08, 0.92).toDouble();
  }
}

/// Bar periode dengan isian, penanda "Hari ini", dan label tanggal.
class PeriodBar extends StatelessWidget {
  const PeriodBar({
    super.key,
    required this.start,
    required this.end,
    required this.today,
    this.fill = 0,
    this.fillColor,
  });

  final DateTime start;
  final DateTime end;
  final DateTime today;

  /// Isian 0..1 (mis. persen budget terpakai).
  final double fill;
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final marker = PeriodBarMath.markerPosition(start, end, today);
    final f = fill.isNaN ? 0.0 : fill.clamp(0.0, 1.0);
    String fmt(DateTime d) => shortDate(d);
    return Semantics(
      label:
          'Periode ${fmt(start)} sampai ${fmt(end)}'
          '${marker == null ? '' : ', hari ini ditandai'}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth;
              return SizedBox(
                height: 44,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 6,
                      height: 14,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Stack(
                          children: [
                            Container(color: p.track),
                            FractionallySizedBox(
                              widthFactor: f,
                              child: Container(color: fillColor ?? p.accent),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (marker != null) ...[
                      Positioned(
                        left: w * marker - 1,
                        bottom: 2,
                        width: 2,
                        height: 22,
                        child: ColoredBox(color: p.ink),
                      ),
                      Positioned(
                        left: (w * marker - 28).clamp(0.0, w - 56),
                        top: 0,
                        width: 56,
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          decoration: BoxDecoration(
                            color: p.ink,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Hari ini',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: p.card,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(fmt(start), style: TextStyle(fontSize: 11, color: p.muted)),
              Text(fmt(end), style: TextStyle(fontSize: 11, color: p.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
