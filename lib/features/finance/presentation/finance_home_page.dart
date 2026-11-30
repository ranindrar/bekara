import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../app_update/presentation/about_update_page.dart';
import '../../../app/security/app_lock_controller.dart';
import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import 'dashboard_tab.dart';

import '../../../core/providers/core_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cash_flow/presentation/cash_flow_page.dart';
import '../../profile/presentation/profile_page.dart';
import '../../settings/presentation/backup_sheet.dart';
import '../../settings/presentation/security_settings_page.dart';
import '../../settings/presentation/settings_tab.dart';
import '../../settings/presentation/theme_settings_page.dart';
import '../../attachments/data/attachment_service.dart';
import '../../credit/presentation/credit_page.dart';
import '../../household/domain/household_context.dart';
import '../../household/presentation/invite_partner_sheet.dart';
import '../../../app/theme/theme_preferences.dart';
import '../../../core/database/local_data_owner.dart';
import '../../../core/logging/app_logger.dart';
import '../data/description_hint_store.dart';
import '../data/finance_service.dart';
import '../domain/description_hints.dart';
import 'hint_suggestion_chip.dart';
import '../domain/finance_validation.dart';
import '../domain/transaction_grouping.dart';
import '../domain/transaction_selection.dart';

final financeServiceProvider = Provider<FinanceService>(
  (ref) => FinanceService(
    ref.watch(supabaseClientProvider)!,
    ref.watch(appDatabaseProvider),
  ),
);
final financeRefreshProvider = StateProvider<int>((ref) => 0);

/// Seeds description hints from the server for the signed-in user, at most
/// once a day. Never throws: suggestions are optional.
final descriptionHintSeedProvider = FutureProvider<void>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  // Retry after a failed (offline) seed whenever finance data refreshes;
  // the seeder's daily gate prevents repeat fetches after a success.
  ref.watch(financeRefreshProvider);
  if (userId == null) return;
  try {
    await ref.watch(localDataOwnerProvider.future);
    final finance = ref.read(financeServiceProvider);
    await DescriptionHintSeeder(
      store: ref.read(descriptionHintStoreProvider),
      preferences: ref.read(themePreferencesProvider),
      fetch: finance.descriptionHints,
    ).seedIfDue(userId);
  } catch (_) {
    AppLogger.info('Description hint seed failed', name: 'bekara.hints');
  }
});

final financeDataProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  ref.watch(financeRefreshProvider);
  ref.watch(currentUserIdProvider);
  final service = ref.watch(financeServiceProvider);
  final values = await Future.wait([
    service.dashboard(),
    service.wallets(),
    service.transactions(),
    service.categoryReport(),
    service.pendingMutationCount(),
  ]);
  return {
    'dashboard': values[0],
    'wallets': values[1],
    'transactions': values[2],
    'report': values[3],
    'pendingCount': values[4],
  };
});

class FinanceHomePage extends ConsumerStatefulWidget {
  const FinanceHomePage({required this.contextData, super.key});
  final HouseholdContext contextData;

  @override
  ConsumerState<FinanceHomePage> createState() => _FinanceHomePageState();
}

class _FinanceHomePageState extends ConsumerState<FinanceHomePage> {
  static const _cashFlowTab = 2;
  static const _titles = [
    'Ringkasan',
    'Transaksi',
    'Cash Flow',
    'Kredit',
    'Pengaturan',
  ];

  int _index = 0;

  /// Tabs are built the first time they are opened, so Cash Flow and Kredit
  /// do not load their data at start-up.
  final _visited = <int>{0};
  CashFlowSection _cashFlowSection = CashFlowSection.top;
  int _cashFlowRequest = 0;

  void _selectTab(int index) => setState(() {
    _index = index;
    _visited.add(index);
  });

