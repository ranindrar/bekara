import 'package:bekara/app/theme.dart';
import 'package:bekara/features/finance/domain/category_tone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('same name gives the same tone, ignoring case and spaces', () {
    expect(toneForCategory('Makanan'), toneForCategory(' makanan '));
    expect(toneForCategory('Bensin'), toneForCategory('Bensin'));
  });

  test('empty or missing name is neutral', () {
    expect(toneForCategory(null), ChipTone.neutral);
    expect(toneForCategory('  '), ChipTone.neutral);
  });

  test('names spread over several tones', () {
    final tones = {
      for (final n in [
        'Makanan',
        'Bensin',
        'Listrik',
        'Gaji',
        'Hiburan',
        'Kesehatan',
        'Pendidikan',
        'Belanja',
      ])
        toneForCategory(n),
    };
    expect(tones.length, greaterThan(2));
  });
}
