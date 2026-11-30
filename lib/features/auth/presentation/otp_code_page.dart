import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../application/password_recovery.dart';
import '../domain/auth_errors.dart';
import 'auth_controller.dart';

const otpLength = 8;

enum OtpPurpose { signup, recovery }

/// "Masukkan kode": the 8-digit code from the signup or password-reset email.
/// A verified code creates a session; [AuthGate] then takes over (onboarding
/// for signup, the new-password screen for recovery).
class OtpCodePage extends ConsumerStatefulWidget {
  const OtpCodePage({
    required this.email,
    required this.purpose,
    this.resendCooldown = const Duration(seconds: 60),
    super.key,
  });

  final String email;
  final OtpPurpose purpose;
  final Duration resendCooldown;

  @override
  ConsumerState<OtpCodePage> createState() => _OtpCodePageState();
}

class _OtpCodePageState extends ConsumerState<OtpCodePage> {
  final _code = TextEditingController();
  Timer? _timer;
  int _remaining = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // A code was just sent when this screen opens.
    _startCooldown();
    _code.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _remaining = widget.resendCooldown.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _remaining--);
      if (_remaining <= 0) timer.cancel();
    });
  }

  bool get _recovery => widget.purpose == OtpPurpose.recovery;

  Future<void> _confirm() async {
    final service = ref.read(authServiceProvider);
    if (service == null || _busy) return;
    final recovery = ref.read(passwordRecoveryProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_recovery) {
        // Before the session exists, so the gate never shows the app.
        await recovery.begin();
        await service.verifyRecoveryCode(widget.email, _code.text);
      } else {
        await service.verifySignupCode(widget.email, _code.text);
      }
    } catch (error) {
      if (_recovery) await recovery.end();
      if (mounted) setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final service = ref.read(authServiceProvider);
    if (service == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_recovery) {
        await service.resetPassword(widget.email);
      } else {
        await service.resendSignupCode(widget.email);
      }
      if (!mounted) return;
      setState(_startCooldown);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kode baru dikirim.')));
    } catch (error) {
      if (mounted) setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    final complete = _code.text.length == otpLength;
    return Scaffold(
      appBar: AppBar(title: const Text('Masukkan kode')),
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
                    _recovery
                        ? 'Kode reset kata sandi sudah dikirim ke'
                        : 'Kode konfirmasi sudah dikirim ke',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.email,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Buka email itu (boleh di perangkat lain), lalu masukkan '
                    'kode $otpLength digit di sini. Kode berlaku 1 jam.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: p.muted),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    key: const Key('otp-code'),
                    controller: _code,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(otpLength),
                    ],
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: 8,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Kode $otpLength digit',
                      counterText: '',
                      errorText: _error,
                      errorMaxLines: 3,
                    ),
                    onSubmitted: (_) {
                      if (complete) _confirm();
                    },
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: complete && !_busy ? _confirm : null,
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Konfirmasi'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('otp-resend'),
                    onPressed: _remaining > 0 || _busy ? null : _resend,
                    child: Text(
                      _remaining > 0
                          ? 'Kirim ulang kode ($_remaining)'
                          : 'Kirim ulang kode',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
