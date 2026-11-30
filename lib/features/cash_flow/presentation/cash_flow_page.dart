import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/theme.dart';
import '../../../core/backup/backup_service.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/sync/sync_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../finance/data/finance_service.dart';
import '../../finance/domain/finance_validation.dart';
import '../../../ui/ui.dart';
import '../../household/domain/household_context.dart';
import '../data/cash_flow_service.dart';

final cashFlowServiceProvider = Provider<CashFlowService>(
  (ref) => CashFlowService(ref.watch(supabaseClientProvider)!),
);
final cashFlowRefreshProvider = StateProvider<int>((ref) => 0);
final cashFlowDataProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  ref.watch(cashFlowRefreshProvider);
  ref.watch(currentUserIdProvider);
  final service = ref.watch(cashFlowServiceProvider);
  final finance = FinanceService(
    ref.watch(supabaseClientProvider)!,
    ref.watch(appDatabaseProvider),
  );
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
    this.onSynchronized,
    this.initialSection = CashFlowSection.top,
    super.key,
  });

  final HouseholdContext contextData;
  final VoidCallback? onSynchronized;
  final CashFlowSection initialSection;

  @override
  ConsumerState<CashFlowPage> createState() => _CashFlowPageState();
}

class _CashFlowPageState extends ConsumerState<CashFlowPage> {
  final _recurringKey = GlobalKey();
  final _scrollController = ScrollController();
  bool _scrolled = false;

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
                        OutlinedButton.icon(
                          onPressed: _synchronize,
                          icon: const Icon(Icons.sync),
                          label: const Text('Sinkronkan'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _showBackup,
                          icon: const Icon(Icons.backup_outlined),
                          label: const Text('Backup/CSV'),
                        ),
                      ],
                    ),
                  ),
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
                            leading: IconTile(
                              period['status'] == 'LOCKED'
                                  ? Icons.lock
                                  : period['status'] == 'REVIEWED'
                                  ? Icons.fact_check
                                  : Icons.calendar_month,
                            ),
                            title: Text(
                              '${period['type'] == 'HOUSEHOLD' ? 'Keluarga' : 'Pribadi'} · ${period['status']}',
                            ),
                            subtitle: Text(
                              '${period['startDate']} – ${period['endDate']}\nAuto-lock ${period['autoLockOn']}',
                            ),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              onSelected: (action) =>
                                  _periodAction(period, action),
                              itemBuilder: (_) => [
                                if (period['status'] == 'OPEN')
                                  const PopupMenuItem(
                                    value: 'review',
                                    child: Text('Tandai sudah direview'),
                                  ),
                                if (period['status'] == 'REVIEWED')
                                  const PopupMenuItem(
                                    value: 'lock',
                                    child: Text('Tutup dan kunci'),
                                  ),
                                const PopupMenuItem(
                                  value: 'report',
                                  child: Text('Lihat laporan koreksi'),
                                ),
                              ],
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
                        '${formatRupiah(budget['spent'])} dari ${formatRupiah(budget['amount'])} · ${budget['status']}',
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
                              '${item['dueDate']} · ${item['frequency']} · ${item['status']}',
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

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      _refresh();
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

  Future<void> _periodAction(Map<String, dynamic> period, String action) async {
    final service = ref.read(cashFlowServiceProvider);
    if (action == 'report') {
      final report = await service.periodReport(period['id'] as String);
      if (!mounted) return;
      final restore = await BekaraSheet.show<bool>(
        context,
        title: 'Laporan setelah penutupan',
        cancelLabel: 'Tutup',
        primaryLabel: 'Restore cache',
        onPrimary: () => true,
        builder: (_) => SelectableText(
          'Total saat ditutup:\n${report['closedSummary'] ?? 'Belum ditutup'}\n\n'
          'Kondisi saat ini:\n${report['currentSummary']}\n\n'
          'Koreksi setelah ditutup:\n${report['corrections']}',
        ),
      );
      if (restore == true && mounted) await _showRestoreDialog();
      return;
    }
    await _run(
      () => action == 'review'
          ? service.reviewPeriod(period['id'] as String)
          : service.lockPeriod(period['id'] as String),
    );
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
    );
  }

  Future<void> _showObligationDialog(Map<String, dynamic> data) async {
    final wallets = data['wallets'] as List<Map<String, dynamic>>;
    final categories = data['categories'] as List<Map<String, dynamic>>;
    if (wallets.isEmpty || categories.isEmpty) return;
    var walletId = wallets.first['id'] as String;
    var categoryId = categories.first['id'] as String;
    var frequency = 'MONTHLY';
    var scope = 'HOUSEHOLD';
    var dueDate = DateTime.now();
    final name = TextEditingController();
    final amount = TextEditingController();
    await _formSheet(
      title: 'Tambah tagihan rutin',
      subtitle: 'Pengingat tagihan; pengeluaran tercatat saat dibayar.',
      primaryLabel: 'Simpan',
      controllers: [name, amount],
      submit: () => _attempt(
        () => ref
            .read(cashFlowServiceProvider)
            .saveObligation(
              name: FinanceValidation.requiredText(
                name.text,
                'Nama tagihan',
                minLength: 2,
              ),
              walletId: walletId,
              categoryId: categoryId,
              scope: scope,
              frequency: frequency,
              estimatedAmount: FinanceValidation.normalizeAmount(amount.text),
              nextDueDate: dueDate,
            ),
      ),
      fields: (context, setSheetState) => [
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
              initialValue: walletId,
              decoration: const InputDecoration(labelText: 'Dompet'),
              items: wallets
                  .map(
                    (item) => DropdownMenuItem(
                      value: item['id'] as String,
                      child: Text(item['name'] as String),
                    ),
                  )
                  .toList(),
              onChanged: (value) => walletId = value!,
            ),
            const SizedBox(height: 10),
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
          failure = await _attempt(
            () => ref
                .read(cashFlowServiceProvider)
                .confirmObligation(
                  occurrenceId: item['occurrenceId'] as String,
                  actualAmount: FinanceValidation.normalizeAmount(amount.text),
                  transactionDate: DateTime.now(),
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
        );
      }
    }
  }

  Future<void> _synchronize() async {
    final householdId = widget.contextData.householdId;
    if (householdId == null) return;
    await _run(() async {
      final result = await SyncService(
        ref.read(supabaseClientProvider)!,
        ref.read(appDatabaseProvider),
      ).synchronize(householdId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sinkron: ${result.pushed} dikirim, ${result.pulled} diterima, ${result.conflicts} konflik.',
          ),
        ),
      );
      widget.onSynchronized?.call();
    });
  }

  Future<void> _showBackup() async {
    await _run(() async {
      final remote = await ref.read(cashFlowServiceProvider).exportRemoteData();
      final backup = BackupService(ref.read(appDatabaseProvider));
      final json = await backup.createBackup(remote);
      final csv = backup.transactionsCsv(remote);
      if (!mounted) return;
      await BekaraSheet.show<void>(
        context,
        title: 'Backup dan export',
        cancelLabel: 'Tutup',
        builder: (_) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HintBox(
              'Backup JSON memiliki checksum dan dapat direstore secara idempotent. CSV tidak menyertakan deskripsi transaksi private.',
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: csv));
                    },
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Salin CSV'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: json));
                    },
                    icon: const Icon(Icons.data_object),
                    label: const Text('Salin JSON'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Future<void> _showRestoreDialog() async {
    final source = TextEditingController();
    await _formSheet(
      title: 'Restore cache dari JSON',
      primaryLabel: 'Restore',
      controllers: [source],
      submit: () async {
        // Seperti sebelumnya: isian kosong = tidak melakukan apa pun.
        if (source.text.trim().isEmpty) return null;
        return _attempt(
          () => BackupService(
            ref.read(appDatabaseProvider),
          ).restoreLocalBackup(source.text),
        );
      },
      fields: (context, setSheetState) => [
        TextField(
          controller: source,
          minLines: 5,
          maxLines: 12,
          decoration: const InputDecoration(
            labelText: 'Backup JSON',
            helperText: 'Checksum dan versi schema akan diverifikasi.',
          ),
        ),
      ],
    );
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
        '${forecast['health']?.toString() ?? '—'}',
  );
}
