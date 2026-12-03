import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/security/app_lock_controller.dart';
import '../../../app/theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../../ui/ui.dart';
import '../../../core/logging/app_logger.dart';
import '../../finance/data/description_hint_store.dart';
import '../../finance/data/finance_service.dart';
import '../../finance/domain/description_hints.dart';
import '../../finance/domain/transaction_selection.dart';
import '../../finance/domain/finance_validation.dart';
import '../../finance/domain/privacy_rules.dart';
import '../../finance/presentation/finance_home_page.dart'
    show financeServiceProvider;
import '../../importer/data/import_service.dart';
import '../../importer/domain/csv_import_parser.dart';
import '../data/credit_service.dart';

// Identitas tipe akun, bukan tema; ujung gradien dijaga kontras >= 3 dengan teks putih.
const _cardGradient = [Color(0xFF3A4A63), Color(0xFF1B2330)];
const _paylaterGradient = [Color(0xFF7A5CC2), Color(0xFF5A3FA0)];

final creditServiceProvider = Provider<CreditService>(
  (ref) => CreditService(
    ref.read(supabaseClientProvider)!,
    ref.read(appDatabaseProvider),
    currentUserId: () => ref.read(currentUserIdProvider),
  ),
);

const _cycleHint =
    'Lihat tanggal tutup & jatuh tempo di lembar tagihan kartu Anda.';

class CreditPage extends ConsumerStatefulWidget {
  const CreditPage({
    required this.householdId,
    this.onChanged,
    this.onRecordPurchase,
    this.onPayBill,
    super.key,
  });

  final String householdId;
  final VoidCallback? onChanged;

  /// Opens the shared "Catat transaksi" form for a purchase on the credit
  /// account with this wallet id. The page reloads once the future completes.
  final Future<void> Function(String walletId)? onRecordPurchase;

  /// Opens the shared form to pay the bill of the credit account with this id.
  /// The page reloads once the future completes.
  final Future<void> Function(String accountId)? onPayBill;

  @override
  ConsumerState<CreditPage> createState() => _CreditPageState();
}

class _CreditPageState extends ConsumerState<CreditPage> {
  Map<String, dynamic>? _dashboard;
  List<Map<String, dynamic>> _notifications = const [];
  List<Map<String, dynamic>> _wallets = const [];
  List<Map<String, dynamic>> _categories = const [];
  Object? _error;
  bool _loading = true;

  CreditService get _credit => ref.read(creditServiceProvider);

