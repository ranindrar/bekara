import 'package:bekara/features/finance/domain/finance_validation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('nominal validation', () {
    test('normalizes Indonesian grouping and decimal separators', () {
      expect(FinanceValidation.normalizeAmount('25.000'), '25000');
      expect(FinanceValidation.normalizeAmount('10,5'), '10.5');
    });

    test('rejects zero and invalid values', () {
      expect(
        () => FinanceValidation.normalizeAmount('0'),
        throwsFormatException,
      );
      expect(
        () => FinanceValidation.normalizeAmount('abc'),
        throwsFormatException,
      );
    });
  });

  group('correction date guard', () {
    test('rejects dates after tomorrow, accepts up to tomorrow', () {
      final now = DateTime(2026, 12, 1, 23, 0);
      expect(
        () => FinanceValidation.ensureNotFarFuture(DateTime(2026, 12, 3), now),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Tanggal tidak boleh lebih dari besok.',
          ),
        ),
      );
      FinanceValidation.ensureNotFarFuture(DateTime(2026, 12, 2, 18), now);
      FinanceValidation.ensureNotFarFuture(DateTime(2026, 11, 1), now);
    });

    test('maps the server date error', () {
      expect(
        FinanceValidation.friendlyError(Exception('VALIDATION_ERROR: date')),
        'Tanggal tidak boleh lebih dari besok.',
      );
    });
  });

  group('safe error messages', () {
    test('maps authorization and concurrency errors', () {
      expect(
        FinanceValidation.friendlyError(Exception('FORBIDDEN')),
        contains('izin'),
      );
      expect(
        FinanceValidation.friendlyError(Exception('VERSION_CONFLICT')),
        contains('berubah'),
      );
    });

    test('maps category management errors', () {
      expect(
        FinanceValidation.friendlyError(Exception('CATEGORY_LOCKED')),
        'Kategori ini dipakai fitur lain dan tidak bisa diubah.',
      );
      expect(
        FinanceValidation.friendlyError(Exception('CATEGORY_NAME_TAKEN')),
        'Nama kategori sudah dipakai.',
      );
      expect(
        FinanceValidation.friendlyError(
          const PostgrestException(
            message: 'CATEGORY_IN_USE: Listrik, wifi rumah',
            code: 'P0001',
          ),
        ),
        'Dipakai di tagihan rutin: Listrik, wifi rumah. Ganti kategorinya dulu.',
      );
      expect(
        FinanceValidation.friendlyError(Exception('VALIDATION_ERROR')),
        'Data belum valid. Periksa kembali input Anda.',
      );
    });

    test('does not expose unknown backend details', () {
      expect(
        FinanceValidation.friendlyError(Exception('secret database detail')),
        isNot(contains('secret')),
      );
      expect(
        FinanceValidation.friendlyError(Exception('PERIOD_LOCKED')),
        contains('dikunci'),
      );
      expect(
        FinanceValidation.friendlyError(Exception('LOCKED_FUNDS_IN_USE')),
        contains('dana terkunci'),
      );
      expect(
        FinanceValidation.friendlyError(
          Exception('VALIDATION_ERROR: category'),
        ),
        contains('Kategori'),
      );
      expect(
        FinanceValidation.friendlyError(Exception('NOT_FOUND: wallet')),
        contains('Dompet'),
      );
      expect(
        FinanceValidation.friendlyError(Exception('UNAUTHENTICATED')),
        contains('Sesi'),
      );
    });
  });
}
