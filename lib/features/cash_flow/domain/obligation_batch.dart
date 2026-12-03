import 'package:uuid/uuid.dart';

class ObligationPayment {
  const ObligationPayment({
    required this.occurrenceId,
    required this.name,
    required this.amount,
    required this.date,
  });

  final String occurrenceId;
  final String name;
  final String amount;
  final DateTime date;

  String get reference => ObligationBatch.referenceFor(
    occurrenceId: occurrenceId,
    date: date,
    amount: amount,
  );
}

class ObligationResult {
  const ObligationResult(this.payment, [this.error]);

  final ObligationPayment payment;
  final String? error;

  bool get ok => error == null;
}

class ObligationBatch {
  const ObligationBatch._();

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Pending occurrences due on or before [today] (date only), by dueDate then name.
  static List<Map<String, dynamic>> due(
    List<Map<String, dynamic>> occurrences,
    DateTime today,
  ) {
    final limit = _day(today);
    final result = occurrences.where((o) {
      final dueDate = o['dueDate'] as String?;
      if (o['status'] != 'PENDING' || dueDate == null) return false;
      return dueDate.substring(0, 10).compareTo(limit) <= 0;
    }).toList();
    result.sort((a, b) {
      final byDate = (a['dueDate'] as String).compareTo(b['dueDate'] as String);
      if (byDate != 0) return byDate;
      return ((a['name'] as String?) ?? '').compareTo(
        (b['name'] as String?) ?? '',
      );
    });
    return result;
  }

  static String referenceFor({
    required String occurrenceId,
    required DateTime date,
    required String amount,
  }) => const Uuid().v5(
    Namespace.url.value,
    'bekara-obligation|$occurrenceId|${_day(date)}|$amount',
  );

  /// Pays sequentially; a failure is recorded per item and does not stop the batch.
  static Future<List<ObligationResult>> payAll(
    List<ObligationPayment> items,
    Future<void> Function(ObligationPayment) pay,
  ) async {
    final results = <ObligationResult>[];
    for (final item in items) {
      try {
        await pay(item);
        results.add(ObligationResult(item));
      } catch (e) {
        results.add(ObligationResult(item, e.toString()));
      }
    }
    return results;
  }
}
