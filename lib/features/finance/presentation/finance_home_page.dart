import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../app_update/presentation/about_update_page.dart';
import '../../../app/security/app_lock_controller.dart';
import '../../../app/theme.dart';
import '../../../ui/ui.dart';
import 'categories_page.dart';
import 'dashboard_tab.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_triggers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../cash_flow/presentation/cash_flow_page.dart';
import '../../profile/presentation/profile_page.dart';
import '../../settings/presentation/backup_sheet.dart';
import '../../settings/presentation/period_settings_page.dart';
import '../../settings/presentation/security_settings_page.dart';
import '../../settings/presentation/settings_tab.dart';
import '../../settings/presentation/theme_settings_page.dart';
import '../../attachments/data/attachment_service.dart';
import '../../credit/data/credit_service.dart';
import '../../credit/domain/credit_account_option.dart';
import '../../credit/presentation/credit_page.dart';
import '../../household/domain/household_context.dart';
import '../../household/presentation/invite_partner_sheet.dart';
import '../../notifications/application/notification_providers.dart';
import '../../notifications/domain/notification_schedule.dart';
import '../../notifications/presentation/notification_settings_page.dart';
import '../../../app/theme/theme_preferences.dart';
import '../../../core/database/local_data_owner.dart';
import '../../../core/logging/app_logger.dart';
import '../data/description_hint_store.dart';
import '../data/finance_service.dart';
import '../data/local_finance_writer.dart';
import '../domain/description_hints.dart';
import '../../cash_flow/domain/cash_flow_rules.dart' show DateRange;
import '../domain/range_summary.dart';
import '../domain/transaction_folding.dart';
import 'credit_payment_fields.dart';
import 'credit_purchase_fields.dart';
import 'failed_transaction_sheet.dart';
import 'filter_providers.dart';
import 'hint_suggestion_chip.dart';
import 'local_finance_providers.dart';
import 'report_page.dart';
import 'transaction_actions_sheet.dart';
import 'sync_status_line.dart';
import 'transaction_filter_bar.dart';
import 'transactions_tab.dart';
import '../domain/transaction_filter.dart';
import '../domain/finance_validation.dart';
import '../domain/privacy_rules.dart';
import '../domain/transaction_selection.dart';

