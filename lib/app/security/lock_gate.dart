import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/local_data_owner.dart';
import '../../core/providers/core_providers.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../ui/ui.dart';
import '../theme.dart';
import 'app_lock_controller.dart';
import 'recents_privacy.dart';

/// Sits above the router (MaterialApp.builder). While locked it renders the
/// [LockScreen] instead of the app, so no financial data is ever built. While
/// the app is leaving the foreground with the lock on, a [PrivacyCover] hides
/// the content from the recent-apps snapshot.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _covered = _isBackground(WidgetsBinding.instance.lifecycleState);
    _syncRecents(ref.read(appLockControllerProvider).enabled);
  }

  /// With the lock on, Android must not keep a recent-apps screenshot.
  void _syncRecents(bool lockEnabled) =>
      ref.read(recentsPrivacyProvider).setScreenshotEnabled(!lockEnabled);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static bool _isBackground(AppLifecycleState? s) =>
      s == AppLifecycleState.inactive ||
      s == AppLifecycleState.hidden ||
      s == AppLifecycleState.paused;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(appLockControllerProvider.notifier);
    if (state == AppLifecycleState.paused) {
      controller.onPaused(DateTime.now());
    } else if (state == AppLifecycleState.resumed) {
      controller.onResumed(DateTime.now());
    }
    final covered = _isBackground(state);
    if (covered != _covered) setState(() => _covered = covered);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appLockControllerProvider.select((s) => s.enabled), (
      previous,
      next,
    ) {
      if (previous != next) _syncRecents(next);
    });
    final lock = ref.watch(appLockControllerProvider);
    // Fail closed: any locked state replaces the app, whatever `enabled` is.
    if (lock.locked) return const LockScreen();
    // Keep the Stack shape fixed so toggling the cover never rebuilds the
    // app's element tree (and loses its navigation/form state).
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_covered && lock.enabled) const PrivacyCover(),
      ],
    );
  }
}

/// Opaque logo layer shown over the app while it is in the background.
class PrivacyCover extends StatelessWidget {
  const PrivacyCover({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.palette.background,
      child: const Center(child: BekaraLogo(size: 104)),
    );
  }
}

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _signingOut = false;

  /// Unsent changes that blocked the last "Keluar dari akun" (0 = none).
  int _unsent = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlock();
    });
  }

  void _unlock() => ref.read(appLockControllerProvider.notifier).unlock();

  Future<void> _signOut() async {
    if (_signingOut) return;
    final service = ref.read(authServiceProvider);
    // No auth service: nothing to sign out of, so nothing may be released.
    if (service == null) return;
    setState(() => _signingOut = true);
    // Same guard as Keluar in Pengaturan: changes the server does not have
    // yet would be set aside on this phone. If they cannot be counted, stay
    // signed in rather than risk them.
    final userId = service.currentUserId;
    int unsent;
    try {
      unsent = userId == null
          ? 0
          : await unsentCountFor(ref.read(appDatabaseProvider), userId);
    } on Object {
      if (mounted) setState(() => _signingOut = false);
      return;
    }
    if (!mounted) return;
    if (unsent > 0) {
      // The lock screen sits above the Navigator, so no dialog: the reason
      // is shown in place, next to "Buka kunci".
      setState(() {
        _signingOut = false;
        _unsent = unsent;
      });
      return;
    }
    try {
      await service.signOut();
    } on Object {
      // Still signed in: keep the data locked.
      if (mounted) setState(() => _signingOut = false);
      return;
    }
    if (!mounted) return;
    // Release only once the session is really gone.
    if (service.hasSession) {
      setState(() => _signingOut = false);
      return;
    }
    ref.read(appLockControllerProvider.notifier).releaseAfterSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BekaraLogo(size: 88),
                const SizedBox(height: 20),
                Text(
                  'Bekara terkunci',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Gunakan sidik jari, wajah, atau kunci layar HP.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _signingOut ? null : _unlock,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Buka kunci'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _signingOut ? null : _signOut,
                  child: const Text('Keluar dari akun'),
                ),
                if (_unsent > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Belum bisa keluar',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ada $_unsent transaksi belum terkirim. Buka kunci dan '
                    'sambungkan internet dulu agar tidak hilang.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
