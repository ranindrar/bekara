import '../../../core/database/app_database.dart';

/// How a folded transaction is shown in lists.
enum DisplayState {
  /// Plain transaction.
  normal,

  /// Latest value of a correction chain ("Dikoreksi").
  corrected,

  /// Cancelled without replacement: struck through, not counted in totals.
  cancelled,
}

/// One visible row after corrections and cancellations are folded.
class DisplayTransaction {
  const DisplayTransaction({
    required this.row,
    required this.state,
    this.history = const [],
    this.reversals = const {},
    this.failedChange,
  });

  /// The row to show (the latest value for a correction chain).
  final LocalTransaction row;
  final DisplayState state;

  /// Older rows of the correction chain, newest first.
  final List<LocalTransaction> history;

  /// REVERSAL rows keyed by the id of the row they reverse (for [history] rows
  /// and for a cancelled [row]); their description is the reason.
  final Map<String, LocalTransaction> reversals;

  /// This user's correction or cancellation of this row (or of a row in its
  /// [history]) that the server refused: shown as a failure note on this row,
  /// where it can be discarded. It does not change what is counted.
  final LocalTransaction? failedChange;

  /// Whether totals count this row.
  bool get counted => state != DisplayState.cancelled;
}

/// Identity used by `reversalOfId`/`correctionOfId` links: the server id, or
/// the local id for rows not confirmed by the server yet.
String transactionKey(LocalTransaction row) => row.serverId ?? row.localId;

/// The original a local correction/cancellation marker points at, or null
/// when [row] is not such a marker (server rows never are).
String? markerTarget(LocalTransaction row) {
  if (row.serverId != null) return null;
  if (row.kind == 'REVERSAL') return row.reversalOfId;
  return row.correctionOfId;
}

/// A correction/cancellation marker the server refused.
bool isFailedChange(LocalTransaction row) =>
    row.syncState == 'FAILED' && markerTarget(row) != null;

/// Folds server rows (original, reversal, replacement) and local pending
/// markers into the rows a list shows:
/// - REVERSAL rows are never shown;
/// - a refused (FAILED) correction or cancellation marker folds nothing: it
///   is attached as [DisplayTransaction.failedChange] to the row showing its
///   original (or the chain that replaced it), and is not shown on its own;
/// - a row that has a replacement (`correctionOfId` pointing at it) is hidden,
///   and the newest replacement is shown as [DisplayState.corrected];
/// - a REVERSED row without replacement, or a row with a REVERSAL pointing at
///   it (e.g. a pending cancellation), is shown as [DisplayState.cancelled].
///
/// Sorted by transaction date, then `updatedAt`, newest first (then by id, so
/// the order is stable).
List<DisplayTransaction> foldForDisplay(List<LocalTransaction> rows) {
  final byKey = <String, LocalTransaction>{};
  final replacementOf = <String, LocalTransaction>{};
  final reversalOf = <String, LocalTransaction>{};
  final failedChanges = <LocalTransaction>[];
  for (final row in rows) {
    if (isFailedChange(row)) {
      failedChanges.add(row);
      continue;
    }
    byKey[transactionKey(row)] = row;
    final correctionOf = row.correctionOfId;
    if (correctionOf != null) {
      final existing = replacementOf[correctionOf];
      if (existing == null || _isNewer(row, existing)) {
        replacementOf[correctionOf] = row;
      }
    }
    final reversalOfId = row.reversalOfId;
    if (row.kind == 'REVERSAL' && reversalOfId != null) {
      reversalOf[reversalOfId] = row;
    }
  }

  final result = <DisplayTransaction>[];
  for (final row in rows) {
    if (row.kind == 'REVERSAL' || isFailedChange(row)) continue;
    final key = transactionKey(row);
    if (replacementOf.containsKey(key)) continue;

    final history = <LocalTransaction>[];
    final reversals = <String, LocalTransaction>{};
    final seen = <String>{key};
    var previousKey = row.correctionOfId;
    while (previousKey != null && seen.add(previousKey)) {
      final previous = byKey[previousKey];
      if (previous == null) break;
      history.add(previous);
      final reversal = reversalOf[previousKey];
      if (reversal != null) reversals[previousKey] = reversal;
      previousKey = previous.correctionOfId;
    }

    final ownReversal = reversalOf[key];
    final cancelled = row.status == 'REVERSED' || ownReversal != null;
    if (ownReversal != null) reversals[key] = ownReversal;
    result.add(
      DisplayTransaction(
        row: row,
        state: cancelled
            ? DisplayState.cancelled
            : (row.correctionOfId != null
                  ? DisplayState.corrected
                  : DisplayState.normal),
        history: history,
        reversals: reversals,
      ),
    );
  }
  if (failedChanges.isNotEmpty) {
    final itemOf = <String, int>{};
    for (final (index, item) in result.indexed) {
      itemOf[transactionKey(item.row)] = index;
      for (final previous in item.history) {
        itemOf[transactionKey(previous)] = index;
      }
    }
    for (final marker in failedChanges) {
      final index = itemOf[markerTarget(marker)];
      if (index == null || result[index].failedChange != null) continue;
      final item = result[index];
      result[index] = DisplayTransaction(
        row: item.row,
        state: item.state,
        history: item.history,
        reversals: item.reversals,
        failedChange: marker,
      );
    }
  }
  result.sort((a, b) {
    final byDate = b.row.transactionDate.compareTo(a.row.transactionDate);
    if (byDate != 0) return byDate;
    final byUpdate = b.row.updatedAt.compareTo(a.row.updatedAt);
    if (byUpdate != 0) return byUpdate;
    return b.row.localId.compareTo(a.row.localId);
  });
  return result;
}

