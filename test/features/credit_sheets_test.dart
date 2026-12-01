import 'dart:convert';

import 'package:bekara/app/theme.dart';
import 'package:bekara/features/credit/data/credit_service.dart';
import 'package:bekara/features/credit/presentation/credit_page.dart';
import 'package:bekara/features/finance/data/finance_service.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/finance/presentation/local_finance_providers.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/data/local_finance_writer.dart';
import 'package:drift/native.dart';
import 'package:bekara/ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

class _FakeCredit implements CreditService {
  Map<String, Object?>? created;
  Object? createError;
  int payCalls = 0;
  List<Map<String, dynamic>> accounts = const [];

  @override
  Future<Map<String, dynamic>> dashboard(String householdId) async => {
    'accounts': accounts,
    'forecast': {'personalDue': '0', 'householdReserve': '0'},
    'nearestDue': null,
  };

  @override
  Future<List<Map<String, dynamic>>> notifications() async => const [];

  @override
  Future<void> createAccount({
    required String accountType,
    required String scope,
    required String providerName,
    required String accountName,
    required String lastFour,
    required String creditLimit,
    required String openingLiability,
    required int statementDay,
    required int dueDay,
  }) async {
    if (createError != null) throw createError!;
    created = {
      'accountType': accountType,
      'scope': scope,
      'providerName': providerName,
      'accountName': accountName,
      'lastFour': lastFour,
      'creditLimit': creditLimit,
      'openingLiability': openingLiability,
      'statementDay': statementDay,
      'dueDay': dueDay,
    };
  }

