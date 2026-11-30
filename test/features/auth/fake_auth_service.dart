import 'dart:async';

import 'package:bekara/features/auth/data/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState;

/// In-memory [AuthService] for widget tests. Records every call in [calls];
/// set an `...Error` field to make that call throw.
class FakeAuthService implements AuthService {
  FakeAuthService({this.userId, this.email});

  String? userId;
  String? email;
  bool signUpNeedsConfirmation = true;
  Object? signInError;
  Object? verifyError;
  Object? resendError;
  Object? resetError;
  Object? reauthError;
  Object? updateError;
  final calls = <String>[];
  final _events = StreamController<AuthState>.broadcast();

  void _signedIn(String address) {
    userId = 'user-$address';
    email = address;
    _events.add(AuthState(AuthChangeEvent.signedIn, null));
  }

  /// Simulates Supabase restoring a persisted session after start-up.
  void restoreSession(String address) => _signedIn(address);

  Future<void> _maybeThrow(Object? error) async {
    if (error != null) throw error;
  }

  @override
  Stream<AuthState> get authStateChanges => _events.stream;

  @override
  String? get currentUserId => userId;

  @override
  String? get currentEmail => email;

  @override
  bool get hasSession => userId != null;

  @override
  Future<void> signIn(String address, String password) async {
    calls.add('signIn:$address:$password');
    await _maybeThrow(signInError);
    _signedIn(address);
  }

  @override
  Future<bool> signUp(String name, String address, String password) async {
    calls.add('signUp:$name:$address');
    if (!signUpNeedsConfirmation) _signedIn(address);
    return signUpNeedsConfirmation;
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    userId = null;
    email = null;
    _events.add(AuthState(AuthChangeEvent.signedOut, null));
  }

  @override
  Future<void> resetPassword(String address) async {
    calls.add('resetPassword:$address');
    await _maybeThrow(resetError);
  }

  @override
  Future<void> verifySignupCode(String address, String code) async {
    calls.add('verifySignup:$address:$code');
    await _maybeThrow(verifyError);
    _signedIn(address);
  }

  @override
  Future<void> verifyRecoveryCode(String address, String code) async {
    calls.add('verifyRecovery:$address:$code');
    await _maybeThrow(verifyError);
    _signedIn(address);
  }

  @override
  Future<void> resendSignupCode(String address) async {
    calls.add('resendSignup:$address');
    await _maybeThrow(resendError);
  }

  @override
  Future<void> updatePassword(String password) async {
    calls.add('updatePassword:$password');
    await _maybeThrow(updateError);
  }

  @override
  Future<void> reauthenticate(String address, String password) async {
    calls.add('reauthenticate:$address:$password');
    await _maybeThrow(reauthError);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
