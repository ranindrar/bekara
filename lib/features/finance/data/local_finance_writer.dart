import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/sync/sync_engine.dart' show isRefusedMutation;
import '../../credit/domain/credit_account_option.dart';
import '../domain/finance_validation.dart';
import '../domain/privacy_rules.dart';

/// Optimistic writes: every change is stored on this phone first, as a
/// `PENDING` row in [LocalTransactions] plus the RPC call in
/// [PendingMutations], in one Drift transaction. The sync engine sends the
/// queue later; the RPC payloads are exactly what the server already accepts
/// (`post_transaction`, `post_transfer`, `correct_transaction`,
/// `reverse_transaction`), and their client reference makes resending safe.
///
/// Local markers follow the folding contract (see `transaction_folding.dart`):
/// - a correction is a new row (`correctionOfId` = original server id) with
///   the new values; the original row is left as it is;
/// - a cancellation (correction to 0, or reversal) is a `REVERSAL` row with
///   `reversalOfId` = original server id.
class LocalFinanceWriter {
  LocalFinanceWriter(
    this.db, {
    required this.currentUserId,
    String Function()? newReference,
    DateTime Function()? clock,
  }) : _newReference = newReference ?? _uuid.v4,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final AppDatabase db;
  final String? Function() currentUserId;
  final String Function() _newReference;
  final DateTime Function() _clock;

  /// Shown when a correction targets a row the server has not confirmed.
  static const waitForSync = 'Tunggu sampai transaksi terkirim';

