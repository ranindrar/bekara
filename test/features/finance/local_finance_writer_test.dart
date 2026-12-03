import 'dart:convert';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/credit/domain/credit_account_option.dart';
import 'package:bekara/features/finance/data/local_finance_writer.dart';
import 'package:bekara/features/finance/presentation/failed_transaction_sheet.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const me = 'u1';

void main() {
  late AppDatabase db;
  late LocalFinanceWriter writer;
  var userId = me;
  var counter = 0;
  final now = DateTime(2026, 12, 1, 9, 30);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    userId = me;
    counter = 0;
    writer = LocalFinanceWriter(
      db,
      currentUserId: () => userId,
      newReference: () => 'ref-${++counter}',
      clock: () => now,
    );
    for (final (index, wallet) in [
      {'id': 'w1', 'name': 'BCA', 'ownerId': me, 'isShared': false},
      {'id': 'w2', 'name': 'Tabungan', 'ownerId': me, 'isShared': false},
    ].indexed) {
      await db
          .into(db.localWallets)
          .insert(
            LocalWalletsCompanion.insert(
              id: wallet['id']! as String,
              payloadJson: jsonEncode(wallet),
              sortIndex: index,
            ),
          );
    }
    await db
        .into(db.localCategories)
        .insert(
          LocalCategoriesCompanion.insert(
            id: 'c1',
            payloadJson: jsonEncode({'id': 'c1', 'name': 'Makanan'}),
          ),
        );
  });
  tearDown(() => db.close());

  Future<List<LocalTransaction>> rows() => (db.select(
    db.localTransactions,
  )..orderBy([(row) => OrderingTerm.asc(row.localId)])).get();
  Future<List<PendingMutation>> queue() => (db.select(
    db.pendingMutations,
  )..orderBy([(row) => OrderingTerm.asc(row.clientReferenceId)])).get();
  Map<String, dynamic> params(PendingMutation mutation) =>
      (jsonDecode(mutation.payloadJson) as Map<String, dynamic>)['params']
          as Map<String, dynamic>;

  Future<String> expense({String amount = '185.000'}) =>
      writer.recordTransaction(
        walletId: 'w1',
        categoryId: 'c1',
        kind: 'EXPENSE',
        amount: amount,
        description: ' Belanja ',
        scope: 'HOUSEHOLD',
        privacyMode: 'HOUSEHOLD_VISIBLE',
        transactionDate: DateTime(2026, 11, 30, 18),
      );

  Future<void> insertSynced(
    String id, {
    String status = 'POSTED',
    String kind = 'EXPENSE',
    String owner = me,
    String scope = 'HOUSEHOLD',
  }) => db
      .into(db.localTransactions)
      .insert(
        LocalTransactionsCompanion.insert(
          localId: id,
          serverId: Value(id),
          ownerUserId: owner,
          kind: kind,
          status: status,
          scope: scope,
          privacy: 'HOUSEHOLD_VISIBLE',
          isOwner: owner == me,
          transactionDate: DateTime(2026, 11, 20),
          amount: '50000.00',
          direction: const Value('DEBIT'),
          description: const Value('Bensin'),
          walletId: const Value('w1'),
          walletName: const Value('BCA'),
          categoryId: const Value('c1'),
          categoryName: const Value('Makanan'),
          syncState: 'SYNCED',
          updatedAt: DateTime.utc(2026, 11, 20),
        ),
      );

  const creditAccount = CreditAccountOption(
    id: 'a1',
    walletId: 'cw1',
    accountType: 'CREDIT_CARD',
    scope: 'HOUSEHOLD',
    accountName: 'Kartu BNI',
    remainingLimit: '5000000',
    outstanding: '0',
    statementDay: 25,
    dueDay: 10,
  );

  test(
    'credit purchase writes local row and queues post_credit_purchase',
    () async {
      final reference = await writer.recordCreditPurchase(
        account: creditAccount,
        categoryId: 'c1',
        principal: '1.500.000',
        financingCost: '0',
        tenor: 3,
        description: ' Laptop ',
        scope: 'HOUSEHOLD',
        transactionDate: DateTime(2026, 11, 30, 18),
      );

      final [row] = await rows();
      expect(row.localId, reference);
      expect(row.kind, 'EXPENSE');
      expect(row.direction, 'DEBIT');
      expect(row.walletId, 'cw1');
      expect(row.walletName, 'Kartu BNI');
      expect(row.amount, '1500000');
      expect(row.syncState, 'PENDING');
      final [mutation] = await queue();
      expect(mutation.operation, 'post_credit_purchase');
      expect(mutation.syncStatus, 'PENDING_SYNC');
      expect(params(mutation)['payload'], {
        'clientReferenceId': reference,
        'accountId': 'a1',
        'categoryId': 'c1',
        'principal': '1500000',
        'financingCost': '0',
        'tenor': 3,
        'description': 'Laptop',
        'scope': 'HOUSEHOLD',
        'privacyMode': 'HOUSEHOLD_VISIBLE',
        'transactionDate': '2026-11-30',
      });
    },
  );

  test('private credit purchase uses the private privacy mode', () async {
    await writer.recordCreditPurchase(
      account: const CreditAccountOption(
        id: 'a3',
        walletId: 'cw3',
        accountType: 'CREDIT_CARD',
        scope: 'PRIVATE',
        accountName: 'Kartu Pribadi',
        remainingLimit: '5000000',
        outstanding: '0',
        statementDay: 25,
        dueDay: 10,
      ),
      categoryId: 'c1',
      principal: '100000',
      financingCost: '5000',
      tenor: 1,
      description: '',
      scope: 'PRIVATE',
      transactionDate: now,
    );
    final [mutation] = await queue();
    final payload = params(mutation)['payload'] as Map;
    expect(payload['privacyMode'], 'PRIVATE_SUMMARY');
    expect(payload['financingCost'], '5000');
  });

  test('credit purchase uses the scope the account forces', () async {
    const paylater = CreditAccountOption(
      id: 'a2',
      walletId: 'cw2',
      accountType: 'PAYLATER',
      scope: 'PRIVATE',
      accountName: 'PayLater X',
      remainingLimit: '5000000',
      outstanding: '0',
      statementDay: 25,
      dueDay: 10,
    );
    for (final (account, passed) in [
      (paylater, 'HOUSEHOLD'),
      (creditAccount, 'PRIVATE'),
    ]) {
      await writer.recordCreditPurchase(
        account: account,
        categoryId: 'c1',
        principal: '100000',
        financingCost: '0',
        tenor: 1,
        description: '',
        scope: passed,
        transactionDate: now,
      );
    }
    final mutations = await queue();
    expect(mutations.map((m) => (params(m)['payload'] as Map)['scope']), [
      'PRIVATE',
      'HOUSEHOLD',
    ]);
    final scopes = (await rows()).map((r) => r.scope).toSet();
    expect(scopes, {'PRIVATE', 'HOUSEHOLD'});
  });

  test('canResubmit needs a known wallet unless it is a transfer', () async {
    await insertSynced('e1');
    await insertSynced('t1', kind: 'TRANSFER');
    final [e1, t1] = await rows();
    expect(canResubmit(e1, walletIds: {'w1'}), isTrue);
    expect(canResubmit(e1, walletIds: {'w2'}), isFalse);
    expect(canResubmit(t1, walletIds: const {}), isTrue);
  });

  test('record writes local row and queue atomically', () async {
    final reference = await expense();

    expect(reference, 'ref-1');
    final [row] = await rows();
    expect(row.localId, reference);
    expect(row.clientReferenceId, reference);
    expect(row.serverId, isNull);
    expect(row.syncState, 'PENDING');
    expect(row.status, 'POSTED');
    expect(row.kind, 'EXPENSE');
    expect(row.direction, 'DEBIT');
    expect(row.amount, '185000');
    expect(row.description, 'Belanja');
    expect(row.walletName, 'BCA');
    expect(row.categoryName, 'Makanan');
    expect(row.isOwner, isTrue);
    expect(row.transactionDate, DateTime(2026, 11, 30));

    final [mutation] = await queue();
    expect(mutation.clientReferenceId, reference);
    expect(mutation.operation, 'post_transaction');
    expect(mutation.localTransactionId, reference);
    expect(mutation.syncStatus, 'PENDING_SYNC');
    expect(params(mutation), {
      'payload': {
        'clientReferenceId': reference,
        'walletId': 'w1',
        'categoryId': 'c1',
        'kind': 'EXPENSE',
        'amount': '185000',
        'description': 'Belanja',
        'transactionDate': '2026-11-30',
        'scope': 'HOUSEHOLD',
        'privacyMode': 'HOUSEHOLD_VISIBLE',
      },
    });
  });

  test('invalid amount writes nothing', () async {
    await expectLater(expense(amount: 'abc'), throwsFormatException);
    expect(await rows(), isEmpty);
    expect(await queue(), isEmpty);
  });

  test('private transaction is always a summary', () async {
    await writer.recordTransaction(
      walletId: 'w1',
      categoryId: 'c1',
      kind: 'INCOME',
      amount: '10000',
      description: '',
      scope: 'PRIVATE',
      privacyMode: 'PRIVATE_FULL',
      transactionDate: now,
    );
    final [row] = await rows();
    expect(row.privacy, 'PRIVATE_SUMMARY');
    expect(row.direction, 'CREDIT');
    expect(row.description, isNull);
    final payload = params((await queue()).single)['payload'] as Map;
    expect(payload['privacyMode'], 'PRIVATE_SUMMARY');
  });

  test('transfer row carries both wallets', () async {
    final reference = await writer.recordTransfer(
      sourceWalletId: 'w1',
      destinationWalletId: 'w2',
      amount: '250000',
      description: 'Nabung',
      transactionDate: DateTime(2026, 12, 1),
    );

    final [row] = await rows();
    expect(row.kind, 'TRANSFER');
    expect(row.direction, 'DEBIT');
    expect(row.scope, 'HOUSEHOLD');
    expect(row.walletId, 'w1');
    expect(row.walletName, 'BCA');
    expect(row.counterpartWalletId, 'w2');
    expect(row.counterpartWalletName, 'Tabungan');
    expect(row.categoryId, isNull);
    final [mutation] = await queue();
    expect(mutation.operation, 'post_transfer');
    expect(params(mutation), {
      'payload': {
        'clientReferenceId': reference,
        'sourceWalletId': 'w1',
        'destinationWalletId': 'w2',
        'amount': '250000',
        'description': 'Nabung',
        'transactionDate': '2026-12-01',
      },
    });
  });

  Future<void> edit({
    String id = 's1',
    String amount = '45.000',
    DateTime? date,
    String walletId = 'w1',
    String categoryId = 'c1',
    String description = 'Bensin motor',
    String reason = '',
  }) => writer.recordEdit(
    serverTransactionId: id,
    amount: amount,
    transactionDate: date ?? DateTime(2026, 11, 19),
    walletId: walletId,
    categoryId: categoryId,
    description: description,
    reason: reason,
  );

  test(
    'edit rejects a date later than tomorrow and accepts tomorrow',
    () async {
      await insertSynced('s1');
      await expectLater(
        edit(date: DateTime(2026, 12, 3)),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Tanggal tidak boleh lebih dari besok.',
          ),
        ),
      );
      await edit(date: DateTime(2026, 12, 2));
    },
  );

  test('edit of PENDING row throws', () async {
    final reference = await expense();
    await expectLater(
      edit(id: reference),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Tunggu sampai transaksi terkirim',
        ),
      ),
    );
    expect(await queue(), hasLength(1));
  });

  test('edit writes a pending replacement with the new values', () async {
    await insertSynced('s1');
    await db
        .into(db.localCategories)
        .insert(
          LocalCategoriesCompanion.insert(
            id: 'c2',
            payloadJson: jsonEncode({'id': 'c2', 'name': 'Transportasi'}),
          ),
        );

    await edit(walletId: 'w2', categoryId: 'c2');

    final [marker, original] = await rows();
    expect(original.localId, 's1');
    expect(original.syncState, 'SYNCED');
    expect(original.amount, '50000.00');
    expect(marker.localId, 'ref-1');
    expect(marker.serverId, isNull);
    expect(marker.syncState, 'PENDING');
    expect(marker.correctionOfId, 's1');
    expect(marker.amount, '45000');
    expect(marker.description, 'Bensin motor');
    expect(marker.transactionDate, DateTime(2026, 11, 19));
    expect(marker.walletId, 'w2');
    expect(marker.walletName, 'Tabungan');
    expect(marker.categoryId, 'c2');
    expect(marker.categoryName, 'Transportasi');
    expect(marker.isOwner, isTrue);
  });

  test('edit payload carries transactionDate and correctionDate', () async {
    await insertSynced('s1');

    await edit(reason: ' Salah nominal ');

    final [mutation] = await queue();
    expect(mutation.operation, 'correct_transaction');
    expect(mutation.localTransactionId, 'ref-1');
    expect(params(mutation), {
      'payload': {
        'transactionId': 's1',
        'correctedAmount': '45000',
        'reason': 'Salah nominal',
        'description': 'Bensin motor',
        'transactionDate': '2026-11-19',
        'correctionDate': '2026-11-19',
        'clientReferenceId': 'ref-1',
        'walletId': 'w1',
        'categoryId': 'c1',
      },
    });
  });

  test('edit with an empty reason queues an empty reason', () async {
    await insertSynced('s1');
    await edit();
    expect(params((await queue()).single)['payload']['reason'], '');
  });

  test('edit with a 2-character reason throws', () async {
    await insertSynced('s1');
    await expectLater(edit(reason: 'ab'), throwsA(anything));
    expect(await queue(), isEmpty);
  });

  test('edit with amount 0 throws', () async {
    await insertSynced('s1');
    await expectLater(edit(amount: '0'), throwsA(anything));
    expect(await queue(), isEmpty);
  });

  test("edit of a partner's household row keeps isOwner false", () async {
    await insertSynced('s1', owner: 'u2');
    await edit();
    final marker = (await rows()).firstWhere((row) => row.localId == 'ref-1');
    expect(marker.isOwner, isFalse);
    expect(marker.ownerUserId, me);
  });

  test('editing a transfer or bill payment throws', () async {
    await insertSynced('t1', kind: 'TRANSFER');
    await insertSynced('b1', kind: 'BILL_PAYMENT');
    await expectLater(edit(id: 't1'), throwsStateError);
    await expectLater(edit(id: 'b1'), throwsStateError);
    expect(await queue(), isEmpty);
  });

  test('delete queues amount 0 on the original date', () async {
    await insertSynced('s1');

    await writer.recordDelete(serverTransactionId: 's1');

    final [marker, _] = await rows();
    expect(marker.kind, 'REVERSAL');
    expect(marker.reversalOfId, 's1');
    expect(marker.correctionOfId, isNull);
    expect(marker.direction, 'CREDIT');
    expect(marker.description, isNull);
    final [mutation] = await queue();
    expect(mutation.operation, 'correct_transaction');
    expect(params(mutation), {
      'payload': {
        'transactionId': 's1',
        'correctedAmount': '0',
        'reason': '',
        'description': '',
        'transactionDate': '2026-11-20',
        'correctionDate': '2026-11-20',
        'clientReferenceId': 'ref-1',
        'walletId': '',
        'categoryId': '',
      },
    });
  });

  test('second edit waits for the first', () async {
    await insertSynced('s1');
    await edit();
    await expectLater(edit(), throwsStateError);
    expect(await queue(), hasLength(1));

    // Refused: the user must discard it first (it stays on the original).
    await (db.update(db.localTransactions)
          ..where((row) => row.localId.equals('ref-1')))
        .write(const LocalTransactionsCompanion(syncState: Value('FAILED')));
    await expectLater(
      edit(),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Buang dulu perubahan yang gagal terkirim',
        ),
      ),
    );
  });

  test('edit of a reversed row is refused', () async {
    await insertSynced('s1', status: 'REVERSED');
    await expectLater(edit(), throwsStateError);
  });

  test('reversal writes a pending REVERSAL row', () async {
    await insertSynced('s1');

    await writer.recordReversal(
      serverTransactionId: 's1',
      reason: 'Batal beli',
    );

    final [marker, _] = await rows();
    expect(marker.kind, 'REVERSAL');
    expect(marker.reversalOfId, 's1');
    expect(marker.clientReferenceId, 'ref-1');
    expect(marker.amount, '50000.00');
    final [mutation] = await queue();
    expect(mutation.operation, 'reverse_transaction');
    expect(params(mutation), {
      'transaction_id': 's1',
      'transaction_date': '2026-12-01',
      'reason': 'Batal beli',
      'client_reference_id': 'ref-1',
    });
  });

  test('discard removes both', () async {
    final keep = await expense();
    final reference = await expense();

    await writer.discard(reference);

    expect((await rows()).map((row) => row.localId), [keep]);
    expect((await queue()).map((row) => row.clientReferenceId), [keep]);
  });

  Future<void> markFailed(String reference, String lastError) async {
    await (db.update(
      db.localTransactions,
    )..where((row) => row.localId.equals(reference))).write(
      const LocalTransactionsCompanion(
        syncState: Value('FAILED'),
        errorMessage: Value('Data tidak valid, periksa lagi'),
      ),
    );
    await (db.update(
      db.pendingMutations,
    )..where((row) => row.clientReferenceId.equals(reference))).write(
      PendingMutationsCompanion(
        syncStatus: const Value('SYNC_FAILED'),
        lastError: Value(lastError),
      ),
    );
  }

  test('resubmit after a server error keeps the old reference', () async {
    // Not a business refusal: the server may have committed it (e.g. 504
    // after commit). A new reference could post it twice, so Ubah waits for
    // the engine to resend the old one.
    final old = await expense();
    await markFailed(old, 'SERVER_ERROR');

    await expectLater(
      writer.resubmit(
        old,
        walletId: 'w1',
        categoryId: 'c1',
        kind: 'EXPENSE',
        amount: '20000',
        description: 'Belanja',
        scope: 'HOUSEHOLD',
        privacyMode: 'HOUSEHOLD_VISIBLE',
        transactionDate: now,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          LocalFinanceWriter.retrying,
        ),
      ),
    );
    expect((await rows()).single.localId, old);
    expect((await queue()).single.clientReferenceId, old);
  });

  test('resubmit uses a new reference', () async {
    final old = await expense();
    await markFailed(old, 'VALIDATION_ERROR');

    final reference = await writer.resubmit(
      old,
      walletId: 'w1',
      categoryId: 'c1',
      kind: 'EXPENSE',
      amount: '20000',
      description: 'Belanja',
      scope: 'HOUSEHOLD',
      privacyMode: 'HOUSEHOLD_VISIBLE',
      transactionDate: now,
    );

    expect(reference, isNot(old));
    final [row] = await rows();
    expect(row.localId, reference);
    expect(row.syncState, 'PENDING');
    expect(row.errorMessage, isNull);
    expect(row.amount, '20000');
    final [mutation] = await queue();
    expect(mutation.clientReferenceId, reference);
  });

  test('queue owner is current user', () async {
    await expense();
    userId = 'u2';
    await expense();

    expect((await queue()).map((row) => row.ownerUserId), [me, 'u2']);
    expect((await rows()).map((row) => row.ownerUserId), [me, 'u2']);
  });
}
