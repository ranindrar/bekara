import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/providers/core_providers.dart';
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

final cashFlowServiceProvider = Provider<CashFlowService>(
  (ref) => CashFlowService(ref.watch(supabaseClientProvider)!),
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
            final p = context.palette;
            final forecast = data['forecast'] as Map<String, dynamic>;
            final periods = data['periods'] as List<Map<String, dynamic>>;
            final budgets = data['budgets'] as List<Map<String, dynamic>>;
            final funds = data['funds'] as List<Map<String, dynamic>>;
            final obligations =
                data['obligations'] as List<Map<String, dynamic>>;
            Widget empty(String text) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(text, style: TextStyle(color: p.muted)),
            );
            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _ForecastCard(forecast: forecast),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _showBudgetDialog(data),
                          icon: const Icon(Icons.savings_outlined),
                          label: const Text('Budget'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => _showFundDialog(data),
                          icon: const Icon(Icons.lock_outline),
                          label: const Text('Kunci dana'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => _showObligationDialog(data),
                          icon: const Icon(Icons.event_repeat),
                          label: const Text('Tagihan rutin'),
                        ),
                        if (widget.onReport case final onReport?)
                          FilledButton.tonalIcon(
                            onPressed: onReport,
                            icon: const Icon(Icons.pie_chart_outline),
                            label: const Text('Laporan'),
                          ),
                      ],
                    ),
                  ),
                  const SyncStatusLine(prefix: 'Sinkron otomatis'),
                  const SizedBox(height: 8),
                  SectionHeader(
                    'Periode',
                    action: TextButton(
                      onPressed: _showStartDayDialog,
                      child: const Text('Atur tanggal mulai'),
                    ),
                  ),
                  ...periods
                      .take(8)
                      .map(
                        (period) => Card(
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: ListTile(
                            leading: const IconTile(Icons.calendar_month),
                            title: Text(
                              period['type'] == 'HOUSEHOLD'
                                  ? 'Keluarga'
                                  : 'Pribadi',
                            ),
                            subtitle: Text(
                              '${period['startDate']} – ${period['endDate']}',
                            ),
                          ),
                        ),
                      ),
                  const SectionHeader('Budget periode aktif'),
                  if (budgets.isEmpty) empty('Belum ada budget.'),
                  ...budgets.map(
                    (budget) => ListTile(
                      leading: CircleAvatar(
                        backgroundColor: p.soft,
                        foregroundColor: p.accentInk,
                        child: Text(
                          '${budget['percentage']}%',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      title: Text(budget['category'] as String),
                      subtitle: Text(
                        '${formatRupiah(budget['spent'])} dari ${formatRupiah(budget['amount'])} · ${statusLabel(budget['status'])}',
                      ),
                      trailing: Text(
                        'Sisa\n${formatRupiah(budget['remaining'])}',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ),
                  const SectionHeader('Dana terkunci (soft lock)'),
                  if (funds.isEmpty) empty('Belum ada alokasi terkunci.'),
                  ...funds.map(
                    (fund) => ListTile(
                      leading: const IconTile(Icons.lock_outline),
                      title: Text(fund['label'] as String),
                      subtitle: Text(fund['wallet'] as String),
                      trailing: MoneyText(
                        fund['amount'],
                        tone: MoneyTone.number,
                      ),
                      onLongPress: () => _releaseFund(fund),
                    ),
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
                  ...obligations
                      .take(20)
                      .map(
                        (item) => Card(
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: ListTile(
                            leading: IconTile(
                              item['status'] == 'PAID'
                                  ? Icons.check_circle
                                  : Icons.schedule,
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
                      ),
                ],
              ),
            );
          },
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

  Future<void> _showStartDayDialog() async {
    var day = 25;
    await _formSheet(
      title: 'Awal periode pribadi',
      subtitle: 'Biasanya tanggal gajian. Berlaku mulai periode berikutnya.',
      primaryLabel: 'Simpan',
      controllers: const [],
      submit: () => _attempt(
        () => ref.read(cashFlowServiceProvider).setPersonalStartDay(day),
      ),
      fields: (context, setSheetState) => [
        DropdownButtonFormField<int>(
          initialValue: day,
          decoration: const InputDecoration(labelText: 'Tanggal mulai'),
          items: List.generate(
            31,
            (index) => DropdownMenuItem(
              value: index + 1,
              child: Text('Tanggal ${index + 1}'),
            ),
          ),
          onChanged: (value) => day = value!,
        ),
      ],
    );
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

  Future<void> _resolveOccurrence(Map<String, dynamic> item) async {
    final amount = TextEditingController(
      text: item['estimatedAmount'].toString(),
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
