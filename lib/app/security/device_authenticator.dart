import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Asks the device to verify the user (biometrics, or the device PIN/pattern).
abstract class DeviceAuthenticator {
  /// Whether the device has biometrics or a screen lock to authenticate with.
  /// Returns null when that could not be determined (error): callers must not
  /// treat unknown as "no screen lock".
  Future<bool?> isAvailable();

  /// Returns true only when the user passed verification.
  Future<bool> authenticate(String reason);
}

class LocalAuthAuthenticator implements DeviceAuthenticator {
  LocalAuthAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool?> isAvailable() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return null;
    }
  }

  // local_auth 3.x replaced AuthenticationOptions(biometricOnly, stickyAuth)
  // with the named arguments biometricOnly / persistAcrossBackgrounding.
  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      // LocalAuthException (cancelled, locked out, not enrolled, ...).
      return false;
    }
  }
}

class FakeAuthenticator implements DeviceAuthenticator {
  FakeAuthenticator({
    this.available = true,
    this.result = true,
    this.hang = false,
  });

  /// null simulates an error while checking availability.
  bool? available;

  /// When true, isAvailable never completes.
  bool hang;
  bool result;
  int calls = 0;

  @override
  Future<bool?> isAvailable() {
    if (hang) return Completer<bool?>().future;
    return Future.value(available);
  }

  @override
  Future<bool> authenticate(String reason) async {
    calls++;
    return result;
  }
}

final deviceAuthenticatorProvider = Provider<DeviceAuthenticator>(
  (_) => FakeAuthenticator(available: false),
);
