import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_preferences.dart';
import '../../../core/database/app_database.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/providers/core_providers.dart';
import '../domain/description_hints.dart';

const _hintKinds = {'INCOME', 'EXPENSE'};

/// Keys with fewer letters than a suggestion needs would match too much.
bool _storable(String key) =>
    key.replaceAll(' ', '').length >= DescriptionHints.minLetters;

/// Reads and writes the user's description hints in the local database.
class DescriptionHintStore {
  DescriptionHintStore(this.database);
  final AppDatabase database;

  /// Remembers one saved transaction. Transfers and descriptions without
  /// letters are ignored.
  Future<void> record({
    required String ownerId,
    required String kind,
    required String description,
    required String categoryId,
    required String walletId,
    required String scope,
    required String privacyMode,
    required DateTime at,
  }) async {
    final key = DescriptionHints.normalize(description);
    if (!_hintKinds.contains(kind) || !_storable(key)) return;
    await database.transaction(() async {
      final existing = await _find(
        ownerId,
        kind,
        key,
        categoryId,
        walletId,
        scope,
      );
      await _upsert(
        ownerId: ownerId,
        kind: kind,
        key: key,
        categoryId: categoryId,
        walletId: walletId,
        scope: scope,
        privacyMode: privacyMode,
        useCount: (existing?.useCount ?? 0) + 1,
        lastUsedAt: at,
      );
    });
  }

  /// Merges rows from `my_description_hints`. A combination keeps the larger
  /// of its local and seeded counts and the later of the two dates, so
  /// seeding again is harmless.
  Future<void> mergeSeed(
    String ownerId,
    List<Map<String, dynamic>> rows,
  ) async {
    final grouped = <String, _SeedHint>{};
    for (final row in rows) {
      final kind = row['kind'] as String? ?? '';
      final key = DescriptionHints.normalize(
        row['description'] as String? ?? '',
      );
      if (!_hintKinds.contains(kind) || !_storable(key)) continue;
      final seed = _SeedHint(
        kind: kind,
        key: key,
        categoryId: row['categoryId'] as String,
        walletId: row['walletId'] as String,
        scope: row['scope'] as String,
        privacyMode: row['privacy'] as String,
        useCount: (row['useCount'] as num).toInt(),
        lastUsedAt: DateTime.parse(row['lastUsed'] as String),
      );
      final id = seed.identity;
      final previous = grouped[id];
      grouped[id] = previous == null ? seed : previous.combine(seed);
    }
    await database.transaction(() async {
      for (final seed in grouped.values) {
        final existing = await _find(
          ownerId,
          seed.kind,
          seed.key,
          seed.categoryId,
          seed.walletId,
          seed.scope,
        );
        await _upsert(
          ownerId: ownerId,
          kind: seed.kind,
          key: seed.key,
          categoryId: seed.categoryId,
          walletId: seed.walletId,
          scope: seed.scope,
          privacyMode: existing?.privacyMode ?? seed.privacyMode,
          useCount: existing == null || seed.useCount > existing.useCount
              ? seed.useCount
              : existing.useCount,
          lastUsedAt:
              existing == null || seed.lastUsedAt.isAfter(existing.lastUsedAt)
              ? seed.lastUsedAt
              : existing.lastUsedAt,
        );
      }
    });
  }

  Future<List<DescriptionHint>> forOwner(String ownerId) async {
    final rows = await (database.select(
      database.localDescriptionHints,
    )..where((t) => t.ownerId.equals(ownerId))).get();
    return [
      for (final row in rows)
        DescriptionHint(
          kind: row.kind,
          descriptionKey: row.descriptionKey,
          categoryId: row.categoryId,
          walletId: row.walletId,
          scope: row.scope,
          privacyMode: row.privacyMode,
          useCount: row.useCount,
          lastUsedAt: row.lastUsedAt,
        ),
    ];
  }

  Future<LocalDescriptionHint?> _find(
    String ownerId,
    String kind,
    String key,
    String categoryId,
    String walletId,
    String scope,
  ) =>
      (database.select(database.localDescriptionHints)..where(
            (t) =>
                t.ownerId.equals(ownerId) &
                t.kind.equals(kind) &
                t.descriptionKey.equals(key) &
                t.categoryId.equals(categoryId) &
                t.walletId.equals(walletId) &
                t.scope.equals(scope),
          ))
          .getSingleOrNull();

  Future<void> _upsert({
    required String ownerId,
    required String kind,
    required String key,
    required String categoryId,
    required String walletId,
    required String scope,
    required String privacyMode,
    required int useCount,
    required DateTime lastUsedAt,
  }) => database
      .into(database.localDescriptionHints)
      .insertOnConflictUpdate(
        LocalDescriptionHintsCompanion.insert(
          ownerId: ownerId,
          kind: kind,
          descriptionKey: key,
          categoryId: categoryId,
          walletId: walletId,
          scope: scope,
          privacyMode: privacyMode,
          useCount: Value(useCount),
          lastUsedAt: lastUsedAt,
        ),
      );
}

class _SeedHint {
  const _SeedHint({
    required this.kind,
    required this.key,
    required this.categoryId,
    required this.walletId,
    required this.scope,
    required this.privacyMode,
    required this.useCount,
    required this.lastUsedAt,
  });

  final String kind, key, categoryId, walletId, scope, privacyMode;
  final int useCount;
  final DateTime lastUsedAt;

  String get identity => '$kind|$key|$categoryId|$walletId|$scope';

  _SeedHint combine(_SeedHint other) => _SeedHint(
    kind: kind,
    key: key,
    categoryId: categoryId,
    walletId: walletId,
    scope: scope,
    privacyMode: privacyMode,
    useCount: useCount + other.useCount,
    lastUsedAt: other.lastUsedAt.isAfter(lastUsedAt)
        ? other.lastUsedAt
        : lastUsedAt,
  );
}

final descriptionHintStoreProvider = Provider<DescriptionHintStore>(
  (ref) => DescriptionHintStore(ref.watch(appDatabaseProvider)),
);

/// Pulls the user's own history from the server at most once a day per
/// user. A failed fetch (offline) leaves the seed due for the next attempt.
class DescriptionHintSeeder {
  DescriptionHintSeeder({
    required this.store,
    required this.preferences,
    required this.fetch,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const interval = Duration(hours: 24);
  static String keyFor(String ownerId) => 'hints.lastSeedAt.$ownerId';

  final DescriptionHintStore store;
  final ThemePreferences preferences;
  final Future<List<Map<String, dynamic>>> Function() fetch;
  final DateTime Function() _clock;

  Future<bool> seedIfDue(String ownerId) async {
    final now = _clock();
    final last = DateTime.tryParse(
      await preferences.read(keyFor(ownerId)) ?? '',
    );
    if (last != null &&
        now.difference(last) < interval &&
        // An account switch wipes the cache; reseed even if seeded today.
        (await store.forOwner(ownerId)).isNotEmpty) {
      return false;
    }
    final List<Map<String, dynamic>> rows;
    try {
      rows = await fetch();
    } catch (_) {
      AppLogger.info(
        'Description hint seed skipped; will retry',
        name: 'bekara.hints',
      );
      return false;
    }
    await store.mergeSeed(ownerId, rows);
    await preferences.write(keyFor(ownerId), now.toIso8601String());
    return true;
  }
}
