import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/ui/money.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'local_finance_fixture.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  localTestWidgets('dashboard adds pending expense to balance', (t) async {
    await seedLocal(
      db,
      dashboard: {
        'totalBalance': '1000000.00',
        'monthlyIncome': '0',
        'monthlyExpense': '0',
      },
      wallets: [testWallet('w1', 'BCA', balance: '1000000.00')],
      rows: [
        testRow('ref-1', syncState: 'PENDING', amount: '185000'),
        // Refused by the server: not counted.
        testRow('ref-2', syncState: 'FAILED', amount: '1000'),
      ],
    );
    await pumpLocalHome(t, db);

    expect(find.text(formatRupiah(815000)), findsOneWidget);
    expect(find.text(formatRupiah(1000000)), findsNothing);
  });

  localTestWidgets('Beranda shows when data was last updated', (t) async {
    await seedLocal(db);
    await pumpLocalHome(
      t,
      db,
      status: SyncStatus(
        lastSuccessAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    );
    expect(find.text('Diperbarui 2 jam lalu'), findsOneWidget);
  });
}
