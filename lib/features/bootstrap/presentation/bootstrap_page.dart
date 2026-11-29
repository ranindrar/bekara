import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../ui/ui.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../household/domain/household_context.dart';
import '../../household/presentation/invite_partner_sheet.dart';

class BootstrapPage extends ConsumerWidget {
  const BootstrapPage({super.key, this.householdContext});

  final HouseholdContext? householdContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final environment = ref.watch(appEnvironmentProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bekara')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              householdContext == null
                  ? 'Fondasi aplikasi siap'
                  : 'Halo, ${householdContext!.displayName}',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.palette.ink,
              ),
            ),
            const SizedBox(height: 12),
            if (householdContext != null) ...[
              Text('Keluarga ${householdContext!.householdName} sudah aktif.'),
              const SizedBox(height: 12),
              if (householdContext!.isOwner)
                OutlinedButton.icon(
                  onPressed: () => showInvitePartnerSheet(context, ref),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Undang pasangan'),
                ),
              const SizedBox(height: 12),
            ],
            const Text(
              'Aplikasi akan membantu suami dan istri melihat kondisi keuangan pribadi dan keluarga tanpa menghitung transfer internal sebagai pengeluaran.',
            ),
            const SizedBox(height: 24),
            _StatusCard(
              icon: Icons.phone_android,
              title: 'Database offline',
              description:
                  'Drift/SQLite aktif untuk cache dan antrean sinkronisasi.',
              ready: true,
            ),
            const SizedBox(height: 12),
            _StatusCard(
              icon: Icons.cloud_outlined,
              title: 'Supabase',
              description: environment.hasSupabaseConfiguration
                  ? 'Konfigurasi Supabase ditemukan.'
                  : 'Belum dikonfigurasi. Aplikasi tetap dapat dibuka secara lokal.',
              ready: environment.hasSupabaseConfiguration,
            ),
            const SizedBox(height: 24),
            const Text(
              'Langkah berikutnya: autentikasi dan pembuatan household.',
            ),
            if (environment.hasSupabaseConfiguration) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ref.read(authServiceProvider)?.signOut(),
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.ready,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Card(
      child: ListTile(
        leading: IconTile(icon),
        title: Text(
          title,
          style: TextStyle(fontWeight: FontWeight.w700, color: p.ink),
        ),
        subtitle: Text(description, style: TextStyle(color: p.muted)),
        trailing: Icon(
          ready ? Icons.check_circle : Icons.info_outline,
          color: ready ? p.income : p.accent,
        ),
      ),
    );
  }
}
