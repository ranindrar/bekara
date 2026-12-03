import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/sync/sync_providers.dart';
import '../../finance/presentation/sync_status_line.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/data/finance_service.dart';
import '../../finance/data/personal_period_store.dart';
import '../../finance/presentation/filter_providers.dart';
import '../../finance/domain/finance_validation.dart';
import '../../finance/domain/transaction_selection.dart';
import '../../../ui/ui.dart';
import '../../household/domain/household_context.dart';
import '../../notifications/data/recurring_occurrence_cache.dart';
import '../data/cash_flow_service.dart';
import '../domain/obligation_batch.dart';
import '../domain/period_scope.dart';
import 'cash_flow_period_providers.dart';
import 'period_picker_sheet.dart';

final cashFlowServiceProvider = Provider<CashFlowService>(
  (ref) => CashFlowService(ref.watch(supabaseClientProvider)!),
);

/// Last known connectivity; null until the first event (treated as online).
final cashFlowOnlineProvider = StreamProvider<bool>(
  (ref) => ref.watch(connectivityChangesProvider),
);
final cashFlowRefreshProvider = StateProvider<int>((ref) => 0);
final cashFlowDataProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  ref.watch(cashFlowRefreshProvider);
  ref.watch(currentUserIdProvider);
  final service = ref.watch(cashFlowServiceProvider);
  final finance = FinanceService(ref.watch(supabaseClientProvider)!);
  final values = await Future.wait([
    service.periods(),
    service.forecast(),
    service.lockedFunds(),
    service.obligations(),
    finance.wallets(),
    finance.categories('EXPENSE'),
  ]);
  final periods = values[0] as List<Map<String, dynamic>>;
  final today = DateTime.now();
  bool isCurrent(Map<String, dynamic>? period, String type) {
    if (period == null || period['type'] != type) return false;
    final start = DateTime.parse(period['startDate'] as String);
    final end = DateTime.parse(period['endDate'] as String);
    final date = DateTime(today.year, today.month, today.day);
    return !date.isBefore(start) && !date.isAfter(end);
  }

  final activeHousehold = periods.cast<Map<String, dynamic>?>().firstWhere(
    (period) => isCurrent(period, 'HOUSEHOLD'),
    orElse: () => null,
  );
  final activePersonal = periods.cast<Map<String, dynamic>?>().firstWhere(
    (period) => isCurrent(period, 'PERSONAL'),
    orElse: () => null,
  );
  final userId = ref.read(currentUserIdProvider);
  if (activePersonal != null && userId != null) {
    // Laporan/Transaksi "Periode ini" with Cakupan Pribadi reads this day.
    try {
      await ref
          .read(personalPeriodStoreProvider)
          .rememberFromPeriodStart(
            userId,
            DateTime.parse(activePersonal['startDate'] as String),
          );
      ref.invalidate(personalStartDayProvider);
    } catch (_) {
      // Optional: "Periode ini" then uses the household day.
    }
  }
  if (userId != null) {
    // Recurring bill reminders are scheduled from this copy.
    try {
      await ref
          .read(recurringOccurrenceCacheProvider)
          .save(userId, values[3] as List<Map<String, dynamic>>);
    } catch (_) {
      // Optional: reminders keep the previous copy.
    }
  }
  int periodGroup(Map<String, dynamic> period) {
    if (isCurrent(period, period['type'] as String)) return 0;
    final end = DateTime.parse(period['endDate'] as String);
    return end.isBefore(DateTime(today.year, today.month, today.day)) ? 1 : 2;
  }

  periods.sort((left, right) {
    final leftGroup = periodGroup(left);
    final rightGroup = periodGroup(right);
    if (leftGroup != rightGroup) return leftGroup.compareTo(rightGroup);
    final leftStart = DateTime.parse(left['startDate'] as String);
    final rightStart = DateTime.parse(right['startDate'] as String);
    return leftGroup == 1
        ? rightStart.compareTo(leftStart)
        : leftStart.compareTo(rightStart);
  });
  final budgetGroups = await Future.wait([
    if (activeHousehold != null)
      service.budgets(activeHousehold['id'] as String),
    if (activePersonal != null) service.budgets(activePersonal['id'] as String),
  ]);
  final budgets = budgetGroups.expand((group) => group).toList();
  return {
    'periods': periods,
    'forecast': values[1],
    'funds': values[2],
    'obligations': values[3],
    'wallets': values[4],
    'categories': values[5],
    'budgets': budgets,
    'activeHouseholdPeriod': activeHousehold,
    'activePersonalPeriod': activePersonal,
  };
});

enum CashFlowSection { top, recurring }

class CashFlowPage extends ConsumerStatefulWidget {
  const CashFlowPage({
    required this.contextData,
    this.onReport,
    this.initialSection = CashFlowSection.top,
    this.sectionRequest = 0,
    super.key,
  });

  final HouseholdContext contextData;

  /// Shows the "Laporan" action when non-null.
  final VoidCallback? onReport;
  final CashFlowSection initialSection;