  /// Shown when Ubah is used on a change that was not refused for good: the
  /// server may already have it, so it is resent with its own reference.
  static const retrying = 'Transaksi ini sedang dikirim ulang, tunggu sebentar';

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
    final normalized = FinanceValidation.normalizeAmount(amount);
    final privacy = scope == 'HOUSEHOLD'
        ? 'HOUSEHOLD_VISIBLE'
        : privacyForScope(scope);
    final text = description.trim();
    return db.transaction(() async {
      final owner = _owner();
      final reference = _newReference();
      final payload = {
        'clientReferenceId': reference,
        'walletId': walletId,
        'categoryId': categoryId,
        'kind': kind,
        'amount': normalized,
        'description': text,
        'transactionDate': _day(transactionDate),
        'scope': scope,
        'privacyMode': privacy,
      };
      await db
          .into(db.localTransactions)
          .insert(
            _pendingRow(
              reference,
              owner: owner,
              kind: kind,
              scope: scope,
              privacy: privacy,
              transactionDate: transactionDate,
              amount: normalized,
              direction: kind == 'INCOME' ? 'CREDIT' : 'DEBIT',
              description: text,
              walletId: walletId,
              walletName: await _walletName(walletId),
              categoryId: categoryId,
              categoryName: await _categoryName(categoryId),
            ),
          );
      await _enqueue(reference, owner, 'post_transaction', {
        'payload': payload,
      });
      return reference;
    });
  }

  /// Queues `post_credit_purchase` for a credit or paylater account. The
  /// local row sits on the account's own wallet until the server answers.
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
    // The account decides the scope when it forces one (PayLater, family card).
    scope = account.lockedScope ?? scope;
    final normalized = FinanceValidation.normalizeAmount(principal);
    final cost = FinanceValidation.normalizeAmount(
      financingCost,
      allowZero: true,
    );
    final privacy = scope == 'HOUSEHOLD'
        ? 'HOUSEHOLD_VISIBLE'
        : privacyForScope(scope);
    final text = description.trim();
    return db.transaction(() async {
      final owner = _owner();
      final reference = _newReference();
      await db
          .into(db.localTransactions)
          .insert(
            _pendingRow(
              reference,
              owner: owner,
              kind: 'EXPENSE',
              scope: scope,
              privacy: privacy,
              transactionDate: transactionDate,
              amount: normalized,
              direction: 'DEBIT',
              description: text,
              walletId: account.walletId,
              walletName: account.accountName,
              categoryId: categoryId,
              categoryName: await _categoryName(categoryId),
            ),
          );
      await _enqueue(reference, owner, 'post_credit_purchase', {
        'payload': {
          'clientReferenceId': reference,
          'accountId': account.id,
          'categoryId': categoryId,
          'principal': normalized,
          'financingCost': cost,
          'tenor': tenor,
          'description': text,
          'scope': scope,
          'privacyMode': privacy,
          'transactionDate': _day(transactionDate),
        },
      });
      return reference;
    });
  }

  Future<String> recordTransfer({
    required String sourceWalletId,
    required String destinationWalletId,
    required String amount,
    required String description,
    required DateTime transactionDate,
  }) async {
    final normalized = FinanceValidation.normalizeAmount(amount);
    final text = description.trim();
    return db.transaction(() async {
      final owner = _owner();
      final reference = _newReference();
      await db
          .into(db.localTransactions)
          .insert(
            _pendingRow(
              reference,
              owner: owner,
              kind: 'TRANSFER',
              scope: 'HOUSEHOLD',
              privacy: 'HOUSEHOLD_VISIBLE',
              transactionDate: transactionDate,
              amount: normalized,
              direction: 'DEBIT',
              description: text,
              walletId: sourceWalletId,
              walletName: await _walletName(sourceWalletId),
              counterpartWalletId: destinationWalletId,
              counterpartWalletName: await _walletName(destinationWalletId),
            ),
          );
      await _enqueue(reference, owner, 'post_transfer', {
        'payload': {
          'clientReferenceId': reference,
          'sourceWalletId': sourceWalletId,
          'destinationWalletId': destinationWalletId,
          'amount': normalized,
          'description': text,
          'transactionDate': _day(transactionDate),
        },
      });
      return reference;
    });
  }

  /// Queues `correct_transaction` as an edit of a row the server already has:
  /// new amount, date, wallet, category and description. The original stays
  /// as it is until the server answers; the replacement row shows the new
  /// values meanwhile. [reason] is optional (at least 3 characters when
  /// given).
  Future<void> recordEdit({
    required String serverTransactionId,
    required String amount,
    required DateTime transactionDate,
    required String walletId,
    required String categoryId,
    required String description,
    String reason = '',
  }) async {
    final normalized = FinanceValidation.normalizeAmount(amount);
    FinanceValidation.ensureNotFarFuture(transactionDate, _clock());
    final why = _optionalReason(reason);
    final text = description.trim();
    return db.transaction(() async {
      final owner = _owner();
      final original = await _editableOriginal(serverTransactionId);
      final reference = _newReference();
      final day = DateTime(
        transactionDate.year,
        transactionDate.month,
        transactionDate.day,
      );
      await db
          .into(db.localTransactions)
          .insert(
            original
                .copyWith(
                  localId: reference,
                  serverId: const Value(null),
                  clientReferenceId: Value(reference),
                  ownerUserId: owner,
                  transactionDate: day,
                  amount: normalized,
                  description: Value(
                    text.isEmpty ? original.description : text,
                  ),
                  walletId: Value(walletId),
                  walletName: Value(
                    walletId == original.walletId
                        ? original.walletName
                        : await _walletName(walletId) ?? original.walletName,
                  ),
                  categoryId: Value(categoryId),
                  categoryName: Value(
                    categoryId == original.categoryId
                        ? original.categoryName
                        : await _categoryName(categoryId) ??
                              original.categoryName,
                  ),
                  reversalOfId: const Value(null),
                  correctionOfId: Value(serverTransactionId),
                  syncState: 'PENDING',
                  errorMessage: const Value(null),
                  serverVersion: 0,
                  updatedAt: _clock().toUtc(),
                )
                .toCompanion(true),
          );
      await _enqueue(reference, owner, 'correct_transaction', {
        'payload': {
          'transactionId': serverTransactionId,
          'correctedAmount': normalized,
          'reason': why,
          'description': text,
          'transactionDate': _day(day),
          'correctionDate': _day(day),
          'clientReferenceId': reference,
          'walletId': walletId,
          'categoryId': categoryId,
        },
      });
    });
  }

  /// Queues `correct_transaction` with amount 0: the server reverses the
  /// transaction on its own date, without a replacement.
  Future<void> recordDelete({
    required String serverTransactionId,
    String reason = '',
  }) async {
    final why = _optionalReason(reason);
    return db.transaction(() async {
      final owner = _owner();
      final original = await _editableOriginal(serverTransactionId);
      final reference = _newReference();
      await db
          .into(db.localTransactions)
          .insert(
            _reversalMarker(
              reference,
              owner,
              original,
              why,
              date: original.transactionDate,
            ),
          );
      await _enqueue(reference, owner, 'correct_transaction', {
        'payload': {
          'transactionId': serverTransactionId,
          'correctedAmount': '0',
          'reason': why,
          'description': '',
          'transactionDate': _day(original.transactionDate),
          'correctionDate': _day(original.transactionDate),
          'clientReferenceId': reference,
          'walletId': '',
          'categoryId': '',
        },
      });
    });
  }

  String _optionalReason(String reason) {
    final text = reason.trim();
    if (text.isEmpty) return '';
    return FinanceValidation.requiredText(text, 'Alasan', minLength: 3);
  }

  /// A confirmed Pemasukan/Pengeluaran this user may change: their own, or
  /// any household one.
  Future<LocalTransaction> _editableOriginal(String id) async {
    final original = await _confirmedOriginal(id);
    if (!original.isOwner && original.scope != 'HOUSEHOLD') {
      throw StateError('Transaksi ini tidak bisa diubah');
    }
    if (!const {'INCOME', 'EXPENSE'}.contains(original.kind)) {
      throw StateError('Transaksi ini tidak bisa diubah');
    }
    return original;
  }

  /// Queues `reverse_transaction` (cancellation without replacement).
  Future<void> recordReversal({
    required String serverTransactionId,
    required String reason,
  }) async {
    final why = FinanceValidation.requiredText(reason, 'Alasan', minLength: 3);
    return db.transaction(() async {
      final owner = _owner();
      final original = await _confirmedOriginal(serverTransactionId);
      if (!original.isOwner) {
        throw StateError('Hanya pemilik yang bisa membatalkan transaksi ini');
      }
      final reference = _newReference();
      await db
          .into(db.localTransactions)
          .insert(_reversalMarker(reference, owner, original, why));
      await _enqueue(reference, owner, 'reverse_transaction', {
        'transaction_id': serverTransactionId,
        'transaction_date': _day(_clock()),
        'reason': why,
        'client_reference_id': reference,
      });
    });
  }

  /// Drops a change that was not accepted by the server yet: its local row
  /// and its queued call.
  Future<void> discard(String clientReferenceId) => db.transaction(() async {
    await (db.delete(
      db.pendingMutations,
    )..where((row) => row.clientReferenceId.equals(clientReferenceId))).go();
    await (db.delete(
      db.localTransactions,
    )..where((row) => row.localId.equals(clientReferenceId))).go();
  });

  /// Replaces a transaction the server refused for good (a business code)
  /// with corrected values. A new reference is used: the server may have kept
  /// the old one with a failed payload. Other failures may have been
  /// committed, so they are not replaced ([retrying]): the engine resends the
  /// old reference first.
  Future<String> resubmit(
    String clientReferenceId, {
    required String walletId,
    required String categoryId,
    required String kind,
    required String amount,
    required String description,
    required String scope,
    required String privacyMode,
    required DateTime transactionDate,
  }) => db.transaction(() async {
    await _ensureRefused(clientReferenceId);
    await discard(clientReferenceId);
    return recordTransaction(
      walletId: walletId,
      categoryId: categoryId,
      kind: kind,
      amount: amount,
      description: description,
      scope: scope,
      privacyMode: privacyMode,
      transactionDate: transactionDate,
    );
  });

  /// Like [resubmit], for a failed transfer.
  Future<String> resubmitTransfer(
    String clientReferenceId, {
    required String sourceWalletId,
    required String destinationWalletId,
    required String amount,
    required String description,
    required DateTime transactionDate,
  }) => db.transaction(() async {
    await _ensureRefused(clientReferenceId);
    await discard(clientReferenceId);
    return recordTransfer(
      sourceWalletId: sourceWalletId,
      destinationWalletId: destinationWalletId,
      amount: amount,
      description: description,
      transactionDate: transactionDate,
    );
  });

  Future<void> _ensureRefused(String clientReferenceId) async {
    final mutation =
        await (db.select(db.pendingMutations)
              ..where((row) => row.clientReferenceId.equals(clientReferenceId)))
            .getSingleOrNull();
    if (mutation != null &&
        !isRefusedMutation(mutation.syncStatus, mutation.lastError)) {
      throw StateError(retrying);
    }
  }

  String _owner() {
    final owner = currentUserId();
    if (owner == null || owner.isEmpty) throw StateError('UNAUTHENTICATED');
    return owner;
  }

  /// The original of a correction or cancellation: confirmed by the server,
  /// still counted, and without another change waiting to be sent.
  Future<LocalTransaction> _confirmedOriginal(String id) async {
    final original =
        await (db.select(
              db.localTransactions,
            )..where((row) => row.serverId.equals(id) | row.localId.equals(id)))
            .getSingleOrNull();
    if (original == null) throw StateError('Transaksi tidak ditemukan');
    if (original.serverId == null || original.syncState != 'SYNCED') {
      throw StateError(waitForSync);
    }
    if (original.status != 'POSTED' || original.kind == 'REVERSAL') {
      throw StateError('Transaksi ini sudah dibatalkan');
    }
    final waiting =
        await (db.select(db.localTransactions)..where(
              (row) =>
                  row.syncState.isNotValue('SYNCED') &
                  (row.correctionOfId.equals(id) |
                      (row.kind.equals('REVERSAL') &
                          row.reversalOfId.equals(id))),
            ))
            .get();
    if (waiting.any((row) => row.syncState == 'FAILED')) {
      throw StateError('Buang dulu perubahan yang gagal terkirim');
    }
    if (waiting.isNotEmpty) {
      throw StateError('Tunggu sampai koreksi sebelumnya terkirim');
    }
    return original;
  }

  LocalTransactionsCompanion _reversalMarker(
    String reference,
    String owner,
    LocalTransaction original,
    String reason, {
    DateTime? date,
  }) => _pendingRow(
    reference,
    owner: owner,
    kind: 'REVERSAL',
    scope: original.scope,
    privacy: original.privacy,
    transactionDate: date ?? _clock(),
    amount: original.amount,
    direction: switch (original.direction) {
      'CREDIT' => 'DEBIT',
      'DEBIT' => 'CREDIT',
      _ => null,
    },
    description: reason,
    walletId: original.walletId,
    walletName: original.walletName,
    categoryId: original.categoryId,
    categoryName: original.categoryName,
    reversalOfId: original.serverId,
  );

  LocalTransactionsCompanion _pendingRow(
    String reference, {
    required String owner,
    required String kind,
    required String scope,
    required String privacy,
    required DateTime transactionDate,
    required String amount,
    required String? direction,
    required String description,
    String? walletId,
    String? walletName,
    String? counterpartWalletId,
    String? counterpartWalletName,
    String? categoryId,
    String? categoryName,
    String? reversalOfId,
  }) => LocalTransactionsCompanion.insert(
    localId: reference,
    clientReferenceId: Value(reference),
    ownerUserId: owner,
    kind: kind,
    status: 'POSTED',
    scope: scope,
    privacy: privacy,
    isOwner: true,
    transactionDate: DateTime(
      transactionDate.year,
      transactionDate.month,
      transactionDate.day,
    ),
    amount: amount,
    direction: Value(direction),
    description: Value(description.isEmpty ? null : description),
    walletId: Value(walletId),
    walletName: Value(walletName),
    counterpartWalletId: Value(counterpartWalletId),
    counterpartWalletName: Value(counterpartWalletName),
    categoryId: Value(categoryId),
    categoryName: Value(categoryName),
    reversalOfId: Value(reversalOfId),
    syncState: 'PENDING',
    updatedAt: _clock().toUtc(),
  );

  Future<void> _enqueue(
    String reference,
    String owner,
    String operation,
    Map<String, dynamic> params,
  ) => db
      .into(db.pendingMutations)
      .insert(
        PendingMutationsCompanion.insert(
          clientReferenceId: reference,
          operation: operation,
          payloadJson: jsonEncode({'params': params}),
          syncStatus: const Value('PENDING_SYNC'),
          ownerUserId: Value(owner),
          localTransactionId: Value(reference),
          createdAt: Value(_clock().toUtc()),
          updatedAt: Value(_clock().toUtc()),
        ),
      );

  Future<String?> _walletName(String id) async => _name(
    await (db.select(db.localWallets)..where((row) => row.id.equals(id)))
        .getSingleOrNull()
        .then((row) => row?.payloadJson),
  );

  Future<String?> _categoryName(String id) async => _name(
    await (db.select(db.localCategories)..where((row) => row.id.equals(id)))
        .getSingleOrNull()
        .then((row) => row?.payloadJson),
  );

  static String? _name(String? payloadJson) {
    if (payloadJson == null) return null;
    final value = (jsonDecode(payloadJson) as Map)['name'];
    return value is String ? value : null;
  }

  static String _day(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
