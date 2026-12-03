import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/auth/data/auth_service.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'finance/local_finance_fixture.dart';

class _FakeAuth implements AuthService {
  int signOuts = 0;

  @override
  Future<void> signOut() async => signOuts++;

  @override
  String? get currentEmail => 'me@contoh.test';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  late AppDatabase db;
  late _FakeAuth auth;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    auth = _FakeAuth();
  });
  tearDown(() => db.close());

  Future<void> pending(
    String reference,
    String owner, {
    String status = 'PENDING_SYNC',
  }) => db
      .into(db.pendingMutations)
      .insert(
        PendingMutationsCompanion.insert(
          clientReferenceId: reference,
          operation: 'post_transaction',
          payloadJson: '{"params":{}}',
          ownerUserId: Value(owner),
          syncStatus: Value(status),
        ),
      );

  Future<void> tapKeluar(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Pengaturan'),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Keluar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar'));
    await t.pumpAndSettle();
  }

  localTestWidgets('logout blocked when unsent > 0', (t) async {
    await seedLocal(db);
    await pending('r1', 'me');
    await pending('r2', 'me');
    await pending('other', 'partner');
    await pumpLocalHome(
      t,
      db,
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    await tapKeluar(t);

    expect(
      find.text(
        'Ada 2 transaksi belum terkirim. Sambungkan internet dulu agar '
        'tidak hilang.',
      ),
      findsOneWidget,
    );
    expect(find.text('Lihat'), findsOneWidget);
    expect(find.text('Tutup'), findsOneWidget);
    expect(auth.signOuts, 0);

    await t.tap(find.text('Lihat'));
    await t.pumpAndSettle();
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(auth.signOuts, 0);
  });

  localTestWidgets('refused changes ask to fix them, not to reconnect', (
    t,
  ) async {
    await seedLocal(db);
    await pending('r1', 'me', status: 'SYNC_FAILED');
    await pumpLocalHome(
      t,
      db,
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    await tapKeluar(t);
    expect(
      find.text(
        'Ada 1 perubahan ditolak server. Ubah atau buang dulu di tab '
        'Transaksi.',
      ),
      findsOneWidget,
    );
    expect(auth.signOuts, 0);
  });

  localTestWidgets('waiting and refused changes are both named', (t) async {
    await seedLocal(db);
    await pending('r1', 'me');
    await pending('r2', 'me', status: 'CONFLICT');
    await pumpLocalHome(
      t,
      db,
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    await tapKeluar(t);
    expect(
      find.text(
        'Ada 1 transaksi belum terkirim dan 1 perubahan ditolak server. '
        'Sambungkan internet, lalu ubah atau buang yang ditolak di tab '
        'Transaksi.',
      ),
      findsOneWidget,
    );
    expect(auth.signOuts, 0);
  });

  localTestWidgets('logout allowed when queue empty', (t) async {
    await seedLocal(db);
    await pending('other', 'partner');
    await pumpLocalHome(
      t,
      db,
      overrides: [authServiceProvider.overrideWithValue(auth)],
    );
    await tapKeluar(t);
    expect(auth.signOuts, 1);
    expect(find.text('Belum bisa keluar'), findsNothing);
  });

  localTestWidgets('foreign queue banner offers discard with confirmation', (
    t,
  ) async {
    await seedLocal(db);
    await pending('mine', 'me');
    await pending('o1', 'partner');
    await pending('o2', 'partner');
    await pumpLocalHome(t, db);

    expect(
      find.text(
        'Ada 2 transaksi dari akun lain yang belum terkirim di HP ini.',
      ),
      findsOneWidget,
    );
    await t.tap(find.widgetWithText(TextButton, 'Buang'));
    await t.pumpAndSettle();
    expect(find.text('Buang transaksi akun lain?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Buang'));
    await t.pumpAndSettle();

    final left = await db.select(db.pendingMutations).get();
    expect(left.map((row) => row.clientReferenceId), ['mine']);
    expect(find.textContaining('dari akun lain'), findsNothing);
  });
}
