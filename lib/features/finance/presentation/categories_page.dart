import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../ui/ui.dart';
import '../../cash_flow/presentation/cash_flow_page.dart';
import '../domain/category_tone.dart';
import '../domain/finance_validation.dart';
import 'finance_home_page.dart';

/// Pengaturan → Kategori: daftar kategori, tambah, ubah nama/sifat,
/// sembunyikan dan tampilkan lagi. Butuh internet (membaca server langsung).
class CategoriesPage extends ConsumerStatefulWidget {
  const CategoriesPage({super.key});

  static const necessityLabels = {
    'REQUIRED': 'Wajib',
    'FLEXIBLE': 'Fleksibel',
    'FINANCIAL': 'Keuangan',
  };

  @override
  ConsumerState<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends ConsumerState<CategoriesPage> {
  List<Map<String, dynamic>>? _rows;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final rows = await ref.read(financeServiceProvider).allCategories();
      if (!mounted) return;
      setState(() => _rows = rows);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _rows = null;
        _failed = true;
      });
    }
  }

  /// Setelah perubahan tersimpan di server: kirim/tarik sinkronisasi supaya
  /// salinan lokal ikut berubah, muat ulang layar yang membaca server, lalu
  /// muat ulang daftar ini.
  Future<void> _changed(String message) async {
    unawaited(ref.read(syncEngineProvider)?.requestSync());
    ref.read(financeRefreshProvider.notifier).state++;
    ref.read(cashFlowRefreshProvider.notifier).state++;
    _snack(message);
    await _load();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _sheetError(SheetError error, String message) {
    if (error.show(message)) return;
    _snack(message);
  }

  /// Null bila berhasil, selain itu pesan untuk pengguna.
  Future<String?> _update(
    Map<String, dynamic> category, {
    String? name,
    String? necessityType,
    bool? active,
  }) async {
    try {
      await ref
          .read(financeServiceProvider)
          .updateCategory(
            id: category['id'] as String,
            expectedVersion: (category['version'] as num).toInt(),
            name: name,
            necessityType: necessityType,
            active: active,
          );
      return null;
    } catch (error) {
      // Data di server sudah berubah: muat ulang daftar supaya versi terbaru
      // terpakai saat pengguna membuka kategori itu lagi.
      if ('$error'.contains('NOT_FOUND_OR_VERSION_CONFLICT')) {
        unawaited(_load());
      }
      return FinanceValidation.friendlyError(error);
    }
  }

  Future<void> _add() async {
    final name = TextEditingController();
    var direction = 'EXPENSE';
    var scope = 'HOUSEHOLD';
    final error = SheetError();
    final saved = await BekaraSheet.show<bool>(
      context,
      title: 'Tambah kategori',
      primaryLabel: 'Simpan',
      onPrimary: () async {
        // Sama seperti dialog lama: nama kosong menutup tanpa menyimpan.
        if (name.text.trim().isEmpty) return false;
        try {
          await ref
              .read(financeServiceProvider)
              .createCategory(
                name: name.text,
                direction: direction,
                scope: scope,
              );
          return true;
        } catch (failure) {
          _sheetError(error, FinanceValidation.friendlyError(failure));
          return null;
        }
      },
      builder: (_) => DisposeWith(
        controllers: [name],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nama'),
                ),
                FormSection(
                  'Jenis',
                  children: [
                    ChoiceCards<String>(
                      options: const [
                        ChoiceOption(
                          value: 'EXPENSE',
                          label: 'Pengeluaran',
                          icon: Icons.north_east,
                        ),
                        ChoiceOption(
                          value: 'INCOME',
                          label: 'Pemasukan',
                          icon: Icons.south_west,
                        ),
                      ],
                      value: direction,
                      onChanged: (value) =>
                          setSheetState(() => direction = value),
                    ),
                  ],
                ),
                FormSection(
                  'Cakupan',
                  children: [
                    ChoiceCards<String>(
                      options: const [
                        ChoiceOption(
                          value: 'HOUSEHOLD',
                          label: 'Keluarga',
                          icon: Icons.family_restroom,
                        ),
                        ChoiceOption(
                          value: 'PRIVATE',
                          label: 'Pribadi',
                          icon: Icons.visibility_off_outlined,
                        ),
                      ],
                      value: scope,
                      onChanged: (value) => setSheetState(() => scope = value),
                    ),
                  ],
                ),
                SheetErrorText(error.message),
              ],
            );
          },
        ),
      ),
    );
    if (saved == true) await _changed('Kategori disimpan');
  }

  Future<bool> _confirmHide(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sembunyikan kategori?'),
          content: const Text(
            'Transaksi lama tetap memakai kategori ini. Kategori tidak bisa '
            'dipilih lagi untuk transaksi baru.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Sembunyikan'),
            ),
          ],
        ),
      ) ==
      true;

  /// Sheet "Ubah kategori"; hasilnya pesan snackbar sukses, '' bila tidak
  /// ada yang berubah, null bila ditutup.
  Future<void> _edit(Map<String, dynamic> category) async {
    final originalName = '${category['name']}';
    final expense = category['direction'] == 'EXPENSE';
    final originalNecessity = category['necessityType'] as String?;
    final name = TextEditingController(text: originalName);
    var necessity = originalNecessity ?? 'FLEXIBLE';
    var hiding = false;
    final error = SheetError();
    final result = await BekaraSheet.show<String>(
      context,
      title: 'Ubah kategori',
      primaryLabel: 'Simpan',
      onPrimary: () async {
        final newName = name.text.trim() == originalName ? null : name.text;
        final newNecessity = expense && necessity != originalNecessity
            ? necessity
            : null;
        if (newName == null && newNecessity == null) return '';
        final failure = await _update(
          category,
          name: newName,
          necessityType: newNecessity,
        );
        if (failure == null) return 'Kategori disimpan';
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: [name],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            Future<void> hide() async {
              if (!await _confirmHide(context) || !context.mounted) return;
              setSheetState(() => hiding = true);
              final failure = await _update(category, active: false);
              if (!context.mounted) return;
              setSheetState(() => hiding = false);
              if (failure == null) {
                Navigator.of(context).pop('Kategori disembunyikan');
              } else {
                _sheetError(error, failure);
              }
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nama'),
                ),
                if (expense)
                  FormSection(
                    'Sifat',
                    children: [
                      ChoiceCards<String>(
                        options: const [
                          ChoiceOption(
                            value: 'REQUIRED',
                            label: 'Wajib',
                            icon: Icons.home_outlined,
                          ),
                          ChoiceOption(
                            value: 'FLEXIBLE',
                            label: 'Fleksibel',
                            icon: Icons.shopping_bag_outlined,
                          ),
                          ChoiceOption(
                            value: 'FINANCIAL',
                            label: 'Keuangan',
                            icon: Icons.savings_outlined,
                          ),
                        ],
                        value: necessity,
                        onChanged: (value) =>
                            setSheetState(() => necessity = value),
                      ),
                    ],
                  ),
                SheetErrorText(error.message),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: hiding ? null : hide,
                  icon: const Icon(Icons.visibility_off_outlined),
                  label: const Text('Sembunyikan'),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (result != null && result.isNotEmpty) await _changed(result);
  }

  Future<void> _showAgain(Map<String, dynamic> category) async {
    final error = SheetError();
    final shown = await BekaraSheet.show<bool>(
      context,
      title: '${category['name']}',
      primaryLabel: 'Tampilkan lagi',
      onPrimary: () async {
        final failure = await _update(category, active: true);
        if (failure == null) return true;
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) {
          error.bind(context, setSheetState);
          return SheetErrorText(error.message);
        },
      ),
    );
    if (shown == true) await _changed('Kategori ditampilkan lagi');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategori'),
        actions: [
          IconButton(
            tooltip: 'Tambah kategori',
            onPressed: _rows == null ? null : _add,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final rows = _rows;
    if (_failed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EmptyState(
              icon: Icons.wifi_off,
              message: 'Daftar kategori butuh internet.',
            ),
            FilledButton(onPressed: _load, child: const Text('Coba lagi')),
          ],
        ),
      );
    }
    if (rows == null) {
      return const Center(child: CircularProgressIndicator());
    }
    bool active(Map<String, dynamic> c) => c['active'] != false;
    final expense = [
      for (final c in rows)
        if (active(c) && c['direction'] == 'EXPENSE') c,
    ];
    final income = [
      for (final c in rows)
        if (active(c) && c['direction'] == 'INCOME') c,
    ];
    final hidden = [
      for (final c in rows)
        if (!active(c)) c,
    ];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (expense.isNotEmpty)
            GroupedSection(
              title: 'Pengeluaran',
              children: [
                for (final c in expense) _tile(c, onTap: () => _edit(c)),
              ],
            ),
          if (income.isNotEmpty)
            GroupedSection(
              title: 'Pemasukan',
              children: [
                for (final c in income) _tile(c, onTap: () => _edit(c)),
              ],
            ),
          if (hidden.isNotEmpty)
            GroupedSection(
              title: 'Tersembunyi',
              children: [
                for (final c in hidden) _tile(c, onTap: () => _showAgain(c)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _tile(Map<String, dynamic> c, {required VoidCallback onTap}) {
    final p = context.palette;
    final locked = c['locked'] == true;
    final hidden = c['active'] == false;
    final necessity = c['direction'] == 'EXPENSE'
        ? CategoriesPage.necessityLabels[c['necessityType']]
        : null;
    final pills = [
      if (!locked && necessity != null) Pill(necessity, kind: PillKind.accent),
      if (!locked && c['scope'] == 'PRIVATE')
        const Pill('Pribadi', kind: PillKind.neutral),
    ];
    return GroupedRow(
      icon: c['direction'] == 'INCOME' ? Icons.south_west : Icons.sell_outlined,
      tone: hidden ? ChipTone.neutral : toneForCategory('${c['name']}'),
      title: '${c['name']}',
      subtitle: locked ? 'Dipakai fitur lain' : null,
      trailing: locked
          ? Icon(Icons.lock_outline, color: p.muted)
          : pills.isEmpty
          ? null
          : Wrap(spacing: 6, children: pills),
      onTap: locked ? null : onTap,
    );
  }
}