  /// Switches to the Cash Flow tab, optionally scrolling to [section].
  void _openCashFlowTab({CashFlowSection? section}) => setState(() {
    if (section != null) {
      _cashFlowSection = section;
      _cashFlowRequest++;
    }
    _index = _cashFlowTab;
    _visited.add(_cashFlowTab);
  });

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(financeDataProvider);
    ref.watch(descriptionHintSeedProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: FilledButton(
            onPressed: _refresh,
            child: const Text('Coba lagi'),
          ),
        ),
        data: (value) {
          final dashboard = value['dashboard'] as Map<String, dynamic>;
          final wallets = value['wallets'] as List<Map<String, dynamic>>;
          final transactions =
              value['transactions'] as List<Map<String, dynamic>>;
          final pendingCount = value['pendingCount'] as int;
          return Column(
            children: [
              if (pendingCount > 0)
                Material(
                  color: Theme.of(context).colorScheme.tertiaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined),
                    title: Text(
                      '$pendingCount perubahan menunggu sinkronisasi',
                    ),
                    subtitle: const Text(
                      'Buka Cash Flow untuk mengirim data ke server.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openCashFlowTab,
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: _index,
                  children: _lazy([
                    DashboardTab(
                      displayName: _displayName(),
                      householdName: widget.contextData.householdName ?? '',
                      currentUserId: ref
                          .read(supabaseClientProvider)
                          ?.auth
                          .currentUser
                          ?.id,
                      dashboard: dashboard,
                      wallets: wallets,
                      onRecord: () => _showTransactionDialog(wallets),
                      onTransfer: () =>
                          _showTransactionDialog(wallets, transfer: true),
                      onBills: () => _openCashFlowTab(
                        section: CashFlowSection.recurring,
                      ),
                    ),
                    _TransactionsTab(
                      transactions: transactions,
                      onReverse: _correctTransaction,
                      onAttachments: _showAttachments,
                    ),
                    CashFlowPage(
                      contextData: widget.contextData,
                      onSynchronized: _refresh,
                      onReport: openReport,
                      initialSection: _cashFlowSection,
                      sectionRequest: _cashFlowRequest,
                    ),
                    CreditPage(
                      householdId: widget.contextData.householdId!,
                      onChanged: _refresh,
                    ),
                    SettingsTab(
                      profile: ProfileSummary(
                        name: _displayName(),
                        email:
                            ref.read(authServiceProvider)?.currentEmail ?? '',
                        householdLabel:
                            '${widget.contextData.householdName ?? 'Keluarga'} · ${widget.contextData.roleLabel}',
                      ),
                      onProfile: _openProfile,
                      onWallets: _openWallets,
                      onCategory: _showCategoryDialog,
                      onTheme: _openTheme,
                      onSecurity: _openSecurity,
                      onBackup: () => showBackupSheet(context, ref),
                      onAbout: _openAbout,
                      onLogout: () => ref.read(authServiceProvider)?.signOut(),
                      onInvitePartner: widget.contextData.isOwner
                          ? () => showInvitePartnerSheet(context, ref)
                          : null,
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      ),
      // "Catat" only on Beranda and Transaksi.
      floatingActionButton: data.valueOrNull == null || _index > 1
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showTransactionDialog(
                data.value!['wallets'] as List<Map<String, dynamic>>,
              ),
              icon: const Icon(Icons.add),
              label: const Text('Catat'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Transaksi',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: 'Cash Flow',
          ),
          NavigationDestination(
            icon: Icon(Icons.credit_card_outlined),
            label: 'Kredit',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }

  String _displayName() {
    final name = widget.contextData.displayName.trim();
    if (name.isNotEmpty) return name;
    final email =
        ref.read(supabaseClientProvider)?.auth.currentUser?.email ?? '';
    return email.split('@').first;
  }

  List<Widget> _lazy(List<Widget> tabs) => [
    for (var i = 0; i < tabs.length; i++)
      _visited.contains(i) ? tabs[i] : const SizedBox.shrink(),
  ];

  /// Finance changes (transactions, wallets) also move the Cash Flow numbers,
  /// and the Cash Flow tab stays mounted, so refresh both.
  void _refresh() {
    ref.read(financeRefreshProvider.notifier).state++;
    ref.read(cashFlowRefreshProvider.notifier).state++;
  }

  /// Pengaturan → Dompet: wallet list with add, reconcile (long-press) and
  /// partner visibility.
  void _openWallets() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Consumer(
          builder: (context, ref, _) {
            final wallets =
                ref.watch(financeDataProvider).valueOrNull?['wallets']
                    as List<Map<String, dynamic>>? ??
                const [];
            return Scaffold(
              appBar: AppBar(
                title: const Text('Dompet'),
                actions: [
                  IconButton(
                    tooltip: 'Tambah dompet',
                    onPressed: _showWalletDialog,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              body: _WalletList(
                wallets: wallets,
                currentUserId: ref
                    .read(supabaseClientProvider)
                    ?.auth
                    .currentUser
                    ?.id,
                onReconcile: _reconcileWallet,
                onToggleVisibility: _toggleWalletVisibility,
              ),
            );
          },
        ),
      ),
    );
  }

  void openReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Consumer(
          builder: (context, ref, _) {
            final report =
                ref.watch(financeDataProvider).valueOrNull?['report']
                    as List<Map<String, dynamic>>? ??
                const [];
            return Scaffold(
              appBar: AppBar(title: const Text('Laporan')),
              body: _ReportTab(report: report),
            );
          },
        ),
      ),
    );
  }

  void _openProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()));
  }

