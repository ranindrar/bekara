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

/// Items of one calendar day, with a relative label ("Hari ini", "Kemarin").
class DayGroup<T> {
  const DayGroup({
    required this.date,
    required this.label,
    required this.items,
  });
  final DateTime date;
  final String label;
  final List<T> items;
}

/// Kelompokkan [items] per tanggal (terbaru dulu); urutan item dipertahankan.
List<DayGroup<T>> groupByDay<T>(
  List<T> items,
  DateTime Function(T item) dateOf, {
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final base = DateTime(now.year, now.month, now.day);
  final byDate = <DateTime, List<T>>{};
  for (final item in items) {
    final d = dateOf(item);
    byDate.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(item);
  }
  final dates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
  final fmt = DateFormat('EEEE, d MMM', 'id_ID');
  return [
    for (final d in dates)
      DayGroup(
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

/// Kelompokkan transaksi per tanggal (terbaru dulu); urutan item dipertahankan.
List<TransactionDay> groupTransactionsByDate(
  List<Map<String, dynamic>> rows, {
  DateTime? today,
}) => [
  for (final day in groupByDay(
    rows,
    (row) => DateTime.parse('${row['transaction_date']}'),
    today: today,
  ))
    TransactionDay(date: day.date, label: day.label, items: day.items),
];

enum TransactionTone { income, expense, neutral }

/// Nada nominal: dari jenis transaksi; REVERSAL mengikuti arah ledger
/// (CREDIT = masuk, DEBIT = keluar); arah null (baris pribadi pasangan) netral.
TransactionTone transactionTone(Map<String, dynamic> row) =>
    switch (row['kind']) {
      'INCOME' => TransactionTone.income,
      'EXPENSE' => TransactionTone.expense,
      'REVERSAL' => switch (row['direction']) {
        'CREDIT' => TransactionTone.income,
        'DEBIT' => TransactionTone.expense,
        _ => TransactionTone.neutral,
      },
      _ => TransactionTone.neutral,
    };

/// Judul baris: deskripsi, lalu kategori, lalu "Transfer" (transfer) atau
/// "Transaksi pribadi".
String transactionTitle(Map<String, dynamic> row) {
  for (final key in ['description', 'category_name']) {
    final v = row[key];
    if (v is String && v.trim().isNotEmpty) return v;
  }
  return row['kind'] == 'TRANSFER' ? 'Transfer' : 'Transaksi pribadi';
}

/// Baris kedua: nama dompet. Transfer ke/dari pasangan menyebut orangnya:
/// "Ke Sari · Mandiri Sari" (pengirim) atau "Masuk dari Randy · BCA"
/// (penerima). Transfer antar dompet sendiri: "BCA → Tabungan".
String? transactionSubtitle(Map<String, dynamic> row) {
  final wallet = _text(row['wallet_name']);
  if (row['kind'] != 'TRANSFER') return wallet;
  final other = _text(row['counterpart_wallet_name']);
  final person = _text(row['counterpart_name']);
  if (person != null) {
    final prefix = row['direction'] == 'CREDIT'
        ? 'Masuk dari $person'
        : 'Ke $person';
    return other == null ? prefix : '$prefix · $other';
  }
  if (wallet != null && other != null) return '$wallet → $other';
  return wallet;
}

String? _text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;
