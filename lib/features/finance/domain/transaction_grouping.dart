import 'package:intl/intl.dart';

class TransactionDay {
  const TransactionDay({
    required this.date,
    required this.label,
    required this.items,
  });
  final DateTime date;
  final String label;
  final List<Map<String, dynamic>> items;
}

/// Kelompokkan transaksi per tanggal (terbaru dulu); urutan item dipertahankan.
List<TransactionDay> groupTransactionsByDate(
  List<Map<String, dynamic>> rows, {
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final base = DateTime(now.year, now.month, now.day);
  final byDate = <DateTime, List<Map<String, dynamic>>>{};
  for (final r in rows) {
    final d = DateTime.parse('${r['transaction_date']}');
    byDate.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(r);
  }
  final dates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
  final fmt = DateFormat('EEEE, d MMM', 'id_ID');
  return [
    for (final d in dates)
      TransactionDay(
        date: d,
        label: d == base
            ? 'Hari ini'
            : d == DateTime(base.year, base.month, base.day - 1)
            ? 'Kemarin'
            : fmt.format(d),
        items: byDate[d]!,
      ),
  ];
}
