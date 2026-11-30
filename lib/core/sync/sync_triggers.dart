import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sync_providers.dart';

/// Starts a sync when the signed-in home opens, when the app comes back to
/// the foreground, and when the network comes back.
class SyncTriggers extends ConsumerStatefulWidget {
  const SyncTriggers({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SyncTriggers> createState() => _SyncTriggersState();
}

class _SyncTriggersState extends ConsumerState<SyncTriggers>
    with WidgetsBindingObserver {
  StreamSubscription<bool>? _connectivity;
  bool? _online;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivity = ref.read(connectivityChangesProvider).listen((online) {
      final wasOnline = _online;
      _online = online;
      if (!online) {
        ref.read(syncEngineProvider)?.markOffline();
      } else if (wasOnline == false) {
        _sync();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  void _sync() {
    if (!mounted) return;
    unawaited(ref.read(syncEngineProvider)?.requestSync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivity?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
