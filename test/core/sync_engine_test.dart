import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_transport.dart';
import 'package:bekara/features/credit/domain/credit_account_option.dart';
import 'package:bekara/features/finance/data/local_finance_writer.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

const me = 'u1';
const household = 'h1';

/// Server stand-in: idempotent per client reference, like the real RPCs.
class FakeTransport implements SyncTransport {
  final calls = <(String, Map<String, dynamic>)>[];

  /// Server rows created by post_transaction, keyed by client reference.
  final committed = <String, String>{};

  /// Pull pages returned in order (the last one repeats).
  List<Map<String, dynamic>> pages = [page()];
  var _page = 0;

  /// Thrown (once) instead of answering the next push.
  Object? failNextPush;

  /// Commit the next push, then throw a network error (crash/lost answer).
  bool loseNextAnswer = false;

  /// Commit the next push, then throw this (e.g. a 504 from the gateway).
  Object? failAfterCommit;

  /// Server rows created, to prove nothing was posted twice.
  var posts = 0;

  /// Answer for post_credit_purchase (it returns the aggregate id).
  Map<String, dynamic>? creditResult;

  /// Holds sync_pull until completed.
  Completer<void>? pullGate;

  List<String> get functions => [for (final call in calls) call.$1];

  @override
  Future<dynamic> rpc(String function, Map<String, dynamic> params) async {
    calls.add((function, params));
    if (function == 'sync_pull') {
      await pullGate?.future;
      final body = pages[_page];
      if (_page < pages.length - 1) _page++;
      return body;
    }
    final failure = failNextPush;
    if (failure != null) {
      failNextPush = null;
      throw failure;
    }
    final reference =
        (params['payload'] as Map?)?['clientReferenceId'] as String? ??
        params['client_reference_id'] as String;
    final id = committed.putIfAbsent(reference, () {
      posts++;
      return 's${committed.length + 1}';
    });
    final afterCommit = failAfterCommit;
    if (afterCommit != null) {
      failAfterCommit = null;
      throw afterCommit;
    }
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const SocketException('Connection reset by peer');
    }
    if (function == 'post_credit_purchase' && creditResult != null) {
      return creditResult;
    }
    return {'id': id, 'version': 1};
  }
}

Map<String, dynamic> page({
  List<Map<String, dynamic>> transactions = const [],
  int nextCursor = 1,
  bool hasMore = false,
  bool snapshot = false,
}) => {
  'transactions': transactions,
  'wallets': [
    {'id': 'w1', 'name': 'BCA', 'balance': '1000000'},
  ],
  'categories': [
    {'id': 'c1', 'name': 'Makanan'},
  ],
  'dashboard': {'totalBalance': '1000000'},
  'nextCursor': nextCursor,
  'hasMore': hasMore,
  'snapshot': snapshot,
};

Map<String, dynamic> serverRow(String id, String reference) => {
  'sequence': 1,
  'operation': 'UPSERT',
  'id': id,
  'row': {
    'id': id,
    'clientReferenceId': reference,
    'kind': 'EXPENSE',
    'status': 'POSTED',
    'scope': 'HOUSEHOLD',
    'privacy': 'HOUSEHOLD_VISIBLE',
    'ownerId': me,
    'isOwner': true,
    'transactionDate': '2026-12-01',
    'amount': '185000.00',
    'direction': 'DEBIT',
    'description': 'Belanja',
    'walletId': 'w1',
    'walletName': 'BCA',
    'counterpartWalletId': null,
    'counterpartWalletName': null,
    'counterpartName': null,
    'categoryId': 'c1',
    'categoryName': 'Makanan',
    'reversalOfId': null,
    'correctionOfId': null,
    'updatedAt': '2026-12-01T03:04:05Z',
    'version': 1,
  },
};

