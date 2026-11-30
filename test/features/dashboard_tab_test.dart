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
    expect(find.text('Bekal keluarga saat ini'), findsOneWidget);
    expect(find.text('Rp 28.080.000'), findsOneWidget);
    expect(find.text('Dompet kita'), findsOneWidget);
    expect(find.text('BCA'), findsOneWidget);
    expect(find.text('Bersama'), findsOneWidget);
    // Wallets are always visible to the partner: no "disembunyikan" label.
    expect(find.text('Pribadi · disembunyikan'), findsNothing);
    expect(find.text('Pribadi'), findsNWidgets(2));
    expect(find.text('Rp 4,53 jt'), findsOneWidget);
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
}
