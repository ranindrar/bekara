import '../../../core/database/app_database.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import 'category_report.dart';
import 'transaction_filter.dart';
import 'transaction_folding.dart';

const reportCsvHeader = [
  'Tanggal',
  'Jenis',
  'Dompet',
  'Jenis dompet',
  'Kategori',
  'Keterangan',
  'Cakupan',
  'Nominal',
];

String isoDay(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

/// `laporan-2026-10-25-2026-11-24.csv`
String reportFileName(DateRange range) =>
    'laporan-${isoDay(range.start)}-${isoDay(range.end)}.csv';

String kindLabel(String kind) => switch (kind) {
  'EXPENSE' => 'Pengeluaran',
  'INCOME' => 'Pemasukan',
  'TRANSFER' => 'Transfer',
  'BILL_PAYMENT' => 'Bayar tagihan',
  _ => kind,
};

/// CSV (RFC 4180, CRLF) of the filtered, folded [items] (newest first, as
/// `foldForDisplay` sorts them), written oldest first.
/// Cancelled rows and rows refused by the server are left out; corrections appear with their latest value.
/// [walletTypes] maps wallet id → `walletType`; wallets not in it (credit)
/// are Non-tunai.
String buildReportCsv(
  List<DisplayTransaction> items, {
  required Map<String, String> walletTypes,
}) {
  final rows = [
    for (final item in items.reversed)
      if (countsInReport(item)) item.row,
  ];
  final buffer = StringBuffer()..write(_line(reportCsvHeader));
  for (final row in rows) {
    buffer.write(_line(_cells(row, walletTypes)));
  }
  return buffer.toString();
}

List<String> _cells(LocalTransaction row, Map<String, String> walletTypes) {
  final partner = isPartnerSummary(row);
  String? typeOf(String? id, String? name) {
    if (id == null && name == null) return null;
    return walletTypes[id] == 'CASH' ? 'Tunai' : 'Non-tunai';
  }

  var wallet = row.walletName ?? '';
  var walletType = typeOf(row.walletId, row.walletName) ?? '';
  if (row.kind == 'TRANSFER' &&
      (row.counterpartWalletId != null || row.counterpartWalletName != null)) {
    final other = row.counterpartWalletName ?? '';
    final otherType =
        typeOf(row.counterpartWalletId, row.counterpartWalletName) ?? '';
    final incoming = row.direction == 'CREDIT';
    wallet = incoming ? '$other → $wallet' : '$wallet → $other';
    walletType = incoming
        ? '$otherType → $walletType'
        : '$walletType → $otherType';
  }
  return [
    isoDay(row.transactionDate),
    kindLabel(row.kind),
    _safeText(wallet),
    walletType,
    partner ? 'Pribadi pasangan' : _safeText(row.categoryName ?? ''),
    _safeText(row.description ?? ''),
    row.scope == 'PRIVATE' ? 'Pribadi' : 'Keluarga',
    rupiahOf(row.amount).toString(),
  ];
}

/// Spreadsheets run text starting with = + - @ as a formula; a leading
/// apostrophe keeps it text.
String _safeText(String value) =>
    value.isNotEmpty && '=+-@\t\r'.contains(value[0]) ? "'$value" : value;

String _line(List<String> cells) => '${cells.map(_escape).join(',')}\r\n';

String _escape(String value) {
  if (value.contains(RegExp(r'[",\r\n]'))) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}
