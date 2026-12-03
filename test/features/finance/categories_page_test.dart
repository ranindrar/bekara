import 'package:bekara/app/theme.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/features/finance/data/finance_service.dart';
import 'package:bekara/features/finance/presentation/categories_page.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

Map<String, dynamic> _category(
  String id,
  String name, {
  String direction = 'EXPENSE',
  String scope = 'HOUSEHOLD',
  String? necessity = 'FLEXIBLE',
  bool locked = false,
  bool active = true,
}) => {
  'id': id,
  'name': name,
  'direction': direction,
  'scope': scope,
  'necessityType': necessity,
  'systemCategory': locked ? 'SALARY' : null,
  'locked': locked,
  'active': active,
  'version': 1,
};

class _UpdateCall {
  _UpdateCall(
    this.id,
    this.expectedVersion,
    this.name,
    this.necessity,
    this.active,
  );
  final String id;
  final int expectedVersion;
  final String? name;
  final String? necessity;
  final bool? active;
}

class _FakeFinance implements FinanceService {
  List<Map<String, dynamic>> rows = [
    _category('c1', 'Makanan', necessity: 'REQUIRED'),
    _category('c2', 'Gaji', direction: 'INCOME', necessity: null, locked: true),
    _category('c3', 'Hiburan', active: false),
  ];
  Object? loadError;
  Object? updateError;
  int loads = 0;
  final updates = <_UpdateCall>[];

  @override
  Future<List<Map<String, dynamic>>> allCategories() async {
    loads++;
    if (loadError != null) throw loadError!;
    return rows;
  }

  @override
  Future<void> updateCategory({
    required String id,
    required int expectedVersion,
    String? name,
    String? necessityType,
    bool? active,
  }) async {
    updates.add(_UpdateCall(id, expectedVersion, name, necessityType, active));
    if (updateError != null) throw updateError!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSync implements SyncEngine {
  int calls = 0;

  @override
  Future<void> requestSync() async => calls++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester t, _FakeFinance fake, _FakeSync sync) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        financeServiceProvider.overrideWithValue(fake),
        syncEngineProvider.overrideWithValue(sync),
      ],
      child: MaterialApp(theme: _theme(), home: const CategoriesPage()),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('shows expense, income and hidden sections', (t) async {
    await _pump(t, _FakeFinance(), _FakeSync());

    expect(find.widgetWithText(AppBar, 'Kategori'), findsOneWidget);
    expect(find.text('PENGELUARAN'), findsOneWidget);
    expect(find.text('PEMASUKAN'), findsOneWidget);
    expect(find.text('TERSEMBUNYI'), findsOneWidget);
    expect(find.text('Wajib'), findsOneWidget);
    expect(find.text('Dipakai fitur lain'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    final ys = [
      for (final s in [
        'PENGELUARAN',
        'Makanan',
        'PEMASUKAN',
        'Gaji',
        'TERSEMBUNYI',
        'Hiburan',
      ])
        t.getTopLeft(find.text(s)).dy,
    ];
    expect([...ys]..sort(), ys);
  });

  testWidgets('no hidden section when nothing is hidden', (t) async {
    final fake = _FakeFinance()..rows = [_category('c1', 'Makanan')];
    await _pump(t, fake, _FakeSync());
    expect(find.text('TERSEMBUNYI'), findsNothing);
    expect(find.text('Fleksibel'), findsOneWidget);
  });

  testWidgets('private expense shows Pribadi in subtitle', (t) async {
    final fake = _FakeFinance()
      ..rows = [
        _category('c1', 'Skincare', scope: 'PRIVATE', necessity: 'FINANCIAL'),
      ];
    await _pump(t, fake, _FakeSync());
    expect(find.text('Keuangan'), findsOneWidget);
    expect(find.text('Pribadi'), findsOneWidget);
  });

  testWidgets('rename sends name and version', (t) async {
    final fake = _FakeFinance();
    final sync = _FakeSync();
    await _pump(t, fake, sync);

    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    expect(find.text('Ubah kategori'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextField, 'Nama'),
      'Makanan & Jajan',
    );
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.updates, hasLength(1));
    final call = fake.updates.single;
    expect(call.id, 'c1');
    expect(call.expectedVersion, 1);
    expect(call.name, 'Makanan & Jajan');
    expect(call.necessity, isNull);
    expect(call.active, isNull);
    expect(sync.calls, 1);
    expect(fake.loads, 2);
    expect(find.text('Ubah kategori'), findsNothing);
    expect(find.text('Kategori disimpan'), findsOneWidget);
  });

  testWidgets('changing only necessity sends necessityType', (t) async {
    final fake = _FakeFinance();
    await _pump(t, fake, _FakeSync());

    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    expect(find.text('SIFAT'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('choice-FINANCIAL')));
    await t.pump();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    final call = fake.updates.single;
    expect(call.name, isNull);
    expect(call.necessity, 'FINANCIAL');
    expect(call.active, isNull);
  });

  testWidgets('income edit sheet has no necessity choice', (t) async {
    final fake = _FakeFinance()
      ..rows = [_category('c9', 'Bonus', direction: 'INCOME', necessity: null)];
    await _pump(t, fake, _FakeSync());
    await t.tap(find.text('Bonus'));
    await t.pumpAndSettle();
    expect(find.text('Ubah kategori'), findsOneWidget);
    expect(find.text('SIFAT'), findsNothing);
  });

  testWidgets('locked row has no edit sheet', (t) async {
    await _pump(t, _FakeFinance(), _FakeSync());
    await t.tap(find.text('Gaji'));
    await t.pumpAndSettle();
    expect(find.text('Ubah kategori'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('hide asks first then sends active false', (t) async {
    final fake = _FakeFinance();
    final sync = _FakeSync();
    await _pump(t, fake, sync);

    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sembunyikan'));
    await t.pumpAndSettle();
    expect(find.text('Sembunyikan kategori?'), findsOneWidget);
    expect(
      find.text(
        'Transaksi lama tetap memakai kategori ini. Kategori tidak bisa dipilih lagi untuk transaksi baru.',
      ),
      findsOneWidget,
    );
    expect(fake.updates, isEmpty);

    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Sembunyikan'),
      ),
    );
    await t.pumpAndSettle();

    final call = fake.updates.single;
    expect(call.id, 'c1');
    expect(call.expectedVersion, 1);
    expect(call.active, isFalse);
    expect(call.name, isNull);
    expect(call.necessity, isNull);
    expect(sync.calls, 1);
    expect(find.text('Kategori disembunyikan'), findsOneWidget);
  });

  testWidgets('cancelling hide sends nothing', (t) async {
    final fake = _FakeFinance();
    await _pump(t, fake, _FakeSync());
    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sembunyikan'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Batal'),
      ),
    );
    await t.pumpAndSettle();
    expect(fake.updates, isEmpty);
    expect(find.text('Ubah kategori'), findsOneWidget);
  });

