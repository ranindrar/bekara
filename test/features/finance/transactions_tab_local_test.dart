import 'dart:convert';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/presentation/filter_providers.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'local_finance_fixture.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> openTransactions(WidgetTester t) async {
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Transaksi'),
      ),
    );
    await t.pumpAndSettle();
  }

  localTestWidgets('pending row shows "Belum terkirim"', (t) async {
    await seedLocal(
      db,
      rows: [testRow('ref-1', syncState: 'PENDING', description: 'Sayur')],
    );
    await pumpLocalHome(t, db);
    await openTransactions(t);

    expect(find.text('Sayur'), findsOneWidget);
    expect(find.text('Belum terkirim'), findsOneWidget);
  });

  localTestWidgets(
    'failed row shows message and opens sheet with Ubah and Buang',
    (t) async {
      await seedLocal(
        db,
        rows: [
          testRow(
            'ref-1',
            syncState: 'FAILED',
            description: 'Sayur',
            errorMessage: 'Data tidak valid, periksa lagi',
          ),
        ],
      );
      await db
          .into(db.pendingMutations)
          .insert(
            PendingMutationsCompanion.insert(
              clientReferenceId: 'ref-1',
              operation: 'post_transaction',
              payloadJson: '{"params":{}}',
              syncStatus: const Value('SYNC_FAILED'),
              ownerUserId: const Value('me'),
              localTransactionId: const Value('ref-1'),
            ),
          );
      await pumpLocalHome(t, db);
      await openTransactions(t);

      expect(
        find.text('Gagal: Data tidak valid, periksa lagi'),
        findsOneWidget,
      );
      await t.tap(find.text('Sayur'));
      await t.pumpAndSettle();
      expect(find.text('Transaksi gagal dikirim'), findsOneWidget);
      expect(find.text('Ubah'), findsOneWidget);

      await t.tap(find.text('Buang'));
      await t.pumpAndSettle();
      expect(find.text('Buang transaksi ini?'), findsOneWidget);
      expect(find.text('Belum tersimpan di server.'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Buang'));
      await t.pumpAndSettle();

      expect(await db.select(db.localTransactions).get(), isEmpty);
      expect(await db.select(db.pendingMutations).get(), isEmpty);
      expect(find.text('Sayur'), findsNothing);
    },
  );

  for (final (label, marker) in [
    (
      'Pembatalan',
      testRow(
        'ref-r',
        kind: 'REVERSAL',
        direction: 'CREDIT',
        description: 'Tidak jadi',
        reversalOfId: 's1',
        syncState: 'FAILED',
        errorMessage: 'Data tidak valid, periksa lagi',
      ),
    ),
    (
      'Koreksi',
      testRow(
        'ref-r',
        amount: '45000.00',
        description: 'Bensin baru',
        correctionOfId: 's1',
        syncState: 'FAILED',
        errorMessage: 'Data tidak valid, periksa lagi',
      ),
    ),
  ]) {
    localTestWidgets('refused ${label.toLowerCase()} shows on the original '
        'and Buang discards it', (t) async {
      await seedLocal(
        db,
        rows: [
          testRow('s1', description: 'Bensin'),
          marker,
        ],
      );
      await db
          .into(db.pendingMutations)
          .insert(
            PendingMutationsCompanion.insert(
              clientReferenceId: 'ref-r',
              operation: 'reverse_transaction',
              payloadJson: '{"params":{}}',
              syncStatus: const Value('SYNC_FAILED'),
              lastError: const Value('VALIDATION_ERROR'),
              ownerUserId: const Value('me'),
              localTransactionId: const Value('ref-r'),
            ),
          );
      await pumpLocalHome(t, db);
      await openTransactions(t);

      expect(find.text('Dibatalkan'), findsNothing);
      expect(find.text('Dikoreksi'), findsNothing);
      expect(find.text('Bensin baru'), findsNothing);
      expect(
        find.text('$label gagal: Data tidak valid, periksa lagi'),
        findsOneWidget,
      );
      await t.tap(find.text('Bensin'));
      await t.pumpAndSettle();
      expect(find.text('Perubahan gagal dikirim'), findsOneWidget);
      expect(find.text('Ubah'), findsNothing);

      await t.tap(find.text('Buang'));
      await t.pumpAndSettle();
      expect(find.text('Buang perubahan ini?'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Buang'));
      await t.pumpAndSettle();

      expect(
        (await db.select(db.localTransactions).get()).map((r) => r.localId),
        ['s1'],
      );
      expect(await db.select(db.pendingMutations).get(), isEmpty);
      expect(find.textContaining('gagal:'), findsNothing);
      expect(find.text('Bensin'), findsOneWidget);
    });
  }

  localTestWidgets('Ubah opens Catat filled in and resubmits', (t) async {
    await seedLocal(
      db,
      wallets: [testWallet('w1', 'BCA')],
      categories: [testCategory('c1', 'Makanan')],
      rows: [
        testRow(
          'ref-1',
          syncState: 'FAILED',
          description: 'Sayur',
          amount: '15000',
          errorMessage: 'Gagal disimpan server',
        ),
      ],
    );
    await pumpLocalHome(t, db);
    await openTransactions(t);
    await t.tap(find.text('Sayur'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ubah'));
    await t.pumpAndSettle();

    expect(find.text('Catat transaksi'), findsOneWidget);
    expect(find.widgetWithText(TextField, '15000'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, '15000'), '16000');
    await t.ensureVisible(find.text('Simpan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Simpan'));
    await t.pumpAndSettle();

    final rows = await db.select(db.localTransactions).get();
    expect(rows, hasLength(1));
    expect(rows.single.localId, isNot('ref-1'));
    expect(rows.single.amount, '16000');
    expect(rows.single.syncState, 'PENDING');
  });

  localTestWidgets('Ubah with a hidden category starts on the default one', (
    t,
  ) async {
    // The refused row uses c1, which is hidden: only c2 is in the cache.
    await seedLocal(
      db,
      wallets: [testWallet('w1', 'BCA')],
      categories: [testCategory('c2', 'Belanja')],
      rows: [
        testRow(
          'ref-1',
          syncState: 'FAILED',
          description: 'Sayur',
          amount: '15000',
          errorMessage: 'Gagal disimpan server',
        ),
      ],
    );
    await pumpLocalHome(t, db);
    await openTransactions(t);
    await t.tap(find.text('Sayur'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ubah'));
    await t.pumpAndSettle();

    expect(t.takeException(), isNull);
    expect(find.text('Catat transaksi'), findsOneWidget);
    final dropdown = t.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>).last,
    );
    expect(dropdown.value, 'c2');
  });

  localTestWidgets('corrected row shows "Dikoreksi" and tap opens history', (
    t,
  ) async {
    await seedLocal(
      db,
      rows: [
        testRow('s1', status: 'REVERSED', amount: '50000.00'),
        testRow(
          'r1',
          kind: 'REVERSAL',
          direction: 'CREDIT',
          description: 'Salah nominal',
          reversalOfId: 's1',
        ),
        testRow(
          's2',
          amount: '45000.00',
          description: 'Belanja',
          correctionOfId: 's1',
        ),
      ],
    );
    await pumpLocalHome(t, db);
    await openTransactions(t);

    expect(find.text('Dikoreksi'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    await t.tap(find.text('Belanja'));
    await t.pumpAndSettle();

    expect(find.text('Riwayat transaksi'), findsOneWidget);
    expect(find.text('Nilai lama'), findsOneWidget);
    expect(find.text('Alasan: Salah nominal'), findsOneWidget);
  });

  localTestWidgets('cancelled row is struck through', (t) async {
    await seedLocal(
      db,
      rows: [
        testRow('s1', status: 'REVERSED', description: 'Bensin'),
        testRow(
          'r1',
          kind: 'REVERSAL',
          direction: 'CREDIT',
          description: 'Tidak jadi',
          reversalOfId: 's1',
        ),
      ],
    );
    await pumpLocalHome(t, db);
    await openTransactions(t);

    expect(find.text('Dibatalkan'), findsOneWidget);
    final title = t.widget<Text>(find.text('Bensin'));
    expect(title.style?.decoration, TextDecoration.lineThrough);
  });

  localTestWidgets('first launch with empty cache explains what to do', (
    t,
  ) async {
    await seedLocal(db, dashboard: null);
    await pumpLocalHome(t, db);

    expect(
      find.text('Belum ada data. Sambungkan internet untuk sinkron pertama.'),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await openTransactions(t);
    expect(
      find.text('Belum ada data. Sambungkan internet untuk sinkron pertama.'),
      findsOneWidget,
    );
  });

  localTestWidgets('long-press on a pending row asks to wait', (t) async {
    await seedLocal(
      db,
      rows: [testRow('ref-1', syncState: 'PENDING', description: 'Sayur')],
    );
    await pumpLocalHome(t, db);
    await openTransactions(t);
    await t.longPress(find.text('Sayur'));
    await t.pumpAndSettle();
    expect(find.text('Tunggu sampai transaksi terkirim'), findsOneWidget);
    expect(find.text('Koreksi transaksi'), findsNothing);
  });

  localTestWidgets('correction is saved locally as pending', (t) async {
    await seedLocal(db, rows: [testRow('s1', description: 'Bensin')]);
    await pumpLocalHome(t, db);
    await openTransactions(t);
    await t.longPress(find.text('Bensin'));
    await t.pumpAndSettle();

    expect(find.widgetWithText(TextField, '50000'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, '50000'), '45000');
    await t.enterText(
      find.widgetWithText(TextField, 'Alasan koreksi'),
      'Salah nominal',
    );
    await t.tap(find.text('Simpan koreksi'));
    await t.pumpAndSettle();

    expect(find.text('Dikoreksi'), findsOneWidget);
    expect(find.text('Belum terkirim'), findsOneWidget);
    final queue = await db.select(db.pendingMutations).get();
    expect(queue.single.operation, 'correct_transaction');
  });

  localTestWidgets('correction keeps the original transaction date', (t) async {
    await seedLocal(
      db,
      rows: [
        testRow('s1', description: 'Bensin', date: DateTime(2026, 11, 26)),
      ],
    );
    await pumpLocalHome(
      t,
      db,
      overrides: [
        filterClockProvider.overrideWithValue(() => DateTime(2026, 11, 28)),
      ],
    );
    await openTransactions(t);
    await t.longPress(find.text('Bensin'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, '50000'), '45000');
    await t.enterText(
      find.widgetWithText(TextField, 'Alasan koreksi'),
      'Salah nominal',
    );
    await t.tap(find.text('Simpan koreksi'));
    await t.pumpAndSettle();

    final queue = await db.select(db.pendingMutations).get();
    expect(queue.single.payloadJson, contains('"correctionDate":"2026-11-26"'));
    expect(jsonDecode(queue.single.payloadJson), isA<Map>());
  });
}
