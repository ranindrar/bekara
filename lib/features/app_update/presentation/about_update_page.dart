import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../ui/bekara_logo.dart';
import '../application/app_update_providers.dart';
import '../domain/app_release.dart';
import 'update_gate.dart';

class AboutUpdatePage extends ConsumerWidget {
  const AboutUpdatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final installed = ref.watch(installedVersionProvider).valueOrNull;
    final status = ref.watch(updateStatusProvider);
    final checking = status.isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang & pembaruan')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Center(child: BekaraLogo(size: 72, showWordmark: true)),
          const SizedBox(height: 12),
          if (installed != null)
            Text(
              'Versi ${installed.version} (build ${installed.build})',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted),
            ),
          const SizedBox(height: 28),
          if (checking)
            const Center(child: CircularProgressIndicator())
          else
            _StatusSection(status: status.valueOrNull),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: checking
                ? null
                : () => ref.invalidate(updateStatusProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Cek pembaruan'),
          ),
        ],
      ),
    );
  }
}

class _StatusSection extends StatelessWidget {
  const _StatusSection({required this.status});

  final UpdateStatus? status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = this.status;
    final release = status?.release;
    if (status == null || status.checkFailed) {
      return Text(
        'Tidak bisa memeriksa pembaruan. Periksa koneksi.',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.error),
      );
    }
    if (status.decision == UpdateDecision.none || release == null) {
      return Text(
        'Bekara sudah versi terbaru',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.ink, fontWeight: FontWeight.w600),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Versi ${release.version} tersedia',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: p.ink,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (release.notes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            release.notes,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted),
          ),
        ],
        const SizedBox(height: 16),
        UpdateActionPanel(release: release),
      ],
    );
  }
}