  FinanceService get _finance => ref.read(financeServiceProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final values = await Future.wait([
        _credit.dashboard(widget.householdId),
        _credit.notifications(),
        _finance.wallets(),
        _finance.categories(),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboard = values[0] as Map<String, dynamic>;
        _notifications = values[1] as List<Map<String, dynamic>>;
        _wallets = values[2] as List<Map<String, dynamic>>;
        _categories = values[3] as List<Map<String, dynamic>>;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: const Text('Muat ulang kredit'),
        ),
      );
    }
    final p = context.palette;
    final dashboard = _dashboard ?? const <String, dynamic>{};
    final accounts = (dashboard['accounts'] as List? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final forecast = Map<String, dynamic>.from(
      dashboard['forecast'] as Map? ?? const {},
    );
    num totalOutstanding = 0;
    num totalLimit = 0;
    for (final account in accounts) {
      totalOutstanding += num.tryParse('${account['outstanding']}') ?? 0;
      totalLimit += num.tryParse('${account['creditLimit']}') ?? 0;
    }
    final usage = totalLimit > 0 ? totalOutstanding / totalLimit : null;
    final nearestDue = dashboard['nearestDue'];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (dashboard['offline'] == true)
            const BekaraCard(
              margin: EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: Icon(Icons.cloud_off),
                title: Text('Menampilkan cache akun kredit'),
                subtitle: Text('Pembayaran tetap memerlukan koneksi.'),
              ),
            ),
          HeroBalanceCard(
            title: 'Total kewajiban',
            amount: totalOutstanding,
            caption:
                'Tagihan pribadi ${formatRupiah(forecast['personalDue'])} · '
                'Reserve keluarga ${formatRupiah(forecast['householdReserve'])}'
                '${nearestDue == null ? '' : '\nJatuh tempo terdekat: $nearestDue'}',
            progress: usage?.toDouble(),
            progressLabel: usage == null
                ? null
                : '${(usage * 100).round()}% dari total limit terpakai',
          ),
          if (_notifications.isNotEmpty) ...[
            const SectionHeader('Pengingat'),
            for (final notification in _notifications)
              BekaraCard(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const IconTile(Icons.notifications_active_outlined),
                  title: Text(
                    '${statusLabel(notification['eventType'])} · ${notification['accountName']}',
                  ),
                  subtitle: Text(
                    '${notification['dueDate']} · ${formatRupiah(notification['outstanding'])}',
                  ),
                  onTap: () {
                    final account = accounts
                        .cast<Map<String, dynamic>?>()
                        .firstWhere(
                          (item) => item?['id'] == notification['accountId'],
                          orElse: () => null,
                        );
                    if (account != null) _showDetails(account);
                  },
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) => _run(() async {
                      await _credit.markNotification(
                        notification['eventKey'] as String,
                        dismiss: value == 'dismiss',
                      );
                    }),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'read',
                        child: Text('Tandai dibaca'),
                      ),
                      PopupMenuItem(
                        value: 'dismiss',
                        child: Text('Abaikan pengingat'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          SectionHeader(
            'Akun kredit',
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Impor CSV',
                  onPressed: _showImport,
                  icon: Icon(Icons.upload_file, color: p.accentInk),
                ),
                TextButton.icon(
                  onPressed: _showCreateAccount,
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah'),
                ),
              ],
            ),
          ),
          if (accounts.isEmpty)
            const EmptyState(
              icon: Icons.credit_card,
              message: 'Belum ada kartu kredit atau PayLater.',
            ),
          for (final account in accounts) _accountCard(account),
        ],
      ),
    );
  }

  Widget _accountCard(Map<String, dynamic> account) {
    final p = context.palette;
    final active = account['status'] == 'ACTIVE';
    final remaining = num.tryParse('${account['remainingLimit']}') ?? 0;
    final overLimit = remaining < 0;
    final outstanding = num.tryParse('${account['outstanding']}') ?? 0;
    final limit = num.tryParse('${account['creditLimit']}') ?? 0;
    final used = limit > 0 ? (outstanding / limit).clamp(0.0, 1.0) : null;
    final paylater = account['accountType'] == 'PAYLATER';
    final details = [
      '${account['providerName']}',
      account['scope'] == 'HOUSEHOLD' ? 'Keluarga' : 'Pribadi',
      if (account['lastFour'] != null) '•••• ${account['lastFour']}',
      if (account['dueDay'] != null) 'jatuh tempo ${account['dueDay']}',
    ].join(' · ');
    final status = overLimit
        ? const Pill('Limit terlampaui', kind: PillKind.bad)
        : !active
        ? Pill(statusLabel(account['status']))
        : outstanding <= 0
        ? const Pill('Lunas', kind: PillKind.good)
        : const Pill('Aktif', kind: PillKind.accent);
    const white = Colors.white;
    const soft = Color(0xCCFFFFFF);
    final r = BorderRadius.circular(p.radiusCard);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: p.shadowCard,
        color: p.card,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: paylater ? _paylaterGradient : _cardGradient,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        paylater ? Icons.shopping_bag : Icons.credit_card,
                        color: white,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${account['accountName']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: white,
                              ),
                            ),
                            Text(
                              details,
                              style: const TextStyle(fontSize: 11, color: soft),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(child: status),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Tagihan berjalan',
                    style: TextStyle(fontSize: 11, color: soft),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: MoneyText(
                      account['outstanding'],
                      style: const TextStyle(fontSize: 24, color: white),
                    ),
                  ),
                  if (used != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(
                        children: [
                          Container(height: 6, color: const Color(0x40FFFFFF)),
                          FractionallySizedBox(
                            widthFactor: used.toDouble(),
                            child: Container(height: 6, color: white),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(used * 100).round()}% dari limit '
                      '${formatRupiah(account['creditLimit'], compact: true)}',
                      style: const TextStyle(fontSize: 11, color: soft),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sisa limit ${formatRupiah(account['remainingLimit'])}'
                    '${active ? '' : ' · ${statusLabel(account['status'])}'}',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilledButton.tonal(
                        onPressed: active
                            ? () => _openForm(
                                widget.onRecordPurchase,
                                '${account['walletId']}',
                              )
                            : null,
                        child: const Text('Belanja'),
                      ),
                      OutlinedButton(
                        onPressed: active
                            ? () => _openForm(
                                widget.onPayBill,
                                '${account['id']}',
                              )
                            : null,
                        child: const Text('Bayar'),
                      ),
                      TextButton(
                        onPressed: () => _showDetails(account),
                        child: const Text('Tagihan'),
                      ),
                      TextButton(
                        onPressed: () => _showReconcile(account),
                        child: const Text('Rekonsiliasi'),
                      ),
                      TextButton(
                        onPressed: () => _showManageAccount(account),
                        child: const Text('Kelola'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- sheets

  /// Sheet form standar. [submit] berisi validasi + panggilan layanan dan
  /// mengembalikan pesan galat (null = selesai, sheet ditutup). Galat tampil
  /// di dalam sheet; bila sheet sudah tidak teratas, jatuh ke SnackBar.
  Future<void> _formSheet({
    required String title,
    String? subtitle,
    required String primaryLabel,
    required List<ChangeNotifier> controllers,
    required Future<String?> Function() submit,
    required List<Widget> Function(BuildContext, StateSetter) fields,
  }) async {
    final error = SheetError();
    await BekaraSheet.show<bool>(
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
  }

  void _sheetError(SheetError error, String message) {
    if (error.show(message)) return;
    _message(message);
  }

  /// Seperti [_run], tetapi galat dikembalikan sebagai pesan (null = sukses)
  /// agar sheet tetap terbuka. Sukses: muat ulang lalu [CreditPage.onChanged].
  Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      return FinanceValidation.friendlyError(error);
    }
    unawaited(_run(() async {}));
    return null;
  }

  Future<void> _showCreateAccount() async {
    final provider = TextEditingController();
    final name = TextEditingController();
    final lastFour = TextEditingController();
    final limit = TextEditingController();
    final opening = TextEditingController(text: '0');
    var type = 'PAYLATER';
    var scope = 'PRIVATE';
    var statementDay = 25;
    var dueDay = 10;
    final statementText = TextEditingController(text: '$statementDay');
    final dueText = TextEditingController(text: '$dueDay');
    await _formSheet(
      title: 'Tambah akun kredit',
      subtitle: 'Biar tagihan tidak terlewat.',
      primaryLabel: 'Simpan',
      controllers: [
        provider,
        name,
        lastFour,
        limit,
        opening,
        statementText,
        dueText,
      ],
      submit: () => _attempt(
        () => _credit.createAccount(
          accountType: type,
          scope: scope,
          providerName: provider.text,
          accountName: name.text,
          lastFour: lastFour.text,
          creditLimit: limit.text,
          openingLiability: opening.text,
          statementDay: statementDay,
          dueDay: dueDay,
        ),
      ),
      fields: (context, setSheetState) => [
        FormSection(
          'Jenis',
          children: [
            ChoiceCards<String>(
              options: const [
                ChoiceOption(
                  value: 'CREDIT_CARD',
                  label: 'Kartu kredit',
                  icon: Icons.credit_card,
                ),
                ChoiceOption(
                  value: 'PAYLATER',
                  label: 'PayLater',
                  icon: Icons.shopping_bag,
                ),
              ],
              value: type,
              onChanged: (value) => setSheetState(() {
                type = value;
                if (type == 'PAYLATER') scope = 'PRIVATE';
              }),
            ),
          ],
        ),
        FormSection(
          'Kepemilikan',
          children: [
            ChoiceCards<String>(
              options: [
                const ChoiceOption(
                  value: 'PRIVATE',
                  label: 'Pribadi',
                  icon: Icons.person_outline,
                ),
                if (type != 'PAYLATER')
                  const ChoiceOption(
                    value: 'HOUSEHOLD',
                    label: 'Keluarga',
                    icon: Icons.family_restroom,
                  ),
              ],
              value: scope,
              onChanged: (value) => setSheetState(() {
                if (type != 'PAYLATER') scope = value;
              }),
            ),
            if (type == 'PAYLATER')
              const HintBox('PayLater selalu tercatat sebagai akun pribadi.'),
          ],
        ),
        FormSection(
          'Detail kartu',
          children: [
            _pair(
              _LabeledField(
                fieldKey: 'provider',
                label: 'Penyedia',
                hint: 'mis. BCA',
                controller: provider,
              ),
              _LabeledField(
                fieldKey: 'lastFour',
                label: '4 digit akhir',
                hint: 'opsional',
                controller: lastFour,
                number: true,
                maxLength: 4,
              ),
            ),
            _LabeledField(
              fieldKey: 'name',
              label: 'Nama akun',
              hint: 'mis. Kartu belanja',
              controller: name,
            ),
            _pair(
              _LabeledField(
                fieldKey: 'limit',
                label: 'Limit',
                hint: 'Rp 0',
                controller: limit,
                number: true,
              ),
              _LabeledField(
                fieldKey: 'opening',
                label: 'Tagihan saat ini',
                controller: opening,
                number: true,
              ),
            ),
          ],
        ),
        FormSection(
          'Siklus tagihan',
          children: _cycleFields(
            statementText,
            dueText,
            (v) => statementDay = v,
            (v) => dueDay = v,
          ),
        ),
      ],
    );
  }

  Widget _pair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: left),
      const SizedBox(width: 10),
      Expanded(child: right),
    ],
  );

  /// Isian tanggal siklus: nilai terakhir yang valid dipakai (seperti dulu).
  List<Widget> _cycleFields(
    TextEditingController statementText,
    TextEditingController dueText,
    ValueChanged<int> onStatement,
    ValueChanged<int> onDue,
  ) {
    ValueChanged<String> parse(ValueChanged<int> onChanged) => (text) {
      final parsed = int.tryParse(text);
      if (parsed != null) onChanged(parsed);
    };
    return [
      _pair(
        _LabeledField(
          fieldKey: 'statementDay',
          label: 'Tanggal tutup tagihan',
          hint: '1–31',
          controller: statementText,
          number: true,
          onChanged: parse(onStatement),
        ),
        _LabeledField(
          fieldKey: 'dueDay',
          label: 'Tanggal jatuh tempo',
          hint: '1–31',
          controller: dueText,
          number: true,
          onChanged: parse(onDue),
        ),
      ),
      const HintBox(_cycleHint),
    ];
  }

  Future<void> _showManageAccount(Map<String, dynamic> account) async {
    final provider = TextEditingController(text: '${account['providerName']}');
    final name = TextEditingController(text: '${account['accountName']}');
    final lastFour = TextEditingController(
      text: '${account['lastFour'] ?? ''}',
    );
    final limit = TextEditingController(text: '${account['creditLimit']}');
    var statementDay = account['statementDay'] as int;
    var dueDay = account['dueDay'] as int;
    final statementText = TextEditingController(text: '$statementDay');
    final dueText = TextEditingController(text: '$dueDay');
    var archive = false;
    await _formSheet(
      title: 'Kelola ${account['accountName']}',
      primaryLabel: 'Simpan',
      controllers: [provider, name, lastFour, limit, statementText, dueText],
      submit: () => _attempt(() async {
        if (archive) {
          await _credit.archiveAccount(
            account['id'] as String,
            account['version'] as int,
          );
        } else {
          await _credit.updateAccount(
            accountId: account['id'] as String,
            expectedVersion: account['version'] as int,
            providerName: provider.text,
            accountName: name.text,
            lastFour: lastFour.text,
            creditLimit: limit.text,
            statementDay: statementDay,
            dueDay: dueDay,
          );
        }
      }),
      fields: (context, setSheetState) => [
        FormSection(
          'Detail kartu',
          children: [
            _pair(
              _LabeledField(
                fieldKey: 'provider',
                label: 'Penyedia',
                controller: provider,
              ),
              _LabeledField(
                fieldKey: 'lastFour',
                label: '4 digit akhir',
                controller: lastFour,
                number: true,
                maxLength: 4,
              ),
            ),
            _LabeledField(
              fieldKey: 'name',
              label: 'Nama akun',
              controller: name,
            ),
            _LabeledField(
              fieldKey: 'limit',
              label: 'Limit',
              controller: limit,
              number: true,
            ),
          ],
        ),
        FormSection(
          'Siklus tagihan',
          children: _cycleFields(
            statementText,
            dueText,
            (v) => statementDay = v,
            (v) => dueDay = v,
          ),
        ),
        if (account['status'] == 'ACTIVE')
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: archive,
            title: const Text('Arsipkan akun'),
            subtitle: const Text('Hanya bisa jika kewajiban sudah nol.'),
            onChanged: (value) => setSheetState(() => archive = value ?? false),
          ),
      ],
    );
  }

  Future<void> _showDetails(Map<String, dynamic> account) async {
    try {
      final values = await Future.wait([
        _credit.bills(account['id'] as String, widget.householdId),
        _credit.installments(account['id'] as String, widget.householdId),
        _credit.payments(account['id'] as String),
      ]);
      if (!mounted) return;
      final bills = values[0];
      final installments = values[1];
      final payments = values[2];
      await BekaraSheet.show<void>(
        context,
        title: 'Tagihan',
        subtitle: '${account['accountName']}',
        builder: (_) => DefaultTabController(
          length: 3,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'Tagihan'),
                  Tab(text: 'Cicilan'),
                  Tab(text: 'Bayar'),
                ],
              ),
              SizedBox(
                height: 360,
                child: TabBarView(
                  children: [
                    _detailList(
                      bills,
                      (x) => '${x['periodStart']}–${x['periodEnd']}',
                      (x) => [
                        if (_billPill(x) == null) statusLabel(x['status']),
                        formatRupiah(x['outstanding']),
                      ].join(' · '),
                      icon: Icons.receipt_long,
                      pill: _billPill,
                    ),
                    installments.isEmpty
                        ? const Center(child: Text('Belum ada data.'))
                        : ListView.builder(
                            itemCount: installments.length,
                            itemBuilder: (_, index) {
                              final item = installments[index];
                              return ListTile(
                                leading: const IconTile(
                                  Icons.event_repeat,
                                  size: 38,
                                ),
                                title: Text(
                                  '${item['description'] ?? 'Cicilan'} #${item['installmentNumber']}',
                                ),
                                subtitle: Text(
                                  '${item['dueDate']} · ${formatRupiah(item['remaining'])} · ${statusLabel(item['scope'])}',
                                ),
                                trailing:
                                    num.tryParse('${item['remaining']}') == 0
                                    ? null
                                    : IconButton(
                                        tooltip: 'Catat refund',
                                        onPressed: () => _showRefund(item),
                                        icon: const Icon(Icons.undo),
                                      ),
                              );
                            },
                          ),
                    _detailList(
                      payments,
                      (x) => '${x['paymentDate']} · ${x['sourceWallet']}',
                      (x) => formatRupiah(x['amount']),
                      icon: Icons.payments,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (error) {
      _message(FinanceValidation.friendlyError(error));
    }
  }

  Pill? _billPill(Map<String, dynamic> bill) => switch (bill['status']) {
    'PAID' => const Pill('Lunas', kind: PillKind.good),
    'OVERDUE' => const Pill('Terlambat', kind: PillKind.bad),
    _ => null,
  };

  Widget _detailList(
    List<Map<String, dynamic>> rows,
    String Function(Map<String, dynamic>) title,
    String Function(Map<String, dynamic>) subtitle, {
    required IconData icon,
    Pill? Function(Map<String, dynamic>)? pill,
  }) => rows.isEmpty
      ? const Center(child: Text('Belum ada data.'))
      : ListView.builder(
          itemCount: rows.length,
          itemBuilder: (_, i) => ListTile(
            leading: IconTile(icon, size: 38),
            title: Text(title(rows[i])),
            subtitle: Text(subtitle(rows[i])),
            trailing: pill?.call(rows[i]),
          ),
        );

  Future<void> _showRefund(Map<String, dynamic> installment) async {
    final amount = TextEditingController(text: '${installment['remaining']}');
    final reason = TextEditingController();
    await _formSheet(
      title: 'Catat refund kredit',
      primaryLabel: 'Refund',
      controllers: [amount, reason],
      submit: () => _attempt(
        () => _credit.refundPurchase(
          purchaseId: installment['purchaseId'] as String,
          amount: amount.text,
          reason: reason.text,
        ),
      ),
      fields: (context, setSheetState) => [
        _gap(
          TextField(
            controller: amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Nominal refund'),
          ),
        ),
        _gap(
          TextField(
            controller: reason,
            decoration: const InputDecoration(labelText: 'Alasan'),
          ),
        ),
        const HintBox(
          'Refund mengurangi konsumsi dan kewajiban secara audited.',
        ),
      ],
    );
  }

  Future<void> _showReconcile(Map<String, dynamic> account) async {
    final actual = TextEditingController(text: '${account['outstanding']}');
    final reason = TextEditingController();
    await _formSheet(
      title: 'Rekonsiliasi',
      subtitle: '${account['accountName']}',
      primaryLabel: 'Sesuaikan',
      controllers: [actual, reason],
      submit: () => _attempt(
        () => _credit.reconcile(
          accountId: account['id'] as String,
          actualLiability: actual.text,
          reason: reason.text,
        ),
      ),
      fields: (context, setSheetState) => [
        _gap(
          TextField(
            controller: actual,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Kewajiban aktual'),
          ),
        ),
        _gap(
          TextField(
            controller: reason,
            decoration: const InputDecoration(labelText: 'Alasan'),
          ),
        ),
      ],
    );
  }

  Future<void> _showImport() async {
    // The picker pauses the app; keep the lock from replacing this page.
    final result = await ref
        .read(appLockControllerProvider.notifier)
        .runExternal(
          () => FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: const ['csv'],
            withData: true,
          ),
        );
    if (!mounted) return;
    if (result == null || result.files.single.bytes == null) return;
    CsvImportPreview preview;
    try {
      preview = CsvImportParser.parse(result.files.single.bytes!);
    } catch (error) {
      return _message(error.toString());
    }
    if (preview.rows.isEmpty || preview.issues.isNotEmpty) {
      return _message(
        '${preview.rows.length} valid, ${preview.issues.length} bermasalah. Perbaiki CSV sebelum commit.',
      );
    }
    final expenses = _categories
        .where((c) => c['direction'] == 'EXPENSE')
        .toList();
    final incomes = _categories
        .where((c) => c['direction'] == 'INCOME')
        .toList();
    if (_wallets.isEmpty || expenses.isEmpty || incomes.isEmpty) {
      return _message(
        'Impor memerlukan dompet, kategori pemasukan, dan kategori pengeluaran.',
      );
    }
    String? walletId = _wallets.first['id'] as String?;
    String? expenseId = expenses.first['id'] as String?;
    String? incomeId = incomes.first['id'] as String?;
    var scope = 'HOUSEHOLD';
    final userId = ref.read(supabaseClientProvider)?.auth.currentUser?.id;
    var hints = const <DescriptionHint>[];
    if (userId != null) {
      try {
        hints = await ref.read(descriptionHintStoreProvider).forOwner(userId);
      } catch (_) {
        AppLogger.info('Description hints unavailable', name: 'bekara.hints');
      }
    }
    Map<int, String> assignedFor(String scope) =>
        DescriptionHints.importCategories(
          rows: preview.rows,
          hints: hints,
          categories: _categories,
          scope: scope,
          now: DateTime.now(),
        );
    var assigned = assignedFor(scope);
    // Pilihan manual per baris; dikosongkan saat cakupan berubah karena
    // kategori pribadi tidak berlaku untuk cakupan keluarga.
    final overrides = <int, String>{};
    String? categoryFor(CsvImportRow row) =>
        overrides[row.rowNumber] ??
        assigned[row.rowNumber] ??
        (row.kind == 'EXPENSE' ? expenseId : incomeId);
    if (!mounted) return;
    await _formSheet(
      title: 'Impor ${preview.rows.length} baris',
      primaryLabel: 'Commit',
      controllers: const [],
      submit: () async {
        // Sama seperti dialog lama: pilihan kosong menutup tanpa impor.
        if (walletId == null || expenseId == null || incomeId == null) {
          return null;
        }
        return _attempt(() async {
          final committed =
              await ImportService(ref.read(supabaseClientProvider)!).commit(
                fileName: result.files.single.name,
                preview: preview,
                walletId: walletId!,
                expenseCategoryId: expenseId!,
                incomeCategoryId: incomeId!,
                scope: scope,
                privacyMode: privacyForScope(scope),
                rowCategoryIds: {...assigned, ...overrides},
              );
          if (committed['duplicate'] != true && userId != null) {
            await _recordImportHints(
              userId: userId,
              rows: preview.rows,
              categoryFor: categoryFor,
              walletId: walletId!,
              scope: scope,
            );
          }
          _message(
            committed['duplicate'] == true
                ? 'File ini sudah pernah diimpor; tidak ada duplikasi.'
                : '${committed['committedRows']} transaksi berhasil diimpor.',
          );
        });
      },
      fields: (context, setSheetState) {
        final p = context.palette;
        return [
          _gap(
            Text(
              '${assigned.length} dari ${preview.rows.length} baris terkategori dari riwayat',
            ),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            height: preview.rows.length * 72.0 < 260
                ? preview.rows.length * 72.0
                : 260,
            decoration: BoxDecoration(
              border: Border.all(color: p.track),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListView.builder(
              itemCount: preview.rows.length,
              itemBuilder: (context, index) {
                final row = preview.rows[index];
                final options = TransactionSelection.categories(
                  _categories,
                  row.kind,
                  scope,
                );
                final current = categoryFor(row);
                final value = options.any((c) => c['id'] == current)
                    ? current
                    : null;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.description,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${DateFormat('dd/MM/yyyy').format(row.date)} · ${formatRupiah(row.amount)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButton<String>(
                          key: ValueKey(
                            'import-row-${row.rowNumber}-$scope-$value',
                          ),
                          value: value,
                          isExpanded: true,
                          hint: const Text('Kategori'),
                          items: [
                            for (final c in options)
                              DropdownMenuItem(
                                value: c['id'] as String,
                                child: Text(
                                  '${c['name']}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => setSheetState(() {
                            if (v != null) overrides[row.rowNumber] = v;
                          }),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          _gap(
            DropdownButtonFormField<String>(
              initialValue: walletId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Dompet'),
              items: [
                for (final w in _wallets)
                  DropdownMenuItem(
                    value: w['id'] as String,
                    child: Text('${w['name']}'),
                  ),
              ],
              onChanged: (v) => walletId = v,
            ),
          ),
          _gap(
            DropdownButtonFormField<String>(
              initialValue: expenseId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Kategori pengeluaran',
              ),
              items: [
                for (final c in expenses)
                  DropdownMenuItem(
                    value: c['id'] as String,
                    child: Text('${c['name']}'),
                  ),
              ],
              onChanged: (v) => setSheetState(() => expenseId = v),
            ),
          ),
          _gap(
            DropdownButtonFormField<String>(
              initialValue: incomeId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Kategori pemasukan',
              ),
              items: [
                for (final c in incomes)
                  DropdownMenuItem(
                    value: c['id'] as String,
                    child: Text('${c['name']}'),
                  ),
              ],
              onChanged: (v) => setSheetState(() => incomeId = v),
            ),
          ),
          FormSection(
            'Cakupan seluruh baris',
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
                    icon: Icons.person_outline,
                  ),
                ],
                value: scope,
                onChanged: (v) => setSheetState(() {
                  scope = v;
                  assigned = assignedFor(scope);
                  overrides.clear();
                }),
              ),
            ],
          ),
          const HintBox(
            'Commit bersifat atomik dan file yang sama tidak akan diduplikasi.',
          ),
        ];
      },
    );
  }

  /// Baris yang berhasil diimpor ikut menjadi saran; kegagalan diabaikan.
  Future<void> _recordImportHints({
    required String userId,
    required List<CsvImportRow> rows,
    required String? Function(CsvImportRow) categoryFor,
    required String walletId,
    required String scope,
  }) async {
    try {
      final store = ref.read(descriptionHintStoreProvider);
      final now = DateTime.now();
      for (final row in rows) {
        final categoryId = categoryFor(row);
        if (categoryId == null) continue;
        await store.record(
          ownerId: userId,
          kind: row.kind,
          description: row.description,
          categoryId: categoryId,
          walletId: walletId,
          scope: scope,
          privacyMode: privacyForScope(scope),
          at: now,
        );
      }
    } catch (_) {
      AppLogger.info('Import hints not recorded', name: 'bekara.hints');
    }
  }

  Widget _gap(Widget child) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: child);

  /// Hands off to the shared form, then reloads what it may have changed.
  Future<void> _openForm(
    Future<void> Function(String id)? open,
    String id,
  ) async {
    if (open == null) return;
    await open(id);
    if (mounted) await _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _load();
      widget.onChanged?.call();
    } catch (error) {
      _message(FinanceValidation.friendlyError(error));
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }
}

/// Isian dengan label di atas kotak (boleh membungkus) agar label panjang
/// seperti "Tanggal tutup tagihan" tidak terpotong di kolom sempit.
class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    this.hint,
    this.number = false,
    this.maxLength,
    this.onChanged,
  });

  final String fieldKey;
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool number;
  final int? maxLength;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 4),
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.muted,
              ),
            ),
          ),
          TextField(
            key: ValueKey('credit-field-$fieldKey'),
            controller: controller,
            keyboardType: number ? TextInputType.number : null,
            maxLength: maxLength,
            onChanged: onChanged,
            decoration: InputDecoration(hintText: hint, counterText: ''),
          ),
        ],
      ),
    );
  }
}
