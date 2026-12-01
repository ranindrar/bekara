import 'dart:async';

import 'package:bekara/app/theme.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/database/local_data_owner.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_transport.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/credit/data/credit_service.dart';
import 'package:bekara/features/credit/domain/credit_account_option.dart';
import 'package:bekara/features/credit/presentation/credit_page.dart';
import 'package:bekara/features/finance/data/description_hint_store.dart';
import 'package:bekara/features/finance/data/finance_service.dart';
import 'package:bekara/features/finance/data/local_finance_writer.dart';
import 'package:bekara/features/finance/domain/description_hints.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/finance/presentation/local_finance_providers.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'finance/local_finance_fixture.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

const _privateNote =
    'Pasangan tetap melihat nominal dan tanggal. Keterangan, kategori, dan dompet disembunyikan.';

class _FakeAuth implements GoTrueClient {
  @override
  User? get currentUser => const User(
    id: 'me',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClient implements SupabaseClient {
  final _auth = _FakeAuth();

  @override
  GoTrueClient get auth => _auth;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Online finance calls and the local writer.
class _FakeFinance implements FinanceService, LocalFinanceWriter {
  bool? lastShared;
  String? lastName;
  int postCalls = 0;
  String? lastScope;
  String? lastPrivacy;
  String? lastWalletId;
  final creditPurchases = <Map<String, Object?>>[];

  @override
  Future<String> recordCreditPurchase({
    required CreditAccountOption account,
    required String categoryId,
    required String principal,
    required String financingCost,
    required int tenor,
    required String description,
    required String scope,
    required DateTime transactionDate,
  }) async {
    creditPurchases.add({
      'accountId': account.id,
      'principal': principal,
      'financingCost': financingCost,
      'tenor': tenor,
      'scope': scope,
    });
    return 'credit-ref';
  }

  @override
  Future<void> createWallet({
    required String name,
    required String type,
    required String openingBalance,
    bool shared = false,
  }) async {
    lastName = name;
    lastShared = shared;
  }

  @override
  Future<List<Map<String, dynamic>>> wallets() async => const [];
  @override
  Future<List<Map<String, dynamic>>> categories([String? direction]) async => [
    {
      'id': 'c1',
      'name': 'Makanan',
      'direction': 'EXPENSE',
      'scope': 'HOUSEHOLD',
      'active': true,
    },
    {
      'id': 'c2',
      'name': 'Belanja Rumah',
      'direction': 'EXPENSE',
      'scope': 'HOUSEHOLD',
      'active': true,
    },
    {
      'id': 'c3',
      'name': 'Perawatan',
      'direction': 'EXPENSE',
      'scope': 'PRIVATE',
      'active': true,
    },
  ];

  @override
  Future<String> recordTransaction({
    required String walletId,
    required String categoryId,
    required String kind,
    required String amount,
    required String description,
    required String scope,
    required String privacyMode,
    required DateTime transactionDate,
  }) async {
    postCalls++;
    lastWalletId = walletId;
    lastScope = scope;
    lastPrivacy = privacyMode;
    return 'ref-$postCalls';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Credit accounts as the last sync cached them; the refresh fails (offline).
class _FakeCredit implements CreditService {
  _FakeCredit(
    this.accounts, {
    this.billList = const [],
    this.billsError,
    this.payError,
    this.dashboardAccounts,
  });
  final List<CreditAccountOption> accounts;
  final List<Map<String, dynamic>> billList;
  final Object? billsError;
  Object? payError;
  var payErrorOnce = false;
  final payRefs = <String?>[];
  final List<Map<String, dynamic>>? dashboardAccounts;
  final billPayments = <Map<String, Object?>>[];
  var dashboardCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> bills(
    String accountId,
    String householdId, {
    bool cacheFallback = true,
  }) async {
    if (billsError != null) throw billsError!;
    return billList;
  }

  @override
  Future<Map<String, dynamic>> payBill({
    required String accountId,
    required String sourceWalletId,
    required String amount,
    required String description,
    required DateTime paymentDate,
    String? clientReferenceId,
  }) async {
    payRefs.add(clientReferenceId);
    if (payError != null) {
      final error = payError!;
      if (payErrorOnce) payError = null;
      throw error;
    }
    billPayments.add({
      'accountId': accountId,
      'sourceWalletId': sourceWalletId,
      'amount': amount,
      'description': description,
      'paymentDate': paymentDate,
    });
    return {};
  }

  @override
  Future<List<CreditAccountOption>> cachedAccounts(String householdId) async =>
      accounts;

  @override
  Future<List<Map<String, dynamic>>> notifications() async => const [];

  @override
  Future<Map<String, dynamic>> dashboard(String householdId) async {
    dashboardCalls++;
    final rows = dashboardAccounts;
    if (rows == null) throw StateError('offline');
    return {
      'accounts': rows,
      'forecast': {'personalDue': '0', 'householdReserve': '0'},
      'nearestDue': null,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CreditAccountOption _card(
  String id,
  String name, {
  String type = 'CREDIT_CARD',
  String scope = 'PRIVATE',
  String remaining = '11725000',
  String outstanding = '0',
}) => CreditAccountOption(
  id: id,
  walletId: 'cw-$id',
  accountType: type,
  scope: scope,
  accountName: name,
  remainingLimit: remaining,
  outstanding: outstanding,
  statementDay: 20,
  dueDay: 5,
);

class _FakeHintStore implements DescriptionHintStore {
  _FakeHintStore([this.hints = const [], this.failRecord = false]);
  final List<DescriptionHint> hints;
  final bool failRecord;
  final recorded = <String>[];

  @override
  Future<List<DescriptionHint>> forOwner(String ownerId) async => hints;

  @override
  Future<void> record({
    required String ownerId,
    required String kind,
    required String description,
    required String categoryId,
    required String walletId,
    required String scope,
    required String privacyMode,
    required DateTime at,
  }) async {
    if (failRecord) throw StateError('database closed');
    recorded.add('$ownerId|$kind|$description|$categoryId|$walletId|$scope');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DescriptionHint _hint(
  String key,
  String category, {
  String scope = 'HOUSEHOLD',
  String privacy = 'HOUSEHOLD_VISIBLE',
  String wallet = 'w1',
}) => DescriptionHint(
  kind: 'EXPENSE',
  descriptionKey: key,
  categoryId: category,
  walletId: wallet,
  scope: scope,
  privacyMode: privacy,
  useCount: 3,
  lastUsedAt: DateTime.now(),
);

const _categories = <Map<String, dynamic>>[
  {
    'id': 'c1',
    'name': 'Makanan',
    'direction': 'EXPENSE',
    'scope': 'HOUSEHOLD',
    'active': true,
  },
  {
    'id': 'c2',
    'name': 'Belanja Rumah',
    'direction': 'EXPENSE',
    'scope': 'HOUSEHOLD',
    'active': true,
  },
  {
    'id': 'c3',
    'name': 'Perawatan',
    'direction': 'EXPENSE',
    'scope': 'PRIVATE',
    'active': true,
  },
];

Widget _host(
  _FakeFinance fake, [
  _FakeHintStore? hints,
  List<Map<String, dynamic>> extraWallets = const [],
  List<LocalTransaction> transactions = const [],
  List<CreditAccountOption> cards = const [],
  _FakeCredit? creditFake,
  List<Override> extraOverrides = const [],
]) => ProviderScope(
  overrides: [
    ...extraOverrides,
    creditServiceProvider.overrideWithValue(creditFake ?? _FakeCredit(cards)),
    supabaseClientProvider.overrideWithValue(_FakeClient()),
    currentUserIdProvider.overrideWith(() => FixedUserId('me')),
    localDataOwnerProvider.overrideWith((ref) async {}),
    syncTransportProvider.overrideWithValue(null),
    financeServiceProvider.overrideWithValue(fake),
    localFinanceWriterProvider.overrideWithValue(fake),
    descriptionHintStoreProvider.overrideWithValue(hints ?? _FakeHintStore()),
    descriptionHintSeedProvider.overrideWith((ref) async {}),
    localDashboardProvider.overrideWith((ref) => Stream.value(testDashboard)),
    localWalletsProvider.overrideWith(
      (ref) => Stream.value([testWallet('w1', 'BCA'), ...extraWallets]),
    ),
    localCategoriesProvider.overrideWith((ref) => Stream.value(_categories)),
    localTransactionRowsProvider.overrideWith(
      (ref) => Stream.value(transactions),
    ),
    localTransactionsProvider.overrideWith(
      (ref) => Stream.value(foldForDisplay(transactions)),
    ),
  ],
  child: MaterialApp(
    theme: _theme(),
    home: const FinanceHomePage(
      contextData: HouseholdContext(
        displayName: 'Rani',
        householdId: 'h1',
        householdName: 'Keluarga',
      ),
    ),
  ),
);

Future<void> _openTab(WidgetTester t, String label) async {
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await t.pumpAndSettle();
  await t.tap(find.byType(FloatingActionButton));
  await t.pumpAndSettle();
}

/// Pengaturan → Dompet → "+".
Future<void> _openWalletSheet(WidgetTester t) async {
  await t.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Pengaturan'),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.text('Dompet'));
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('Tambah dompet'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets(
    'wallet sheet has no visibility switch and explains shared ownership',
    (t) async {
      final fake = _FakeFinance();
      await t.pumpWidget(_host(fake));
      await t.pumpAndSettle();
      await _openWalletSheet(t);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Tambah dompet'), findsOneWidget);
      expect(find.text('Terlihat oleh pasangan'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.text('Dompet pribadi'), findsOneWidget);
      expect(find.text('Dompet bersama'), findsNothing);
      expect(find.textContaining('Total keluarga di Beranda'), findsOneWidget);

      await t.tap(find.text('Dipakai berdua (mis. uang tunai di rumah)'));
      await t.pumpAndSettle();

      await t.enterText(find.widgetWithText(TextField, 'Nama'), 'Kas');
      await t.ensureVisible(find.text('Simpan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Simpan'));
      await t.pumpAndSettle();

      expect(fake.lastShared, isTrue);
      expect(fake.lastName, 'Kas');
      expect(find.byType(BottomSheet), findsNothing);
    },
  );

  testWidgets('wallet list has no eye toggle and says always visible', (
    t,
  ) async {
    await t.pumpWidget(_host(_FakeFinance()));
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Pengaturan'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Dompet'));
    await t.pumpAndSettle();

    expect(find.text('BCA'), findsOneWidget);
    expect(find.text('Pribadi · selalu terlihat pasangan'), findsOneWidget);
    expect(find.byIcon(Icons.visibility), findsNothing);
    expect(find.byIcon(Icons.visibility_off), findsNothing);
    expect(find.byTooltip('Sembunyikan dari pasangan'), findsNothing);
  });

  testWidgets('transfer destinations are grouped and include partner wallets', (
    t,
  ) async {
    Map<String, dynamic> wallet(String id, String name, String owner) => {
      'id': id,
      'name': name,
      'walletType': 'BANK_ACCOUNT',
      'balance': '0',
      'availableBalance': '0',
      'isShared': false,
      'acceptsHouseholdTransfer': false,
      'ownerId': owner,
      'active': true,
      'version': 1,
    };
    await t.pumpWidget(
      _host(_FakeFinance(), null, [
        wallet('w2', 'Tabungan', 'me'),
        wallet('w3', 'Mandiri Sari', 'partner'),
      ]),
    );
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');
    await t.tap(find.text('Transfer'));
    await t.pumpAndSettle();

    await t.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Ke'));
    await t.pumpAndSettle();
    expect(find.text('Dompetku'), findsOneWidget);
    expect(find.text('Dompet pasangan'), findsOneWidget);
    expect(find.text('Tabungan'), findsWidgets);
    await t.tap(find.text('Mandiri Sari').last);
    await t.pumpAndSettle();
    expect(
      find.text('Transfer ke dompet pasangan terlihat oleh kalian berdua.'),
      findsOneWidget,
    );
  });

  testWidgets('transfer rows name the other person', (t) async {
    await t.pumpWidget(
      _host(_FakeFinance(), null, const [], [
        localTransaction(
          't1',
          kind: 'TRANSFER',
          description: null,
          amount: '100000',
          counterpartName: 'Sari',
          counterpartWalletName: 'Mandiri Sari',
          categoryName: null,
        ),
        localTransaction(
          't2',
          kind: 'TRANSFER',
          description: 'Kembalian',
          amount: '40000',
          direction: 'CREDIT',
          counterpartName: 'Sari',
          counterpartWalletName: 'Mandiri Sari',
          categoryName: null,
          isOwner: false,
        ),
      ]),
    );
    await t.pumpAndSettle();
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Transaksi'),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Ke Sari · Mandiri Sari'), findsOneWidget);
    expect(find.text('Kembalian'), findsOneWidget);
    expect(find.text('Masuk dari Sari · Mandiri Sari'), findsOneWidget);
  });

  testWidgets('transaction sheet keeps open on invalid amount', (t) async {
    final fake = _FakeFinance();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Catat transaksi'), findsOneWidget);

    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Masukkan nominal yang valid.'), findsOneWidget);
    expect(fake.postCalls, 0);
  });

  testWidgets('transfer card replaces the transfer switch', (t) async {
    final fake = _FakeFinance();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    expect(find.text('Transfer internal'), findsNothing);
    expect(
      find.widgetWithText(DropdownButtonFormField<String>, 'Kategori'),
      findsOneWidget,
    );

    await t.tap(find.text('Transfer'));
    await t.pumpAndSettle();
    expect(find.text('Tidak ada dompet tujuan yang tersedia.'), findsOneWidget);
    // The Transaksi filter bar behind the sheet also has a "Kategori" chip.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Kategori'),
      ),
      findsNothing,
    );
    expect(find.text('Siapa yang boleh melihat?'.toUpperCase()), findsNothing);

    await t.tap(find.text('Pemasukan'));
    await t.pumpAndSettle();
    expect(find.text('Tidak ada dompet tujuan yang tersedia.'), findsNothing);
    expect(
      find.text('Belum ada kategori untuk jenis dan cakupan ini.'),
      findsOneWidget,
    );
  });

  Finder description() => find.widgetWithText(TextField, 'Keterangan');
  Finder categoryField(String label) => find.descendant(
    of: find.widgetWithText(DropdownButtonFormField<String>, 'Kategori'),
    matching: find.text(label),
  );
  const chip = ValueKey('hint-suggestion');

  testWidgets(
    'typing a known description shows a suggestion without changing fields',
    (t) async {
      final hints = _FakeHintStore([_hint('indomaret', 'c2')]);
      await t.pumpWidget(_host(_FakeFinance(), hints));
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');

      await t.enterText(description(), 'Indom');
      await t.pumpAndSettle();

      expect(
        find.text('Saran: Belanja Rumah · BCA · Keluarga'),
        findsOneWidget,
      );
      expect(categoryField('Makanan'), findsOneWidget);
    },
  );

  testWidgets('tapping the suggestion fills category, wallet and scope', (
    t,
  ) async {
    final hints = _FakeHintStore([
      _hint('skincare', 'c3', scope: 'PRIVATE', privacy: 'PRIVATE_SUMMARY'),
    ]);
    await t.pumpWidget(_host(_FakeFinance(), hints));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    await t.enterText(description(), 'skincare');
    await t.pumpAndSettle();
    expect(find.text('Saran: Perawatan · BCA · Pribadi'), findsOneWidget);
    await t.tap(find.byKey(chip));
    await t.pumpAndSettle();

    expect(categoryField('Perawatan (Pribadi)'), findsOneWidget);
    expect(find.text(_privateNote), findsOneWidget);
    expect(find.byKey(chip), findsNothing);
  });

  testWidgets('Catat defaults to Keluarga and Pribadi is always a summary', (
    t,
  ) async {
    final fake = _FakeFinance();
    await t.pumpWidget(_host(fake));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    expect(find.text(_privateNote), findsNothing);
    await t.tap(find.text('Pribadi'));
    await t.pumpAndSettle();
    expect(find.text(_privateNote), findsOneWidget);
    expect(
      find.widgetWithText(DropdownButtonFormField<String>, 'Privasi'),
      findsNothing,
    );
    expect(find.text('Penuh — hanya saya'), findsNothing);

    await t.enterText(find.widgetWithText(TextField, 'Nominal'), '50000');
    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.lastScope, 'PRIVATE');
    expect(fake.lastPrivacy, 'PRIVATE_SUMMARY');
  });

  testWidgets('a full-privacy hint is applied as a summary', (t) async {
    final fake = _FakeFinance();
    final hints = _FakeHintStore([
      _hint('kado', 'c3', scope: 'PRIVATE', privacy: 'PRIVATE_FULL'),
    ]);
    await t.pumpWidget(_host(fake, hints));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    await t.enterText(description(), 'kado');
    await t.pumpAndSettle();
    await t.tap(find.byKey(chip));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Nominal'), '90000');
    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.lastScope, 'PRIVATE');
    expect(fake.lastPrivacy, 'PRIVATE_SUMMARY');
  });

  testWidgets('no suggestion under three letters or in transfer mode', (
    t,
  ) async {
    final hints = _FakeHintStore([_hint('indomaret', 'c2')]);
    await t.pumpWidget(_host(_FakeFinance(), hints));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    await t.enterText(description(), 'In');
    await t.pumpAndSettle();
    expect(find.byKey(chip), findsNothing);

    await t.tap(find.text('Transfer'));
    await t.pumpAndSettle();
    await t.enterText(description(), 'Indomaret');
    await t.pumpAndSettle();
    expect(find.byKey(chip), findsNothing);
  });

  testWidgets('saving records the description hint', (t) async {
    final fake = _FakeFinance();
    final hints = _FakeHintStore();
    await t.pumpWidget(_host(fake, hints));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    await t.enterText(find.widgetWithText(TextField, 'Nominal'), '25000');
    await t.enterText(description(), 'Indomaret susu');
    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.postCalls, 1);
    expect(hints.recorded, ['me|EXPENSE|Indomaret susu|c1|w1|HOUSEHOLD']);
  });

  testWidgets('hint store failure does not fail the save', (t) async {
    final fake = _FakeFinance();
    await t.pumpWidget(_host(fake, _FakeHintStore(const [], true)));
    await t.pumpAndSettle();
    await _openTab(t, 'Transaksi');

    await t.enterText(find.widgetWithText(TextField, 'Nominal'), '25000');
    await t.enterText(description(), 'Indomaret');
    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    expect(fake.postCalls, 1);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Transaksi disimpan.'), findsOneWidget);
  });
  group('spend with a credit card', () {
    const cardItem = 'Kartu Belanja · sisa limit Rp 11.725.000';
    Future<void> pickWallet(WidgetTester t, String label) async {
      await t.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'Bayar pakai'),
      );
      await t.pumpAndSettle();
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    Future<void> save(WidgetTester t) async {
      await t.ensureVisible(find.text('Simpan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Simpan'));
      await t.pumpAndSettle();
    }

    testWidgets('credit cards listed only for Pengeluaran', (t) async {
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], [
          _card('a1', 'Kartu Belanja'),
        ]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');

      await t.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'Bayar pakai'),
      );
      await t.pumpAndSettle();
      expect(find.text('Kartu kredit & PayLater'), findsOneWidget);
      expect(find.text(cardItem), findsOneWidget);
      await t.tap(find.text('BCA - Rp 100.000 tersedia').last);
      await t.pumpAndSettle();

      await t.tap(find.text('Pemasukan'));
      await t.pumpAndSettle();
      await t.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'Dompet'),
      );
      await t.pumpAndSettle();
      expect(find.text(cardItem), findsNothing);
    });

    testWidgets('paylater locks scope to Pribadi', (t) async {
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], [
          _card('p1', 'PayLater X', type: 'PAYLATER', remaining: '500000'),
        ]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await pickWallet(t, 'PayLater X · sisa limit Rp 500.000');

      expect(find.text('Keluarga'), findsNothing);
      expect(find.text('PayLater selalu tercatat Pribadi.'), findsOneWidget);
      expect(find.text('Sisa limit PayLater X'), findsOneWidget);
    });

    testWidgets('over limit shows the warning', (t) async {
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], [
          _card('a1', 'Kartu Belanja', remaining: '100000'),
        ]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await pickWallet(t, 'Kartu Belanja · sisa limit Rp 100.000');
      await t.enterText(find.widgetWithText(TextField, 'Nominal'), '250000');
      await t.pumpAndSettle();

      expect(find.textContaining('Melebihi sisa limit.'), findsOneWidget);
    });

    testWidgets('switching kind resets card wallet', (t) async {
      final fake = _FakeFinance();
      await t.pumpWidget(
        _host(
          fake,
          null,
          [testWallet('w2', 'Dompet Dua')],
          const [],
          [_card('a1', 'Kartu Belanja')],
        ),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await pickWallet(t, 'Dompet Dua - Rp 100.000 tersedia');
      await pickWallet(t, cardItem);
      await t.tap(find.text('Pemasukan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pengeluaran'));
      await t.pumpAndSettle();
      expect(find.text('Sisa limit Kartu Belanja'), findsNothing);
      await t.enterText(find.widgetWithText(TextField, 'Nominal'), '50000');
      await save(t);

      expect(fake.creditPurchases, isEmpty);
      expect(fake.lastWalletId, 'w1');
    });

    testWidgets('household card locks scope to Keluarga', (t) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final fake = _FakeFinance();
      await t.pumpWidget(
        _host(fake, null, const [], const [], [
          _card('h1', 'Kartu Keluarga', scope: 'HOUSEHOLD'),
        ]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await t.tap(find.text('Pribadi'));
      await t.pumpAndSettle();
      await pickWallet(t, 'Kartu Keluarga · sisa limit Rp 11.725.000');

      expect(find.text('Pribadi'), findsNothing);
      expect(
        find.text('Kartu keluarga selalu tercatat Keluarga.'),
        findsOneWidget,
      );
      expect(categoryField('Makanan'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Nominal'), '50000');
      await save(t);
      expect(fake.creditPurchases.single['scope'], 'HOUSEHOLD');
    });

    testWidgets('hint chip cannot change the scope a card forces', (t) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final fake = _FakeFinance();
      final hints = _FakeHintStore([_hint('indomaret', 'c2', wallet: 'gone')]);
      await t.pumpWidget(
        _host(fake, hints, const [], const [], [
          _card('p1', 'PayLater X', type: 'PAYLATER'),
        ]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await pickWallet(t, 'PayLater X · sisa limit Rp 11.725.000');
      await t.enterText(description(), 'Indom');
      await t.pumpAndSettle();
      await t.tap(find.byKey(chip));
      await t.pumpAndSettle();

      expect(find.text('PayLater selalu tercatat Pribadi.'), findsOneWidget);
      expect(find.text('Keluarga'), findsNothing);
      await t.enterText(find.widgetWithText(TextField, 'Nominal'), '50000');
      await save(t);
      expect(fake.creditPurchases.single['scope'], 'PRIVATE');
    });

    testWidgets('card purchase queues post_credit_purchase', (t) async {
      final fake = _FakeFinance();
      await t.pumpWidget(
        _host(fake, null, const [], const [], [_card('a1', 'Kartu Belanja')]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await pickWallet(t, cardItem);
      await t.enterText(find.widgetWithText(TextField, 'Nominal'), '300000');
      await t.tap(find.widgetWithText(DropdownButtonFormField<int>, 'Cicilan'));
      await t.pumpAndSettle();
      await t.tap(find.text('3 bulan').last);
      await t.pumpAndSettle();
      await save(t);

      expect(fake.postCalls, 0);
      expect(fake.creditPurchases, hasLength(1));
      expect(fake.creditPurchases.single['tenor'], 3);
      expect(fake.creditPurchases.single['accountId'], 'a1');
      expect(find.text('Belanja kredit disimpan.'), findsOneWidget);
    });

    testWidgets('empty credit cache shows no card group', (t) async {
      final fake = _FakeFinance();
      await t.pumpWidget(_host(fake));
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await t.tap(
        find.widgetWithText(DropdownButtonFormField<String>, 'Bayar pakai'),
      );
      await t.pumpAndSettle();
      expect(find.text('Kartu kredit & PayLater'), findsNothing);
      await t.tap(find.text('BCA - Rp 100.000 tersedia').last);
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Nominal'), '50000');
      await save(t);

      expect(fake.postCalls, 1);
    });
  });

  group('pay a credit bill from Transfer', () {
    const payItem = 'Kartu Belanja · utang Rp 1.750.000';
    const offlineText = 'Bayar tagihan butuh koneksi. Coba lagi saat online.';
    final cards = [_card('a1', 'Kartu Belanja', outstanding: '1750000')];
    final bills = <Map<String, dynamic>>[
      {
        'id': 'b1',
        'status': 'OPEN',
        'outstanding': '1250000',
        'dueDate': '2026-12-05',
      },
      {
        'id': 'b2',
        'status': 'UNBILLED',
        'outstanding': '500000',
        'dueDate': '2027-01-05',
      },
    ];

    Future<void> openPay(WidgetTester t, _FakeCredit credit) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], const [], credit),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await t.tap(find.text('Transfer'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Ke'));
      await t.pumpAndSettle();
      await t.tap(find.text(payItem).last);
      await t.pumpAndSettle();
    }

    testWidgets('pay bill prefills printed bill', (t) async {
      await openPay(t, _FakeCredit(cards, billList: bills));

      expect(
        find.text('Tagihan tercetak · jatuh tempo 05 Des 2026'),
        findsOneWidget,
      );
      expect(find.text('Total utang Rp 1.750.000'), findsOneWidget);
      expect(find.widgetWithText(TextField, '1.250.000'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Bayar tagihan Kartu Belanja'),
        findsOneWidget,
      );
      expect(find.text('Bayar'), findsOneWidget);
      expect(find.text('Simpan'), findsNothing);
      expect(
        find.text(
          'Butuh koneksi. Pembayaran dialokasikan ke tagihan tertua lebih '
          'dulu. Tidak dihitung sebagai pengeluaran, karena belanjanya sudah '
          'dicatat.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('pay bill sends the form', (t) async {
      final credit = _FakeCredit(cards, billList: bills);
      await openPay(t, credit);
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();

      expect(credit.billPayments.single['accountId'], 'a1');
      expect(credit.billPayments.single['sourceWalletId'], 'w1');
      expect(credit.billPayments.single['amount'], '1.250.000');
      expect(
        credit.billPayments.single['description'],
        'Bayar tagihan Kartu Belanja',
      );
      expect(find.text('Pembayaran tagihan dicatat.'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('pay bill uses form date', (t) async {
      final credit = _FakeCredit(cards, billList: bills);
      await openPay(t, credit);
      final now = DateTime.now();
      final day = now.day > 1 ? now.day - 1 : 1;
      await t.ensureVisible(find.text('Tanggal transaksi'));
      await t.tap(find.text('Tanggal transaksi'));
      await t.pumpAndSettle();
      await t.tap(find.text('$day'));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();

      final date = credit.billPayments.single['paymentDate'] as DateTime;
      expect([date.year, date.month, date.day], [now.year, now.month, day]);
    });

    testWidgets('pay bill offline keeps sheet open', (t) async {
      final credit = _FakeCredit(
        cards,
        billList: bills,
        payError: Exception('SocketException: Failed host lookup'),
      );
      await openPay(t, credit);
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();

      expect(find.text(offlineText), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(credit.billPayments, isEmpty);
    });

    testWidgets('retried pay bill reuses the reference until it changes', (
      t,
    ) async {
      final credit = _FakeCredit(
        cards,
        billList: bills,
        payError: Exception('ClientException: Connection closed'),
      )..payErrorOnce = true;
      await openPay(t, credit);
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();
      expect(find.text(offlineText), findsOneWidget);

      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();
      expect(credit.payRefs, hasLength(2));
      expect(credit.payRefs[0], isNotNull);
      expect(credit.payRefs[1], credit.payRefs[0]);
      expect(credit.billPayments, hasLength(1));
    });

    testWidgets('changing the amount before a retry starts a new reference', (
      t,
    ) async {
      final credit = _FakeCredit(
        cards,
        billList: bills,
        payError: Exception('ClientException: Connection closed'),
      )..payErrorOnce = true;
      await openPay(t, credit);
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();

      await t.enterText(find.widgetWithText(TextField, '1.250.000'), '500000');
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();
      expect(credit.payRefs, hasLength(2));
      expect(credit.payRefs[1], isNot(credit.payRefs[0]));
    });

    testWidgets('overpayment shows the server message', (t) async {
      final credit = _FakeCredit(
        cards,
        billList: bills,
        payError: Exception('CREDIT_OVERPAYMENT'),
      );
      await openPay(t, credit);
      await t.tap(find.text('Bayar'));
      await t.pumpAndSettle();

      expect(find.text('Pembayaran melebihi sisa tagihan.'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
    });

    testWidgets('bills offline shows the connection message', (t) async {
      await openPay(
        t,
        _FakeCredit(
          cards,
          billsError: Exception('SocketException: Failed host lookup'),
        ),
      );

      expect(find.text(offlineText), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
    });

    testWidgets('no printed bill leaves amount empty', (t) async {
      await openPay(
        t,
        _FakeCredit(
          cards,
          billList: [
            {
              'id': 'b2',
              'status': 'UNBILLED',
              'outstanding': '500000',
              'dueDate': '2027-01-05',
            },
          ],
        ),
      );

      final field = t.widget<TextField>(
        find.widgetWithText(TextField, 'Nominal'),
      );
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('Bayar on the Kredit tab opens Transfer to that card', (
      t,
    ) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      // A card with no debt: the kept card must still show in "Ke".
      final paid = [_card('a1', 'Kartu Belanja')];
      final credit = _FakeCredit(
        paid,
        dashboardAccounts: [
          {
            'id': 'a1',
            'walletId': 'cw-a1',
            'accountName': 'Kartu Belanja',
            'providerName': 'BCA',
            'accountType': 'CREDIT_CARD',
            'scope': 'PRIVATE',
            'status': 'ACTIVE',
            'outstanding': '0',
            'remainingLimit': '11725000',
            'creditLimit': '11725000',
            'statementDay': 20,
            'dueDay': 5,
            'version': 1,
          },
        ],
      );
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], paid, credit),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Kredit'),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(OutlinedButton, 'Bayar'));
      await t.tap(find.widgetWithText(OutlinedButton, 'Bayar'));
      await t.pumpAndSettle();

      expect(find.text('Catat transaksi'), findsOneWidget);
      final ke = find.widgetWithText(DropdownButtonFormField<String>, 'Ke');
      expect(ke, findsOneWidget);
      expect(
        find.descendant(of: ke, matching: find.textContaining('Kartu Belanja')),
        findsOneWidget,
      );
      expect(find.widgetWithText(FilledButton, 'Bayar'), findsOneWidget);
    });

    testWidgets('Belanja on the Kredit tab preselects the card', (t) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final cardsList = [_card('a1', 'Kartu Belanja')];
      final credit = _FakeCredit(
        cardsList,
        dashboardAccounts: [
          {
            'id': 'a1',
            'walletId': 'cw-a1',
            'accountName': 'Kartu Belanja',
            'providerName': 'BCA',
            'accountType': 'CREDIT_CARD',
            'scope': 'PRIVATE',
            'status': 'ACTIVE',
            'outstanding': '0',
            'remainingLimit': '11725000',
            'creditLimit': '11725000',
            'statementDay': 20,
            'dueDay': 5,
            'version': 1,
          },
        ],
      );
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], cardsList, credit),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Kredit'),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Belanja'));
      await t.tap(find.widgetWithText(FilledButton, 'Belanja'));
      await t.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Catat transaksi'), findsOneWidget);
      expect(find.textContaining('Kartu Belanja'), findsWidgets);
    });

    testWidgets('Kredit tab reloads only after the sync push finished', (
      t,
    ) async {
      t.view.physicalSize = const Size(800, 1400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final sync = _GatedSync(db);
      final credit = _FakeCredit(
        [_card('a1', 'Kartu Belanja')],
        dashboardAccounts: [
          {
            'id': 'a1',
            'walletId': 'cw-a1',
            'accountName': 'Kartu Belanja',
            'providerName': 'BCA',
            'accountType': 'CREDIT_CARD',
            'scope': 'PRIVATE',
            'status': 'ACTIVE',
            'outstanding': '0',
            'remainingLimit': '11725000',
            'creditLimit': '11725000',
            'statementDay': 20,
            'dueDay': 5,
            'version': 1,
          },
        ],
      );
      await t.pumpWidget(
        _host(
          _FakeFinance(),
          null,
          const [],
          const [],
          const [],
          credit,
          [syncEngineProvider.overrideWithValue(sync)],
        ),
      );
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Kredit'),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.widgetWithText(FilledButton, 'Belanja'));
      await t.tap(find.widgetWithText(FilledButton, 'Belanja'));
      await t.pumpAndSettle();
      Navigator.of(t.element(find.text('Catat transaksi'))).pop();
      await t.pumpAndSettle();

      expect(sync.requests, greaterThan(0));
      final before = credit.dashboardCalls;
      sync.gate.complete();
      await t.pumpAndSettle();
      expect(credit.dashboardCalls, before + 1);
    });

    testWidgets('cards without debt are not offered', (t) async {
      await t.pumpWidget(
        _host(_FakeFinance(), null, const [], const [], [
          _card('a1', 'Kartu Belanja'),
        ]),
      );
      await t.pumpAndSettle();
      await _openTab(t, 'Transaksi');
      await t.tap(find.text('Transfer'));
      await t.pumpAndSettle();

      expect(
        find.widgetWithText(DropdownButtonFormField<String>, 'Ke'),
        findsNothing,
      );
    });
  });
}

class _NoTransport implements SyncTransport {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A sync engine whose push finishes only when the test says so.
class _GatedSync extends SyncEngine {
  _GatedSync(AppDatabase db)
    : super(db: db, transport: _NoTransport(), scope: () async => null);

  final gate = Completer<void>();
  var requests = 0;

  @override
  Future<void> requestSync() {
    requests++;
    return gate.future;
  }
}
