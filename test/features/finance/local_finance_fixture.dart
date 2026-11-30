import 'dart:convert';

import 'package:bekara/app/theme.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:flutter/material.dart' show MaterialApp;
import 'package:bekara/core/database/local_data_owner.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' hide Table;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Signed in as a fixed user, without an auth service.
class FixedUserId extends CurrentUserIdNotifier {
  FixedUserId(this.id);
  final String? id;

  @override
  String? build() => id;
}

const testDashboard = <String, dynamic>{
  'totalBalance': '0',
  'monthlyIncome': '0',
  'monthlyExpense': '0',
};

Map<String, dynamic> testWallet(
  String id,
  String name, {
  String owner = 'me',
  String balance = '100000',
  bool shared = false,
}) => {
  'id': id,
  'name': name,
  'walletType': 'BANK_ACCOUNT',
  'balance': balance,
  'availableBalance': balance,
  'isShared': shared,
  'ownerId': owner,
  'partnerVisible': true,
  'active': true,
  'version': 1,
};

Map<String, dynamic> testCategory(
  String id,
  String name, {
  String direction = 'EXPENSE',
  String scope = 'HOUSEHOLD',
}) => {
  'id': id,
  'name': name,
  'direction': direction,
  'scope': scope,
  'active': true,
};

LocalTransactionsCompanion testRow(
  String id, {
  String? serverId,
  String kind = 'EXPENSE',
  String status = 'POSTED',
  String scope = 'HOUSEHOLD',
  String syncState = 'SYNCED',
  String amount = '50000.00',
  String? direction = 'DEBIT',
  String? description = 'Belanja',
  String? walletId = 'w1',
  String? walletName = 'BCA',
  String? counterpartWalletName,
  String? counterpartName,
  String? categoryName = 'Makanan',
  String? reversalOfId,
  String? correctionOfId,
  String? errorMessage,
  bool isOwner = true,
  DateTime? date,
  DateTime? updatedAt,
}) => LocalTransactionsCompanion.insert(
  localId: id,
  serverId: Value(syncState == 'SYNCED' ? (serverId ?? id) : serverId),
  clientReferenceId: Value(syncState == 'SYNCED' ? null : id),
  ownerUserId: isOwner ? 'me' : 'partner',
  kind: kind,
  status: status,
  scope: scope,
  privacy: 'HOUSEHOLD_VISIBLE',
  isOwner: isOwner,
  transactionDate: date ?? DateTime.now(),
  amount: amount,
  direction: Value(direction),
  description: Value(description),
  walletId: Value(walletId),
  walletName: Value(walletName),
  counterpartWalletName: Value(counterpartWalletName),
  counterpartName: Value(counterpartName),
  categoryId: Value(categoryName == null ? null : 'c1'),
  categoryName: Value(categoryName),
  reversalOfId: Value(reversalOfId),
  correctionOfId: Value(correctionOfId),
  syncState: syncState,
  errorMessage: Value(errorMessage),
  updatedAt: updatedAt ?? DateTime.utc(2026, 12, 1),
);

/// Fills the local tables like a finished pull would. Without [dashboard]
/// the phone has never synced.
Future<void> seedLocal(
  AppDatabase db, {
  Map<String, dynamic>? dashboard = testDashboard,
  List<Map<String, dynamic>> wallets = const [],
  List<Map<String, dynamic>> categories = const [],
  List<LocalTransactionsCompanion> rows = const [],
}) async {
  for (final (index, wallet) in wallets.indexed) {
    await db
        .into(db.localWallets)
        .insert(
          LocalWalletsCompanion.insert(
            id: wallet['id'] as String,
            payloadJson: jsonEncode(wallet),
            sortIndex: index,
          ),
        );
  }
  for (final category in categories) {
    await db
        .into(db.localCategories)
        .insert(
          LocalCategoriesCompanion.insert(
            id: category['id'] as String,
            payloadJson: jsonEncode(category),
          ),
        );
  }
  for (final row in rows) {
    await db.into(db.localTransactions).insert(row);
  }
  if (dashboard != null) {
    await db
        .into(db.localDashboard)
        .insert(
          LocalDashboardCompanion.insert(
            key: 'current',
            payloadJson: jsonEncode(dashboard),
            syncedAt: DateTime.utc(2026, 12, 1),
          ),
        );
  }
}

/// Overrides for the signed-in home reading [db], with no server.
List<Override> localFinanceOverrides(
  AppDatabase db, {
  String userId = 'me',
  SyncStatus? status,
}) => [
  appDatabaseProvider.overrideWithValue(db),
  currentUserIdProvider.overrideWith(() => FixedUserId(userId)),
  localDataOwnerProvider.overrideWith((ref) async {}),
  syncTransportProvider.overrideWithValue(null),
  descriptionHintSeedProvider.overrideWith((ref) async {}),
  if (status != null)
    syncStatusProvider.overrideWith((ref) => Stream.value(status)),
];

/// Unmounts the tree so Drift stream queries close before the test ends.
Future<void> unmount(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(milliseconds: 10));
}

/// [testWidgets] for screens that watch Drift streams: the tree is unmounted
/// at the end of [body] so the streams' close timers fire inside the test.
void localTestWidgets(String description, WidgetTesterCallback body) =>
    testWidgets(description, (t) async {
      await body(t);
      await unmount(t);
    });

/// A local row as the stream providers deliver it.
LocalTransaction localTransaction(
  String id, {
  String kind = 'EXPENSE',
  String status = 'POSTED',
  String scope = 'HOUSEHOLD',
  String syncState = 'SYNCED',
  String amount = '50000.00',
  String? direction = 'DEBIT',
  String? description = 'Belanja',
  String? walletId = 'w1',
  String? walletName = 'BCA',
  String? counterpartWalletName,
  String? counterpartName,
  String? categoryName = 'Makanan',
  String? reversalOfId,
  String? correctionOfId,
  String? errorMessage,
  bool isOwner = true,
  DateTime? date,
}) => LocalTransaction(
  localId: id,
  serverId: syncState == 'SYNCED' ? id : null,
  clientReferenceId: syncState == 'SYNCED' ? null : id,
  ownerUserId: isOwner ? 'me' : 'partner',
  kind: kind,
  status: status,
  scope: scope,
  privacy: 'HOUSEHOLD_VISIBLE',
  isOwner: isOwner,
  transactionDate: date ?? DateTime.now(),
  amount: amount,
  direction: direction,
  description: description,
  walletId: walletId,
  walletName: walletName,
  counterpartWalletName: counterpartWalletName,
  counterpartName: counterpartName,
  categoryId: categoryName == null ? null : 'c1',
  categoryName: categoryName,
  reversalOfId: reversalOfId,
  correctionOfId: correctionOfId,
  syncState: syncState,
  errorMessage: errorMessage,
  serverVersion: 1,
  updatedAt: DateTime.utc(2026, 12, 1),
);

/// Pumps the signed-in home reading [db] (no server) and settles.
Future<void> pumpLocalHome(
  WidgetTester t,
  AppDatabase db, {
  SyncStatus? status,
  List<Override> overrides = const [],
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...localFinanceOverrides(db, status: status),
        supabaseClientProvider.overrideWithValue(null),
        ...overrides,
      ],
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        home: const FinanceHomePage(
          contextData: HouseholdContext(
            displayName: 'Rani',
            householdId: 'h1',
            householdName: 'Keluarga',
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}