void main() {
  late AppDatabase db;
  late FakeTransport transport;
  late SyncEngine engine;
  late LocalFinanceWriter writer;
  var references = 0;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    transport = FakeTransport();
    engine = SyncEngine(
      db: db,
      transport: transport,
      scope: () async => const SyncScope(userId: me, householdId: household),
    );
    references = 0;
    writer = LocalFinanceWriter(
      db,
      currentUserId: () => me,
      newReference: () => 'ref-${++references}',
    );
  });
  tearDown(() async {
    engine.dispose();
    await db.close();
  });

  Future<String> record() => writer.recordTransaction(
    walletId: 'w1',
    categoryId: 'c1',
    kind: 'EXPENSE',
    amount: '185000',
    description: 'Belanja',
    scope: 'HOUSEHOLD',
    privacyMode: 'HOUSEHOLD_VISIBLE',
    transactionDate: DateTime(2026, 12, 1),
  );
  Future<LocalTransaction> row(String localId) => (db.select(
    db.localTransactions,
  )..where((row) => row.localId.equals(localId))).getSingle();
  Future<List<PendingMutation>> queue() => db.select(db.pendingMutations).get();
  Future<void> legacy(
    String reference, {
    String owner = me,
    String status = 'PENDING_SYNC',
    String? lastError,
  }) => db
      .into(db.pendingMutations)
      .insert(
        PendingMutationsCompanion.insert(
          clientReferenceId: reference,
          operation: 'post_transaction',
          payloadJson: jsonEncode({
            'params': {
              'payload': {'clientReferenceId': reference},
            },
          }),
          syncStatus: Value(status),
          lastError: Value(lastError),
          ownerUserId: Value(owner),
        ),
      );

  test('push then pull in order', () async {
    final reference = await record();
    transport.pages = [
      page(transactions: [serverRow('s1', reference)], snapshot: true),
    ];

    await engine.requestSync();

    expect(transport.functions, ['post_transaction', 'sync_pull']);
    final local = await row(reference);
    expect(local.serverId, 's1');
    expect(local.syncState, 'SYNCED');
    expect(await queue(), isEmpty);
    final status = await engine.currentStatus();
    expect(status.phase, SyncPhase.idle);
    expect(status.lastSuccessAt, isNotNull);
    expect(status.pendingCount, 0);
  });

  test(
    'accepted push keeps the row pending until the pull confirms it',
    () async {
      final reference = await record();
      // The pull page does not carry the row yet.
      await engine.requestSync();
      final local = await row(reference);
      expect(local.serverId, 's1');
      expect(local.syncState, 'PENDING');
      expect(await queue(), isEmpty);
    },
  );

  test('network error keeps pending and reports offline', () async {
    final reference = await record();
    transport.failNextPush = const SocketException('Failed host lookup');

    await engine.requestSync();

    expect(transport.functions, ['post_transaction']);
    expect((await row(reference)).syncState, 'PENDING');
    expect((await queue()).single.syncStatus, 'PENDING_SYNC');
    final status = await engine.currentStatus();
    expect(status.phase, SyncPhase.offline);
    expect(status.pendingCount, 1);
  });

  test('server rejection marks FAILED with Indonesian message', () async {
    final reference = await record();
    transport.failNextPush = Exception('VALIDATION_ERROR: category');

    await engine.requestSync();

    final local = await row(reference);
    expect(local.syncState, 'FAILED');
    expect(local.errorMessage, 'Data tidak valid, periksa lagi');
    final mutation = (await queue()).single;
    expect(mutation.syncStatus, 'SYNC_FAILED');
    expect(mutation.lastError, 'VALIDATION_ERROR');
    expect(transport.functions, ['post_transaction', 'sync_pull']);
    expect((await engine.currentStatus()).failedCount, 1);

    // Not resent automatically: the user chooses Ubah or Buang.
    await engine.requestSync();
    expect(transport.functions, ['post_transaction', 'sync_pull', 'sync_pull']);
  });

  test('refusal never marks a row the server already has', () async {
    // A row with this mutation's local id that already carries a server id
    // (e.g. adopted by an older app version) belongs to the server: only the
    // queued call is marked failed.
    await db
        .into(db.localTransactions)
        .insert(
          LocalTransactionsCompanion.insert(
            localId: 'ref-x',
            serverId: const Value('s-partner'),
            clientReferenceId: const Value('ref-x'),
            ownerUserId: 'u2',
            kind: 'EXPENSE',
            status: 'POSTED',
            scope: 'HOUSEHOLD',
            privacy: 'HOUSEHOLD_VISIBLE',
            isOwner: false,
            transactionDate: DateTime(2026, 12, 1),
            amount: '30.00',
            syncState: 'SYNCED',
            updatedAt: DateTime.utc(2026, 12, 1),
          ),
        );
    await db
        .into(db.pendingMutations)
        .insert(
          PendingMutationsCompanion.insert(
            clientReferenceId: 'ref-x',
            operation: 'correct_transaction',
            payloadJson: jsonEncode({
              'params': {
                'payload': {'clientReferenceId': 'ref-x'},
              },
            }),
            syncStatus: const Value('PENDING_SYNC'),
            ownerUserId: const Value(me),
            localTransactionId: const Value('ref-x'),
          ),
        );
    transport.failNextPush = Exception('VALIDATION_ERROR');

    await engine.requestSync();

    final local = await row('ref-x');
    expect(local.syncState, 'SYNCED');
    expect(local.errorMessage, isNull);
    expect((await queue()).single.syncStatus, 'SYNC_FAILED');
  });

  test(
    "partner's correction first: own refused correction stays visible",
    () async {
      // s0 is confirmed; this user corrects it offline.
      await db
          .into(db.localTransactions)
          .insert(
            LocalTransactionsCompanion.insert(
              localId: 's0',
              serverId: const Value('s0'),
              ownerUserId: me,
              kind: 'EXPENSE',
              status: 'POSTED',
              scope: 'HOUSEHOLD',
              privacy: 'HOUSEHOLD_VISIBLE',
              isOwner: true,
              transactionDate: DateTime(2026, 12, 1),
              amount: '50.00',
              direction: const Value('DEBIT'),
              syncState: 'SYNCED',
              updatedAt: DateTime.utc(2026, 12, 1),
            ),
          );
      await writer.recordEdit(
        serverTransactionId: 's0',
        amount: '45',
        transactionDate: DateTime(2026, 12, 1),
        walletId: 'w1',
        categoryId: 'c1',
        description: '',
        reason: 'salah ketik',
      );
      // The partner's correction arrived first: the server refuses ours.
      transport.failNextPush = Exception('VALIDATION_ERROR');
      final partner = serverRow('s-new', 'partner-ref');
      (partner['row'] as Map)
        ..['correctionOfId'] = 's0'
        ..['ownerId'] = 'u2'
        ..['isOwner'] = false
        ..['clientReferenceId'] = null;
      transport.pages = [
        page(transactions: [partner]),
      ];

      await engine.requestSync();

      final marker = await row('ref-1');
      expect(marker.serverId, isNull);
      expect(marker.syncState, 'FAILED');
      final theirs = await (db.select(
        db.localTransactions,
      )..where((r) => r.serverId.equals('s-new'))).getSingle();
      expect(theirs.syncState, 'SYNCED');
      expect((await engine.currentStatus()).failedCount, 1);

      await writer.discard('ref-1');
      expect(await queue(), isEmpty);
      expect((await engine.currentStatus()).failedCount, 0);
    },
  );

  test('504 after commit then retry posts once', () async {
    final reference = await record();
    transport.failAfterCommit = const PostgrestException(
      message: 'Gateway Timeout',
      code: '504',
    );

    await engine.requestSync();

    expect(engine.phase, SyncPhase.error);
    expect(transport.functions, ['post_transaction']);
    expect((await row(reference)).syncState, 'PENDING');
    expect((await queue()).single.syncStatus, 'PENDING_SYNC');
    expect((await engine.currentStatus()).failedCount, 0);

    transport.pages = [
      page(transactions: [serverRow('s1', reference)]),
    ];
    await engine.requestSync();

    expect(transport.posts, 1);
    expect(transport.committed, {reference: 's1'});
    expect(await queue(), isEmpty);
    expect(await db.select(db.localTransactions).get(), hasLength(1));
    expect((await row(reference)).syncState, 'SYNCED');
  });

  for (final (name, failure) in <(String, Object)>[
    ('502', const PostgrestException(message: 'Bad Gateway', code: '502')),
    (
      '503',
      const PostgrestException(message: 'Service Unavailable', code: '503'),
    ),
    (
      'schema cache',
      const PostgrestException(
        message:
            'Could not find the function public.post_transaction(payload) '
            'in the schema cache',
        code: 'PGRST202',
      ),
    ),
    (
      'rate limit',
      const PostgrestException(message: 'Too Many Requests', code: '429'),
    ),
    ('timeout', TimeoutException('rpc', const Duration(seconds: 30))),
    ('unknown', Exception('boom')),
  ]) {
    test('$name keeps the queue pending and stops the round', () async {
      final first = await record();
      final second = await record();
      transport.failNextPush = failure;

      await engine.requestSync();

      expect(transport.functions, ['post_transaction']);
      for (final reference in [first, second]) {
        expect((await row(reference)).syncState, 'PENDING');
      }
      expect(
        (await queue()).map((m) => m.syncStatus),
        everyElement('PENDING_SYNC'),
      );
      final status = await engine.currentStatus();
      expect(status.phase, anyOf(SyncPhase.error, SyncPhase.offline));
      expect(status.pendingCount, 2);
      expect(status.failedCount, 0);
    });
  }

  for (final code in [
    'FORBIDDEN',
    'NOT_FOUND',
    'WALLET_INACTIVE',
    'TRANSFER_SAME_WALLET',
    'CREDIT_OVERPAYMENT',
    'CREDIT_ACCOUNT_REQUIRED',
    'IDEMPOTENCY_CONFLICT',
    'PERIOD_LOCKED',
    'FEATURE_REMOVED',
  ]) {
    test('$code is a refusal', () async {
      final reference = await record();
      transport.failNextPush = PostgrestException(message: code, code: 'P0001');

      await engine.requestSync();

      expect((await row(reference)).syncState, 'FAILED');
      final mutation = (await queue()).single;
      expect(mutation.syncStatus, 'SYNC_FAILED');
      expect(mutation.lastError, code);
      expect(engine.phase, SyncPhase.idle);
    });
  }

  test(
    'failure recorded as SERVER_ERROR is resent with its reference',
    () async {
      // Refused by an older build for a reason that was not a business code:
      // the server may have it, so the same reference is sent again.
      final reference = await record();
      await (db.update(
        db.pendingMutations,
      )..where((m) => m.clientReferenceId.equals(reference))).write(
        const PendingMutationsCompanion(
          syncStatus: Value('SYNC_FAILED'),
          lastError: Value('SERVER_ERROR'),
        ),
      );
      await (db.update(
        db.localTransactions,
      )..where((r) => r.localId.equals(reference))).write(
        const LocalTransactionsCompanion(
          syncState: Value('FAILED'),
          errorMessage: Value('Gagal disimpan server'),
        ),
      );
      expect((await engine.currentStatus()).failedCount, 0);

      await engine.requestSync();

      expect(transport.committed.keys, [reference]);
      final local = await row(reference);
      expect(local.serverId, 's1');
      expect(local.syncState, 'PENDING');
      expect(local.errorMessage, isNull);
      expect(await queue(), isEmpty);
    },
  );

  test('user messages', () {
    expect(
      userMessageFor(Exception('FORBIDDEN: wallet')),
      'Tidak punya akses ke dompet atau kategori ini',
    );
    expect(
      userMessageFor(Exception('NOT_FOUND: wallet')),
      'Dompet atau kategori sudah tidak ada',
    );
    expect(
      userMessageFor(Exception('WALLET_INACTIVE')),
      'Dompet sudah dinonaktifkan',
    );
    expect(userMessageFor(Exception('boom')), 'Gagal disimpan server');
    expect(isNetworkError(const SocketException('x')), isTrue);
    expect(isNetworkError(Exception('VALIDATION_ERROR')), isFalse);
  });

  test('credit purchase result adopts aggregateId as server id', () async {
    final reference = await writer.recordCreditPurchase(
      account: const CreditAccountOption(
        id: 'a1',
        walletId: 'cw1',
        accountType: 'CREDIT_CARD',
        scope: 'HOUSEHOLD',
        accountName: 'Kartu BNI',
        remainingLimit: '0',
        outstanding: '0',
        statementDay: 25,
        dueDay: 10,
      ),
      categoryId: 'c1',
      principal: '185000',
      financingCost: '0',
      tenor: 1,
      description: 'Belanja',
      scope: 'HOUSEHOLD',
      transactionDate: DateTime(2026, 12, 1),
    );
    transport.creditResult = {'id': 'p1', 'aggregateId': 'a1'};

    await engine.requestSync();
    expect((await row(reference)).serverId, 'a1');

    transport.pages = [
      page(transactions: [serverRow('a1', reference)], snapshot: true),
    ];
    await engine.requestSync();
    expect(await db.select(db.localTransactions).get(), hasLength(1));
  });

  test('crash after server commit resends same reference once', () async {
    final reference = await record();
    transport.loseNextAnswer = true;

    await engine.requestSync();
    expect(engine.phase, SyncPhase.offline);
    expect((await queue()).single.clientReferenceId, reference);

    transport.pages = [
      page(transactions: [serverRow('s1', reference)], nextCursor: 2),
    ];
    await engine.requestSync();

    final pushes = [
      for (final call in transport.calls)
        if (call.$1 == 'post_transaction')
          (call.$2['payload'] as Map)['clientReferenceId'],
    ];
    expect(pushes, [reference, reference]);
    expect(transport.committed, {reference: 's1'});
    expect(await db.select(db.localTransactions).get(), hasLength(1));
    expect((await row(reference)).syncState, 'SYNCED');
    expect(await queue(), isEmpty);
  });

  test('concurrent requests coalesce into one follow-up', () async {
    transport.pullGate = Completer<void>();
    final first = engine.requestSync();
    await Future<void>.delayed(Duration.zero);
    expect(engine.phase, SyncPhase.syncing);
    final others = [
      engine.requestSync(),
      engine.requestSync(),
      engine.requestSync(),
    ];
    transport.pullGate!.complete();
    await Future.wait([first, ...others]);

    expect(transport.functions, ['sync_pull', 'sync_pull']);
    expect(engine.phase, SyncPhase.idle);

    await engine.requestSync();
    expect(transport.functions, hasLength(3));
  });

  test("other owner's queue never pushed", () async {
    await legacy('foreign', owner: 'u2');

    await engine.requestSync();

    expect(transport.functions, ['sync_pull']);
    expect((await queue()).single.syncStatus, 'PENDING_SYNC');
    expect((await engine.currentStatus()).pendingCount, 0);
  });

  Future<void> storeCursor(int cursor) => db
      .into(db.syncCursors)
      .insertOnConflictUpdate(
        SyncCursorsCompanion.insert(
          householdId: household,
          cursor: Value(BigInt.from(cursor)),
        ),
      );

  test('snapshot pages loop with snapshot_after and a fixed cursor', () async {
    transport.pages = [
      page(nextCursor: 7, hasMore: true, snapshot: true)
        ..['snapshotAfter'] = 'id-2',
      page(nextCursor: 7, hasMore: true, snapshot: true)
        ..['snapshotAfter'] = 'id-4',
      page(nextCursor: 7, snapshot: true)..['snapshotAfter'] = 'id-5',
    ];

    await engine.requestSync();

    expect(
      [
        for (final call in transport.calls)
          [
            call.$2['cursor_value'],
            call.$2['snapshot_after'],
            call.$2['snapshot_cursor'],
          ],
      ],
      [
        [0, null, null],
        [0, 'id-2', 7],
        [0, 'id-4', 7],
      ],
    );
    expect((await db.select(db.syncCursors).getSingle()).cursor.toInt(), 7);
  });

  test('unconfirmed accepted row triggers a snapshot at most hourly', () async {
    var now = DateTime.utc(2026, 12, 1, 8);
    final clocked = SyncEngine(
      db: db,
      transport: transport,
      scope: () async => const SyncScope(userId: me, householdId: household),
      clock: () => now,
    );
    addTearDown(clocked.dispose);
    await storeCursor(5);
    await record();
    List<int> pulls() => [
      for (final call in transport.calls)
        if (call.$1 == 'sync_pull') call.$2['cursor_value'] as int,
    ];

    // Accepted, but no pull brings the row back (a skipped change).
    await clocked.requestSync();
    expect(pulls(), [5]);
    now = now.add(const Duration(minutes: 9));
    await clocked.requestSync();
    expect(pulls(), [5, 1]);

    now = now.add(const Duration(minutes: 2));
    await clocked.requestSync();
    expect(pulls(), [5, 1, 1, 0], reason: 'pending over 10 minutes');

    now = now.add(const Duration(minutes: 30));
    await clocked.requestSync();
    expect(pulls(), [5, 1, 1, 0, 1], reason: 'once per hour');

    now = now.add(const Duration(minutes: 31));
    await clocked.requestSync();
    expect(pulls(), [5, 1, 1, 0, 1, 1, 0]);
  });

  test('pull loops until hasMore false', () async {
    await storeCursor(1);
    transport.pages = [page(nextCursor: 5, hasMore: true), page(nextCursor: 9)];

    await engine.requestSync();

    expect(
      [for (final call in transport.calls) call.$2['cursor_value']],
      [1, 5],
    );
    final cursor = await db.select(db.syncCursors).getSingle();
    expect(cursor.cursor.toInt(), 9);

    await engine.requestSync();
    expect(transport.calls.last.$2['cursor_value'], 9);
  });

  test('legacy queue item without localTransactionId is pushed', () async {
    await legacy('old-1');
    await legacy(
      'old-2',
      status: 'SYNC_FAILED',
      lastError: 'NETWORK_OR_SERVER_ERROR',
    );
    await legacy('old-3', status: 'SYNC_FAILED', lastError: 'FORBIDDEN');
    transport.failNextPush = Exception('VALIDATION_ERROR');

    await engine.requestSync();

    expect(transport.functions, [
      'post_transaction',
      'post_transaction',
      'sync_pull',
    ]);
    final remaining = await queue();
    expect(
      {for (final m in remaining) m.clientReferenceId: m.syncStatus},
      {'old-1': 'SYNC_FAILED', 'old-3': 'SYNC_FAILED'},
    );
    expect(await db.select(db.localTransactions).get(), isEmpty);
  });

  test('status stream follows queue and phase', () async {
    final seen = <SyncStatus>[];
    final subscription = engine
        .status(userId: me, householdId: household)
        .listen(seen.add);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await record();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await engine.requestSync();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await subscription.cancel();

    expect(seen.first.pendingCount, 0);
    expect(seen.any((status) => status.pendingCount == 1), isTrue);
    expect(seen.any((status) => status.phase == SyncPhase.syncing), isTrue);
    expect(seen.last.phase, SyncPhase.idle);
    expect(seen.last.pendingCount, 0);
    expect(seen.last.lastSuccessAt, isNotNull);
  });

  test('no scope (signed out) does nothing', () async {
    final idle = SyncEngine(
      db: db,
      transport: transport,
      scope: () async => null,
    );
    addTearDown(idle.dispose);
    await idle.requestSync();
    expect(transport.calls, isEmpty);
  });
}
