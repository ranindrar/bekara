import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/features/finance/presentation/dashboard_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

Widget _host({
  Map<String, dynamic>? dashboard,
  List<Map<String, dynamic>>? wallets,
  List<String>? calls,
}) => MaterialApp(
  theme: _theme(),
  home: Scaffold(
    body: DashboardTab(
      displayName: 'suami',
      householdName: 'Rumah Demo',
      currentUserId: 'me',
      dashboard:
          dashboard ??
          {
            'totalBalance': '28080000.00',
            'monthlyIncome': '0',
            'monthlyExpense': '670000.00',
          },
      wallets:
          wallets ??
          [
            {
              'id': 'w1',
              'name': 'BCA',
              'walletType': 'BANK_ACCOUNT',
              'balance': '4530000.00',
              'isShared': true,
              'ownerId': 'me',
              'partnerVisible': true,
            },
            {
              'id': 'w2',
              'name': 'Tunai',
              'walletType': 'CASH',
              'balance': '500000',
              'isShared': false,
              'ownerId': 'me',
              'partnerVisible': false,
            },
            {
              'id': 'w3',
              'name': 'GoPay',
              'walletType': 'E_WALLET',
              'balance': '100000',
              'isShared': false,
              'ownerId': 'me',
              'partnerVisible': true,
            },
          ],
      onRecord: () => calls?.add('record'),
      onTransfer: () => calls?.add('transfer'),
      onBills: () => calls?.add('bills'),
    ),
  ),
);

