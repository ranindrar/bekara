import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:flutter_test/flutter_test.dart';

LocalTransaction tx(
  String id, {
  String kind = 'EXPENSE',
  String status = 'POSTED',
  String amount = '100.00',
  String? direction,
  String syncState = 'SYNCED',
  bool fromServer = true,
  String? walletId = 'w1',
  String? counterpartWalletId,
  String? reversalOfId,
  String? correctionOfId,
  DateTime? date,
  DateTime? updatedAt,
}) => LocalTransaction(
  localId: id,
  serverId: fromServer ? id : null,
  clientReferenceId: fromServer ? null : id,
  ownerUserId: 'u1',
  kind: kind,
  status: status,
  scope: 'HOUSEHOLD',
  privacy: 'HOUSEHOLD_VISIBLE',
  isOwner: true,
  transactionDate: date ?? DateTime(2026, 12, 1),
  amount: amount,
  direction:
      direction ??
      (kind == 'INCOME' ? 'CREDIT' : (kind == 'REVERSAL' ? 'CREDIT' : 'DEBIT')),
  walletId: walletId,
  counterpartWalletId: counterpartWalletId,
  reversalOfId: reversalOfId,
  correctionOfId: correctionOfId,
  syncState: syncState,
  serverVersion: fromServer ? 1 : 0,
  updatedAt: updatedAt ?? DateTime.utc(2026, 12, 1),
);

List<String> ids(List<DisplayTransaction> rows) =>
    rows.map((row) => row.row.localId).toList();

