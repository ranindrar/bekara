import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import 'household_gate.dart';

enum _Mode { create, join }

class HouseholdOnboardingPage extends ConsumerStatefulWidget {
  const HouseholdOnboardingPage({super.key});

  @override
  ConsumerState<HouseholdOnboardingPage> createState() =>
      _HouseholdOnboardingPageState();
}

class _HouseholdOnboardingPageState
    extends ConsumerState<HouseholdOnboardingPage> {
  final _name = TextEditingController();
  final _token = TextEditingController();
  int _startDay = 25;
  bool _busy = false;
  _Mode _mode = _Mode.create;

  @override
  void dispose() {
    _name.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final creating = _mode == _Mode.create;
    return Scaffold(
      appBar: AppBar(title: const Text('Mulai bersama Bekara')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: BekaraLogo(size: 56),
          ),
          const SizedBox(height: 12),
          Text(
            'Selamat datang!',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: p.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Mulai dengan membuat keluarga baru, atau gabung dengan kode undangan dari pasangan.',
            style: TextStyle(color: p.muted),
          ),
          const SizedBox(height: 18),
          ChoiceCards<_Mode>(
            options: const [
              ChoiceOption(
                value: _Mode.create,
                label: 'Buat rumah tangga',
                icon: Icons.home,
              ),
              ChoiceOption(
                value: _Mode.join,
                label: 'Gabung dengan kode',
                icon: Icons.group_add,
              ),
            ],
            value: _mode,
            onChanged: (value) {
              if (!_busy) setState(() => _mode = value);
            },
          ),
          if (creating)
            FormSection(
              'Buat keluarga baru',
              children: [
                TextField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'Nama keluarga'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _startDay,
                  decoration: const InputDecoration(
                    labelText: 'Tanggal awal periode laporan',
                  ),
                  items: List.generate(31, (index) => index + 1)
                      .map(
                        (day) => DropdownMenuItem(
                          value: day,
                          child: Text('Tanggal $day'),
                        ),
                      )
                      .toList(),
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _startDay = value ?? 25),
                ),
                const SizedBox(height: 8),
                const HintBox(
                  'Pilih tanggal gajian. Laporan bulanan Bekara dihitung dari tanggal ini, mis. 25 Okt – 24 Nov. Pasangan dapat diundang setelah keluarga dibuat.',
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _create,
                  child: const Text('Buat keluarga'),
                ),
              ],
            )
          else
            FormSection(
              'Gabung dengan pasangan',
              children: [
                TextField(
                  controller: _token,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'Kode undangan'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _join,
                  child: const Text('Gabung keluarga'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _create() async {
    if (_name.text.trim().length < 2) {
      return _message('Nama keluarga minimal 2 karakter.');
    }
    await _run(
      () => ref
          .read(householdServiceProvider)
          .createHousehold(_name.text, _startDay),
    );
  }

  Future<void> _join() async {
    if (_token.text.trim().isEmpty) return _message('Masukkan kode undangan.');
    await _run(
      () => ref.read(householdServiceProvider).acceptInvitation(_token.text),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(householdContextProvider);
    } catch (_) {
      _message('Proses belum berhasil. Periksa data dan coba lagi.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }
}
