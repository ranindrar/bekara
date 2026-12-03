import 'package:bekara/app/theme.dart';
import 'package:bekara/features/cash_flow/data/cash_flow_service.dart';
import 'package:bekara/features/cash_flow/domain/period_scope.dart';
import 'package:bekara/features/cash_flow/presentation/cash_flow_page.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:bekara/features/household/data/household_service.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:bekara/features/settings/presentation/period_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHousehold implements HouseholdService {
  final calls = <String>[];

  @override
  Future<void> setHouseholdPeriodStartDay(int day) async {
    calls.add('household:$day');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCashFlow implements CashFlowService {
  _FakeCashFlow(this.calls);

  final List<String> calls;

  @override
  Future<void> setPersonalStartDay(int day) async {
    calls.add('personal:$day');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _context = HouseholdContext(
  displayName: 'Asqa',
  householdId: 'h1',
  householdName: 'Keluarga',
  role: 'OWNER',
  reportingStartDay: 25,
);

Future<ProviderContainer> _pump(
  WidgetTester t, {
  required _FakeHousehold household,
  DateTime? today,
  bool online = true,
  int? personalDay,
  PeriodScope scope = PeriodScope.household,
}) async {
  await t.binding.setSurfaceSize(const Size(400, 1400));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final container = ProviderContainer(
    overrides: [
      householdServiceProvider.overrideWithValue(household),
      cashFlowServiceProvider.overrideWithValue(_FakeCashFlow(household.calls)),
      householdContextProvider.overrideWith((ref) async => _context),
      personalStartDayProvider.overrideWith((ref) async => personalDay),
      cashFlowOnlineProvider.overrideWith((ref) => Stream.value(online)),
      filterClockProvider.overrideWithValue(
        () => today ?? DateTime(2026, 12, 3),
      ),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: PeriodSettingsPage(initialScope: scope),
      ),
    ),
  );
  await t.pumpAndSettle();
  return container;
}

Finder _day(int d) => find.byKey(Key('period-day-$d'));

FilledButton _button(WidgetTester t) =>
    t.widget<FilledButton>(find.byType(FilledButton));

void main() {
  testWidgets('picking a day updates the Berikutnya preview', (t) async {
    await _pump(t, household: _FakeHousehold());
    expect(find.text('Sekarang: 25 Nov - 24 Des 2026'), findsOneWidget);
    expect(find.text('25 Des - 24 Jan 2027'), findsOneWidget);

    await t.tap(_day(1));
    await t.pump();
    expect(find.text('25 Des - 31 Des 2026'), findsOneWidget);
    expect(find.text('tanggal baru 1'), findsOneWidget);
  });

  testWidgets('save is disabled when the day is unchanged', (t) async {
    await _pump(t, household: _FakeHousehold());
    expect(_button(t).onPressed, isNull);
    await t.tap(_day(26));
    await t.pump();
    expect(_button(t).onPressed, isNotNull);
    await t.tap(_day(25));
    await t.pump();
    expect(_button(t).onPressed, isNull);
  });

  testWidgets('household scope saves via household service', (t) async {
    final household = _FakeHousehold();
    final container = await _pump(t, household: household);
    final before = container.read(cashFlowRefreshProvider);
    await t.tap(_day(28));
    await t.pump();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(household.calls, ['household:28']);
    expect(container.read(cashFlowRefreshProvider), before + 1);
    expect(_button(t).onPressed, isNull);
  });

  testWidgets('personal scope saves via cash flow service', (t) async {
    final household = _FakeHousehold();
    final container = await _pump(t, household: household, personalDay: 20);
    await t.tap(find.text('Pribadi'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Hanya kamu yang bisa mengubahnya.'),
      findsOneWidget,
    );
    final before = container.read(cashFlowRefreshProvider);
    await t.tap(_day(10));
    await t.pump();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(household.calls, ['personal:10']);
    expect(container.read(cashFlowRefreshProvider), before + 1);
  });

  testWidgets('offline disables saving with a clear label', (t) async {
    await _pump(t, household: _FakeHousehold(), online: false);
    await t.tap(_day(26));
    await t.pump();
    expect(find.text('Butuh koneksi internet'), findsOneWidget);
    expect(_button(t).onPressed, isNull);
  });

  testWidgets('day 31 in February clamps to the last day', (t) async {
    await _pump(t, household: _FakeHousehold(), today: DateTime(2027, 2, 10));
    await t.tap(_day(31));
    await t.pump();
    // Current period (day 25) is 25 Jan - 24 Feb; new day 31 -> next period
    // starts 25 Feb and ends 27 Feb (28 Feb is the clamped boundary).
    expect(find.text('25 Feb - 27 Feb 2027'), findsOneWidget);
  });
}
