import 'dart:async';

import 'package:bekara/core/sync/sync_engine.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/core/sync/sync_triggers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingEngine implements SyncEngine {
  int requests = 0;
  int offline = 0;

  @override
  Future<void> requestSync() async => requests++;

  @override
  void markOffline() => offline++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('opening, resuming and reconnecting request a sync', (t) async {
    final engine = _CountingEngine();
    final network = StreamController<bool>.broadcast();
    addTearDown(network.close);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          syncEngineProvider.overrideWithValue(engine),
          connectivityChangesProvider.overrideWithValue(network.stream),
        ],
        child: const SyncTriggers(child: SizedBox()),
      ),
    );
    await t.pump();
    expect(engine.requests, 1);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(engine.requests, 2);

    network.add(true);
    await t.pump();
    expect(engine.requests, 2, reason: 'first report is not a change');

    network.add(false);
    await t.pump();
    expect(engine.offline, 1);
    network.add(true);
    await t.pump();
    expect(engine.requests, 3);
  });
}
