import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/household/presentation/household_gate.dart';
import '../database/local_data_owner.dart';
import '../providers/core_providers.dart';
import 'sync_engine.dart';
import 'sync_transport.dart';

final syncTransportProvider = Provider<SyncTransport?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : SupabaseSyncTransport(client);
});

/// `true` when the phone has a network connection. Empty by default (tests,
/// local-only mode); the app bootstrap overrides it with `connectivity_plus`.
final connectivityChangesProvider = Provider<Stream<bool>>(
  (ref) => const Stream.empty(),
);

/// The sync engine of the signed-in user (null when signed out or without a
/// server). A new engine is made for every account, so a sync started for
/// the previous account stops writing once it is disposed.
final syncEngineProvider = Provider<SyncEngine?>((ref) {
  final transport = ref.watch(syncTransportProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (transport == null || userId == null) return null;
  final engine = SyncEngine(
    db: ref.watch(appDatabaseProvider),
    transport: transport,
    scope: () async {
      if (ref.read(currentUserIdProvider) != userId) return null;
      // The local tables must belong to this account before anything is
      // pushed or pulled.
      await ref.read(localDataOwnerProvider.future);
      final household = (await ref.read(
        householdContextProvider.future,
      )).householdId;
      if (household == null) return null;
      return SyncScope(userId: userId, householdId: household);
    },
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final engine = ref.watch(syncEngineProvider);
  if (engine == null) return Stream.value(const SyncStatus());
  return engine.status(
    userId: ref.watch(currentUserIdProvider),
    householdId: ref.watch(householdContextProvider).valueOrNull?.householdId,
  );
});
