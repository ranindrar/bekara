import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  const AuthService(this.client);

  final SupabaseClient client;

  Stream<AuthState> get authStateChanges => client.auth.onAuthStateChange;

  /// Id of the signed-in user, or null when there is no session.
  String? get currentUserId => client.auth.currentSession?.user.id;

  /// Email of the signed-in user, or null when there is no session.
  String? get currentEmail => client.auth.currentUser?.email;

  bool get hasSession => client.auth.currentSession != null;

  Future<void> signIn(String email, String password) =>
      client.auth.signInWithPassword(email: email.trim(), password: password);

  /// Returns true when the account still needs its email confirmed (no
  /// session yet): the app then asks for the 8-digit code.
  Future<bool> signUp(String name, String email, String password) async {
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'display_name': name.trim()},
    );
    // With email confirmation on, Supabase hides existing accounts behind a
    // user without identities instead of an error; no code is sent then.
    if (response.session == null &&
        response.user?.identities?.isEmpty == true) {
      throw const AuthException(
        'User already registered',
        code: 'user_already_exists',
      );
    }
    return response.session == null;
  }

  Future<void> signOut() => client.auth.signOut();

  /// Sends the password-reset email (with a code). Also used to resend it.
  Future<void> resetPassword(String email) =>
      client.auth.resetPasswordForEmail(email.trim());

  /// Confirms a new account with the emailed code; creates a session.
  Future<void> verifySignupCode(String email, String code) => client.auth
      .verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.signup);

  /// Verifies a password-reset code; creates a temporary recovery session.
  Future<void> verifyRecoveryCode(String email, String code) =>
      client.auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: OtpType.recovery,
      );

  Future<void> resendSignupCode(String email) =>
      client.auth.resend(email: email.trim(), type: OtpType.signup);

  Future<void> updatePassword(String password) =>
      client.auth.updateUser(UserAttributes(password: password));

  /// Checks the current password by signing in again with it.
  Future<void> reauthenticate(String email, String password) =>
      client.auth.signInWithPassword(email: email.trim(), password: password);
}
