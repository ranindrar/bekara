import 'package:bekara/app/security/app_lock_controller.dart';
import 'package:bekara/app/security/device_authenticator.dart';
import 'package:bekara/app/security/lock_gate.dart';
import 'package:bekara/app/security/recents_privacy.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/auth/data/auth_service.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/ui/bekara_logo.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _secret = 'Rp 28.080.000';

class _FakeAuthService implements AuthService {
  int signOuts = 0;
  bool fail = false;

  /// Simulates a sign-out call that returns but leaves the session in place.
  bool keepSession = false;
  bool _session = true;

  @override
  bool get hasSession => _session;

  @override
  String? get currentUserId => _session ? 'me' : null;

  @override
  Future<void> signOut() async {
    signOuts++;
    if (fail) throw Exception('offline');
    if (!keepSession) _session = false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRecents implements RecentsPrivacy {
  final calls = <bool>[];

  @override
  Future<void> setScreenshotEnabled(bool enabled) async => calls.add(enabled);
}

class _Counted extends StatefulWidget {
  const _Counted();
  static int inits = 0;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    _Counted.inits++;
  }

  @override
  Widget build(BuildContext context) => const Text(_secret);
}

Future<ProviderContainer> _pump(
  WidgetTester t, {
  required AppLockState initial,
  FakeAuthenticator? auth,
  AuthService? authService,
  RecentsPrivacy? recents,
  AppDatabase? database,
}) async {
  final db = database ?? AppDatabase(NativeDatabase.memory());
  if (database == null) addTearDown(db.close);
  final container = ProviderContainer(
    overrides: [
      themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
      deviceAuthenticatorProvider.overrideWithValue(
        auth ?? FakeAuthenticator(),
      ),
      initialAppLockStateProvider.overrideWithValue(initial),
      authServiceProvider.overrideWithValue(authService),
      appDatabaseProvider.overrideWithValue(db),
      if (recents != null) recentsPrivacyProvider.overrideWithValue(recents),
    ],
  );
  addTearDown(container.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
        builder: (context, child) => LockGate(child: child!),
        home: const Scaffold(body: _Counted()),
      ),
    ),
  );
  return container;
}

const _locked = AppLockState(enabled: true, locked: true, available: true);
const _enabled = AppLockState(
  enabled: true,
  timeout: Duration.zero,
  available: true,
);

Future<void> _lifecycle(WidgetTester t, List<AppLifecycleState> states) async {
  for (final s in states) {
    t.binding.handleAppLifecycleStateChanged(s);
    await t.pump();
  }
}

