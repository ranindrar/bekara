import 'package:bekara/app/theme.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cash_flow_test_data.dart';

void main() {
  testWidgets('budget >= 100% is red, says Lewat and has a semantic ring', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(400, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final handle = t.ensureSemantics();
    await t.pumpWidget(cashFlowHost(FakeCashFlow()));
    await t.pumpAndSettle();

    expect(find.text('Lewat ${formatRupiah(50000)}'), findsOneWidget);
    expect(find.text('Sisa ${formatRupiah(380000)}'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Budget Hiburan 125 persen')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Budget Makan 62 persen')), findsOneWidget);
    expect(find.textContaining('Terpakai 73% budget'), findsOneWidget);
    final lewat = t.widget<Text>(find.text('Lewat ${formatRupiah(50000)}'));
    expect(lewat.style?.color, paletteFor(BekaraThemeId.jingga).error);
    handle.dispose();
  });

  testWidgets('stat pair shows summary values and delta vs previous period', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(400, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(cashFlowHost(FakeCashFlow()));
    await t.pumpAndSettle();
    expect(find.text(formatRupiah(2000000, compact: true)), findsOneWidget);
    expect(find.text(formatRupiah(5000000, compact: true)), findsOneWidget);
    // Expense fell from 3 jt to 2 jt (-33%), income rose 4 jt -> 5 jt (+25%).
    expect(find.text('-33% vs periode lalu'), findsOneWidget);
    expect(find.text('+25% vs periode lalu'), findsOneWidget);
  });

  final themes = [...BekaraThemeId.values.map(paletteFor), malamHangat];
  for (final p in themes) {
    testWidgets('no overflow at 360px and text scale 1.3 (${p.accent})', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        cashFlowHost(FakeCashFlow(), palette: p, textScale: 1.3),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.drag(find.byType(ListView), const Offset(0, -900));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Ganti'), findsOneWidget);
    });
  }
}
