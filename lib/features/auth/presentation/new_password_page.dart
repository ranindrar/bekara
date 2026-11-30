import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/logging/app_logger.dart';
import '../application/password_recovery.dart';
import '../domain/auth_errors.dart';
import '../domain/password_rules.dart';
import 'auth_controller.dart';

/// Shown by [AuthGate] while a password-recovery session is active. Saving
/// opens the app; leaving (Batal, back) signs the recovery session out.
class NewPasswordPage extends ConsumerStatefulWidget {
  const NewPasswordPage({super.key});

  @override
  ConsumerState<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends ConsumerState<NewPasswordPage> {
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final service = ref.read(authServiceProvider);
    if (service == null || _busy) return;
    final invalid = validateNewPassword(_password.text, _repeat.text);
    if (invalid != null) return setState(() => _error = invalid);
    final messenger = ScaffoldMessenger.of(context);
    final recovery = ref.read(passwordRecoveryProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await service.updatePassword(_password.text);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = authErrorMessage(error);
        });
      }
      return;
    }
    // The password is changed now; failing to clear the recovery flag must
    // not look like a failed save. end() clears the in-memory state first.
    try {
      await recovery.end();
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Recovery flag could not be cleared after password change',
        error,
        stackTrace,
        name: 'bekara.auth',
      );
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('Kata sandi baru disimpan.')),
    );
  }

  Future<void> _cancel() async {
    if (_busy) return;
    final service = ref.read(authServiceProvider);
    final recovery = ref.read(passwordRecoveryProvider.notifier);
    setState(() => _busy = true);
    try {
      // Sign out first so the gate never shows the app with this session.
      await service?.signOut();
    } on Object catch (error, stackTrace) {
      // The local session is already gone; only the server call failed.
      AppLogger.error(
        'Recovery sign-out failed',
        error,
        stackTrace,
        name: 'bekara.auth',
      );
    }
    await recovery.end();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final email = ref.watch(authServiceProvider)?.currentEmail;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kata sandi baru'),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      email == null
                          ? 'Buat kata sandi baru untuk akunmu.'
                          : 'Buat kata sandi baru untuk $email.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.muted),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Kata sandi baru',
                        helperText: 'Minimal $minPasswordLength karakter',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscure
                              ? 'Tampilkan kata sandi'
                              : 'Sembunyikan kata sandi',
                          onPressed: () => setState(() => _obscure = !_obscure),
                          icon: Icon(
                            _obscure ? Icons.visibility : Icons.visibility_off,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _repeat,
                      obscureText: _obscure,
                      onFieldSubmitted: (_) => _save(),
                      decoration: InputDecoration(
                        labelText: 'Ulangi kata sandi baru',
                        prefixIcon: const Icon(Icons.lock_outline),
                        errorText: _error,
                        errorMaxLines: 3,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan kata sandi'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _cancel,
                      child: const Text('Batal'),
                    ),
                    Text(
                      'Batal akan mengeluarkanmu; kata sandi lama tetap berlaku.',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: p.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