void main() {
  group('foldForDisplay', () {
    test('reversal rows never shown', () {
      final rows = foldForDisplay([
        tx('a'),
        tx('r', kind: 'REVERSAL', reversalOfId: 'x'),
      ]);
      expect(ids(rows), ['a']);
      expect(rows.single.state, DisplayState.normal);
      expect(rows.single.history, isEmpty);
    });

    test('corrected original hidden, replacement marked corrected', () {
      final rows = foldForDisplay([
        tx('a', status: 'REVERSED'),
        tx('ra', kind: 'REVERSAL', reversalOfId: 'a'),
        tx('b', amount: '90.00', correctionOfId: 'a'),
      ]);
      expect(ids(rows), ['b']);
      expect(rows.single.state, DisplayState.corrected);
      expect(rows.single.history.map((row) => row.localId), ['a']);
      expect(rows.single.reversals['a']?.localId, 'ra');
    });

    test('chain of corrections shows only the latest', () {
      final rows = foldForDisplay([
        tx('a', status: 'REVERSED', amount: '100.00'),
        tx('ra', kind: 'REVERSAL', reversalOfId: 'a'),
        tx('b', status: 'REVERSED', amount: '90.00', correctionOfId: 'a'),
        tx('rb', kind: 'REVERSAL', reversalOfId: 'b'),
        tx('c', amount: '80.00', correctionOfId: 'b'),
      ]);
      expect(ids(rows), ['c']);
      expect(rows.single.state, DisplayState.corrected);
      expect(rows.single.history.map((row) => row.localId), ['b', 'a']);
      expect(displayTotal(rows, kind: 'EXPENSE'), BigInt.from(80));
    });

    test('pure cancellation shown as cancelled', () {
      final rows = foldForDisplay([
        tx('a', status: 'REVERSED'),
        tx('ra', kind: 'REVERSAL', reversalOfId: 'a'),
        tx('b', amount: '40.00'),
      ]);
      expect(ids(rows), ['b', 'a']);
      expect(rows.last.state, DisplayState.cancelled);
      expect(rows.last.reversals['a']?.localId, 'ra');
      expect(displayTotal(rows, kind: 'EXPENSE'), BigInt.from(40));
    });

    test('pending cancellation shows the original as cancelled', () {
      final rows = foldForDisplay([
        tx('a'),
        tx(
          'local-r',
          kind: 'REVERSAL',
          reversalOfId: 'a',
          syncState: 'PENDING',
          fromServer: false,
        ),
      ]);
      expect(ids(rows), ['a']);
      expect(rows.single.state, DisplayState.cancelled);
    });

    test('pending correction', () {
      final rows = foldForDisplay([
        tx('a', amount: '100.00'),
        tx(
          'local-b',
          amount: '75.00',
          correctionOfId: 'a',
          syncState: 'PENDING',
          fromServer: false,
        ),
      ]);
      expect(ids(rows), ['local-b']);
      expect(rows.single.row.amount, '75.00');
      expect(rows.single.row.syncState, 'PENDING');
      expect(rows.single.state, DisplayState.corrected);
      expect(rows.single.history.map((row) => row.localId), ['a']);
    });

    test(
      'refused cancellation: original stays counted, failure shown on it',
      () {
        final rows = foldForDisplay([
          tx('a', amount: '100.00'),
          tx(
            'local-r',
            kind: 'REVERSAL',
            reversalOfId: 'a',
            syncState: 'FAILED',
            fromServer: false,
          ),
        ]);
        expect(ids(rows), ['a']);
        expect(rows.single.state, DisplayState.normal);
        expect(rows.single.counted, isTrue);
        expect(rows.single.reversals, isEmpty);
        expect(rows.single.failedChange?.localId, 'local-r');
        expect(displayTotal(rows, kind: 'EXPENSE'), BigInt.from(100));
      },
    );

    test('refused correction: original shown, failure attached', () {
      final rows = foldForDisplay([
        tx('a', amount: '100.00'),
        tx(
          'local-b',
          amount: '75.00',
          correctionOfId: 'a',
          syncState: 'FAILED',
          fromServer: false,
        ),
      ]);
      expect(ids(rows), ['a']);
      expect(rows.single.state, DisplayState.normal);
      expect(rows.single.row.amount, '100.00');
      expect(rows.single.failedChange?.localId, 'local-b');
    });

    test("refused correction after the partner's: attached to their chain", () {
      final rows = foldForDisplay([
        tx('a', status: 'REVERSED'),
        tx('ra', kind: 'REVERSAL', reversalOfId: 'a'),
        tx('b', amount: '30.00', correctionOfId: 'a'),
        tx(
          'local-b',
          amount: '75.00',
          correctionOfId: 'a',
          syncState: 'FAILED',
          fromServer: false,
        ),
      ]);
      expect(ids(rows), ['b']);
      expect(rows.single.state, DisplayState.corrected);
      expect(rows.single.row.amount, '30.00');
      expect(rows.single.failedChange?.localId, 'local-b');
    });

    test('refused change whose original is not on this phone is hidden', () {
      final failed = tx(
        'local-r',
        kind: 'REVERSAL',
        reversalOfId: 'gone',
        syncState: 'FAILED',
        fromServer: false,
      );
      expect(foldForDisplay([failed]), isEmpty);
      expect(
        foldForDisplay([failed, tx('gone')]).single.failedChange?.localId,
        'local-r',
      );
    });

    test('edited row is placed on its new date', () {
      final rows = foldForDisplay([
        tx('a', date: DateTime(2026, 11, 30)),
        tx('b', date: DateTime(2026, 12, 1)),
        tx(
          'e',
          fromServer: false,
          syncState: 'PENDING',
          correctionOfId: 'a',
          date: DateTime(2026, 12, 2),
        ),
      ]);
      expect(ids(rows), ['e', 'b']);
      expect(rows.first.state, DisplayState.corrected);
      expect(rows.first.row.transactionDate, DateTime(2026, 12, 2));
    });

    test('sorted by date then updatedAt, newest first', () {
      final rows = foldForDisplay([
        tx('old', date: DateTime(2026, 11, 1)),
        tx('new-early', updatedAt: DateTime.utc(2026, 12, 1, 1)),
        tx('new-late', updatedAt: DateTime.utc(2026, 12, 1, 2)),
      ]);
      expect(ids(rows), ['new-late', 'new-early', 'old']);
    });
  });

  group('pendingBalanceDelta', () {
    test('pendingBalanceDelta for income, expense, transfer', () {
      final delta = pendingBalanceDelta([
        tx(
          'i',
          kind: 'INCOME',
          amount: '500.00',
          syncState: 'PENDING',
          fromServer: false,
        ),
        tx('e', amount: '185000.40', syncState: 'PENDING', fromServer: false),
        tx(
          't',
          kind: 'TRANSFER',
          amount: '50.00',
          walletId: 'w1',
          counterpartWalletId: 'w2',
          syncState: 'PENDING',
          fromServer: false,
        ),
      ]);
      expect(delta, {
        'w1': BigInt.from(500 - 185000 - 50),
        'w2': BigInt.from(50),
      });
    });

    test('synced rows add no delta', () {
      expect(pendingBalanceDelta([tx('a'), tx('b', kind: 'INCOME')]), isEmpty);
    });

    test('failed rows add no delta', () {
      expect(
        pendingBalanceDelta([tx('a', syncState: 'FAILED', fromServer: false)]),
        isEmpty,
      );
    });

    test('pending correction counts only the difference', () {
      final delta = pendingBalanceDelta([
        tx('a', amount: '100.00'),
        tx(
          'local-b',
          amount: '75.00',
          correctionOfId: 'a',
          syncState: 'PENDING',
          fromServer: false,
        ),
      ]);
      expect(delta, {'w1': BigInt.from(25)});
    });

    test('pending edit moves money between wallets', () {
      final delta = pendingBalanceDelta([
        tx('a', amount: '50000.00', walletId: 'w1'),
        tx(
          'e',
          amount: '45000',
          walletId: 'w2',
          fromServer: false,
          syncState: 'PENDING',
          correctionOfId: 'a',
        ),
      ]);
      expect(delta, {'w1': BigInt.from(50000), 'w2': BigInt.from(-45000)});
    });

    test('pending cancellation gives the amount back', () {
      final delta = pendingBalanceDelta([
        tx('a', amount: '100.00'),
        tx(
          'local-r',
          kind: 'REVERSAL',
          amount: '100.00',
          reversalOfId: 'a',
          syncState: 'PENDING',
          fromServer: false,
        ),
      ]);
      expect(delta, {'w1': BigInt.from(100)});
    });

    test('already applied on the server adds no delta', () {
      final delta = pendingBalanceDelta([
        tx('a', status: 'REVERSED', amount: '100.00'),
        tx(
          'local-b',
          amount: '75.00',
          correctionOfId: 'a',
          syncState: 'PENDING',
          fromServer: false,
        ),
      ]);
      expect(delta, isEmpty);
    });
  });

  test('rupiahOf rounds to whole rupiah', () {
    expect(rupiahOf('185000.49'), BigInt.from(185000));
    expect(rupiahOf('185000.50'), BigInt.from(185001));
    expect(rupiahOf('12'), BigInt.from(12));
    expect(rupiahOf('-3.60'), BigInt.from(-4));
  });
}
