const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// "5 Des"; tanpa data lokal sehingga aman di tes tanpa inisialisasi locale.
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "25 Nov - 24 Des".
String shortRange(DateTime a, DateTime b) =>
    '${shortDate(a)} - ${shortDate(b)}';

/// "25 Nov 2026".
String longDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
