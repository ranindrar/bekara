import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../bootstrap/presentation/bootstrap_page.dart';
import '../../household/presentation/household_gate.dart';
import '../application/password_recovery.dart';
import 'auth_controller.dart';
import 'auth_page.dart';
import 'new_password_page.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(authServiceProvider) == null) return const BootstrapPage();
    // Anything pushed above the home page (sheets, Cash Flow, code screens,
    // ...) belongs to the previous account: drop it when the user changes.
    ref.listen(currentUserIdProvider, (previous, next) {
      if (previous != next) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return const AuthPage();
    // A verified reset code gives a session before the new password exists:
    // keep the app closed until the new password is saved.
    if (ref.watch(passwordRecoveryProvider)) return const NewPasswordPage();
    // Keyed by user so no State (tabs, loaded credit data) survives a switch.
    return HouseholdGate(key: ValueKey(userId));
  }
}
