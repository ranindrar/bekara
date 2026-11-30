import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/auth_service.dart';
import '../domain/auth_errors.dart';

final authServiceProvider = Provider<AuthService?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : AuthService(client);
});

final authControllerProvider =
    StateNotifierProvider.autoDispose<AuthController, AsyncValue<void>>(
      (ref) => AuthController(ref.watch(authServiceProvider)),
    );

enum SignInOutcome { success, needsConfirmation, failed }

class AuthController extends StateNotifier<AsyncValue<void>> {
  AuthController(this._service) : super(const AsyncData(null));

  final AuthService? _service;

  /// An unconfirmed email is not an error: the caller opens the code screen.
  Future<SignInOutcome> signIn(String email, String password) async {
    state = const AsyncLoading();
    try {
      await _requiredService.signIn(email, password);
      state = const AsyncData(null);
      return SignInOutcome.success;
    } catch (error, stackTrace) {
      if (isEmailNotConfirmed(error)) {
        state = const AsyncData(null);
        return SignInOutcome.needsConfirmation;
      }
      state = AsyncError(error, stackTrace);
      return SignInOutcome.failed;
    }
  }

  /// True when the new account must confirm its email with a code.
  Future<bool> signUp(String name, String email, String password) =>
      _execute(() => _requiredService.signUp(name, email, password));

  AuthService get _requiredService =>
      _service ?? (throw StateError('Supabase belum dikonfigurasi'));

  Future<bool> _execute(Future<bool> Function() action) async {
    state = const AsyncLoading();
    try {
      final result = await action();
      state = const AsyncData(null);
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      return false;
    }
  }
}

/// Id of the signed-in user, kept current from auth events. User-scoped
/// providers watch it so a sign-out or account switch drops cached data.
final currentUserIdProvider = NotifierProvider<CurrentUserIdNotifier, String?>(
  CurrentUserIdNotifier.new,
);

class CurrentUserIdNotifier extends Notifier<String?> {
  @override
  String? build() {
    final service = ref.watch(authServiceProvider);
    if (service == null) return null;
    final subscription = service.authStateChanges.listen((_) {
      final id = service.currentUserId;
      if (id != state) state = id;
    });
    ref.onDispose(subscription.cancel);
    return service.currentUserId;
  }
}