void main() {
  setUp(() => _Counted.inits = 0);

  testWidgets('locked state hides app content entirely', (t) async {
    await _pump(t, initial: _locked, auth: FakeAuthenticator(result: false));
    await t.pump();
    expect(find.text(_secret), findsNothing);
    expect(find.byType(_Counted), findsNothing);
    expect(_Counted.inits, 0);
    expect(find.text('Bekara terkunci'), findsOneWidget);
    expect(find.text('Buka kunci'), findsOneWidget);
    expect(find.byType(BekaraLogo), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(find.text('Keluar dari akun'), findsOneWidget);
  });

  testWidgets('lock screen asks for authentication once when shown', (t) async {
    final auth = FakeAuthenticator(result: false);
    await _pump(t, initial: _locked, auth: auth);
    await t.pumpAndSettle();
    await t.pump();
    expect(auth.calls, 1);
    expect(find.text('Bekara terkunci'), findsOneWidget);
  });

  testWidgets('successful unlock reveals content', (t) async {
    final auth = FakeAuthenticator(result: false);
    await _pump(t, initial: _locked, auth: auth);
    await t.pumpAndSettle();
    auth.result = true;
    await t.tap(find.text('Buka kunci'));
    await t.pumpAndSettle();
    expect(find.text(_secret), findsOneWidget);
    expect(find.text('Bekara terkunci'), findsNothing);
    expect(auth.calls, 2);
  });

  testWidgets('failed unlock stays locked', (t) async {
    final auth = FakeAuthenticator(result: false);
    await _pump(t, initial: _locked, auth: auth);
    await t.pumpAndSettle();
    await t.tap(find.text('Buka kunci'));
    await t.pumpAndSettle();
    expect(find.text(_secret), findsNothing);
    expect(find.text('Bekara terkunci'), findsOneWidget);
    expect(auth.calls, 2);
  });

  testWidgets('sign out from lock screen releases the lock', (t) async {
    final service = _FakeAuthService();
    final c = await _pump(
      t,
      initial: _locked,
      auth: FakeAuthenticator(result: false),
      authService: service,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(service.signOuts, 1);
    expect(find.text('Bekara terkunci'), findsNothing);
    expect(c.read(appLockControllerProvider).enabled, isTrue);
  });

  testWidgets('sign out is refused while changes are unsent', (t) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    Future<void> pending(String reference, String owner) => db
        .into(db.pendingMutations)
        .insert(
          PendingMutationsCompanion.insert(
            clientReferenceId: reference,
            operation: 'post_transaction',
            payloadJson: '{"params":{}}',
            ownerUserId: Value(owner),
          ),
        );
    await pending('r1', 'me');
    await pending('r2', 'me');
    await pending('other', 'partner');
    final service = _FakeAuthService();
    final auth = FakeAuthenticator(result: false);
    await _pump(
      t,
      initial: _locked,
      auth: auth,
      authService: service,
      database: db,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();

    expect(service.signOuts, 0);
    expect(find.text('Belum bisa keluar'), findsOneWidget);
    expect(
      find.text(
        'Ada 2 transaksi belum terkirim. Buka kunci dan sambungkan '
        'internet dulu agar tidak hilang.',
      ),
      findsOneWidget,
    );
    expect(find.text(_secret), findsNothing);

    // "Buka kunci" still works, so the changes can be sent.
    auth.result = true;
    await t.tap(find.text('Buka kunci'));
    await t.pumpAndSettle();
    expect(find.text(_secret), findsOneWidget);
    expect(service.signOuts, 0);
  });

  testWidgets('refused changes on the lock screen ask to fix them', (t) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.pendingMutations)
        .insert(
          PendingMutationsCompanion.insert(
            clientReferenceId: 'r1',
            operation: 'post_transaction',
            payloadJson: '{"params":{}}',
            ownerUserId: const Value('me'),
            syncStatus: const Value('SYNC_FAILED'),
          ),
        );
    final service = _FakeAuthService();
    await _pump(
      t,
      initial: _locked,
      auth: FakeAuthenticator(result: false),
      authService: service,
      database: db,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(service.signOuts, 0);
    expect(
      find.text(
        'Ada 1 perubahan ditolak server. Buka kunci, lalu ubah atau buang '
        'dulu di tab Transaksi.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('failed sign out keeps the lock', (t) async {
    final service = _FakeAuthService()..fail = true;
    await _pump(
      t,
      initial: _locked,
      auth: FakeAuthenticator(result: false),
      authService: service,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(service.signOuts, 1);
    expect(find.text(_secret), findsNothing);
    expect(find.text('Bekara terkunci'), findsOneWidget);
  });

  testWidgets('sign out that leaves the session keeps the lock', (t) async {
    final service = _FakeAuthService()..keepSession = true;
    await _pump(
      t,
      initial: _locked,
      auth: FakeAuthenticator(result: false),
      authService: service,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(service.signOuts, 1);
    expect(find.text(_secret), findsNothing);
    expect(find.text('Bekara terkunci'), findsOneWidget);
    // The button is usable again for another try.
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(service.signOuts, 2);
  });

  testWidgets('without an auth service sign out keeps the lock', (t) async {
    await _pump(t, initial: _locked, auth: FakeAuthenticator(result: false));
    await t.pumpAndSettle();
    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(find.text(_secret), findsNothing);
    expect(find.text('Bekara terkunci'), findsOneWidget);
  });

  testWidgets('paused lifecycle shows privacy cover when enabled', (t) async {
    await _pump(t, initial: _enabled);
    expect(find.byType(PrivacyCover), findsNothing);

    await _lifecycle(t, [AppLifecycleState.inactive]);
    expect(find.byType(PrivacyCover), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PrivacyCover),
        matching: find.byType(BekaraLogo),
      ),
      findsOneWidget,
    );

    await _lifecycle(t, [AppLifecycleState.hidden, AppLifecycleState.paused]);
    expect(find.byType(PrivacyCover), findsOneWidget);

    await _lifecycle(t, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
  });

  testWidgets('privacy cover keeps content state and lifts on resume', (
    t,
  ) async {
    await _pump(
      t,
      initial: _enabled.copyWith(timeout: const Duration(hours: 1)),
    );
    await _lifecycle(t, [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(find.byType(PrivacyCover), findsNothing);
    expect(find.text(_secret), findsOneWidget);
    expect(_Counted.inits, 1);
  });

  testWidgets('no privacy cover when lock is disabled', (t) async {
    await _pump(t, initial: const AppLockState(available: true));
    await _lifecycle(t, [AppLifecycleState.inactive]);
    expect(find.byType(PrivacyCover), findsNothing);
    expect(find.text(_secret), findsOneWidget);
    await _lifecycle(t, [AppLifecycleState.resumed]);
  });

  testWidgets('returning after the timeout locks the app', (t) async {
    await _pump(t, initial: _enabled, auth: FakeAuthenticator(result: false));
    await _lifecycle(t, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await t.pumpAndSettle();
    expect(find.text(_secret), findsNothing);
    expect(find.text('Bekara terkunci'), findsOneWidget);
  });

  testWidgets('recents screenshot follows the lock setting', (t) async {
    final recents = _FakeRecents();
    final c = await _pump(t, initial: _enabled, recents: recents);
    expect(recents.calls, [false]);
    await c.read(appLockControllerProvider.notifier).setEnabled(false);
    await t.pump();
    expect(recents.calls, [false, true]);
    await c.read(appLockControllerProvider.notifier).setEnabled(true);
    await t.pump();
    expect(recents.calls, [false, true, false]);
  });

  testWidgets('recents screenshot stays allowed without a lock', (t) async {
    final recents = _FakeRecents();
    await _pump(
      t,
      initial: const AppLockState(available: true),
      recents: recents,
    );
    expect(recents.calls, [true]);
  });
}
