import 'dart:async';
import 'dart:io';

import 'package:bekara/features/auth/domain/auth_errors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

AuthException _code(String code) =>
    AuthApiException('server message', statusCode: '400', code: code);

void main() {
  const table = {
    'invalid_credentials': 'Email atau kata sandi salah',
    'otp_expired':
        'Kode salah atau sudah kedaluwarsa. Periksa lagi atau kirim ulang kode.',
    'over_email_send_rate_limit':
        'Terlalu sering meminta kode, coba lagi beberapa menit lagi',
    'email_address_not_authorized':
        'Pengiriman email belum diaktifkan, hubungi pemilik aplikasi',
    'weak_password': 'Kata sandi terlalu lemah',
    'user_already_exists': 'Email sudah terdaftar',
    'email_exists': 'Email sudah terdaftar',
    'same_password': 'Kata sandi baru harus berbeda',
    'over_request_rate_limit':
        'Terlalu banyak percobaan, coba lagi beberapa menit lagi',
  };
  for (final entry in table.entries) {
    test('${entry.key} maps to its message', () {
      expect(authErrorMessage(_code(entry.key)), entry.value);
    });
  }

  test('weak password exception maps without code', () {
    expect(
      authErrorMessage(
        AuthWeakPasswordException(
          message: 'weak',
          statusCode: '422',
          reasons: const ['length'],
        ),
      ),
      'Kata sandi terlalu lemah',
    );
  });

  test('network errors say Tidak ada koneksi', () {
    for (final error in <Object>[
      AuthRetryableFetchException(message: 'SocketException: failed'),
      const SocketException('failed host lookup'),
      http.ClientException('connection closed'),
      TimeoutException('slow'),
    ]) {
      expect(authErrorMessage(error), 'Tidak ada koneksi', reason: '$error');
      expect(isNetworkError(error), isTrue, reason: '$error');
    }
  });

  test('server errors are not reported as connection problems', () {
    final error = AuthRetryableFetchException(
      message: 'bad gateway',
      statusCode: '502',
    );
    expect(isNetworkError(error), isFalse);
    expect(
      authErrorMessage(error),
      'Server sedang bermasalah, coba lagi nanti',
    );
  });

  test('unknown auth error does not mention koneksi', () {
    final message = authErrorMessage(_code('something_new'));
    expect(message, 'Terjadi kesalahan, coba lagi');
    expect(message.toLowerCase(), isNot(contains('koneksi')));
    expect(
      authErrorMessage(StateError('x')).toLowerCase(),
      isNot(contains('koneksi')),
    );
  });

  test('email not confirmed is detected', () {
    expect(isEmailNotConfirmed(_code('email_not_confirmed')), isTrue);
    expect(isEmailNotConfirmed(_code('invalid_credentials')), isFalse);
    expect(isEmailNotConfirmed(StateError('x')), isFalse);
  });
}
