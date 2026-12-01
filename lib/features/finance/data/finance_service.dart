import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../domain/finance_validation.dart';

enum FinancialMutationResult { committed, queued }

/// Finance calls that stay online. Transactions, transfers, corrections and
/// cancellations are written locally first (`LocalFinanceWriter`) and sent by
/// the sync engine.
class FinanceService {
  FinanceService(this.client);
  final SupabaseClient client;
  static const _uuid = Uuid();

  Future<List<Map<String, dynamic>>> wallets() => _list('list_wallets');
  Future<List<Map<String, dynamic>>> categories([String? direction]) =>
      _list('list_categories', {'category_direction': direction});
  Future<List<Map<String, dynamic>>> allCategories() =>
      _list('list_all_categories');
  Future<void> updateCategory({
    required String id,
    required int expectedVersion,
    String? name,
    String? necessityType,
    bool? active,
  }) async {
    final patch = <String, dynamic>{
      if (name != null)
        'name': FinanceValidation.requiredText(
          name,
          'Nama kategori',
          minLength: 2,
        ),
      'necessityType': ?necessityType,
      'active': ?active,
    };
    await client.rpc(
      'update_category',
      params: {
        'category_id': id,
        'expected_version': expectedVersion,
        'patch': patch,
      },
    );
  }

  Future<List<Map<String, dynamic>>> descriptionHints() =>
      _list('my_description_hints');
  Future<void> createWallet({
    required String name,
    required String type,
    required String openingBalance,
    required bool shared,
  }) async {
    await client.rpc(
      'create_wallet',
      params: {
        'payload': {
          'name': FinanceValidation.requiredText(
            name,
            'Nama dompet',
            minLength: 2,
          ),
          'walletType': type,
          'openingBalance': FinanceValidation.normalizeAmount(
            openingBalance,
            allowZero: true,
          ),
          'isShared': shared,
          // Kept for older servers; every wallet now accepts transfers.
          'acceptsHouseholdTransfer': shared,
        },
      },
    );
  }

  Future<void> createCategory({
    required String name,
    required String direction,
    required String scope,
  }) async {
    await client.rpc(
      'create_category',
      params: {
        'payload': {
          'name': FinanceValidation.requiredText(
            name,
            'Nama kategori',
            minLength: 2,
          ),
          'direction': direction,
          'scope': scope,
          'necessityType': direction == 'EXPENSE' ? 'FLEXIBLE' : '',
        },
      },
    );
  }

  Future<void> reconcileWallet(
    String walletId,
    String actualBalance,
    String reason,
  ) async {
    await client.rpc(
      'reconcile_wallet',
      params: {
        'payload': {
          'walletId': walletId,
          'actualBalance': FinanceValidation.normalizeSignedAmount(
            actualBalance,
          ),
          'reason': FinanceValidation.requiredText(
            reason,
            'Alasan',
            minLength: 3,
          ),
          'transactionDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
          'clientReferenceId': _uuid.v4(),
        },
      },
    );
  }

  Future<List<Map<String, dynamic>>> _list(
    String function, [
    Map<String, dynamic>? params,
  ]) async {
    final value = await client.rpc(function, params: params);
    return (value as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }
}
