import 'dart:convert';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/presentation/local_finance_providers.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const me = 'u1';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> mutation(
    String reference, {
    String status = 'SYNC_FAILED',
    String? lastError = 'VALIDATION_ERROR',
    bool withRow = true,
  }) => db
      .into(db.pendingMutations)
      .insert(
        PendingMutationsCompanion.insert(
          clientReferenceId: reference,
          operation: 'reverse_transaction',
          payloadJson: jsonEncode({'params': <String, dynamic>{}}),
          syncStatus: Value(status),
          lastError: Value(lastError),
          ownerUserId: const Value(me),
          localTransactionId: Value(withRow ? reference : null),
        ),
      );

  Future<void> row(
    String localId, {
    String? serverId,
    String kind = 'EXPENSE',
    String? reversalOfId,
    String? correctionOfId,
    String syncState = 'FAILED',
  }) => db
      .into(db.localTransactions)
      .insert(
        LocalTransactionsCompanion.insert(
          localId: localId,
          serverId: Value(serverId),
          ownerUserId: me,
          kind: kind,
          status: 'POSTED',
          scope: 'HOUSEHOLD',
          privacy: 'HOUSEHOLD_VISIBLE',
          isOwner: true,
          transactionDate: DateTime(2026, 12, 1),
          amount: '10.00',
          reversalOfId: Value(reversalOfId),
          correctionOfId: Value(correctionOfId),
          syncState: syncState,
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      );

  Future<List<String>> unreachable() async => [
    for (final m in unreachableFailedMutations(
      await db.select(db.pendingMutations).get(),
      await db.select(db.localTransactions).get(),
      me,
    ))
      m.clientReferenceId,
  ];

  test('refused change without a local row is unreachable', () async {
    await mutation('kredit', withRow: false);
    expect(await unreachable(), ['kredit']);
  });

  test('refused new transaction is shown on its own row', () async {
    await row('ref-new');
    await mutation('ref-new');
    expect(await unreachable(), isEmpty);
  });

  test('refused cancellation is reachable on its original', () async {
    await row('s0', serverId: 's0', syncState: 'SYNCED');
    await row('ref-r', kind: 'REVERSAL', reversalOfId: 's0');
    await mutation('ref-r');
    expect(await unreachable(), isEmpty);
  });

  test('refused cancellation of a row not on this phone is unreachable '
      'and discarded with its marker', () async {
    await row('ref-r', kind: 'REVERSAL', reversalOfId: 'gone');
    await row('ref-c', correctionOfId: 'gone-too');
    await mutation('ref-r');
    await mutation('ref-c');
    await row('keep', serverId: 'keep', syncState: 'SYNCED');
    expect(await unreachable(), ['ref-r', 'ref-c']);

    await discardOrphanFailed(db, me);

    expect(await db.select(db.pendingMutations).get(), isEmpty);
    expect(
      (await db.select(db.localTransactions).get()).map((r) => r.localId),
      ['keep'],
    );
  });

  test('refused change whose local id now holds a server row', () async {
    // Adopted by an older build: the row is the server's, not this change.
    await row('ref-x', serverId: 's-partner', syncState: 'SYNCED');
    await mutation('ref-x');
    expect(await unreachable(), ['ref-x']);

    await discardOrphanFailed(db, me);
    expect(await db.select(db.pendingMutations).get(), isEmpty);
    expect(
      (await db.select(db.localTransactions).get()).single.serverId,
      's-partner',
    );
  });

  test('failures that will be resent are not counted', () async {
    await mutation('net', lastError: 'NETWORK_OR_SERVER_ERROR', withRow: false);
    await mutation('srv', lastError: 'SERVER_ERROR', withRow: false);
    await mutation(
      'wait',
      status: 'PENDING_SYNC',
      lastError: null,
      withRow: false,
    );
    expect(await unreachable(), isEmpty);
  });
}