/// Sum of the counted rows (whole rupiah), optionally only of one [kind].
BigInt displayTotal(Iterable<DisplayTransaction> rows, {String? kind}) {
  var total = BigInt.zero;
  for (final item in rows) {
    if (!item.counted) continue;
    if (kind != null && item.row.kind != kind) continue;
    total += rupiahOf(item.row.amount);
  }
  return total;
}

/// Per wallet, the balance change of `PENDING` rows the server has not
/// counted yet (whole rupiah; wallets without change are omitted):
/// - a new row: CREDIT adds, DEBIT subtracts; a transfer also moves the
///   amount to/from the counterpart wallet;
/// - a pending correction: new effect minus the original's effect;
/// - a pending cancellation (REVERSAL): minus the original's effect.
/// A correction or cancellation whose original is already REVERSED on the
/// server adds nothing (the server applied it atomically).
Map<String, BigInt> pendingBalanceDelta(List<LocalTransaction> rows) {
  final byKey = {for (final row in rows) transactionKey(row): row};
  final delta = <String, BigInt>{};
  void add(Map<String, BigInt> effect, {bool negate = false}) {
    effect.forEach((wallet, amount) {
      delta[wallet] =
          (delta[wallet] ?? BigInt.zero) + (negate ? -amount : amount);
    });
  }

  for (final row in rows) {
    if (row.syncState != 'PENDING') continue;
    final originalKey = row.kind == 'REVERSAL'
        ? row.reversalOfId
        : row.correctionOfId;
    final original = originalKey == null ? null : byKey[originalKey];
    final originalCounted =
        original != null &&
        original.syncState == 'SYNCED' &&
        original.status == 'POSTED';
    if (originalKey != null && original != null && !originalCounted) continue;

    if (row.kind != 'REVERSAL') add(_effect(row));
    if (originalCounted) add(_effect(original), negate: true);
  }
  delta.removeWhere((_, amount) => amount == BigInt.zero);
  return delta;
}

Map<String, BigInt> _effect(LocalTransaction row) {
  final amount = rupiahOf(row.amount);
  final direction =
      row.direction ?? (row.kind == 'INCOME' ? 'CREDIT' : 'DEBIT');
  final signed = direction == 'CREDIT' ? amount : -amount;
  final effect = <String, BigInt>{};
  final wallet = row.walletId;
  if (wallet != null) effect[wallet] = signed;
  final counterpart = row.counterpartWalletId;
  if (row.kind == 'TRANSFER' && counterpart != null) {
    effect[counterpart] = (effect[counterpart] ?? BigInt.zero) - signed;
  }
  return effect;
}

bool _isNewer(LocalTransaction a, LocalTransaction b) {
  final byDate = a.transactionDate.compareTo(b.transactionDate);
  if (byDate != 0) return byDate > 0;
  return a.updatedAt.isAfter(b.updatedAt);
}

/// Parses a decimal string ("185000.50") to whole rupiah, rounding half away
/// from zero.
BigInt rupiahOf(String amount) {
  final text = amount.trim();
  final negative = text.startsWith('-');
  final unsigned = negative ? text.substring(1) : text;
  final parts = unsigned.split('.');
  var whole = BigInt.parse(parts[0].isEmpty ? '0' : parts[0]);
  if (parts.length > 1 && parts[1].isNotEmpty && int.parse(parts[1][0]) >= 5) {
    whole += BigInt.one;
  }
  return negative ? -whole : whole;
}
