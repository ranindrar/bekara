import 'package:bekara/ui/status_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('server codes read as Indonesian labels', () {
    expect(statusLabel('SAFE'), 'Aman');
    expect(statusLabel('WARNING'), 'Waspada');
    expect(statusLabel('CRITICAL'), 'Hampir habis');
    expect(statusLabel('EXCEEDED'), 'Lewat batas');
    expect(statusLabel('CONTROL_NEEDED'), 'Perlu dikendalikan');
    expect(statusLabel('PENDING'), 'Menunggu');
    expect(statusLabel('PAID'), 'Lunas');
    expect(statusLabel('SKIPPED'), 'Dilewati');
    expect(statusLabel('RESCHEDULED'), 'Dijadwal ulang');
    expect(statusLabel('WEEKLY'), 'Mingguan');
    expect(statusLabel('MONTHLY'), 'Bulanan');
    expect(statusLabel('INACTIVE'), 'Nonaktif');
    expect(statusLabel('UNBILLED'), 'Belum ditagih');
    expect(statusLabel('ISSUED'), 'Tagihan terbit');
    expect(statusLabel('OVERDUE'), 'Terlambat');
    expect(statusLabel('PARTIALLY_PAID'), 'Dibayar sebagian');
    expect(statusLabel('PRIVATE'), 'Pribadi');
    expect(statusLabel('HOUSEHOLD'), 'Keluarga');
  });

  test('unknown codes and null stay readable', () {
    expect(statusLabel('SOMETHING_NEW'), 'SOMETHING_NEW');
    expect(statusLabel(null), '—');
  });
}