  @override
  Future<Map<String, dynamic>> payBill({
    required String accountId,
    required String sourceWalletId,
    required String amount,
    required String description,
    required DateTime paymentDate,
  }) async {
    payCalls++;
    return const {};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFinance implements FinanceService {
  @override
  Future<List<Map<String, dynamic>>> wallets() async => [
    {'id': 'w1', 'name': 'BCA', 'balance': '100000'},
  ];

  @override
  Future<List<Map<String, dynamic>>> categories([String? direction]) async => [
    {'id': 'c1', 'name': 'Belanja', 'direction': 'EXPENSE'},
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _host(_FakeCredit fake, [LocalFinanceWriter? writer]) => ProviderScope(
  overrides: [
    creditServiceProvider.overrideWithValue(fake),
    if (writer != null) localFinanceWriterProvider.overrideWithValue(writer),
    financeServiceProvider.overrideWithValue(_FakeFinance()),
  ],
  child: MaterialApp(
    theme: _theme(),
    home: const Scaffold(body: CreditPage(householdId: 'h1')),
  ),
);

Future<void> _openCreate(WidgetTester t) async {
  await t.tap(find.text('Tambah'));
  await t.pumpAndSettle();
}

Finder _field(String label) => find.byKey(ValueKey('credit-field-$label'));

Future<void> _save(WidgetTester t) async {
  await t.ensureVisible(find.text('Simpan'));
  await t.pumpAndSettle();
  await t.tap(find.text('Simpan'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('credit account sheet groups fields and shows cycle hint', (
    t,
  ) async {
    final fake = _FakeCredit();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openCreate(t);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Tambah akun kredit'), findsOneWidget);
    expect(find.text('Kartu kredit'), findsOneWidget);
    expect(find.text('PayLater'), findsOneWidget);
    expect(find.byType(ChoiceCards<String>), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) => w is FormSection && w.label == 'Detail kartu',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is FormSection && w.label == 'Siklus tagihan',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is HintBox && w.text.contains('tanggal tutup'),
      ),
      findsOneWidget,
    );
    expect(find.text('Tanggal tutup tagihan'), findsOneWidget);
    expect(find.text('Tanggal jatuh tempo'), findsOneWidget);
    expect(find.textContaining('Cutoff'), findsNothing);

    // Kartu kredit: pilihan Keluarga tersedia.
    await t.tap(find.text('Kartu kredit'));
    await t.pumpAndSettle();
    expect(find.text('Keluarga'), findsOneWidget);
    await t.tap(find.text('Keluarga'));
    await t.pumpAndSettle();

    // PayLater selalu pribadi: Keluarga hilang.
    await t.tap(find.text('PayLater'));
    await t.pumpAndSettle();
    expect(find.text('Keluarga'), findsNothing);
    expect(find.text('Pribadi'), findsOneWidget);

    await t.tap(find.text('Kartu kredit'));
    await t.pumpAndSettle();
    await t.tap(find.text('Keluarga'));
    await t.pumpAndSettle();

    await t.enterText(_field('provider'), 'BCA');
    await t.enterText(_field('name'), 'Kartu belanja');
    await t.enterText(_field('lastFour'), '4242');
    await t.enterText(_field('limit'), '5000000');
    await t.enterText(_field('opening'), '900000');
    await t.enterText(_field('statementDay'), '20');
    await t.enterText(_field('dueDay'), '5');
    await _save(t);

    expect(fake.created, {
      'accountType': 'CREDIT_CARD',
      'scope': 'HOUSEHOLD',
      'providerName': 'BCA',
      'accountName': 'Kartu belanja',
      'lastFour': '4242',
      'creditLimit': '5000000',
      'openingLiability': '900000',
      'statementDay': 20,
      'dueDay': 5,
    });
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('paylater account is forced private', (t) async {
    final fake = _FakeCredit();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openCreate(t);

    await t.tap(find.text('Kartu kredit'));
    await t.pumpAndSettle();
    await t.tap(find.text('Keluarga'));
    await t.pumpAndSettle();
    await t.tap(find.text('PayLater'));
    await t.pumpAndSettle();

    await t.enterText(_field('provider'), 'Shopee');
    await t.enterText(_field('name'), 'Shopee PayLater');
    await t.enterText(_field('limit'), '1000000');
    await _save(t);

    expect(fake.created?['accountType'], 'PAYLATER');
    expect(fake.created?['scope'], 'PRIVATE');
    expect(fake.created?['statementDay'], 25);
    expect(fake.created?['dueDay'], 10);
  });

  testWidgets('create sheet lays out at phone width without truncation', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final fake = _FakeCredit();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openCreate(t);
    await t.tap(find.text('Kartu kredit'));
    await t.pumpAndSettle();

    for (final label in ['Tanggal tutup tagihan', 'Tanggal jatuh tempo']) {
      final paragraph = t.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('create failure keeps sheet open with friendly error', (t) async {
    final fake = _FakeCredit()
      ..createError = const FormatException('Limit wajib diisi.');
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openCreate(t);

    await _save(t);

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Limit wajib diisi.'), findsOneWidget);
  });

  testWidgets('pay bill uses a sheet and calls payBill once', (t) async {
    final fake = _FakeCredit()
      ..accounts = [
        {
          'id': 'a1',
          'accountName': 'BCA Kartu',
          'providerName': 'BCA',
          'accountType': 'CREDIT_CARD',
          'scope': 'HOUSEHOLD',
          'status': 'ACTIVE',
          'outstanding': '900000',
          'remainingLimit': '4100000',
          'creditLimit': '5000000',
          'statementDay': 25,
          'dueDay': 10,
          'version': 1,
        },
      ];
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();

    expect(find.byIcon(Icons.credit_card), findsWidgets);
    expect(find.byType(HeroBalanceCard), findsOneWidget);

    await t.ensureVisible(find.text('Bayar'));
    await t.tap(find.text('Bayar'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Bayar tagihan'), findsOneWidget);

    await t.ensureVisible(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Bayar'));
    await t.pumpAndSettle();
    expect(fake.payCalls, 1);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Pembayaran dicatat.'), findsOneWidget);
  });

  testWidgets('private purchase has no privacy choice and is a summary', (
    t,
  ) async {
    final fake = _FakeCredit()
      ..accounts = [
        {
          'id': 'a2',
          'walletId': 'cw2',
          'accountName': 'Kartu Rani',
          'providerName': 'BNI',
          'accountType': 'CREDIT_CARD',
          'scope': 'PRIVATE',
          'status': 'ACTIVE',
          'outstanding': '0',
          'remainingLimit': '5000000',
          'creditLimit': '5000000',
          'statementDay': 25,
          'dueDay': 10,
          'version': 1,
        },
      ];
    await t.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await t.pumpWidget(
      _host(
        fake,
        LocalFinanceWriter(db, currentUserId: () => 'u1'),
      ),
    );
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Belanja').first);
    await t.tap(find.widgetWithText(FilledButton, 'Belanja'));
    await t.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Detail pribadi'), findsNothing);
    expect(find.text('Ringkasan pribadi'), findsNothing);
    expect(
      find.text(
        'Pasangan tetap melihat nominal dan tanggal. Keterangan, kategori, dan dompet disembunyikan.',
      ),
      findsOneWidget,
    );

    await t.enterText(find.widgetWithText(TextField, 'Pokok'), '150000');
    await t.ensureVisible(find.widgetWithText(FilledButton, 'Catat'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Catat'));
    await t.pumpAndSettle();
    final queued = await db.select(db.pendingMutations).get();
    expect(queued.single.operation, 'post_credit_purchase');
    final payload =
        (jsonDecode(queued.single.payloadJson)['params'] as Map)['payload']
            as Map;
    expect(payload['scope'], 'PRIVATE');
    expect(payload['privacyMode'], 'PRIVATE_SUMMARY');
  });
}
