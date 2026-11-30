import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../cash_flow/domain/cash_flow_rules.dart';
import '../data/personal_period_store.dart';
import '../domain/transaction_filter.dart';
import 'local_finance_providers.dart';

/// Filter of the Transaksi tab; back to the default for another account.
final transactionsFilterProvider = StateProvider<TransactionFilter>((ref) {
  ref.watch(currentUserIdProvider);
  return const TransactionFilter();
});

/// Filter of Laporan (kept while the app runs, like the Transaksi tab's).
final reportFilterProvider = StateProvider<TransactionFilter>((ref) {
  ref.watch(currentUserIdProvider);
  return const TransactionFilter();
});

/// Today's date for range presets; overridden in tests.
final filterClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// The signed-in user's personal period start day, if Cash Flow has loaded
/// it on this phone.
final personalStartDayProvider = FutureProvider<int?>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return ref.watch(personalPeriodStoreProvider).read(userId);
});

/// Wallet id → `walletType` of the local wallets.
final walletTypesProvider = Provider<Map<String, String>>((ref) {
  final wallets = ref.watch(localWalletsProvider).valueOrNull ?? const [];
  return {
    for (final wallet in wallets)
      if (wallet['id'] case final String id)
        id: '${wallet['walletType'] ?? ''}',
  };
});

/// Dates [filter] covers today, with the household period start day
/// [householdStartDay] (personal day falls back to it).
DateRange watchFilterRange(
  WidgetRef ref,
  TransactionFilter filter, {
  required int householdStartDay,
}) {
  final personal = ref.watch(personalStartDayProvider).valueOrNull;
  return resolveFilterRange(
    filter,
    today: ref.watch(filterClockProvider)(),
    householdStartDay: householdStartDay,
    personalStartDay: personal ?? householdStartDay,
  );
}
