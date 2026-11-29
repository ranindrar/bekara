import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../ui/bekara_logo.dart';
import '../application/app_update_providers.dart';
import '../data/apk_installer.dart';
import '../domain/app_release.dart';
import 'update_installer_controller.dart';

/// Sits in MaterialApp.builder, inside LockGate. Offers a newer release once
/// per app start, and blocks the app when the installed build is below
/// `min_build`.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> {
  @override
  Widget build(BuildContext context) {
    final status = ref.watch(updateStatusProvider).valueOrNull;
    final release = status?.release;
    final decision = status?.decision ?? UpdateDecision.none;

    if (decision == UpdateDecision.required && release != null) {
      return _RequiredUpdateScreen(release: release);
    }
    final showPrompt =
        decision == UpdateDecision.optional &&
        release != null &&
        ref.watch(dismissedUpdateBuildProvider) != release.build;
    // The child keeps the same position in the tree whether or not the
    // prompt shows, so dismissing it never resets navigation.
    return Stack(
      children: [
        widget.child,
        if (showPrompt)
          _UpdatePrompt(
            release: release,
            // The download, if any, carries on; About shows its progress.
            onLater: () =>
                ref.read(dismissedUpdateBuildProvider.notifier).state =
                    release.build,
          ),
      ],
    );
  }
}

class _UpdatePrompt extends StatelessWidget {
  const _UpdatePrompt({required this.release, required this.onLater});

  final AppRelease release;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black54,
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: p.card,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Versi ${release.version} tersedia',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                      if (release.notes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          release.notes,
                          style: TextStyle(fontSize: 14, color: p.muted),
                        ),
                      ],
                      const SizedBox(height: 16),
                      UpdateActionPanel(release: release, onLater: onLater),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RequiredUpdateScreen extends StatelessWidget {
  const _RequiredUpdateScreen({required this.release});

  final AppRelease release;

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
                  'Perlu pembaruan',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Versi ini sudah tidak didukung. Perbarui ke versi '
                  '${release.version} untuk lanjut memakai Bekara.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
                if (release.notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    release.notes,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: p.ink),
                  ),
                ],
                const SizedBox(height: 28),
                UpdateActionPanel(release: release),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Perbarui" button that turns into download progress, installer hint or
/// an error with "Coba lagi". Shared by the prompt, the required screen and
/// the about page.
class UpdateActionPanel extends ConsumerWidget {
  const UpdateActionPanel({required this.release, this.onLater, super.key});

  final AppRelease release;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final progress = ref.watch(updateInstallerControllerProvider);
    void start() =>
        ref.read(updateInstallerControllerProvider.notifier).start(release);

    final Widget body = switch (progress) {
      Downloading(:final percent) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(value: percent / 100),
          const SizedBox(height: 8),
          Text(
            'Mengunduh $percent%',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted),
          ),
        ],
      ),
      Installing() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Ikuti petunjuk pemasangan dari Android.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted),
          ),
          // The system installer can be cancelled without telling us.
          TextButton(onPressed: start, child: const Text('Coba lagi')),
        ],
      ),
      InstallFailed(:final message) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.error),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: start, child: const Text('Coba lagi')),
        ],
      ),
      null => FilledButton.icon(
        onPressed: start,
        icon: const Icon(Icons.system_update_outlined),
        label: const Text('Perbarui'),
      ),
    };

    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          body,
          if (onLater != null)
            TextButton(onPressed: onLater, child: const Text('Nanti')),
        ],
      ),
    );
  }
}
