import 'package:supabase_flutter/supabase_flutter.dart';

/// The server calls the sync engine makes; a fake replaces it in tests.
abstract class SyncTransport {
  Future<dynamic> rpc(String function, Map<String, dynamic> params);
}

class SupabaseSyncTransport implements SyncTransport {
  SupabaseSyncTransport(this.client);

  final SupabaseClient client;

  @override
  Future<dynamic> rpc(String function, Map<String, dynamic> params) =>
      client.rpc(function, params: params);
}

/// True when [error] means the server could not be reached (the change may
/// or may not have arrived), so the same call must be retried later.
bool isNetworkError(Object error) {
  final value = error.toString().toLowerCase();
  return value.contains('socketexception') ||
      value.contains('clientexception') ||
      value.contains('failed host lookup') ||
      value.contains('timeoutexception') ||
      value.contains('network') ||
      value.contains('connection');
}

/// Codes the RPCs raise when they refuse a change for good (the same call
/// would be refused again), plus every `CREDIT_*` code. Anything else — 5xx,
/// gateway timeouts, PostgREST schema-cache errors, rate limits, unknown
/// failures — may be temporary, and the change may even have been committed:
/// it stays queued and is resent later with the same client reference.
const businessErrorCodes = [
  'VALIDATION_ERROR',
  'FORBIDDEN',
  'NOT_FOUND_OR_VERSION_CONFLICT',
  'NOT_FOUND',
  'VERSION_CONFLICT',
  'WALLET_INACTIVE',
  'TRANSFER_SAME_WALLET',
  'IDEMPOTENCY_CONFLICT',
  'LOCKED_FUNDS_IN_USE',
  // Raised by servers from before the period lock was removed.
  'PERIOD_LOCKED',
  'FEATURE_REMOVED',
];

final _businessCode = RegExp(
  '\\b(${businessErrorCodes.join('|')}|CREDIT_[A-Z_]+)\\b',
);

/// The business code of a refusal, or null when [error] is not one.
String? businessErrorCodeOf(Object error) {
  final text = error is PostgrestException ? error.message : error.toString();
  return _businessCode.firstMatch(text)?.group(1);
}

/// Whether a stored `pending_mutations.last_error` is a refusal for good.
bool isBusinessErrorCode(String? code) =>
    code != null && _businessCode.matchAsPrefix(code)?.group(0) == code;

/// Indonesian message for a change the server refused.
String userMessageFor(Object error) {
  final code = businessErrorCodeOf(error) ?? '';
  if (code == 'VALIDATION_ERROR') return 'Data tidak valid, periksa lagi';
  if (code == 'FORBIDDEN') {
    return 'Tidak punya akses ke dompet atau kategori ini';
  }
  if (code.startsWith('NOT_FOUND')) {
    return 'Dompet atau kategori sudah tidak ada';
  }
  if (code == 'WALLET_INACTIVE') return 'Dompet sudah dinonaktifkan';
  if (code == 'TRANSFER_SAME_WALLET') return 'Dompet asal dan tujuan sama';
  if (code.startsWith('CREDIT_')) return 'Akun kredit tidak bisa dipakai';
  if (code == 'FEATURE_REMOVED') return 'Fitur ini sudah tidak tersedia';
  return 'Gagal disimpan server';
}

/// Short error code kept in the queue (`pending_mutations.last_error`).
String errorCodeOf(Object error) =>
    businessErrorCodeOf(error) ??
    (error.toString().contains('UNAUTHENTICATED')
        ? 'UNAUTHENTICATED'
        : 'SERVER_ERROR');
