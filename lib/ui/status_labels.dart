/// Indonesian label for a status/frequency/scope code sent by the server, so
/// codes like `SAFE` or `OVERDUE` never reach the screen. Unknown codes are
/// shown as they are rather than hidden.
String statusLabel(Object? code) {
  if (code == null) return '—';
  final value = '$code';
  return _labels[value] ?? value;
}

const _labels = {
  // Budget and cash-flow health.
  'SAFE': 'Aman',
  'WARNING': 'Waspada',
  'CRITICAL': 'Hampir habis',
  'EXCEEDED': 'Lewat batas',
  'CONTROL_NEEDED': 'Perlu dikendalikan',
  // Recurring obligations.
  'PENDING': 'Menunggu',
  'PAID': 'Lunas',
  'SKIPPED': 'Dilewati',
  'RESCHEDULED': 'Dijadwal ulang',
  'WEEKLY': 'Mingguan',
  'MONTHLY': 'Bulanan',
  // Credit accounts, bills, installments, reminders.
  'ACTIVE': 'Aktif',
  'INACTIVE': 'Nonaktif',
  'UNBILLED': 'Belum ditagih',
  'OPEN': 'Berjalan',
  'ISSUED': 'Tagihan terbit',
  'PARTIALLY_PAID': 'Dibayar sebagian',
  'OVERDUE': 'Terlambat',
  'CANCELLED': 'Dibatalkan',
  'SCHEDULED': 'Terjadwal',
  // Scope.
  'PRIVATE': 'Pribadi',
  'HOUSEHOLD': 'Keluarga',
};