void main() {
  testWidgets('shows greeting, hero total and wallets', (t) async {
    await t.pumpWidget(_host());
    expect(find.text('Halo, suami!'), findsOneWidget);
    expect(find.text('Rumah Demo'), findsOneWidget);
    expect(find.text('Total saldo'), findsOneWidget);
    expect(find.text('Rp 28.080.000'), findsOneWidget);
    expect(find.text('Dompet kita'), findsOneWidget);
    expect(find.text('BCA'), findsOneWidget);
    expect(find.text('Bersama'), findsOneWidget);
    // Wallets are always visible to the partner: no "disembunyikan" label.
    expect(find.text('Pribadi · disembunyikan'), findsNothing);
    expect(find.text('Pribadi'), findsNWidgets(2));
    expect(find.text('Rp 4.530.000'), findsOneWidget);
    expect(find.byIcon(Icons.account_balance), findsOneWidget);
    expect(find.byIcon(Icons.payments), findsOneWidget);
    expect(find.byIcon(Icons.phone_iphone), findsOneWidget);
  });

  test('walletIcon maps types', () {
    expect(walletIcon('SAVING'), Icons.savings);
    expect(walletIcon('X'), Icons.account_balance_wallet);
  });

  testWidgets('quick actions fire callbacks', (t) async {
    final calls = <String>[];
    await t.pumpWidget(_host(calls: calls));
    await t.tap(find.text('Catat'));
    await t.tap(find.text('Transfer'));
    await t.tap(find.text('Tagihan'));
    expect(calls, ['record', 'transfer', 'bills']);
  });

  testWidgets('does not overflow with long amount and long wallet name', (
    t,
  ) async {
    t.view.physicalSize = const Size(640, 1136);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      _host(
        dashboard: {
          'totalBalance': '1234567890123',
          'monthlyIncome': '1234567890123',
          'monthlyExpense': '1234567890123',
        },
        wallets: [
          {
            'id': 'w1',
            'name': 'N' * 40,
            'walletType': 'BANK_ACCOUNT',
            'balance': '1234567890123',
            'isShared': true,
            'ownerId': 'me',
            'partnerVisible': true,
          },
        ],
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets("partner's wallet is labelled Milik pasangan", (t) async {
    await t.pumpWidget(
      _host(
        wallets: [
          {
            'id': 'w9',
            'name': 'Dompet Istri',
            'walletType': 'CASH',
            'balance': '100000',
            'isShared': false,
            'ownerId': 'partner',
            'partnerVisible': true,
          },
        ],
      ),
    );
    expect(find.text('Milik pasangan'), findsOneWidget);
    expect(find.text('Pribadi'), findsNothing);
  });

  group('range summary and add wallet', () {
    final today = DateTime(2026, 12, 10);
    // Household start day 25: periode ini = 25 Nov - 24 Des,
    // periode lalu = 25 Okt - 24 Nov.
    List<DisplayTransaction> rows() => foldForDisplay([
      _tx('a', 'EXPENSE', '200000', DateTime(2026, 12, 2)),
      _tx('b', 'INCOME', '1000000', DateTime(2026, 12, 1)),
      _tx('c', 'EXPENSE', '100000', DateTime(2026, 11, 10)),
      _tx('d', 'INCOME', '500000', DateTime(2026, 11, 5)),
      _tx('t', 'TRANSFER', '999999', DateTime(2026, 12, 2)),
    ]);

    Widget host({
      List<DisplayTransaction>? txs,
      VoidCallback? onAdd,
      DateTime? now,
    }) => MaterialApp(
      theme: _theme(),
      home: Scaffold(
        body: DashboardTab(
          displayName: 'suami',
          householdName: 'Rumah',
          currentUserId: 'me',
          dashboard: const {
            'totalBalance': '1000',
            'monthlyIncome': '777000',
            'monthlyExpense': '888000',
          },
          wallets: const [],
          transactions: txs,
          householdStartDay: 25,
          today: now ?? today,
          onAddWallet: onAdd,
          onRecord: () {},
          onTransfer: () {},
          onBills: () {},
        ),
      ),
    );

    testWidgets('changing range changes Keluar and Masuk', (t) async {
      await tall(t);
      await t.pumpWidget(host(txs: rows()));
      expect(find.text('Rp 200 rb'), findsOneWidget);
      expect(find.text('Rp 1 jt'), findsOneWidget);
      await t.tap(find.text('Periode lalu'));
      await t.pumpAndSettle();
      expect(find.text('Rp 100 rb'), findsOneWidget);
      expect(find.text('Rp 500 rb'), findsOneWidget);
      expect(find.text('Rp 200 rb'), findsNothing);
    });

    testWidgets('delta pill shows vs previous period only when it has data', (
      t,
    ) async {
      await tall(t);
      await t.pumpWidget(host(txs: rows()));
      expect(find.text('+100% vs periode lalu'), findsNWidgets(2));
      // Both Keluar and Masuk doubled.
      await t.pumpWidget(
        host(
          txs: foldForDisplay([
            _tx('a', 'EXPENSE', '200000', DateTime(2026, 12, 2)),
          ]),
        ),
      );
      expect(find.textContaining('vs periode lalu'), findsNothing);
    });

    testWidgets('falls back to server numbers without local data', (t) async {
      await tall(t);
      await t.pumpWidget(host());
      expect(find.text('Rp 888 rb'), findsOneWidget);
      expect(find.text('Rp 777 rb'), findsOneWidget);
    });

    testWidgets('header button and dashed card both call onAddWallet', (
      t,
    ) async {
      var calls = 0;
      await tall(t);
      await t.pumpWidget(host(onAdd: () => calls++));
      await t.tap(find.text('Tambah'));
      await t.tap(find.text('Tambah dompet'));
      expect(calls, 2);
    });

    testWidgets('add actions hidden without onAddWallet', (t) async {
      await tall(t);
      await t.pumpWidget(host());
      expect(find.text('Tambah'), findsNothing);
      expect(find.text('Tambah dompet'), findsNothing);
    });
  });
}

LocalTransaction _tx(String id, String kind, String amount, DateTime date) =>
    LocalTransaction(
      localId: id,
      serverId: id,
      clientReferenceId: null,
      ownerUserId: 'me',
      kind: kind,
      status: 'POSTED',
      scope: 'HOUSEHOLD',
      privacy: 'HOUSEHOLD_VISIBLE',
      isOwner: true,
      transactionDate: date,
      amount: amount,
      direction: null,
      description: id,
      walletId: 'w1',
      walletName: 'BCA',
      counterpartWalletId: null,
      counterpartWalletName: null,
      counterpartName: null,
      categoryId: null,
      categoryName: null,
      reversalOfId: null,
      correctionOfId: null,
      syncState: 'SYNCED',
      serverVersion: 1,
      errorMessage: null,
      updatedAt: DateTime.utc(2026, 12, 1),
    );

Future<void> tall(WidgetTester t) async {
  t.view.physicalSize = const Size(1080, 4000);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}
