import 'package:bekara/features/settings/presentation/period_settings_page.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cash_flow_test_data.dart';

Future<FakeCashFlow> _pump(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(400, 1800));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final fake = FakeCashFlow();
  await t.pumpWidget(cashFlowHost(fake));
  await t.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('no old Periode list or "Atur tanggal mulai"', (t) async {
    await _pump(t);
    expect(find.text('Atur tanggal mulai'), findsNothing);
    expect(find.text('Periode'), findsNothing);
    expect(find.text('25 Nov - 24 Des 2026'), findsNWidgets(2));
    expect(find.text('Batas aman harian'), findsOneWidget);
  });

  testWidgets('pill opens the sheet with data-driven rows', (t) async {
    await _pump(t);
    await t.tap(find.text('Ganti'));
    await t.pumpAndSettle();
    expect(find.text('Pilih periode'), findsOneWidget);
    expect(find.text('Periode ini · sisa 22 hari'), findsOneWidget);
    final out = formatRupiah(3000000, compact: true);
    final inc = formatRupiah(4000000, compact: true);
    expect(find.text('Keluar $out · Masuk $inc'), findsOneWidget);
    expect(find.text('Ubah tanggal gajian di Pengaturan'), findsOneWidget);
  });

  testWidgets('picking a past period swaps pill title, hero and budgets', (
    t,
  ) async {
    final fake = await _pump(t);
    await t.tap(find.text('Ganti'));
    await t.pumpAndSettle();
    await t.tap(find.text('25 Okt - 24 Nov 2026'));
    await t.pumpAndSettle();

    expect(find.text('Pilih periode'), findsNothing);
    expect(find.text('Selisih periode'), findsOneWidget);
    expect(find.text('Batas aman harian'), findsNothing);
    expect(find.text(formatRupiah(1000000)), findsOneWidget);
    expect(fake.budgetCalls, ['p0']);
    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('Makan'), findsNothing);
    expect(find.textContaining('Periode lalu · Keluarga'), findsNWidgets(2));
  });

  testWidgets('Pribadi scope uses the personal period and Selisih hero', (
    t,
  ) async {
    await _pump(t);
    await t.tap(find.text('Pribadi').first);
    await t.pumpAndSettle();
    expect(find.text('Selisih periode'), findsOneWidget);
    expect(find.text('1 Des - 31 Des 2026'), findsNWidgets(2));
    expect(find.text('Periode ini · Pribadi'), findsWidgets);
  });

  testWidgets('sheet link opens the period settings page', (t) async {
    await _pump(t);
    await t.tap(find.text('Ganti'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ubah tanggal gajian di Pengaturan'));
    await t.pumpAndSettle();
    expect(find.byType(PeriodSettingsPage), findsOneWidget);
  });
}