  /// Bump to scroll to [initialSection] again while the page stays mounted
  /// (the page lives in a tab).
  final int sectionRequest;

  @override
  ConsumerState<CashFlowPage> createState() => _CashFlowPageState();
}

class _CashFlowPageState extends ConsumerState<CashFlowPage> {
  final _recurringKey = GlobalKey();
  final _scrollController = ScrollController();
  bool _scrolled = false;
  // Occurrence ids the user unchecked in the "Jatuh tempo" card.
  final _unchecked = <String>{};

  @override
  void didUpdateWidget(CashFlowPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sectionRequest != widget.sectionRequest) _scrolled = false;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToInitialSection() {
    if (_scrolled || widget.initialSection != CashFlowSection.recurring) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _recurringKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target);
        return;
      }
      // The title is lazily built; jump near the end so it gets laid out.
      if (!_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final late = _recurringKey.currentContext;
        if (mounted && late != null) Scrollable.ensureVisible(late);
      });
    });
  }

  static const _scopeOptions = [
    ChoiceOption(value: 'HOUSEHOLD', label: 'Keluarga', icon: Icons.home),
    ChoiceOption(value: 'PRIVATE', label: 'Pribadi', icon: Icons.person),
  ];

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(cashFlowDataProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: FilledButton(
              onPressed: _refresh,
              child: const Text('Muat ulang Cash Flow'),
            ),
          ),
          data: (data) {
            _scrollToInitialSection();
            return _content(data);
          },
        );
  }

  static DateTime _day(Object? iso) {
    final d = DateTime.parse('$iso');
    return DateTime(d.year, d.month, d.day);
  }

  Widget _content(Map<String, dynamic> data) {
    final p = context.palette;
    final scope = ref.watch(cashFlowScopeProvider);
    final today = ref.watch(filterClockProvider)();
    final forecast = data['forecast'] as Map<String, dynamic>;
    final funds = data['funds'] as List<Map<String, dynamic>>;
    final obligations = data['obligations'] as List<Map<String, dynamic>>;
    final periods = cashFlowPeriodsFor(
      data['periods'] as List<Map<String, dynamic>>,
      scope,
      today,
    );
    final index = periods.isEmpty
        ? 0
        : ref.watch(selectedPeriodIndexProvider).clamp(0, periods.length - 1);
    final period = periods.isEmpty ? null : periods[index];
    final previous = index + 1 < periods.length ? periods[index + 1] : null;
    final dayOnly = DateTime(today.year, today.month, today.day);
    final start = period == null ? null : _day(period['startDate']);
    final end = period == null ? null : _day(period['endDate']);
    final isCurrent =
        start != null &&
        end != null &&
        !dayOnly.isBefore(start) &&
        !dayOnly.isAfter(end);

    // Budgets: the active period came with the page data; others are loaded
    // on demand.
    final activeId =
        (data[scope == PeriodScope.household
                ? 'activeHouseholdPeriod'
                : 'activePersonalPeriod']
            as Map<String, dynamic>?)?['id'];
    AsyncValue<List<Map<String, dynamic>>> budgetState;
    if (period == null) {
      budgetState = const AsyncData([]);
    } else if (period['id'] == activeId) {
      budgetState = AsyncData([
        for (final b in data['budgets'] as List<Map<String, dynamic>>)
          if (b['periodId'] == null || b['periodId'] == period['id']) b,
      ]);
    } else {
      budgetState = ref.watch(cashFlowBudgetsProvider('${period['id']}'));
    }
    final budgets = budgetState.valueOrNull ?? const <Map<String, dynamic>>[];

    Widget empty(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(text, style: TextStyle(color: p.muted)),
    );

    final income = period == null ? 0 : periodSummaryValue(period, 'income');
    final expense = period == null ? 0 : periodSummaryValue(period, 'expense');

    Widget? hero;
    if (scope == PeriodScope.household &&
        (period == null || (index == 0 && isCurrent))) {
      hero = _ForecastCard(forecast: forecast);
    } else if (period != null) {
      hero = HeroCard(
        title: 'Selisih periode',
        amount: income - expense,
        caption:
            '${isCurrent ? 'Periode berjalan' : 'Periode sudah selesai'}'
            ' · Masuk ${formatRupiah(income, compact: true)}'
            ' · Keluar ${formatRupiah(expense, compact: true)}',
      );
    }

    Widget? delta(num now, num before, {required bool upIsBad}) {
      if (previous == null || before <= 0) return null;
      final pct = ((now - before) / before * 100).round();
      final bad = upIsBad ? pct > 0 : pct < 0;
      return Pill(
        '${pct > 0 ? '+' : ''}$pct% vs periode lalu',
        kind: pct == 0
            ? PillKind.neutral
            : bad
            ? PillKind.bad
            : PillKind.good,
        icon: pct == 0
            ? null
            : pct > 0
            ? Icons.arrow_upward
            : Icons.arrow_downward,
      );
    }

    final contentWidgets = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: SegmentedPills<PeriodScope>(
          value: scope,
          options: [for (final s in PeriodScope.values) PillOption(s, s.label)],
          onChanged: (s) {
            ref.read(cashFlowScopeProvider.notifier).state = s;
            ref.read(selectedPeriodIndexProvider.notifier).state = 0;
          },
        ),
      ),
      if (hero != null)
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: hero)
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
          child: empty('Belum ada periode ${scope.label.toLowerCase()}.'),
        ),
      if (period != null && start != null && end != null) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: _PeriodCard(
            scope: scope,
            start: start,
            end: end,
            today: dayOnly,
            current: isCurrent,
            budgets: budgets,
            budgetsLoading: budgetState.isLoading,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: StatPair(
            expense: expense,
            income: income,
            expenseDelta: delta(
              expense,
              previous == null ? 0 : periodSummaryValue(previous, 'expense'),
              upIsBad: true,
            ),
            incomeDelta: delta(
              income,
              previous == null ? 0 : periodSummaryValue(previous, 'income'),
              upIsBad: false,
            ),
          ),
        ),
      ],
      ActionTiles(
        actions: [
          QuickAction(
            icon: Icons.savings_outlined,
            label: 'Budget',
            onTap: () => _showBudgetDialog(data),
          ),
          QuickAction(
            icon: Icons.lock_outline,
            label: 'Kunci dana',
            onTap: () => _showFundDialog(data),
          ),
          QuickAction(
            icon: Icons.event_repeat,
            label: 'Tagihan',
            onTap: () => _showObligationDialog(data),
          ),
          if (widget.onReport case final onReport?)
            QuickAction(
              icon: Icons.pie_chart_outline,
              label: 'Laporan',
              onTap: onReport,
            ),
        ],
      ),
      const SyncStatusLine(prefix: 'Sinkron otomatis'),
      SectionHeader(isCurrent ? 'Budget periode aktif' : 'Budget periode ini'),
      if (budgetState.isLoading)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (budgets.isEmpty)
        empty('Belum ada budget.')
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: BekaraCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [for (final b in budgets) _BudgetRow(budget: b)],
            ),
          ),
        ),
      const SectionHeader('Dana terkunci (soft lock)'),
      if (funds.isEmpty) empty('Belum ada alokasi terkunci.'),
      for (final fund in funds)
        BekaraCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const IconTile(Icons.lock_outline, tone: ChipTone.plan),
            title: Text(fund['label'] as String),
            subtitle: Text(fund['wallet'] as String),
            trailing: MoneyText(fund['amount'], tone: MoneyTone.number),
            onLongPress: () => _releaseFund(fund),
          ),
        ),
      ..._dueSection(
        obligations,
        data['wallets'] as List<Map<String, dynamic>>,
      ),
      SectionHeader(
        'Tagihan rutin',
        key: _recurringKey,
        action: TextButton(
          onPressed: () => _showObligationDialog(data),
          child: const Text('+ Tambah'),
        ),
      ),
      if (obligations.isEmpty) empty('Belum ada tagihan rutin.'),
      for (final item in obligations.take(20))
        BekaraCard(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: IconTile(
              item['status'] == 'PAID' ? Icons.check_circle : Icons.schedule,
              tone: item['status'] == 'PAID'
                  ? ChipTone.income
                  : ChipTone.accent,
            ),
            title: Text(item['name'] as String),
            subtitle: Text(
              '${item['kind'] == 'TRANSFER' ? '→ ${item['destinationWallet']} · ' : ''}${item['dueDate']} · ${statusLabel(item['frequency'])} · ${statusLabel(item['status'])}',
            ),
            trailing: MoneyText(
              item['actualAmount'] ?? item['estimatedAmount'],
              tone: MoneyTone.number,
            ),
            onTap: item['status'] == 'PENDING'
                ? () => _resolveOccurrence(item)
                : null,
          ),
        ),
    ];

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.only(bottom: 96),
            children: contentWidgets,
          ),
        ),
        if (start != null && end != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: Center(
              child: FloatingPeriodPill(
                title: '${shortRange(start, end)} ${end.year}',
                subtitle:
                    '${isCurrent ? 'Periode ini' : 'Periode lalu'} · ${scope.label}',
                onTap: () => showPeriodPickerSheet(context),
              ),
            ),
          ),
      ],
    );
  }

  void _refresh() {
    ref.read(cashFlowRefreshProvider.notifier).state++;
    ref.read(cashFlowDataProvider.future);
  }

  /// Runs [action], reloads Cash Flow and confirms with [success].
  Future<void> _run(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      _refresh();
      if (success != null) _message(success);
    } catch (error) {
      _message(FinanceValidation.friendlyError(error));
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------------------------------------------------------------- sheets

  /// Sheet form standar. [submit] berisi validasi + panggilan layanan dan
  /// mengembalikan pesan galat (null = selesai, sheet ditutup). Galat tampil
  /// di dalam sheet; bila sheet sudah tidak teratas, jatuh ke SnackBar.
  Future<bool> _formSheet({
    required String title,
    String? subtitle,
    required String primaryLabel,
    required List<ChangeNotifier> controllers,
    required Future<String?> Function() submit,
    required List<Widget> Function(BuildContext, StateSetter) fields,
  }) async {
    final error = SheetError();
    final result = await BekaraSheet.show<bool>(
      context,
      title: title,
      subtitle: subtitle,
      primaryLabel: primaryLabel,
      onPrimary: () async {
        final failure = await submit();
        if (failure == null) return true;
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: controllers,
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...fields(context, setSheetState),
                SheetErrorText(error.message),
              ],
            );
          },
        ),
      ),
    );
    return result == true;
  }

  void _sheetError(SheetError error, String message) {
    if (error.show(message)) return;
    _message(message);
  }

  /// Seperti [_run], tetapi galat dikembalikan sebagai pesan (null = sukses)
  /// agar sheet tetap terbuka. Sukses: muat ulang data Cash Flow.
  Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      return FinanceValidation.friendlyError(error);
    }
    _refresh();
    return null;
  }

  Future<void> _showBudgetDialog(Map<String, dynamic> data) async {
    final householdPeriod =
        data['activeHouseholdPeriod'] as Map<String, dynamic>?;
    final personalPeriod =
        data['activePersonalPeriod'] as Map<String, dynamic>?;
    final categories = data['categories'] as List<Map<String, dynamic>>;
    if (householdPeriod == null ||
        personalPeriod == null ||
        categories.isEmpty) {
      return;
    }
    var categoryId = categories.first['id'] as String;
    var scope = 'HOUSEHOLD';
    final amount = TextEditingController();
    await _formSheet(
      title: 'Tambah budget',
      subtitle: 'Batas belanja per kategori untuk periode aktif.',
      primaryLabel: 'Simpan',
      controllers: [amount],
      submit: () => _attempt(
        () => ref
            .read(cashFlowServiceProvider)
            .saveBudget(
              periodId:
                  (scope == 'HOUSEHOLD'
                          ? householdPeriod
                          : personalPeriod)['id']
                      as String,
              categoryId: categoryId,
              scope: scope,
              amount: FinanceValidation.normalizeAmount(amount.text),
            ),
      ),
      fields: (context, setSheetState) => [
        FormSection(
          'Untuk',
          children: [
            ChoiceCards<String>(
              options: _scopeOptions,
              value: scope,
              onChanged: (value) => setSheetState(() => scope = value),
            ),
          ],
        ),
        FormSection(
          'Budget',
          children: [
            DropdownButtonFormField<String>(
              initialValue: categoryId,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: categories
                  .map(
                    (item) => DropdownMenuItem(
                      value: item['id'] as String,
                      child: Text(item['name'] as String),
                    ),
                  )
                  .toList(),
              onChanged: (value) => categoryId = value!,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Batas budget'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showFundDialog(Map<String, dynamic> data) async {
    final wallets = data['wallets'] as List<Map<String, dynamic>>;
    if (wallets.isEmpty) return;
    var walletId = wallets.first['id'] as String;
    final label = TextEditingController();
    final amount = TextEditingController();
    await _formSheet(
      title: 'Kunci sebagian saldo',
      primaryLabel: 'Kunci',
      controllers: [label, amount],
      submit: () => _attempt(
        () => ref
            .read(cashFlowServiceProvider)
            .saveLockedFund(
              walletId: walletId,
              label: FinanceValidation.requiredText(
                label.text,
                'Tujuan dana',
                minLength: 2,
              ),
              amount: FinanceValidation.normalizeAmount(amount.text),
            ),
      ),
      fields: (context, setSheetState) => [
        FormSection(
          'Dari dompet',
          children: [
            DropdownButtonFormField<String>(
              initialValue: walletId,
              isExpanded: true,
              items: wallets
                  .map(
                    (item) => DropdownMenuItem(
                      value: item['id'] as String,
                      child: Text(
                        '${item['name']} · tersedia ${formatRupiah(item['availableBalance'])}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => walletId = value!,
            ),
          ],
        ),
        FormSection(
          'Dana',
          children: [
            TextField(
              controller: label,
              decoration: const InputDecoration(labelText: 'Tujuan dana'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Nominal'),
            ),
          ],
        ),
        const HintBox(
          'Soft lock tidak memblokir rekening bank. Penggunaan dana memerlukan pelepasan alokasi.',
        ),
      ],
    );
  }

  Future<void> _releaseFund(Map<String, dynamic> fund) async {
    await _run(
      () => ref
          .read(cashFlowServiceProvider)
          .releaseLockedFund(fund['id'] as String, fund['version'] as int),
      success: 'Dana dilepas.',
    );
  }

  Future<void> _showObligationDialog(Map<String, dynamic> data) async {
    final wallets = data['wallets'] as List<Map<String, dynamic>>;
    final categories = data['categories'] as List<Map<String, dynamic>>;
    if (wallets.isEmpty || categories.isEmpty) return;
    final userId = ref.read(currentUserIdProvider) ?? '';
    // Transfer sources are the user's own wallets only.
    final ownWallets = TransactionSelection.transferSources(wallets, userId);
    var kind = 'EXPENSE';
    var walletId = wallets.first['id'] as String;
    var categoryId = categories.first['id'] as String;
    String? destinationId;
    var frequency = 'MONTHLY';
    var scope = 'HOUSEHOLD';
    var dueDate = DateTime.now();
    final name = TextEditingController();
    final amount = TextEditingController();
    bool isTransfer() => kind == 'TRANSFER';
    // Destinations exclude the current source wallet.
    ({List<Map<String, dynamic>> mine, List<Map<String, dynamic>> partner})
    groupsFor() => TransactionSelection.transferDestinationGroups(
      wallets,
      userId,
      walletId,
    );
    String? firstDestination() => groupsFor().mine
        .followedBy(groupsFor().partner)
        .map((w) => w['id'] as String)
        .firstOrNull;
    List<DropdownMenuItem<String>> destinationItems() {
      final groups = groupsFor();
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

    await _formSheet(
      title: 'Tambah tagihan rutin',
      primaryLabel: 'Simpan',
      controllers: [name, amount],
      submit: () => _attempt(() {
        final billName = FinanceValidation.requiredText(
          name.text,
          'Nama tagihan',
          minLength: 2,
        );
        if (isTransfer()) {
          if (destinationId == null) {
            throw const FormatException('Pilih dompet tujuan.');
          }
          if (destinationId == walletId) {
            throw const FormatException('Dompet tujuan harus berbeda.');
          }
        }
        return ref
            .read(cashFlowServiceProvider)
            .saveObligation(
              name: billName,
              walletId: walletId,
              kind: kind,
              categoryId: isTransfer() ? null : categoryId,
              destinationWalletId: isTransfer() ? destinationId : null,
              scope: isTransfer() ? 'HOUSEHOLD' : scope,
              frequency: frequency,
              estimatedAmount: FinanceValidation.normalizeAmount(amount.text),
              nextDueDate: dueDate,
            );
      }),
      fields: (context, setSheetState) => [
        // The sheet subtitle is static, so the kind-dependent one lives here.
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            isTransfer()
                ? 'Pengingat transfer; transfer tercatat saat dibayar.'
                : 'Pengingat tagihan; pengeluaran tercatat saat dibayar.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: context.palette.muted),
          ),
        ),
        FormSection(
          'Jenis',
          children: [
            ChoiceCards<String>(
              options: const [
                ChoiceOption(
                  value: 'EXPENSE',
                  label: 'Pengeluaran',
                  icon: Icons.receipt_long,
                ),
                ChoiceOption(
                  value: 'TRANSFER',
                  label: 'Transfer',
                  icon: Icons.swap_horiz,
                ),
              ],
              value: kind,
              onChanged: (value) => setSheetState(() {
                kind = value;
                if (isTransfer()) {
                  scope = 'HOUSEHOLD';
                  if (!ownWallets.any((w) => w['id'] == walletId) &&
                      ownWallets.isNotEmpty) {
                    walletId = ownWallets.first['id'] as String;
                  }
                  if (destinationId == walletId) destinationId = null;
                  destinationId ??= firstDestination();
                }
              }),
            ),
          ],
        ),
        FormSection(
          'Tagihan',
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Nama tagihan'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Estimasi'),
            ),
          ],
        ),
        FormSection(
          'Frekuensi',
          children: [
            ChoiceCards<String>(
              options: const [
                ChoiceOption(
                  value: 'MONTHLY',
                  label: 'Bulanan',
                  icon: Icons.calendar_month,
                ),
                ChoiceOption(
                  value: 'WEEKLY',
                  label: 'Mingguan',
                  icon: Icons.date_range,
                ),
              ],
              value: frequency,
              onChanged: (value) => setSheetState(() => frequency = value),
            ),
          ],
        ),
        if (!isTransfer())
          FormSection(
            'Untuk',
            children: [
              ChoiceCards<String>(
                options: _scopeOptions,
                value: scope,
                onChanged: (value) => setSheetState(() => scope = value),
              ),
            ],
          ),
        FormSection(
          'Dibayar dari',
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey('source-$kind'),
              initialValue:
                  (isTransfer() ? ownWallets : wallets).any(
                    (w) => w['id'] == walletId,
                  )
                  ? walletId
                  : null,
              decoration: InputDecoration(
                labelText: isTransfer() ? 'Dari dompet' : 'Dompet',
              ),
              items: (isTransfer() ? ownWallets : wallets)
                  .map(
                    (item) => DropdownMenuItem(
                      value: item['id'] as String,
                      child: Text(item['name'] as String),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setSheetState(() {
                walletId = value!;
                if (isTransfer() && destinationId == walletId) {
                  destinationId = firstDestination();
                }
              }),
            ),
            const SizedBox(height: 10),
            if (isTransfer())
              if (groupsFor().mine.isEmpty && groupsFor().partner.isEmpty)
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.info_outline),
                  title: Text('Tidak ada dompet tujuan yang tersedia.'),
                )
              else
                DropdownButtonFormField<String>(
                  key: ValueKey('dest-$walletId'),
                  initialValue: destinationId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Ke dompet'),
                  items: destinationItems(),
                  onChanged: (value) =>
                      setSheetState(() => destinationId = value),
                )
            else
              DropdownButtonFormField<String>(
                initialValue: categoryId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: categories
                    .map(
                      (item) => DropdownMenuItem(
                        value: item['id'] as String,
                        child: Text(item['name'] as String),
                      ),
                    )
                    .toList(),
                onChanged: (value) => categoryId = value!,
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Jatuh tempo pertama'),
              subtitle: Text(DateFormat('dd MMM yyyy').format(dueDate)),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: dueDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 31)),
                  lastDate: DateTime.now().add(const Duration(days: 366)),
                );
                if (picked != null) setSheetState(() => dueDate = picked);
              },
            ),
          ],
        ),
      ],
    );
  }

  /// False when the item's source wallet belongs to the partner and is not
  /// shared: the server would reject the payment.
  bool _payableByMe(
    Map<String, dynamic> item,
    List<Map<String, dynamic>> wallets,
    String? userId,
  ) {
    final wallet = wallets
        .where((w) => w['id'] == item['walletId'])
        .firstOrNull;
    if (wallet == null) return false;
    return wallet['ownerId'] == userId || wallet['isShared'] == true;
  }

  List<Widget> _dueSection(
    List<Map<String, dynamic>> obligations,
    List<Map<String, dynamic>> wallets,
  ) {
    final due = ObligationBatch.due(obligations, DateTime.now());
    if (due.isEmpty) return const [];
    final online = ref.watch(cashFlowOnlineProvider).valueOrNull ?? true;
    final userId = ref.watch(currentUserIdProvider);
    bool mine(Map<String, dynamic> item) => _payableByMe(item, wallets, userId);
    final selected = due
        .where(
          (item) => mine(item) && !_unchecked.contains(item['occurrenceId']),
        )
        .toList();
    final total = selected.fold<num>(
      0,
      (sum, item) => sum + (num.tryParse('${item['estimatedAmount']}') ?? 0),
    );
    return [
      const SectionHeader('Jatuh tempo'),
      BekaraCard(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final item in due)
              CheckboxListTile(
                value: mine(item) && !_unchecked.contains(item['occurrenceId']),
                onChanged: !mine(item)
                    ? null
                    : (checked) => setState(() {
                        final id = item['occurrenceId'] as String;
                        checked == true
                            ? _unchecked.remove(id)
                            : _unchecked.add(id);
                      }),
                title: Text(item['name'] as String),
                subtitle: Text(
                  '${item['kind'] == 'TRANSFER' ? '→ ${item['destinationWallet']} · ' : ''}${item['dueDate']}${mine(item) ? '' : ' · Dibayar oleh pasangan'}',
                ),
                secondary: MoneyText(
                  item['estimatedAmount'],
                  tone: MoneyTone.number,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: online && selected.isNotEmpty
                      ? () => _showPayAllSheet(selected)
                      : null,
                  child: Text(
                    online
                        ? 'Bayar ${selected.length} pos · ${formatRupiah(total)}'
                        : 'Perlu koneksi untuk membayar',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _showPayAllSheet(List<Map<String, dynamic>> dueItems) async {
    final ids = [for (final item in dueItems) item['occurrenceId'] as String];
    final amounts = {
      for (final item in dueItems)
        item['occurrenceId'] as String: TextEditingController(
          text: editableAmount('${item['estimatedAmount']}'),
        ),
    };
    final included = {...ids};
    final done = <String>{};
    final failures = <String, String>{};
    final error = SheetError();
    var date = DateTime.now();
    // Selama pembayaran berjalan, semua kontrol dinonaktifkan.
    var paying = false;
    BuildContext? sheetContext;
    StateSetter? setSheet;
    void setPaying(bool value) {
      final ctx = sheetContext;
      if (ctx != null && ctx.mounted) {
        setSheet?.call(() => paying = value);
      } else {
        paying = value;
      }
    }

    void update(VoidCallback change) {
      final ctx = sheetContext;
      if (ctx != null && ctx.mounted) {
        setSheet?.call(change);
      } else {
        change();
      }
    }

    num runningTotal() {
      num sum = 0;
      for (final id in ids) {
        if (!included.contains(id) || done.contains(id)) continue;
        try {
          sum += num.parse(
            FinanceValidation.normalizeAmount(amounts[id]!.text),
          );
        } catch (_) {
          // Invalid amounts are reported on submit; skip them in the total.
        }
      }
      return sum;
    }

    await BekaraSheet.show<bool>(
      context,
      title: 'Bayar sekaligus',
      subtitle: 'Satu tanggal untuk semua pos. Nominal bisa disesuaikan.',
      primaryLabel: 'Bayar',
      onPrimary: () async {
        final pending = ids
            .where((id) => included.contains(id) && !done.contains(id))
            .toList();
        if (pending.isEmpty) {
          if (done.isNotEmpty) return true;
          _sheetError(error, 'Pilih minimal satu pos.');
          return null;
        }
        setPaying(true);
        try {
          update(() {
            error.message = null;
            failures.clear();
          });
          final payments = <ObligationPayment>[];
          for (final id in pending) {
            final item = dueItems.firstWhere((o) => o['occurrenceId'] == id);
            try {
              payments.add(
                ObligationPayment(
                  occurrenceId: id,
                  name: item['name'] as String,
                  amount: FinanceValidation.normalizeAmount(amounts[id]!.text),
                  date: date,
                ),
              );
            } catch (e) {
              update(() => failures[id] = FinanceValidation.friendlyError(e));
            }
          }
          final results = await ObligationBatch.payAll(payments, (
            payment,
          ) async {
            try {
              await ref
                  .read(cashFlowServiceProvider)
                  .confirmObligation(
                    occurrenceId: payment.occurrenceId,
                    actualAmount: payment.amount,
                    transactionDate: payment.date,
                    clientReferenceId: payment.reference,
                  );
            } catch (e) {
              // payAll stores the thrown text, so throw the Indonesian message.
              throw FinanceValidation.friendlyError(e);
            }
          });
          update(() {
            for (final result in results) {
              final id = result.payment.occurrenceId;
              if (result.ok) {
                done.add(id);
              } else {
                failures[id] = result.error!;
              }
            }
          });
          _refresh();
        } finally {
          setPaying(false);
        }
        final complete = included.every(done.contains);
        return complete ? true : null;
      },
      builder: (_) => DisposeWith(
        controllers: amounts.values.toList(),
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            sheetContext = context;
            setSheet = setSheetState;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: paying
                      ? null
                      : () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: date,
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 366),
                            ),
                            lastDate: DateTime.now().add(
                              const Duration(days: 31),
                            ),
                          );
                          if (picked != null) {
                            setSheetState(() => date = picked);
                          }
                        },
                  icon: const Icon(Icons.event),
                  label: Text(
                    'Tanggal bayar: ${DateFormat('yyyy-MM-dd').format(date)}',
                  ),
                ),
                const SizedBox(height: 8),
                for (final item in dueItems)
                  Builder(
                    builder: (context) {
                      final id = item['occurrenceId'] as String;
                      final ok = done.contains(id);
                      final failure = failures[id];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: amounts[id],
                                    enabled:
                                        !paying && !ok && included.contains(id),
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setSheetState(() {}),
                                    decoration: InputDecoration(
                                      labelText: item['name'] as String,
                                      suffixIcon: ok
                                          ? const Icon(Icons.check_circle)
                                          : null,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: included.contains(id),
                                  onChanged: paying || ok
                                      ? null
                                      : (value) => setSheetState(
                                          () => value
                                              ? included.add(id)
                                              : included.remove(id),
                                        ),
                                ),
                              ],
                            ),
                            if (ok) const Text('✓ Sudah dibayar'),
                            if (failure != null) SheetErrorText(failure),
                          ],
                        ),
                      );
                    },
                  ),
                Text(
                  'Total: ${formatRupiah(runningTotal())}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                SheetErrorText(error.message),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _resolveOccurrence(Map<String, dynamic> item) async {
    final amount = TextEditingController(
      text: editableAmount('${item['estimatedAmount']}'),
    );
    final error = SheetError();
    // Selama 'Sudah dibayar' berjalan, Lewati/Jadwal ulang dinonaktifkan agar
    // occurrence tidak diselesaikan dua kali.
    var paying = false;
    BuildContext? sheetContext;
    StateSetter? setSheet;
    void setPaying(bool value) {
      final ctx = sheetContext;
      if (ctx != null && ctx.mounted) {
        setSheet?.call(() => paying = value);
      } else {
        paying = value;
      }
    }

    // 'pay' diselesaikan di dalam sheet (galat inline); 'skip' dan
    // 'reschedule' menutup sheet lalu diproses seperti sebelumnya.
    final action = await BekaraSheet.show<String>(
      context,
      title: item['name'] as String,
      subtitle: 'Tagihan jatuh tempo ${item['dueDate']}',
      primaryLabel: 'Sudah dibayar',
      onPrimary: () async {
        setPaying(true);
        final String? failure;
        try {
          final actualAmount = FinanceValidation.normalizeAmount(amount.text);
          final paidOn = DateTime.now();
          failure = await _attempt(
            () => ref
                .read(cashFlowServiceProvider)
                .confirmObligation(
                  occurrenceId: item['occurrenceId'] as String,
                  actualAmount: actualAmount,
                  transactionDate: paidOn,
                  clientReferenceId: ObligationBatch.referenceFor(
                    occurrenceId: item['occurrenceId'] as String,
                    date: paidOn,
                    amount: actualAmount,
                  ),
                ),
          );
        } finally {
          setPaying(false);
        }
        if (failure == null) return 'pay';
        _sheetError(error, failure);
        return null;
      },
      builder: (_) => DisposeWith(
        controllers: [amount],
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            error.bind(context, setSheetState);
            sheetContext = context;
            setSheet = setSheetState;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal aktual',
                  ),
                ),
                SheetErrorText(error.message),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: paying
                            ? null
                            : () => Navigator.pop(context, 'skip'),
                        child: const Text('Lewati'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: paying
                            ? null
                            : () => Navigator.pop(context, 'reschedule'),
                        child: const Text('Jadwal ulang'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
    if (action == 'skip') {
      await _run(
        () => ref
            .read(cashFlowServiceProvider)
            .resolveObligation(
              occurrenceId: item['occurrenceId'] as String,
              action: 'SKIP',
            ),
        success: 'Tagihan dilewati.',
      );
    } else if (action == 'reschedule' && mounted) {
      final selected = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 1)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 366)),
      );
      if (selected != null) {
        await _run(
          () => ref
              .read(cashFlowServiceProvider)
              .resolveObligation(
                occurrenceId: item['occurrenceId'] as String,
                action: 'RESCHEDULE',
                rescheduledDate: selected,
              ),
          success: 'Tagihan dijadwal ulang.',
        );
      }
    }
  }
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.forecast});
  final Map<String, dynamic> forecast;

  @override
  Widget build(BuildContext context) => HeroBalanceCard(
    title: 'Batas aman harian',
    amount: forecast['safeDailyLimit'],
    caption:
        'Saldo bebas ${formatRupiah(forecast['availableCash'])} · sisa ${forecast['remainingDays']} hari\n'
        'Saldo kas ${formatRupiah(forecast['cashBalance'])} · '
        'terkunci −${formatRupiah(forecast['lockedFunds'])} · '
        'rutin −${formatRupiah(forecast['routineNeeds'])} · '
        '${statusLabel(forecast['health'])}',
  );
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.scope,
    required this.start,
    required this.end,
    required this.today,
    required this.current,
    required this.budgets,
    required this.budgetsLoading,
  });

  final PeriodScope scope;
  final DateTime start;
  final DateTime end;
  final DateTime today;
  final bool current;
  final List<Map<String, dynamic>> budgets;
  final bool budgetsLoading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    var planned = 0.0;
    var spent = 0.0;
    for (final b in budgets) {
      planned += num.tryParse('${b['amount']}') ?? 0;
      spent += num.tryParse('${b['spent']}') ?? 0;
    }
    final ratio = planned > 0 ? spent / planned : 0.0;
    final total = end.difference(start).inDays + 1;
    final elapsedDays = current ? today.difference(start).inDays + 1 : total;
    final timePct = (elapsedDays / total * 100).round();
    final fillColor = ratio >= 1
        ? p.error
        : ratio >= 0.8
        ? p.accent
        : p.number;
    return BekaraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${current ? 'Periode ini' : 'Periode lalu'} · ${scope.label}',
                      style: TextStyle(fontSize: 12, color: p.muted),
                    ),
                    Text(
                      '${shortRange(start, end)} ${end.year}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Pill(
                current ? 'Hari ke-$elapsedDays dari $total' : 'Selesai',
                kind: current ? PillKind.accent : PillKind.neutral,
              ),
            ],
          ),
          const SizedBox(height: 8),
          PeriodBar(
            start: start,
            end: end,
            today: today,
            fill: ratio,
            fillColor: fillColor,
          ),
          const SizedBox(height: 4),
          Text(
            budgets.isEmpty || budgetsLoading
                ? 'Belum ada budget di periode ini.'
                : 'Terpakai ${(ratio * 100).round()}% budget, '
                      'waktu $timePct% berjalan',
            style: TextStyle(fontSize: 12, color: p.muted),
          ),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({required this.budget});

  final Map<String, dynamic> budget;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final amount = num.tryParse('${budget['amount']}') ?? 0;
    final spent = num.tryParse('${budget['spent']}') ?? 0;
    final pct = num.tryParse('${budget['percentage']}') ?? 0;
    final exceeded = spent > amount || pct >= 100;
    final color = exceeded
        ? p.error
        : pct >= 80
        ? p.accent
        : p.number;
    final name = '${budget['category']}';
    final remaining = exceeded
        ? 'Lewat ${formatRupiah(spent - amount)}'
        : 'Sisa ${formatRupiah(budget['remaining'])}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          RingProgress(
            value: pct / 100,
            color: color,
            label: '${pct.round()}%',
            semanticLabel: 'Budget $name ${pct.round()} persen',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, color: p.ink),
                ),
                Text(
                  '${formatRupiah(budget['spent'])} dari ${formatRupiah(budget['amount'])}'
                  ' · ${statusLabel(budget['status'])}',
                  style: TextStyle(fontSize: 12, color: p.muted),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (pct / 100).clamp(0.0, 1.0).toDouble(),
                    minHeight: 5,
                    color: color,
                    backgroundColor: p.track,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 96),
            child: Text(
              remaining,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: exceeded ? p.error : p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