final financeServiceProvider = Provider<FinanceService>(
  (ref) => FinanceService(ref.watch(supabaseClientProvider)!),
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

class FinanceHomePage extends ConsumerStatefulWidget {
  const FinanceHomePage({required this.contextData, super.key});
  final HouseholdContext contextData;

  @override
  ConsumerState<FinanceHomePage> createState() => _FinanceHomePageState();
}

class _FinanceHomePageState extends ConsumerState<FinanceHomePage> {
  static const _transactionsTab = 1;
  static const _cashFlowTab = 2;
  static const _creditTab = 3;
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
  void initState() {
    super.initState();
    // A notification tap that opened the app (or came in before this page).
    scheduleMicrotask(_routeNotificationTap);
  }

  /// Kredit, Cash Flow (Tagihan rutin) or the Catat form, by the tapped
  /// notification.
  void _routeNotificationTap() {
    if (!mounted) return;
    final target = ref.read(pendingNotificationTapProvider.notifier).consume();
    if (target == null) return;
    // Back to the tabs from any page, sheet or dialog on top.
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (target) {
      case NotificationTarget.credit:
        _selectTab(_creditTab);
      case NotificationTarget.cashFlow:
        _openCashFlowTab(section: CashFlowSection.recurring);
      case NotificationTarget.record:
        _selectTab(0);
        unawaited(_recordFromNotification());
    }
  }

  Future<void> _recordFromNotification() async {
    try {
      // On a cold start the local wallets may not be read yet.
      await ref.read(localWalletsProvider.future);
    } catch (_) {
      // The form then explains that a wallet is needed.
    }
    if (!mounted) return;
    await _showTransactionDialog(_currentWallets());
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(descriptionHintSeedProvider);
    if (widget.contextData.householdId case final householdId?) {
      // Keeps the phone reminders scheduled while signed in.
      ref.watch(notificationSchedulingProvider(householdId));
    }
    ref.listen(pendingNotificationTapProvider, (_, next) {
      if (next != null) scheduleMicrotask(_routeNotificationTap);
    });
    final dashboard = ref.watch(localDashboardProvider);
    final delta = ref.watch(pendingBalanceDeltaProvider);
    final serverWallets =
        ref.watch(localWalletsProvider).valueOrNull ?? const [];
    final wallets = walletsWithPending(serverWallets, delta);
    final transactions = ref.watch(localTransactionsProvider);
    final txFilter = ref.watch(transactionsFilterProvider);
    final txRange = watchFilterRange(
      ref,
      txFilter,
      householdStartDay: widget.contextData.reportingStartDay ?? 1,
    );
    final filteredTransactions = applyTransactionFilter(
      transactions.valueOrNull ?? const [],
      txFilter,
      txRange,
      ref.watch(walletTypesProvider),
    );
    final summary = dashboard.valueOrNull;
    final foreignUnsent =
        ref.watch(foreignUnsentCountProvider).valueOrNull ?? 0;
    final orphanFailed = ref.watch(orphanFailedCountProvider).valueOrNull ?? 0;
    final firstSync = summary == null
        ? _FirstSync(loading: dashboard.isLoading, onRetry: _sync)
        : null;
    return SyncTriggers(
      child: Scaffold(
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
        body: Column(
          children: [
            if (foreignUnsent > 0)
              _QueueBanner(
                text:
                    'Ada $foreignUnsent transaksi dari akun lain yang belum '
                    'terkirim di HP ini.',
                onDiscard: _discardForeign,
              ),
            Expanded(
              child: IndexedStack(
                index: _index,
                children: _lazy([
                  firstSync ??
                      RefreshIndicator(
                        onRefresh: _sync,
                        child: DashboardTab(
                          header: const SyncStatusLine(),
                          displayName: _displayName(),
                          householdName: widget.contextData.householdName ?? '',
                          currentUserId: ref.watch(currentUserIdProvider),
                          dashboard: {
                            ...summary!,
                            'totalBalance': balanceWithPending(
                              summary,
                              serverWallets,
                              delta,
                            ).toString(),
                          },
                          wallets: wallets,
                          transactions: transactions.valueOrNull,
                          householdStartDay:
                              widget.contextData.reportingStartDay ?? 1,
                          personalStartDay: ref
                              .watch(personalStartDayProvider)
                              .valueOrNull,
                          onAddWallet: _showWalletDialog,
                          onWallets: _openWallets,
                          onSeeAllTransactions: () =>
                              _selectTab(_transactionsTab),
                          onTransactionTap: _onTransactionTap,
                          onTransactionLongPress: _editTransaction,
                          onRecord: () => _showTransactionDialog(wallets),
                          onTransfer: () =>
                              _showTransactionDialog(wallets, transfer: true),
                          onBills: () => _openCashFlowTab(
                            section: CashFlowSection.recurring,
                          ),
                        ),
                      ),
                  firstSync != null && (transactions.valueOrNull ?? []).isEmpty
                      ? firstSync
                      : TransactionsTab(
                          header: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SyncStatusLine(),
                              if (orphanFailed > 0)
                                _QueueBanner(
                                  text:
                                      '$orphanFailed perubahan ditolak server '
                                      'dan tidak bisa dikirim.',
                                  onDiscard: _discardOrphanFailed,
                                ),
                              TransactionFilterBar(
                                filter: txFilter,
                                range: txRange,
                                categories: ref.watch(filterCategoriesProvider),
                                wallets: serverWallets,
                                onChanged: (value) =>
                                    ref
                                            .read(
                                              transactionsFilterProvider
                                                  .notifier,
                                            )
                                            .state =
                                        value,
                              ),
                              _FilteredStrip(
                                items: filteredTransactions,
                                range: txRange,
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  0,
                                ),
                                child: Text(
                                  '${filteredTransactions.length} transaksi',
                                  style: TextStyle(
                                    color: context.palette.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          emptyMessage: txFilter.isDefault
                              ? 'Belum ada transaksi periode ini.'
                              : 'Tidak ada transaksi untuk filter ini.',
                          items: filteredTransactions,
                          onTap: _onTransactionTap,
                          onLongPress: _editTransaction,
                          onRefresh: _sync,
                        ),
                  CashFlowPage(
                    contextData: widget.contextData,
                    onReport: openReport,
                    initialSection: _cashFlowSection,
                    sectionRequest: _cashFlowRequest,
                  ),
                  CreditPage(
                    householdId: widget.contextData.householdId!,
                    onChanged: _refresh,
                    onRecordPurchase: (id) =>
                        _openCreditForm(creditWalletId: id),
                    onPayBill: (id) => _openCreditForm(payCreditAccountId: id),
                  ),
                  SettingsTab(
                    profile: ProfileSummary(
                      name: _displayName(),
                      email: ref.read(authServiceProvider)?.currentEmail ?? '',
                      householdLabel:
                          '${widget.contextData.householdName ?? 'Keluarga'} · ${widget.contextData.roleLabel}',
                    ),
                    onProfile: _openProfile,
                    onWallets: _openWallets,
                    onCategory: _openCategories,
                    onPeriod: _openPeriod,
                    periodSummary: widget.contextData.reportingStartDay == null
                        ? null
                        : 'Tanggal ${widget.contextData.reportingStartDay} setiap bulan',
                    onTheme: _openTheme,
                    onSecurity: _openSecurity,
                    onNotifications: _openNotifications,
                    onBackup: () => showBackupSheet(context, ref),
                    onAbout: _openAbout,
                    onLogout: _logout,
                    onInvitePartner: widget.contextData.isOwner
                        ? () => showInvitePartnerSheet(context, ref)
                        : null,
                  ),
                ]),
              ),
            ),
          ],
        ),
        // "Catat" only on Beranda and Transaksi.
        floatingActionButton: _index > _transactionsTab
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _showTransactionDialog(wallets),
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
      ),
    );
  }

  String _displayName() {
    final name = widget.contextData.displayName.trim();
    if (name.isNotEmpty) return name;
    final email = ref.read(authServiceProvider)?.currentEmail ?? '';
    return email.split('@').first;
  }

  List<Widget> _lazy(List<Widget> tabs) => [
    for (var i = 0; i < tabs.length; i++)
      _visited.contains(i) ? tabs[i] : const SizedBox.shrink(),
  ];

  /// Keluar is refused while this account has changes the server does not
  /// have yet: they would be set aside on this phone.
  Future<void> _logout() async {
    final userId = ref.read(currentUserIdProvider);
    final unsent = userId == null
        ? const UnsentChanges(waiting: 0, refused: 0)
        : await unsentFor(ref.read(appDatabaseProvider), userId);
    if (!mounted) return;
    if (unsent.total == 0) {
      await ref.read(authServiceProvider)?.signOut();
      return;
    }
    final show = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Belum bisa keluar'),
        content: Text(unsent.signOutMessage()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Tutup'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Lihat'),
          ),
        ],
      ),
    );
    if (show == true && mounted) _selectTab(_transactionsTab);
  }

  Future<void> _discardForeign() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final confirmed = await confirmDiscard(
      context,
      title: 'Buang transaksi akun lain?',
      message:
          'Transaksi ini belum tersimpan di server dan akan hilang dari HP ini.',
    );
    if (!confirmed) return;
    await discardForeignUnsent(ref.read(appDatabaseProvider), userId);
    _snack('Transaksi akun lain dibuang.');
  }

  Future<void> _discardOrphanFailed() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final confirmed = await confirmDiscard(
      context,
      title: 'Buang perubahan ini?',
      message: 'Perubahan ini ditolak server dan tidak tersimpan.',
    );
    if (!confirmed) return;
    await discardOrphanFailed(ref.read(appDatabaseProvider), userId);
    _snack('Perubahan dibuang.');
  }

  /// Opens the shared form from the Kredit tab. A purchase is queued, so the
  /// tab must not reload until the push finished: requestSync completes when
  /// no sync is running any more (joining one already in flight) and never
  /// throws.
  Future<void> _openCreditForm({
    String? creditWalletId,
    String? payCreditAccountId,
  }) async {
    await _showTransactionDialog(
      _currentWallets(),
      transfer: payCreditAccountId != null,
      creditWalletId: creditWalletId,
      payCreditAccountId: payCreditAccountId,
    );
    await _sync();
  }

  /// Sends queued changes and pulls the latest data.
  Future<void> _sync() async => ref.read(syncEngineProvider)?.requestSync();

  /// "Muat ulang": sync the local copy and reload the screens that still read
  /// the server directly (Cash Flow).
  void _refresh() {
    unawaited(_sync());
    ref.read(financeRefreshProvider.notifier).state++;
    ref.read(cashFlowRefreshProvider.notifier).state++;
  }

  List<Map<String, dynamic>> _currentWallets() => walletsWithPending(
    ref.read(localWalletsProvider).valueOrNull ?? const [],
    ref.read(pendingBalanceDeltaProvider),
  );

  /// Pengaturan → Kategori.
  void _openCategories() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const CategoriesPage()));

  /// Pengaturan → Dompet: wallet list with add and reconcile (long-press).
  /// Every wallet is always visible to the partner.
  void _openWallets() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Consumer(
          builder: (context, ref, _) {
            final wallets = walletsWithPending(
              ref.watch(localWalletsProvider).valueOrNull ?? const [],
              ref.watch(pendingBalanceDeltaProvider),
            );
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
                currentUserId: ref.watch(currentUserIdProvider),
                onReconcile: _reconcileWallet,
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
        builder: (_) => ReportPage(
          householdStartDay: widget.contextData.reportingStartDay ?? 1,
          onTransactionTap: _onTransactionTap,
          onTransactionLongPress: _editTransaction,
        ),
      ),
    );
  }

  void _openProfile() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ProfilePage()));
  }

  void _openPeriod() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const PeriodSettingsPage()));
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

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NotificationSettingsPage()),
    );
  }

  void _openAbout() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AboutUpdatePage()));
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
                          label: 'Dipakai berdua (mis. uang tunai di rumah)',
                          icon: Icons.family_restroom,
                        ),
                      ],
                      value: shared,
                      onChanged: (value) => setSheetState(() => shared = value),
                    ),
                    const HintBox(
                      'Total keluarga di Beranda sudah menggabungkan semua '
                      'dompet kalian, jadi pilih "Dipakai berdua" hanya untuk '
                      'uang yang benar-benar dipegang bersama. Nama dan saldo '
                      'setiap dompet selalu terlihat oleh pasangan.',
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

    /// A transaction the server refused: the form opens with its values and
    /// saving replaces it (Ubah).
    LocalTransaction? resubmit,

    /// A confirmed transaction to change (Ubah transaksi): kind and scope
    /// stay, saving queues an edit of it.
    LocalTransaction? edit,

    /// Opens Pengeluaran with this credit account's wallet already chosen.
    String? creditWalletId,

    /// Opens Transfer with this credit account chosen as the destination,
    /// to pay its bill.
    String? payCreditAccountId,
  }) async {
    final userId = ref.read(currentUserIdProvider);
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
    // A partner's edit keeps the owner's wallet, so it needs none of its own.
    final walletLocked = edit != null && !edit.isOwner;
    if (transactionWallets.isEmpty && !walletLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tambahkan dompet aktif milik Anda atau gunakan dompet bersama.',
          ),
        ),
      );
      return;
    }
    // From the last sync, so Catat works offline.
    var allCategories = const <Map<String, dynamic>>[];
    try {
      allCategories = await ref.read(localCategoriesProvider.future);
    } catch (_) {
      AppLogger.info('Local categories unavailable', name: 'bekara.finance');
    }
    var hints = const <DescriptionHint>[];
    try {
      hints = await ref.read(descriptionHintStoreProvider).forOwner(userId);
    } catch (_) {
      AppLogger.info('Description hints unavailable', name: 'bekara.hints');
    }
    // Cards only for a new Pengeluaran; from the last sync, refreshed below.
    final householdId = widget.contextData.householdId;
    final creditAllowed =
        edit == null && resubmit == null && householdId != null;
    final credit = creditAllowed ? _creditServiceOrNull() : null;
    var cards = const <CreditAccountOption>[];
    if (credit != null) {
      try {
        cards = await credit.cachedAccounts(householdId!);
      } catch (_) {
        AppLogger.info('Credit cache unavailable', name: 'bekara.credit');
      }
    }
    if (!mounted) return;
    final source = resubmit ?? edit;
    final amount = TextEditingController(
      text: source == null ? '' : editableAmount(source.amount),
    );
    final creditFee = TextEditingController(text: '0');
    var tenor = 1;
    CreditAccountOption? card;
    CreditAccountOption? cardFor(String? value) {
      for (final option in cards) {
        if (value != null &&
            (creditCardValue(option) == value || option.walletId == value)) {
          return option;
        }
      }
      return null;
    }

    final description = TextEditingController(text: source?.description ?? '');
    final baseLabel = edit == null ? 'Simpan' : 'Simpan perubahan';
    final primaryLabel = ValueNotifier<String>(baseLabel);
    // Bill payment attempt: one clientReferenceId until the payment changes.
    String? payAttemptKey;
    String? payAttemptRef;
    // Transfer to a credit account: pay its bill (online only).
    CreditAccountOption? payCard;
    ({BigInt amount, String? dueDate})? printed;
    CreditAccountOption? payCardFor(String? value) =>
        value != null && value.startsWith('cr:') ? cardFor(value) : null;
    // Leaving the card takes back what it filled in.
    void dropPayCard() {
      final dropped = payCard;
      if (dropped == null) return;
      if (description.text == creditPaymentDescription(dropped)) {
        description.text = '';
      }
      if (printed != null &&
          amount.text == creditPaymentAmountText(printed!.amount)) {
        amount.text = '';
      }
      payCard = null;
      printed = null;
      primaryLabel.value = baseLabel;
    }

    final reason = TextEditingController();
    var transactionDate = source?.transactionDate ?? DateTime.now();
    var kind = source != null && source.kind != 'TRANSFER'
        ? source.kind
        : 'EXPENSE';
    var scope = source?.scope ?? 'HOUSEHOLD';
    // Ubah keeps showing the original wallet/category even when they are no
    // longer offered for new transactions (e.g. deactivated since).
    List<Map<String, dynamic>> withEditWallet(
      List<Map<String, dynamic>> list,
    ) => edit?.walletId == null || list.any((w) => w['id'] == edit!.walletId)
        ? list
        : [
            ...list,
            {'id': edit!.walletId, 'name': edit.walletName ?? 'Dompet'},
          ];
    List<Map<String, dynamic>> withEditCategory(
      List<Map<String, dynamic>> list,
    ) =>
        edit?.categoryId == null || list.any((c) => c['id'] == edit!.categoryId)
        ? list
        : [
            ...list,
            {'id': edit!.categoryId, 'name': edit.categoryName ?? 'Kategori'},
          ];
    if (payCreditAccountId != null) transfer = true;
    String? walletId =
        source?.walletId ??
        TransactionSelection.firstId(
          transfer
              ? TransactionSelection.transferSources(wallets, userId)
              : transactionWallets,
        );
    String? destinationId = resubmit?.counterpartWalletId;
    if (!transfer && kind == 'EXPENSE') card = cardFor(creditWalletId);
    if (card?.lockedScope != null) scope = card!.lockedScope!;
    // Pesan validasi inline; juga dipakai untuk galat service.
    final validation = SheetError();
    final offeredCategories = TransactionSelection.categories(
      allCategories,
      kind,
      scope,
    );
    // Kategori transaksi yang ditolak atau diubah bisa sudah disembunyikan;
    // mulai dari kategori bawaan agar dropdown tidak memegang nilai di luar
    // pilihannya.
    String? categoryId =
        offeredCategories.any(
          (category) => category['id'] == source?.categoryId,
        )
        ? source!.categoryId
        : TransactionSelection.firstId(offeredCategories);

    // Logika yang dulu ada di switch "Transfer internal".
    void setTransfer(bool value) {
      transfer = value;
      final nextWallets = transfer
          ? TransactionSelection.transferSources(wallets, userId)
          : transactionWallets;
      if (!nextWallets.any((wallet) => wallet['id'] == walletId)) {
        walletId = TransactionSelection.firstId(nextWallets);
      }
      dropPayCard();
      destinationId = null;
      if (transfer) card = null;
      validation.message = null;
    }

    // A card forces its scope; the category list follows the scope.
    void selectCard(CreditAccountOption? next) {
      card = next;
      final locked = next?.lockedScope;
      if (locked != null && locked != scope) {
        scope = locked;
        categoryId = TransactionSelection.firstId(
          TransactionSelection.categories(allCategories, kind, scope),
        );
      }
    }

    var sheetOpen = true;
    StateSetter? refreshSheet;

    // The printed bill fills the amount; offline leaves the sheet as it is.
    Future<void> loadBill(CreditAccountOption target) async {
      try {
        final result = printedBill(
          await credit!.bills(target.id, householdId!, cacheFallback: false),
        );
        if (!sheetOpen || payCard?.id != target.id) return;
        void apply() {
          printed = result;
          amount.text = creditPaymentAmountText(result.amount);
        }

        if (refreshSheet != null) {
          refreshSheet!(apply);
        } else {
          apply();
        }
      } catch (error) {
        if (!sheetOpen || payCard?.id != target.id) return;
        _sheetError(
          validation,
          CreditService.looksOffline(error)
              ? creditPaymentOfflineMessage
              : _writeError(error),
        );
      }
    }

    void selectPayCard(CreditAccountOption next) {
      final previous = payCard;
      if (description.text.trim().isEmpty ||
          (previous != null &&
              description.text == creditPaymentDescription(previous))) {
        description.text = creditPaymentDescription(next);
      }
      payCard = next;
      printed = null;
      amount.text = '';
      primaryLabel.value = 'Bayar';
      unawaited(loadBill(next));
    }

    final preselected = payCreditAccountId == null
        ? null
        : cardFor('cr:$payCreditAccountId');
    if (preselected != null) {
      destinationId = creditCardValue(preselected);
      selectPayCard(preselected);
    }
    if (credit != null) {
      // Refresh in the background; offline or failing keeps the cache.
      unawaited(() async {
        try {
          await credit.dashboard(householdId!);
          final fresh = await credit.cachedAccounts(householdId);
          if (!sheetOpen || !mounted) return;
          refreshSheet?.call(() {
            cards = fresh;
            if (card != null) selectCard(cardFor(creditCardValue(card!)));
            if (payCard != null) {
              final current = cardFor(creditCardValue(payCard!));
              if (current == null) {
                dropPayCard();
                destinationId = null;
              } else {
                payCard = current;
              }
            }
          });
        } catch (_) {
          AppLogger.info('Credit refresh skipped', name: 'bekara.credit');
        }
      }());
    }

    await BekaraSheet.show<bool>(
      context,
      title: edit == null ? 'Catat transaksi' : 'Ubah transaksi',
      primaryLabel: baseLabel,
      primaryLabelListenable: primaryLabel,
      onPrimary: () async {
        final destinations = TransactionSelection.transferDestinations(
          wallets,
          userId,
          walletId,
        );
        final categories = withEditCategory(
          TransactionSelection.categories(allCategories, kind, scope),
        );
        String? error;
        try {
          FinanceValidation.normalizeAmount(amount.text);
        } on FormatException catch (exception) {
          error = exception.message.toString();
        }
        if (error == null && card != null) {
          try {
            FinanceValidation.normalizeAmount(creditFee.text, allowZero: true);
          } on FormatException catch (exception) {
            error = exception.message.toString();
          }
        }
        if (error == null && card == null && walletId == null) {
          error = 'Pilih dompet yang dapat digunakan.';
        } else if (error == null && transfer) {
          if (destinationId == null) {
            error = 'Pilih dompet tujuan.';
          } else if (payCard == null &&
              !destinations.any((wallet) => wallet['id'] == destinationId)) {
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
        final paying = payCard;
        if (paying != null) {
          // Never queued: needs the server, and the bill allocates there.
          // A retry after an ambiguous failure reuses the reference so the
          // server dedupes; any changed field starts a new payment.
          final attemptKey = [
            paying.id,
            walletId,
            FinanceValidation.normalizeAmount(amount.text),
            description.text.trim().isEmpty
                ? creditPaymentDescription(paying)
                : description.text.trim(),
            DateFormat('yyyy-MM-dd').format(transactionDate),
          ].join('|');
          if (attemptKey != payAttemptKey) {
            payAttemptKey = attemptKey;
            payAttemptRef = const Uuid().v4();
          }
          try {
            await credit!.payBill(
              clientReferenceId: payAttemptRef,
              accountId: paying.id,
              sourceWalletId: walletId!,
              amount: amount.text,
              description: description.text.trim().isEmpty
                  ? creditPaymentDescription(paying)
                  : description.text,
              paymentDate: transactionDate,
            );
          } catch (error) {
            _sheetError(
              validation,
              CreditService.looksOffline(error)
                  ? creditPaymentOfflineMessage
                  : _writeError(error),
            );
            return null;
          }
          _afterLocalWrite('Pembayaran tagihan dicatat.');
          return true;
        }
        final writer = ref.read(localFinanceWriterProvider);
        if (edit != null) {
          try {
            await writer.recordEdit(
              serverTransactionId: edit.serverId!,
              amount: amount.text,
              transactionDate: transactionDate,
              walletId: walletId!,
              categoryId: categoryId!,
              description: description.text,
              reason: reason.text,
            );
          } catch (error) {
            _sheetError(validation, _writeError(error));
            return null;
          }
          _afterLocalWrite('Perubahan disimpan.');
          return true;
        }
        if (card != null) {
          try {
            await writer.recordCreditPurchase(
              account: card!,
              categoryId: categoryId!,
              principal: amount.text,
              financingCost: creditFee.text,
              tenor: tenor,
              description: description.text,
              scope: scope,
              transactionDate: transactionDate,
            );
          } catch (error) {
            _sheetError(validation, _writeError(error));
            return null;
          }
          // No hint recorded for card purchases: it would store a credit
          // walletId, and applying it would send a credit wallet to
          // post_transaction.
          _afterLocalWrite('Belanja kredit disimpan.');
          return true;
        }
        try {
          if (transfer) {
            if (resubmit != null) {
              await writer.resubmitTransfer(
                resubmit.localId,
                sourceWalletId: walletId!,
                destinationWalletId: destinationId!,
                amount: amount.text,
                description: description.text,
                transactionDate: transactionDate,
              );
            } else {
              await writer.recordTransfer(
                sourceWalletId: walletId!,
                destinationWalletId: destinationId!,
                amount: amount.text,
                description: description.text,
                transactionDate: transactionDate,
              );
            }
          } else if (resubmit != null) {
            await writer.resubmit(
              resubmit.localId,
              walletId: walletId!,
              categoryId: categoryId!,
              kind: kind,
              amount: amount.text,
              description: description.text,
              scope: scope,
              privacyMode: privacyForScope(scope),
              transactionDate: transactionDate,
            );
          } else {
            await writer.recordTransaction(
              walletId: walletId!,
              categoryId: categoryId!,
              kind: kind,
              amount: amount.text,
              description: description.text,
              scope: scope,
              privacyMode: privacyForScope(scope),
              transactionDate: transactionDate,
            );
          }
        } catch (error) {
          _sheetError(validation, _writeError(error));
          return null;
        }
        if (!transfer) {
          await _recordHint(
            ownerId: userId,
            kind: kind,
            description: description.text,
            categoryId: categoryId!,
            walletId: walletId!,
            scope: scope,
            privacyMode: privacyForScope(scope),
          );
        }
        _afterLocalWrite('Transaksi disimpan.');
        return true;
      },
      builder: (_) => DisposeWith(
        controllers: [amount, description, reason, creditFee],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            validation.bind(context, setSheetState);
            refreshSheet = setSheetState;
            final cardsOffered =
                !transfer && kind == 'EXPENSE' && creditAllowed;
            final suggestion = transfer || edit != null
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
                        suggestion.walletId == walletId));
            final selectableWallets = transfer
                ? TransactionSelection.transferSources(wallets, userId)
                : withEditWallet(transactionWallets);
            final destinations = TransactionSelection.transferDestinations(
              wallets,
              userId,
              walletId,
            );
            final categories = withEditCategory(
              TransactionSelection.categories(allCategories, kind, scope),
            );
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (edit == null)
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
                            if (kind != 'EXPENSE' && card != null) {
                              card = null;
                              walletId = TransactionSelection.firstId(
                                transactionWallets,
                              );
                            }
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
                    if (walletLocked)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.account_balance_wallet),
                        title: Text(edit.walletName ?? 'Dompet'),
                        subtitle: const Text(
                          'Hanya pemilik transaksi yang bisa mengganti dompet.',
                        ),
                      )
                    else if (selectableWallets.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ValueKey(
                          'wallet-$transfer-$walletId-${card?.id}-${cards.length}',
                        ),
                        initialValue: cardsOffered && card != null
                            ? creditCardValue(card!)
                            : walletId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: transfer
                              ? 'Dari dompet'
                              : kind == 'EXPENSE'
                              ? 'Bayar pakai'
                              : 'Dompet',
                        ),
                        items: [
                          ...selectableWallets.map(
                            (wallet) => DropdownMenuItem(
                              value: wallet['id'] as String,
                              child: Text(
                                (wallet['availableBalance'] ??
                                            wallet['balance']) ==
                                        null
                                    ? '${wallet['name']}'
                                    : '${wallet['name']} - ${formatRupiah(wallet['availableBalance'] ?? wallet['balance'])} tersedia',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          if (cardsOffered) ...creditCardItems(context, cards),
                        ],
                        onChanged: (value) => setSheetState(() {
                          final picked = cardsOffered ? cardFor(value) : null;
                          if (picked != null) {
                            selectCard(picked);
                          } else {
                            card = null;
                            walletId = value;
                          }
                          if (payCard == null) destinationId = null;
                          validation.message = null;
                        }),
                      )
                    else
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.warning_amber),
                        title: Text('Tidak ada dompet yang dapat digunakan.'),
                      ),
                    if (transfer &&
                        (destinations.isNotEmpty ||
                            (creditAllowed &&
                                creditPayItems(
                                  context,
                                  cards,
                                  keep: destinationId,
                                ).isNotEmpty)))
                      DropdownButtonFormField<String>(
                        key: ValueKey(
                          'destination-$walletId-$destinationId-${cards.length}',
                        ),
                        initialValue: destinationId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Ke'),
                        items: [
                          ..._destinationItems(
                            TransactionSelection.transferDestinationGroups(
                              wallets,
                              userId,
                              walletId,
                            ),
                          ),
                          if (creditAllowed)
                            ...creditPayItems(
                              context,
                              cards,
                              keep: destinationId,
                            ),
                        ],
                        onChanged: (value) => setSheetState(() {
                          final picked = payCardFor(value);
                          if (picked == null) dropPayCard();
                          destinationId = value;
                          validation.message = null;
                          if (picked != null) selectPayCard(picked);
                        }),
                      )
                    else if (transfer)
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.info_outline),
                        title: Text('Tidak ada dompet tujuan yang tersedia.'),
                      ),
                    if (transfer &&
                        destinations.any(
                          (wallet) =>
                              wallet['id'] == destinationId &&
                              wallet['ownerId'] != userId &&
                              wallet['isShared'] != true,
                        ))
                      const HintBox(
                        'Transfer ke dompet pasangan terlihat oleh kalian berdua.',
                      ),
                    if (transfer && payCard != null)
                      CreditPaymentFields(card: payCard!, bill: printed),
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
                    if (cardsOffered && card != null)
                      CreditPurchaseFields(
                        card: card!,
                        amount: amount,
                        fee: creditFee,
                        tenor: tenor,
                        onTenorChanged: (value) =>
                            setSheetState(() => tenor = value),
                        onChanged: () => setSheetState(() {}),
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
                          if (suggestion.walletId != null) {
                            walletId = suggestion.walletId;
                            card = null;
                          }
                          // A card keeps its forced scope, whatever the hint says.
                          final locked = card?.lockedScope;
                          if (locked != null && locked != scope) {
                            scope = locked;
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
                    if (edit != null) ...[
                      TextField(
                        controller: reason,
                        decoration: const InputDecoration(
                          labelText: 'Alasan (opsional)',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const HintBox('Nilai lama tetap tersimpan di riwayat.'),
                    ],
                  ],
                ),
                if (!transfer && edit == null)
                  FormSection(
                    'Siapa yang boleh melihat?',
                    children: [
                      ChoiceCards<String>(
                        options: [
                          if (card?.lockedScope != 'PRIVATE')
                            const ChoiceOption(
                              value: 'HOUSEHOLD',
                              label: 'Keluarga',
                              icon: Icons.family_restroom,
                            ),
                          if (card?.lockedScope != 'HOUSEHOLD')
                            const ChoiceOption(
                              value: 'PRIVATE',
                              label: 'Pribadi',
                              icon: Icons.visibility_off_outlined,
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
                      if (card != null && creditScopeHint(card!) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: HintBox(creditScopeHint(card!)!),
                        ),
                      if (scope == 'PRIVATE')
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: HintBox(privateSummaryNote),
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
    sheetOpen = false;
    primaryLabel.dispose();
  }

  /// The credit service, or null when it cannot be built (no client yet).
  CreditService? _creditServiceOrNull() {
    try {
      return ref.read(creditServiceProvider);
    } catch (_) {
      return null;
    }
  }

  /// Item dropdown tujuan transfer dengan judul kelompok yang tidak bisa
  /// dipilih: "Dompetku" lalu "Dompet pasangan".
  List<DropdownMenuItem<String>> _destinationItems(
    ({List<Map<String, dynamic>> mine, List<Map<String, dynamic>> partner})
    groups,
  ) {
    DropdownMenuItem<String> header(String key, String label) =>
        DropdownMenuItem(
          value: key,
          enabled: false,
          child: Text(
            label,
            style: TextStyle(
              color: context.palette.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
    DropdownMenuItem<String> item(Map<String, dynamic> wallet) =>
        DropdownMenuItem(
          value: wallet['id'] as String,
          child: Text(
            wallet['name'] as String,
            overflow: TextOverflow.ellipsis,
          ),
        );
    return [
      if (groups.mine.isNotEmpty) ...[
        header('group:mine', 'Dompetku'),
        ...groups.mine.map(item),
      ],
      if (groups.partner.isNotEmpty) ...[
        header('group:partner', 'Dompet pasangan'),
        ...groups.partner.map(item),
      ],
    ];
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

  /// Menjalankan aksi lalu memuat ulang; mengembalikan pesan galat
  /// (null = sukses) agar sheet tetap terbuka saat gagal.
  Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
      _refresh();
      return null;
    } catch (error) {
      return FinanceValidation.friendlyError(error);
    }
  }

  /// Galat dari tulis lokal sebagai pesan untuk pengguna.
  static String _writeError(Object error) => error is StateError
      ? error.message
      : FinanceValidation.friendlyError(error);

  /// After a change is stored on this phone: send it in the background.
  void _afterLocalWrite(String message) {
    unawaited(_sync());
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Tap on a transaction: failed → Ubah/Buang; one that can be changed →
  /// Ubah, Lampiran, Lihat riwayat, Hapus; otherwise riwayat (changed or
  /// cancelled) or attachments.
  Future<void> _onTransactionTap(DisplayTransaction item) async {
    final row = item.row;
    final failed =
        item.failedChange ?? (row.syncState == 'FAILED' ? row : null);
    if (failed != null) {
      final action = await showFailedTransactionSheet(
        context,
        failed,
        walletIds: _knownWalletIds(),
      );
      if (!mounted) return;
      switch (action) {
        case FailedTransactionAction.edit:
          await _showTransactionDialog(
            _currentWallets(),
            transfer: row.kind == 'TRANSFER',
            resubmit: row,
          );
        case FailedTransactionAction.discard:
          await ref.read(localFinanceWriterProvider).discard(failed.localId);
          _snack(failed == row ? 'Transaksi dibuang.' : 'Perubahan dibuang.');
        case null:
          break;
      }
      return;
    }
    final serverId = row.serverId;
    final synced = serverId != null && row.syncState == 'SYNCED';
    if (canEditTransaction(item, walletIds: _knownWalletIds()) &&
        (synced || item.state == DisplayState.normal)) {
      if (!synced) {
        _snack(LocalFinanceWriter.waitForSync);
        return;
      }
      final action = await showTransactionActionsSheet(context, item);
      if (!mounted) return;
      switch (action) {
        case TransactionAction.edit:
          await _editTransaction(item);
        case TransactionAction.attachments:
          await _showAttachments(serverId);
        case TransactionAction.history:
          await showTransactionHistorySheet(
            context,
            item,
            onAttachments: () => _showAttachments(serverId),
          );
        case TransactionAction.delete:
          await _deleteTransaction(item);
        case null:
          break;
      }
      return;
    }
    if (item.state != DisplayState.normal) {
      await showTransactionHistorySheet(
        context,
        item,
        onAttachments: serverId == null
            ? null
            : () => _showAttachments(serverId),
      );
      return;
    }
    if (serverId == null) {
      _snack('Lampiran bisa ditambahkan setelah transaksi terkirim.');
      return;
    }
    await _showAttachments(serverId);
  }

  /// Ubah transaksi (also the long-press shortcut).
  /// Ids of the cached wallets (credit wallets are not among them).
  Set<String> _knownWalletIds() => {
    for (final wallet in _currentWallets()) wallet['id'] as String,
  };

  Future<void> _editTransaction(DisplayTransaction item) async {
    if (!canEditTransaction(item, walletIds: _knownWalletIds())) return;
    final row = item.row;
    if (row.serverId == null || row.syncState != 'SYNCED') {
      _snack(LocalFinanceWriter.waitForSync);
      return;
    }
    await _showTransactionDialog(_currentWallets(), edit: row);
  }

  Future<void> _deleteTransaction(DisplayTransaction item) async {
    final serverId = item.row.serverId;
    if (serverId == null) return;
    final reason = await confirmDeleteTransaction(context);
    if (reason == null || !mounted) return;
    try {
      await ref
          .read(localFinanceWriterProvider)
          .recordDelete(serverTransactionId: serverId, reason: reason);
    } catch (failure) {
      _snack(_writeError(failure));
      return;
    }
    _afterLocalWrite('Transaksi dihapus.');
  }

  Future<void> _reconcileWallet(Map<String, dynamic> wallet) async {
    // The server compares against its own balance; pending changes would be
    // counted twice.
    if (ref.read(pendingBalanceDeltaProvider).containsKey(wallet['id'])) {
      _snack(LocalFinanceWriter.waitForSync);
      return;
    }
    final balance = TextEditingController(
      text: editableAmount('${wallet['balance']}'),
    );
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

  Future<void> _showAttachments(String transactionId) async {
    final client = ref.read(supabaseClientProvider);
    final householdId = widget.contextData.householdId;
    if (client == null || householdId == null) return;
    final service = AttachmentService(client);
    var attachments = <Map<String, dynamic>>[];
    try {
      attachments = await service.list(transactionId);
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
                      attachments = await service.list(transactionId);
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
                    transactionId: transactionId,
                    originalName: file.name,
                    contentType: contentType,
                    bytes: file.bytes!,
                  );
                  attachments = await service.list(transactionId);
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

class _WalletList extends StatelessWidget {
  const _WalletList({
    required this.wallets,
    required this.currentUserId,
    required this.onReconcile,
  });
  final List<Map<String, dynamic>> wallets;
  final String? currentUserId;
  final ValueChanged<Map<String, dynamic>> onReconcile;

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
        final label = shared
            ? 'Bersama'
            : !isMine
            ? 'Milik pasangan'
            : 'Pribadi · selalu terlihat pasangan';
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

/// Beranda/Transaksi before the first sync on this phone: a spinner while
/// the first download runs, otherwise what to do.
class _FirstSync extends ConsumerWidget {
  const _FirstSync({required this.loading, required this.onRetry});

  /// The local copy is still being opened.
  final bool loading;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final syncing =
        ref.watch(syncStatusProvider).valueOrNull?.phase == SyncPhase.syncing;
    if (loading || syncing) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text('Mengunduh data…', style: TextStyle(color: p.muted)),
          ],
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconTile(Icons.cloud_download_outlined, size: 64),
            const SizedBox(height: 12),
            Text(
              'Belum ada data. Sambungkan internet untuk sinkron pertama.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

/// Warning strip with a **Buang** action (queued changes that cannot be
/// sent from this account).
class _QueueBanner extends StatelessWidget {
  const _QueueBanner({required this.text, required this.onDiscard});

  final String text;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: ListTile(
      leading: const Icon(Icons.cloud_off_outlined),
      title: Text(text, style: const TextStyle(fontSize: 13)),
      trailing: TextButton(onPressed: onDiscard, child: const Text('Buang')),
    ),
  );
}

/// Keluar | Masuk | Selisih of the rows the active filter shows.
class _FilteredStrip extends StatelessWidget {
  const _FilteredStrip({required this.items, required this.range});

  final List<DisplayTransaction> items;
  final DateRange range;

  @override
  Widget build(BuildContext context) {
    final s = summarizeRange(items, range);
    return StatStrip(
      expense: s.expense.toString(),
      income: s.income.toString(),
      net: s.net,
    );
  }
}
