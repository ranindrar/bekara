import 'dart:async';

import 'package:bekara/app/security/app_lock_controller.dart';
import 'package:bekara/app/security/device_authenticator.dart';
import 'package:bekara/app/security/lock_gate.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/core/sync/sync_providers.dart';
import 'package:bekara/core/sync/sync_transport.dart';
import 'package:bekara/features/auth/data/auth_service.dart';
import 'package:bekara/features/auth/presentation/auth_controller.dart';
import 'package:bekara/features/auth/presentation/auth_gate.dart';
import 'package:bekara/features/credit/data/credit_service.dart';
import 'package:bekara/features/credit/presentation/credit_page.dart';
import 'package:bekara/features/finance/data/finance_service.dart';
import 'package:bekara/features/finance/presentation/finance_home_page.dart';
import 'package:bekara/features/finance/presentation/local_finance_providers.dart';
import 'package:bekara/features/household/data/household_service.dart';
import 'package:bekara/features/household/domain/household_context.dart';
import 'package:bekara/features/household/presentation/household_gate.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState;

const _suamiWallet = 'Dompet Rahasia Suami';
const _istriWallet = 'Dompet Istri';

class _FakeAuthService implements AuthService {
  _FakeAuthService(this.userId);

  String? userId;
  final _events = StreamController<AuthState>.broadcast();

  void signInAs(String id) {
    userId = id;
    _events.add(AuthState(AuthChangeEvent.signedIn, null));
  }

  @override
  Stream<AuthState> get authStateChanges => _events.stream;

  @override
  String? get currentUserId => userId;

  @override
  String? get currentEmail => userId == null ? null : '$userId@contoh.test';

  @override
  bool get hasSession => userId != null;

  @override
  Future<void> signOut() async {
    userId = null;
    _events.add(AuthState(AuthChangeEvent.signedOut, null));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHousehold implements HouseholdService {
  _FakeHousehold(this.auth);
  final _FakeAuthService auth;

  @override
  Future<HouseholdContext> getMyContext() async => HouseholdContext(
    displayName: auth.userId == 'suami' ? 'Suami' : 'Istri',
    householdId: 'h1',
    householdName: 'Rumah Demo',
    role: 'OWNER',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFinance implements FinanceService {
  @override
  Future<List<Map<String, dynamic>>> categories([String? direction]) async =>
      [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// sync_pull answers for whoever is signed in.
class _FakeTransport implements SyncTransport {
  _FakeTransport(this.auth);
  final _FakeAuthService auth;

  @override
  Future<dynamic> rpc(String function, Map<String, dynamic> params) async {
    if (function != 'sync_pull') throw UnimplementedError(function);
    final suami = auth.userId == 'suami';
    return {
      'transactions': <Map<String, dynamic>>[],
      'wallets': [
        if (suami)
          {
            'id': 'w-suami',
            'name': _suamiWallet,
            'walletType': 'CASH',
            'balance': '9990000',
            'isShared': false,
            'ownerId': 'suami',
            'partnerVisible': true,
            'active': true,
          }
        else
          {
            'id': 'w-istri',
            'name': _istriWallet,
            'walletType': 'CASH',
            'balance': '100000',
            'isShared': false,
            'ownerId': 'istri',
            'partnerVisible': true,
            'active': true,
          },
      ],
      'categories': <Map<String, dynamic>>[],
      'dashboard': {
        'totalBalance': suami ? '9990000' : '100000',
        'monthlyIncome': '0',
        'monthlyExpense': '0',
      },
      'nextCursor': 1,
      'hasMore': false,
      'snapshot': true,
    };
  }
}

class _FakeCredit implements CreditService {
  @override
  Future<Map<String, dynamic>> dashboard(String householdId) async => {
    'accounts': <Map<String, dynamic>>[],
  };

  @override
  Future<List<Map<String, dynamic>>> notifications() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ProviderContainer _container(_FakeAuthService auth, {AppLockState? lock}) {
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final container = ProviderContainer(
    overrides: [
      supabaseClientProvider.overrideWithValue(null),
      authServiceProvider.overrideWithValue(auth),
      appDatabaseProvider.overrideWithValue(database),
      themePreferencesProvider.overrideWithValue(InMemoryThemePreferences()),
      householdServiceProvider.overrideWithValue(_FakeHousehold(auth)),
      financeServiceProvider.overrideWithValue(_FakeFinance()),
      syncTransportProvider.overrideWithValue(_FakeTransport(auth)),
      creditServiceProvider.overrideWithValue(_FakeCredit()),
      deviceAuthenticatorProvider.overrideWithValue(
        FakeAuthenticator(result: false),
      ),
      if (lock != null) initialAppLockStateProvider.overrideWithValue(lock),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settleEvents() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('user-scoped providers reload for the newly signed-in user', () async {
    final auth = _FakeAuthService('suami');
    final c = _container(auth);
    c.listen(currentUserIdProvider, (_, _) {});

    expect(
      (await c.read(householdContextProvider.future)).displayName,
      'Suami',
    );
    c.listen(localWalletsProvider, (_, _) {});
    await c.read(syncEngineProvider)!.requestSync();
    await _settleEvents();
    final before = await c.read(localWalletsProvider.future);
    expect('$before', contains(_suamiWallet));

    await auth.signOut();
    await _settleEvents();
    auth.signInAs('istri');
    await _settleEvents();

    expect(
      (await c.read(householdContextProvider.future)).displayName,
      'Istri',
    );
    expect(
      '${await c.read(localWalletsProvider.future)}',
      isNot(contains(_suamiWallet)),
    );
    await c.read(syncEngineProvider)!.requestSync();
    await _settleEvents();
    final after = await c.read(localWalletsProvider.future);
    expect('$after', isNot(contains(_suamiWallet)));
    expect('$after', contains(_istriWallet));
  });

  testWidgets('sign out from lock screen, sign in as partner: no stale data', (
    t,
  ) async {
    // The Beranda is taller now: the wallet row sits below the 600px fold.
    t.view.physicalSize = const Size(800, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final auth = _FakeAuthService('suami');
    final c = _container(
      auth,
      lock: const AppLockState(
        enabled: true,
        timeout: Duration.zero,
        available: true,
      ),
    );
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: buildAppTheme(paletteFor(BekaraThemeId.jingga)),
          builder: (context, child) => LockGate(child: child!),
          home: const AuthGate(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Halo, Suami!'), findsOneWidget);
    expect(find.text(_suamiWallet), findsOneWidget);

    // Leave and come back: the "Langsung" timeout relocks.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('Bekara terkunci'), findsOneWidget);

    await t.tap(find.text('Keluar dari akun'));
    await t.pumpAndSettle();
    expect(find.text('Bekara terkunci'), findsNothing);
    expect(find.text('Halo, Suami!'), findsNothing);

    auth.signInAs('istri');
    await t.pumpAndSettle();
    expect(find.text('Halo, Istri!'), findsOneWidget);
    expect(find.text('Halo, Suami!'), findsNothing);
    expect(find.text(_suamiWallet), findsNothing);
    expect(find.text(_istriWallet), findsOneWidget);
    // Close the Drift streams and the database inside the test zone.
    await t.pumpWidget(const SizedBox.shrink());
    c.dispose();
    await t.pump(const Duration(milliseconds: 10));
  });
}
