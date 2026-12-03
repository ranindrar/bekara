import 'package:bekara/app/theme.dart';
import 'package:bekara/features/settings/presentation/settings_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ThemeData _theme() => buildAppTheme(paletteFor(BekaraThemeId.jingga));

const _profile = ProfileSummary(
  name: 'Rani Putri',
  email: 'rani@contoh.test',
  householdLabel: 'Keluarga · Pemilik',
);

Widget _settings({void Function(String)? on, VoidCallback? onInvitePartner}) {
  VoidCallback call(String name) =>
      () => on?.call(name);
  return MaterialApp(
    theme: _theme(),
    home: Scaffold(
      body: SettingsTab(
        profile: _profile,
        onProfile: call('profile'),
        onWallets: call('wallets'),
        onCategory: call('category'),
        onPeriod: call('period'),
        onTheme: call('theme'),
        onSecurity: call('security'),
        onNotifications: call('notifications'),
        onBackup: call('backup'),
        onAbout: call('about'),
        onLogout: call('logout'),
        onInvitePartner: onInvitePartner,
      ),
    ),
  );
}

void main() {
  testWidgets('settings lists entries in order and fires callbacks', (t) async {
    final calls = <String>[];
    await t.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      _settings(on: calls.add, onInvitePartner: () => calls.add('invite')),
    );

    const order = [
      'Rani Putri',
      'KEUANGAN',
      'Dompet',
      'Kategori',
      'Periode & tanggal gajian',
      'Notifikasi',
      'KELUARGA',
      'Undang pasangan',
      'TAMPILAN & KEAMANAN',
      'Tema tampilan',
      'Keamanan',
      'DATA',
      'Backup/CSV',
      'LAINNYA',
      'Tentang & pembaruan',
      'Keluar',
    ];
    final ys = [for (final s in order) t.getTopLeft(find.text(s)).dy];
    expect([...ys]..sort(), ys);
    expect(find.text('Cash Flow'), findsNothing);
    expect(find.text('Laporan'), findsNothing);
    expect(
      find.text('Tagihan kredit, tagihan rutin, pengingat catat'),
      findsOneWidget,
    );
    expect(find.text('Tambah dompet dan cocokkan saldo'), findsOneWidget);

    for (final s in order.where((s) => s != s.toUpperCase())) {
      await t.tap(find.text(s));
    }
    expect(calls, [
      'profile',
      'wallets',
      'category',
      'period',
      'notifications',
      'invite',
      'theme',
      'security',
      'backup',
      'about',
      'logout',
    ]);
  });

  testWidgets('profile card is the first entry and opens profile', (t) async {
    final calls = <String>[];
    await t.pumpWidget(_settings(on: calls.add));

    expect(find.text('RP'), findsOneWidget);
    expect(find.text('rani@contoh.test'), findsOneWidget);
    expect(find.text('Keluarga · Pemilik'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Rani Putri')).dy,
      lessThan(t.getTopLeft(find.text('Dompet')).dy),
    );
    await t.tap(find.text('Rani Putri'));
    expect(calls, ['profile']);
  });

  testWidgets('settings hides invite entry when not allowed', (t) async {
    await t.pumpWidget(_settings());
    expect(find.text('Undang pasangan'), findsNothing);
  });

  testWidgets('invite entry sits in Keluarga, between Keuangan and Tampilan', (
    t,
  ) async {
    var invited = 0;
    await t.pumpWidget(_settings(onInvitePartner: () => invited++));
    final invite = t.getTopLeft(find.text('Undang pasangan')).dy;
    expect(invite, greaterThan(t.getTopLeft(find.text('Kategori')).dy));
    expect(invite, lessThan(t.getTopLeft(find.text('Tema tampilan')).dy));
    await t.tap(find.text('Undang pasangan'));
    expect(invited, 1);
  });

  testWidgets('Keluar calls onLogout and Periode row carries the Baru pill', (
    t,
  ) async {
    final calls = <String>[];
    await t.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(_settings(on: calls.add));
    expect(find.text('Baru'), findsOneWidget);
    await t.tap(find.text('Keluar'));
    expect(calls, ['logout']);
  });
}
