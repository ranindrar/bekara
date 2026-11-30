import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

const noConnectionMessage = 'Tidak ada koneksi';
const genericErrorMessage = 'Terjadi kesalahan, coba lagi';

const _messages = {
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
  'email_not_confirmed': 'Email belum dikonfirmasi',
};

/// True only when the request never reached the server (offline, DNS,
/// dropped connection, timeout). Server errors are not connection problems.
bool isNetworkError(Object error) {
  if (error is AuthRetryableFetchException) return error.statusCode == null;
  return error is SocketException ||
      error is http.ClientException ||
      error is TimeoutException ||
      error is HandshakeException;
}

bool isEmailNotConfirmed(Object error) =>
    error is AuthException && error.code == 'email_not_confirmed';

/// Indonesian message for an auth failure. Only network failures mention the
/// connection.
String authErrorMessage(Object error) {
  if (isNetworkError(error)) return noConnectionMessage;
  if (error is AuthWeakPasswordException) return _messages['weak_password']!;
  if (error is AuthRetryableFetchException) {
    return 'Server sedang bermasalah, coba lagi nanti';
  }
  if (error is AuthException) {
    final known = _messages[error.code];
    if (known != null) return known;
  }
  return genericErrorMessage;
}