  void _openTheme() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ThemeSettingsPage()));
  }

  void _openSecurity() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SecuritySettingsPage()),
    );
  }

  void _openAbout() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AboutUpdatePage()));
  }

  Future<void> _toggleWalletVisibility(Map<String, dynamic> wallet) async {
    final visible = wallet['partnerVisible'] != false;
    await _execute(
      () => ref
          .read(financeServiceProvider)
          .setWalletPartnerVisibility(
            walletId: wallet['id'] as String,
            expectedVersion: (wallet['version'] as num).toInt(),
            visible: !visible,
          ),
    );
  }

  /// Galat dari sheet: tampil di dalam sheet bila masih terbuka; bila sheet
  /// sudah ditutup, jatuh ke SnackBar seperti sebelumnya.
  void _sheetError(SheetError error, String message) {
    if (error.show(message) || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showWalletDialog() async {
    final name = TextEditingController();
    final balance = TextEditingController(text: '0');
    var type = 'BANK_ACCOUNT';
    var shared = false;
    var partnerVisible = true;
    final error = SheetError();
    await BekaraSheet.show<bool>(
      context,
      title: 'Tambah dompet',
      subtitle: 'Rekening, tunai, e-wallet, atau tabungan.',
      primaryLabel: 'Simpan',
      onPrimary: () async {
        // Sama seperti dialog lama: nama kosong menutup tanpa menyimpan.
        if (name.text.trim().isEmpty) return true;
        final failure = await _attempt(
          () => ref
              .read(financeServiceProvider)
              .createWallet(
                name: name.text,
                type: type,
                openingBalance: balance.text,
                shared: shared,
                partnerVisible: partnerVisible,
              ),
        );
        if (failure == null) return true;
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: [name, balance],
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
                TextField(
                  controller: balance,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Saldo awal'),
                ),
                FormSection(
                  'Jenis',
                  children: [
                    ChoiceCards<String>(
                      options: const [
                        ChoiceOption(
                          value: 'BANK_ACCOUNT',
                          label: 'Bank',
                          icon: Icons.account_balance_outlined,
                        ),
                        ChoiceOption(
                          value: 'CASH',
                          label: 'Tunai',
                          icon: Icons.payments_outlined,
                        ),
                        ChoiceOption(
                          value: 'E_WALLET',
                          label: 'E-wallet',
                          icon: Icons.phone_iphone,
                        ),
                        ChoiceOption(
                          value: 'SAVING',
                          label: 'Tabungan',
                          icon: Icons.savings_outlined,
                        ),
                      ],
                      value: type,
                      onChanged: (value) => setSheetState(() => type = value),
                    ),
                  ],
                ),
                FormSection(
                  'Kepemilikan',
                  children: [
                    ChoiceCards<bool>(
                      options: const [
                        ChoiceOption(
                          value: false,
                          label: 'Dompet pribadi',
                          icon: Icons.person_outline,
                        ),
                        ChoiceOption(
                          value: true,
                          label: 'Dompet bersama',
                          icon: Icons.family_restroom,
                        ),
                      ],
                      value: shared,
                      onChanged: (value) => setSheetState(() => shared = value),
                    ),
                  ],
                ),
                if (!shared)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: partnerVisible,
                    title: const Text('Terlihat oleh pasangan'),
                    subtitle: Text(
                      partnerVisible
                          ? 'Pasangan melihat nama dan saldo dompet ini'
                          : 'Dompet dan saldonya disembunyikan dari pasangan',
                    ),
                    onChanged: (value) =>
                        setSheetState(() => partnerVisible = value),
                  ),
                SheetErrorText(error.message),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showCategoryDialog() async {
    final name = TextEditingController();
    var direction = 'EXPENSE';
    var scope = 'HOUSEHOLD';
    final error = SheetError();
    await BekaraSheet.show<bool>(
      context,
      title: 'Tambah kategori',
      primaryLabel: 'Simpan',
      onPrimary: () async {
        // Sama seperti dialog lama: nama kosong menutup tanpa menyimpan.
        if (name.text.trim().isEmpty) return true;
        final failure = await _attempt(
          () => ref
              .read(financeServiceProvider)
              .createCategory(
                name: name.text,
                direction: direction,
                scope: scope,
              ),
        );
        if (failure == null) return true;
        _sheetError(error, failure);
        return null;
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
  }

  Future<void> _showTransactionDialog(
    List<Map<String, dynamic>> wallets, {
    bool transfer = false,
  }) async {
    final userId = ref.read(supabaseClientProvider)?.auth.currentUser?.id;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            FinanceValidation.friendlyError(Exception('UNAUTHENTICATED')),
          ),
        ),
      );
      return;
    }
    final transactionWallets = TransactionSelection.transactionWallets(
      wallets,
      userId,
    );
    if (transactionWallets.isEmpty) {
      setState(() => _index = 2);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tambahkan dompet aktif milik Anda atau gunakan dompet bersama.',
          ),
        ),
      );
      return;
    }
    late final List<Map<String, dynamic>> allCategories;
    try {
      allCategories = await ref.read(financeServiceProvider).categories();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FinanceValidation.friendlyError(error))),
      );
      return;
    }
    var hints = const <DescriptionHint>[];
    try {
      hints = await ref.read(descriptionHintStoreProvider).forOwner(userId);
    } catch (_) {
      AppLogger.info('Description hints unavailable', name: 'bekara.hints');
    }
    if (!mounted) return;
    final amount = TextEditingController();
    final description = TextEditingController();
    var transactionDate = DateTime.now();
    var kind = 'EXPENSE';
    var scope = 'HOUSEHOLD';
    var privacyMode = 'PRIVATE_FULL';
    String? walletId = TransactionSelection.firstId(
      transfer
          ? TransactionSelection.transferSources(wallets, userId)
          : transactionWallets,
    );
    String? destinationId;
    // Pesan validasi inline; juga dipakai untuk galat service.
    final validation = SheetError();
    String? categoryId = TransactionSelection.firstId(
      TransactionSelection.categories(allCategories, kind, scope),
    );

    // Logika yang dulu ada di switch "Transfer internal".
    void setTransfer(bool value) {
      transfer = value;
      final nextWallets = transfer
          ? TransactionSelection.transferSources(wallets, userId)
          : transactionWallets;
      if (!nextWallets.any((wallet) => wallet['id'] == walletId)) {
        walletId = TransactionSelection.firstId(nextWallets);
      }
      destinationId = null;
      validation.message = null;
    }

    await BekaraSheet.show<bool>(
      context,
      title: 'Catat transaksi',
      primaryLabel: 'Simpan',
      onPrimary: () async {
        final destinations = TransactionSelection.transferDestinations(
          wallets,
          userId,
          walletId,
        );
        final categories = TransactionSelection.categories(
          allCategories,
          kind,
          scope,
        );
        String? error;
        try {
          FinanceValidation.normalizeAmount(amount.text);
        } on FormatException catch (exception) {
          error = exception.message.toString();
        }
        if (error == null && walletId == null) {
          error = 'Pilih dompet yang dapat digunakan.';
        } else if (error == null && transfer) {
          if (destinationId == null) {
            error = 'Pilih dompet tujuan.';
          } else if (!destinations.any(
            (wallet) => wallet['id'] == destinationId,
          )) {
            error = 'Dompet tujuan sudah tidak tersedia.';
          }
        } else if (error == null && !transfer) {
          if (categoryId == null) {
            error = 'Pilih atau tambahkan kategori terlebih dahulu.';
          } else if (!categories.any(
            (category) => category['id'] == categoryId,
          )) {
            error = 'Kategori tidak sesuai dengan transaksi.';
          }
        }
        if (error != null) {
          _sheetError(validation, error);
          return null;
        }
        final String? failure;
        if (transfer) {
          failure = await _attemptFinancial(
            () => ref
                .read(financeServiceProvider)
                .postTransfer(
                  sourceWalletId: walletId!,
                  destinationWalletId: destinationId!,
                  amount: amount.text,
                  description: description.text,
                  transactionDate: transactionDate,
                ),
          );
        } else {
          failure = await _attemptFinancial(
            () => ref
                .read(financeServiceProvider)
                .postTransaction(
                  walletId: walletId!,
                  categoryId: categoryId!,
                  kind: kind,
                  amount: amount.text,
                  description: description.text,
                  scope: scope,
                  privacyMode: privacyMode,
                  transactionDate: transactionDate,
                ),
          );
        }
        if (failure == null) {
          if (!transfer) {
            await _recordHint(
              ownerId: userId,
              kind: kind,
              description: description.text,
              categoryId: categoryId!,
              walletId: walletId!,
              scope: scope,
              privacyMode: scope == 'HOUSEHOLD'
                  ? 'HOUSEHOLD_VISIBLE'
                  : privacyMode,
            );
          }
          return true;
        }
        _sheetError(validation, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: [amount, description],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            validation.bind(context, setSheetState);
            final suggestion = transfer
                ? null
                : DescriptionHints.suggest(
                    hints: hints,
                    text: description.text,
                    kind: kind,
                    categories: allCategories,
                    wallets: wallets,
                    userId: userId,
                    now: DateTime.now(),
                  );
            // Hidden once the form already matches it (e.g. after a tap).
            final showSuggestion =
                suggestion != null &&
                !(suggestion.categoryId == categoryId &&
                    suggestion.scope == scope &&
                    (suggestion.walletId == null ||
                        suggestion.walletId == walletId) &&
                    (scope == 'HOUSEHOLD' ||
                        suggestion.privacyMode == privacyMode));
            final selectableWallets = transfer
                ? TransactionSelection.transferSources(wallets, userId)
                : transactionWallets;
            final destinations = TransactionSelection.transferDestinations(
              wallets,
              userId,
              walletId,
            );
            final categories = TransactionSelection.categories(
              allCategories,
              kind,
              scope,
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FormSection(
                  'Jenis',
                  children: [
                    ChoiceCards<String>(
                      options: const [
                        ChoiceOption(
                          value: 'INCOME',
                          label: 'Pemasukan',
                          icon: Icons.south_west,
                        ),
                        ChoiceOption(
                          value: 'EXPENSE',
                          label: 'Pengeluaran',
                          icon: Icons.north_east,
                        ),
                        ChoiceOption(
                          value: 'TRANSFER',
                          label: 'Transfer',
                          icon: Icons.swap_horiz,
                        ),
                      ],
                      value: transfer ? 'TRANSFER' : kind,
                      onChanged: (value) => setSheetState(() {
                        if (value == 'TRANSFER') {
                          if (!transfer) setTransfer(true);
                          return;
                        }
                        if (transfer) setTransfer(false);
                        if (value != kind) {
                          kind = value;
                          categoryId = TransactionSelection.firstId(
                            TransactionSelection.categories(
                              allCategories,
                              kind,
                              scope,
                            ),
                          );
                        }
                        validation.message = null;
                      }),
                    ),
                  ],
                ),
                FormSection(
                  'Rincian',
                  children: [
                    if (selectableWallets.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ValueKey('wallet-$transfer-$walletId'),
                        initialValue: walletId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Dompet'),
                        items: selectableWallets
                            .map(
                              (wallet) => DropdownMenuItem(
                                value: wallet['id'] as String,
                                child: Text(
                                  '${wallet['name']} - ${formatRupiah(wallet['availableBalance'] ?? wallet['balance'])} tersedia',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setSheetState(() {
                          walletId = value;
                          destinationId = null;
                          validation.message = null;
                        }),
                      )
                    else
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.warning_amber),
                        title: Text('Tidak ada dompet yang dapat digunakan.'),
                      ),
                    if (transfer && destinations.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ValueKey('destination-$walletId-$destinationId'),
                        initialValue: destinationId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Dompet tujuan',
                        ),
                        items: destinations
                            .map(
                              (wallet) => DropdownMenuItem(
                                value: wallet['id'] as String,
                                child: Text(
                                  wallet['name'] as String,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setSheetState(() {
                          destinationId = value;
                          validation.message = null;
                        }),
                      )
                    else if (transfer)
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.info_outline),
                        title: Text('Tidak ada dompet tujuan yang tersedia.'),
                      ),
                    if (!transfer && categories.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ValueKey('category-$kind-$scope-$categoryId'),
                        initialValue: categoryId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Kategori',
                        ),
                        items: categories
                            .map(
                              (category) => DropdownMenuItem(
                                value: category['id'] as String,
                                child: Text(
                                  category['scope'] == 'PRIVATE'
                                      ? '${category['name']} (Pribadi)'
                                      : category['name'] as String,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setSheetState(() {
                          categoryId = value;
                          validation.message = null;
                        }),
                      )
                    else if (!transfer)
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.info_outline),
                        title: Text(
                          'Belum ada kategori untuk jenis dan cakupan ini.',
                        ),
                      ),
                    TextField(
                      controller: amount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Nominal'),
                      onChanged: (_) =>
                          setSheetState(() => validation.message = null),
                    ),
                    TextField(
                      controller: description,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan',
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                    if (showSuggestion)
                      HintSuggestionChip(
                        suggestion: suggestion,
                        onApply: () => setSheetState(() {
                          categoryId = suggestion.categoryId;
                          scope = suggestion.scope;
                          if (scope == 'PRIVATE') {
                            privacyMode = suggestion.privacyMode;
                          }
                          if (suggestion.walletId != null) {
                            walletId = suggestion.walletId;
                          }
                          validation.message = null;
                        }),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tanggal transaksi'),
                      subtitle: Text(
                        DateFormat(
                          'dd MMMM yyyy',
                          'id_ID',
                        ).format(transactionDate),
                      ),
                      trailing: const Icon(Icons.calendar_month),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: transactionDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null && context.mounted) {
                          setSheetState(() => transactionDate = picked);
                        }
                      },
                    ),
                  ],
                ),
                if (!transfer)
                  FormSection(
                    'Siapa yang boleh melihat?',
                    children: [
                      ChoiceCards<String>(
                        options: const [
                          ChoiceOption(
                            value: 'PRIVATE',
                            label: 'Pribadi',
                            icon: Icons.visibility_off_outlined,
                          ),
                          ChoiceOption(
                            value: 'HOUSEHOLD',
                            label: 'Keluarga',
                            icon: Icons.family_restroom,
                          ),
                        ],
                        value: scope,
                        onChanged: (value) => setSheetState(() {
                          scope = value;
                          categoryId = TransactionSelection.firstId(
                            TransactionSelection.categories(
                              allCategories,
                              kind,
                              scope,
                            ),
                          );
                          validation.message = null;
                        }),
                      ),
                      if (scope == 'PRIVATE')
                        DropdownButtonFormField<String>(
                          key: ValueKey('privacy-$privacyMode'),
                          initialValue: privacyMode,
                          decoration: const InputDecoration(
                            labelText: 'Privasi',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'PRIVATE_FULL',
                              child: Text('Penuh — hanya saya'),
                            ),
                            DropdownMenuItem(
                              value: 'PRIVATE_SUMMARY',
                              child: Text('Ringkasan — nominal & tanggal'),
                            ),
                            DropdownMenuItem(
                              value: 'HOUSEHOLD_VISIBLE',
                              child: Text('Terlihat lengkap'),
                            ),
                          ],
                          onChanged: (value) => privacyMode = value!,
                        ),
                    ],
                  ),
                SheetErrorText(validation.message),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Menyimpan pilihan transaksi sebagai saran; kegagalan tidak boleh
  /// menggagalkan transaksi yang sudah tersimpan.
  Future<void> _recordHint({
    required String ownerId,
    required String kind,
    required String description,
    required String categoryId,
    required String walletId,
    required String scope,
    required String privacyMode,
  }) async {
    try {
      await ref
          .read(descriptionHintStoreProvider)
          .record(
            ownerId: ownerId,
            kind: kind,
            description: description,
            categoryId: categoryId,
            walletId: walletId,
            scope: scope,
            privacyMode: privacyMode,
            at: DateTime.now(),
          );
    } catch (_) {
      AppLogger.info('Description hint not recorded', name: 'bekara.hints');
    }
  }

  /// Seperti [_execute], tetapi mengembalikan pesan galat (null = sukses)
  /// agar sheet tetap terbuka saat gagal.
  Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
      _refresh();
      return null;
    } catch (error) {
      return FinanceValidation.friendlyError(error);
    }
  }

  /// Mutasi keuangan: SnackBar sukses/antre seperti sebelumnya; galat
  /// dikembalikan sebagai pesan (null = sukses).
  Future<String?> _attemptFinancial(
    Future<FinancialMutationResult> Function() action,
  ) async {
    try {
      final result = await action();
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result == FinancialMutationResult.queued
                  ? 'Koneksi belum tersedia. Transaksi disimpan dan menunggu sinkronisasi.'
                  : 'Transaksi berhasil disimpan.',
            ),
          ),
        );
      }
      return null;
    } catch (error) {
      return FinanceValidation.friendlyError(error);
    }
  }

  Future<void> _execute(Future<void> Function() action) async {
    try {
      await action();
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FinanceValidation.friendlyError(error))),
        );
      }
    }
  }

  Future<void> _correctTransaction(Map<String, dynamic> transaction) async {
    final canCorrect =
        transaction['is_owner'] == true || transaction['scope'] == 'HOUSEHOLD';
    if (!canCorrect || transaction['status'] != 'POSTED') {
      return;
    }
    final reason = TextEditingController();
    final amount = TextEditingController(
      text: transaction['amount'].toString(),
    );
    final description = TextEditingController(
      text: transaction['description'] as String? ?? '',
    );
    final error = SheetError();
    await BekaraSheet.show<bool>(
      context,
      title: 'Koreksi transaksi',
      primaryLabel: 'Simpan koreksi',
      onPrimary: () async {
        // Sama seperti dialog lama: alasan kosong menutup tanpa menyimpan.
        if (reason.text.trim().isEmpty) return true;
        final failure = await _attempt(
          () => ref
              .read(cashFlowServiceProvider)
              .correctTransaction(
                transactionId: transaction['id'] as String,
                correctedAmount: FinanceValidation.normalizeAmount(
                  amount.text,
                  allowZero: true,
                ),
                reason: FinanceValidation.requiredText(
                  reason.text,
                  'Alasan',
                  minLength: 3,
                ),
                description: description.text,
                correctionDate: DateTime.now(),
              ),
        );
        if (failure == null) return true;
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: [reason, amount, description],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal benar (0 untuk batalkan)',
                  ),
                ),
                TextField(
                  controller: description,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan benar',
                  ),
                ),
                TextField(
                  controller: reason,
                  decoration: const InputDecoration(
                    labelText: 'Alasan koreksi',
                  ),
                ),
                const SizedBox(height: 8),
                const HintBox(
                  'Transaksi asli tidak dihapus. Sistem membuat reversal dan pengganti yang dapat diaudit.',
                ),
                SheetErrorText(error.message),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _reconcileWallet(Map<String, dynamic> wallet) async {
    final balance = TextEditingController(text: wallet['balance'].toString());
    final reason = TextEditingController();
    final error = SheetError();
    await BekaraSheet.show<bool>(
      context,
      title: 'Rekonsiliasi ${wallet['name']}',
      primaryLabel: 'Sesuaikan',
      onPrimary: () async {
        // Sama seperti dialog lama: alasan kosong menutup tanpa menyimpan.
        if (reason.text.trim().isEmpty) return true;
        final failure = await _attempt(
          () => ref
              .read(financeServiceProvider)
              .reconcileWallet(
                wallet['id'] as String,
                balance.text,
                reason.text,
              ),
        );
        if (failure == null) return true;
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: [balance, reason],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: balance,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Saldo aktual'),
                ),
                TextField(
                  controller: reason,
                  decoration: const InputDecoration(labelText: 'Alasan'),
                ),
                SheetErrorText(error.message),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showAttachments(Map<String, dynamic> transaction) async {
    final client = ref.read(supabaseClientProvider);
    final householdId = widget.contextData.householdId;
    if (client == null || householdId == null) return;
    final service = AttachmentService(client);
    var attachments = <Map<String, dynamic>>[];
    try {
      attachments = await service.list(transaction['id'] as String);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FinanceValidation.friendlyError(error))),
        );
      }
      return;
    }
    if (!mounted) return;
    await BekaraSheet.show<void>(
      context,
      title: 'Lampiran transaksi',
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (attachments.isEmpty)
              const Text('Belum ada lampiran pribadi.')
            else
              for (final item in attachments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    item['contentType'] == 'application/pdf'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.image_outlined,
                  ),
                  title: Text('${item['originalName']}'),
                  subtitle: Text('${item['fileSize']} byte'),
                  onTap: () async {
                    final url = await service.signedUrl(
                      item['objectKey'] as String,
                    );
                    await Clipboard.setData(ClipboardData(text: url));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Tautan aman 5 menit disalin.'),
                        ),
                      );
                    }
                  },
                  trailing: IconButton(
                    tooltip: 'Hapus',
                    onPressed: () async {
                      await service.delete(item['id'] as String);
                      attachments = await service.list(
                        transaction['id'] as String,
                      );
                      setSheetState(() {});
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  // The picker pauses the app; keep the lock from replacing
                  // this sheet while it is open.
                  final result = await ref
                      .read(appLockControllerProvider.notifier)
                      .runExternal(
                        () => FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: const [
                            'jpg',
                            'jpeg',
                            'png',
                            'webp',
                            'pdf',
                          ],
                          withData: true,
                        ),
                      );
                  if (!context.mounted) return;
                  if (result == null || result.files.single.bytes == null) {
                    return;
                  }
                  final file = result.files.single;
                  final extension = file.extension?.toLowerCase();
                  final contentType = switch (extension) {
                    'jpg' || 'jpeg' => 'image/jpeg',
                    'png' => 'image/png',
                    'webp' => 'image/webp',
                    'pdf' => 'application/pdf',
                    _ => throw const FormatException(
                      'Tipe lampiran tidak didukung.',
                    ),
                  };
                  await service.upload(
                    householdId: householdId,
                    transactionId: transaction['id'] as String,
                    originalName: file.name,
                    contentType: contentType,
                    bytes: file.bytes!,
                  );
                  attachments = await service.list(transaction['id'] as String);
                  if (context.mounted) setSheetState(() {});
                },
                icon: const Icon(Icons.attach_file),
                label: const Text('Tambah'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _kindIcon(String? kind) => switch (kind) {
  'INCOME' => Icons.south_west,
  'TRANSFER' => Icons.swap_horiz,
  'REVERSAL' => Icons.undo,
  'BILL_PAYMENT' => Icons.credit_score,
  _ => Icons.north_east,
};

class _TransactionsTab extends StatelessWidget {
  const _TransactionsTab({
    required this.transactions,
    required this.onReverse,
    required this.onAttachments,
  });
  final List<Map<String, dynamic>> transactions;
  final ValueChanged<Map<String, dynamic>> onReverse;
  final ValueChanged<Map<String, dynamic>> onAttachments;
  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long,
        message: 'Belum ada transaksi.',
      );
    }
    final p = context.palette;
    final days = groupTransactionsByDate(transactions);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        for (final day in days) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Text(
              day.label,
              style: TextStyle(
                color: p.muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final t in day.items) _transactionRow(context, t),
        ],
      ],
    );
  }

  Widget _transactionRow(BuildContext context, Map<String, dynamic> t) {
    final p = context.palette;
    final kind = t['kind'] as String?;
    final tone = switch (transactionTone(t)) {
      TransactionTone.income => MoneyTone.income,
      TransactionTone.expense => MoneyTone.expense,
      TransactionTone.neutral => MoneyTone.neutral,
    };
    final wallet = t['wallet_name'] as String?;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onAttachments(t),
          onLongPress: () => onReverse(t),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconTile(_kindIcon(kind)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transactionTitle(t),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: p.ink,
                        ),
                      ),
                      if (wallet != null)
                        Text(
                          wallet,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.muted, fontSize: 12),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(t['amount'], tone: tone),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WalletList extends StatelessWidget {
  const _WalletList({
    required this.wallets,
    required this.currentUserId,
    required this.onReconcile,
    required this.onToggleVisibility,
  });
  final List<Map<String, dynamic>> wallets;
  final String? currentUserId;
  final ValueChanged<Map<String, dynamic>> onReconcile;
  final ValueChanged<Map<String, dynamic>> onToggleVisibility;

  @override
  Widget build(BuildContext context) {
    if (wallets.isEmpty) {
      return const EmptyState(
        icon: Icons.account_balance_wallet,
        message: 'Tambahkan dompet pertama Anda.',
      );
    }
    final p = context.palette;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: wallets.length,
      itemBuilder: (_, i) {
        final w = wallets[i];
        final isMine = w['ownerId'] == currentUserId;
        final shared = w['isShared'] == true;
        final ownPrivate = isMine && !shared;
        final visible = w['partnerVisible'] != false;
        final label = shared
            ? 'Bersama'
            : !isMine
            ? 'Milik pasangan'
            : visible
            ? 'Pribadi · terlihat'
            : 'Disembunyikan dari pasangan';
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: p.card,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onLongPress: () => onReconcile(w),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    IconTile(walletIcon('${w['walletType']}')),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${w['name']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: p.ink,
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    MoneyText(w['balance'], tone: MoneyTone.number),
                    if (ownPrivate)
                      IconButton(
                        tooltip: visible
                            ? 'Sembunyikan dari pasangan'
                            : 'Tampilkan ke pasangan',
                        icon: Icon(
                          visible ? Icons.visibility : Icons.visibility_off,
                          color: p.muted,
                        ),
                        onPressed: () => onToggleVisibility(w),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ReportTab extends StatelessWidget {
  const _ReportTab({required this.report});
  final List<Map<String, dynamic>> report;
  @override
  Widget build(BuildContext context) {
    if (report.isEmpty) {
      return const EmptyState(
        icon: Icons.bar_chart,
        message: 'Belum ada pengeluaran bulan ini.',
      );
    }
    final p = context.palette;
    double amountOf(Map<String, dynamic> r) =>
        num.tryParse('${r['amount']}')?.toDouble() ?? 0;
    final maxAmount = report
        .map(amountOf)
        .fold<double>(0, (a, b) => a > b ? a : b);
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: report.length,
      itemBuilder: (_, i) {
        final r = report[i];
        final fraction = maxAmount > 0
            ? (amountOf(r) / maxAmount).clamp(0.0, 1.0)
            : 0.0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      r['category'] as String,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                  ),
                  MoneyText(r['amount'], tone: MoneyTone.expense),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 8,
                  backgroundColor: p.track,
                  valueColor: AlwaysStoppedAnimation(p.accent),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
