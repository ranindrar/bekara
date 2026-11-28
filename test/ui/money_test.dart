import 'package:bekara/ui/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatRupiah full', () {
    expect(formatRupiah('28080000'), 'Rp 28.080.000');
    expect(formatRupiah(null), 'Rp 0');
    expect(formatRupiah('abc'), 'Rp 0');
    expect(formatRupiah('-50000'), '-Rp 50.000');
  });
  test('formatRupiah compact', () {
    expect(formatRupiah(4530000, compact: true), 'Rp 4,53 jt');
    expect(formatRupiah(750000, compact: true), 'Rp 750 rb');
    expect(formatRupiah(1234567890, compact: true), 'Rp 1,23 M');
    expect(formatRupiah(500, compact: true), 'Rp 500');
    expect(formatRupiah(-2000000, compact: true), '-Rp 2 jt');
  });
}
