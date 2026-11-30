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

/// Indonesian message for a change the server refused.
String userMessageFor(Object error) {
  final value = error.toString().toUpperCase();
  if (value.contains('VALIDATION_ERROR')) {
    return 'Data tidak valid, periksa lagi';
  }
  if (value.contains('FORBIDDEN')) {
    return 'Tidak punya akses ke dompet atau kategori ini';
  }
  if (value.contains('NOT_FOUND')) {
    return 'Dompet atau kategori sudah tidak ada';
  }
  if (value.contains('WALLET_INACTIVE')) return 'Dompet sudah dinonaktifkan';
  return 'Gagal disimpan server';
}

/// Short error code kept in the queue (`pending_mutations.last_error`).
String errorCodeOf(Object error) {
  final value = error.toString().toUpperCase();
  for (final code in const [
    'VALIDATION_ERROR',
    'FORBIDDEN',
    'NOT_FOUND',
    'WALLET_INACTIVE',
    'IDEMPOTENCY_CONFLICT',
    'TRANSFER_SAME_WALLET',
    'CREDIT_ACCOUNT_REQUIRED',
    'UNAUTHENTICATED',
  ]) {
    if (value.contains(code)) return code;
  }
  return 'SERVER_ERROR';
}
