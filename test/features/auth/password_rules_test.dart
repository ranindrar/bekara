import 'package:bekara/features/auth/domain/password_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('new password must have at least 8 characters', () {
    expect(
      validateNewPassword('1234567', '1234567'),
      'Kata sandi minimal 8 karakter',
    );
  });

  test('repeat must match', () {
    expect(
      validateNewPassword('rahasia-baru', 'rahasia-bar'),
      'Ulangi kata sandi baru belum sama',
    );
  });

  test('new password must differ from current', () {
    expect(
      validateNewPassword('rahasia123', 'rahasia123', current: 'rahasia123'),
      'Kata sandi baru harus berbeda',
    );
  });

  test('valid input passes', () {
    expect(validateNewPassword('rahasia-baru', 'rahasia-baru'), isNull);
    expect(
      validateNewPassword('rahasia-baru', 'rahasia-baru', current: 'lama1234'),
      isNull,
    );
  });
}
