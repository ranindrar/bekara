import 'package:bekara/features/profile/domain/profile_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('validateDisplayName bounds', () {
    expect(validateDisplayName('a'), 'Nama minimal 2 karakter');
    expect(validateDisplayName('  a  '), 'Nama minimal 2 karakter');
    expect(validateDisplayName('ab'), isNull);
    expect(validateDisplayName('x' * 80), isNull);
    expect(validateDisplayName('x' * 81), 'Nama maksimal 80 karakter');
    expect(validateDisplayName('  ${'x' * 80}  '), isNull);
  });

  test('initialsOf takes the first two words', () {
    expect(initialsOf('randy saputra wijaya'), 'RS');
    expect(initialsOf('Asqa'), 'A');
    expect(initialsOf('  '), '?');
  });
}