  testWidgets('hide refused shows obligation names', (t) async {
    final fake = _FakeFinance()
      ..updateError = const PostgrestException(
        message: 'CATEGORY_IN_USE: Listrik, wifi rumah',
      );
    final sync = _FakeSync();
    await _pump(t, fake, sync);

    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Sembunyikan'));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Sembunyikan'),
      ),
    );
    await t.pumpAndSettle();

    expect(
      find.text(
        'Dipakai di tagihan rutin: Listrik, wifi rumah. Ganti kategorinya dulu.',
      ),
      findsOneWidget,
    );
    expect(sync.calls, 0);
  });

  testWidgets('rename failure shows message in the sheet', (t) async {
    final fake = _FakeFinance()
      ..updateError = const PostgrestException(message: 'CATEGORY_NAME_TAKEN');
    await _pump(t, fake, _FakeSync());
    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Nama'), 'Belanja');
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(find.text('Ubah kategori'), findsOneWidget);
    expect(find.text('Nama kategori sudah dipakai.'), findsOneWidget);
  });

  testWidgets('rename version conflict reloads the list', (t) async {
    final fake = _FakeFinance()
      ..updateError = const PostgrestException(
        message: 'NOT_FOUND_OR_VERSION_CONFLICT',
      );
    await _pump(t, fake, _FakeSync());
    expect(fake.loads, 1);
    await t.tap(find.text('Makanan'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Nama'), 'Belanja');
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();
    expect(
      find.text('Data sudah berubah. Muat ulang lalu coba lagi.'),
      findsOneWidget,
    );
    expect(fake.loads, 2);
  });

  testWidgets('show again version conflict reloads the list', (t) async {
    final fake = _FakeFinance()
      ..updateError = const PostgrestException(
        message: 'NOT_FOUND_OR_VERSION_CONFLICT',
      );
    await _pump(t, fake, _FakeSync());
    await t.tap(find.text('Hiburan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tampilkan lagi'));
    await t.pumpAndSettle();
    expect(fake.loads, 2);
  });

  testWidgets('show again sends active true', (t) async {
    final fake = _FakeFinance();
    final sync = _FakeSync();
    await _pump(t, fake, sync);

    await t.tap(find.text('Hiburan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tampilkan lagi'));
    await t.pumpAndSettle();

    final call = fake.updates.single;
    expect(call.id, 'c3');
    expect(call.expectedVersion, 1);
    expect(call.active, isTrue);
    expect(call.name, isNull);
    expect(sync.calls, 1);
    expect(find.text('Kategori ditampilkan lagi'), findsOneWidget);
  });

  testWidgets('load failure offers retry', (t) async {
    final fake = _FakeFinance()..loadError = Exception('SocketException');
    await _pump(t, fake, _FakeSync());

    expect(find.text('Daftar kategori butuh internet.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    fake.loadError = null;
    await t.tap(find.text('Coba lagi'));
    await t.pumpAndSettle();
    expect(find.text('Makanan'), findsOneWidget);
    expect(find.text('Daftar kategori butuh internet.'), findsNothing);
  });

  testWidgets('add button opens the add sheet', (t) async {
    await _pump(t, _FakeFinance(), _FakeSync());
    await t.tap(find.byTooltip('Tambah kategori'));
    await t.pumpAndSettle();
    expect(find.text('Tambah kategori'), findsWidgets);
    expect(find.text('JENIS'), findsOneWidget);
    expect(find.text('CAKUPAN'), findsOneWidget);
  });
}
