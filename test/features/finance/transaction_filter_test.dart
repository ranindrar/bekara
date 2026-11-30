import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/cash_flow/domain/cash_flow_rules.dart';
import 'package:bekara/features/finance/domain/transaction_filter.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

LocalTransaction tx(
  String id, {
  String kind = 'EXPENSE',
  String scope = 'HOUSEHOLD',
  String privacy = 'HOUSEHOLD_VISIBLE',
  bool isOwner = true,
  DateTime? date,
  String? walletId = 'bca',
  String? counterpartWalletId,
  String? categoryId = 'food',
}) => LocalTransaction(
  localId: id,
  serverId: id,
  ownerUserId: isOwner ? 'me' : 'partner',
  kind: kind,
  status: 'POSTED',
  scope: scope,
  privacy: privacy,
  isOwner: isOwner,
  transactionDate: date ?? DateTime(2026, 11, 20),
  amount: '1000.00',
  walletId: walletId,
  counterpartWalletId: counterpartWalletId,
  categoryId: categoryId,
  syncState: 'SYNCED',
  serverVersion: 1,
  updatedAt: DateTime(2026, 11, 20),
);

DisplayTransaction shown(LocalTransaction row) =>
    DisplayTransaction(row: row, state: DisplayState.normal);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  DateRange resolve(
    TransactionFilter filter,
    DateTime today, {
    int household = 25,
    int personal = 25,
  }) => resolveFilterRange(
    filter,
    today: today,
    householdStartDay: household,
    personalStartDay: personal,
  );

  void expectRange(DateRange range, DateTime start, DateTime end) {
    expect(range.start, start);
    expect(range.end, end);
  }

  group('resolveFilterRange', () {
    test('this period before and after the start day', () {
      expectRange(
        resolve(const TransactionFilter(), DateTime(2026, 11, 20, 15)),
        DateTime(2026, 10, 25),
        DateTime(2026, 11, 24),
      );
      expectRange(
        resolve(const TransactionFilter(), DateTime(2026, 11, 25)),
        DateTime(2026, 11, 25),
        DateTime(2026, 12, 24),
      );
    });

    test('last period crosses the year', () {
      expectRange(
        resolve(
          const TransactionFilter(range: RangePreset.lastPeriod),
          DateTime(2026, 1, 10),
        ),
        DateTime(2025, 11, 25),
        DateTime(2025, 12, 24),
      );
    });

    test('start day 31 is clamped in February (non-leap)', () {
      final filter = const TransactionFilter();
      expectRange(
        resolve(filter, DateTime(2026, 3, 15), household: 31),
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 30),
      );
      expectRange(
        resolve(filter, DateTime(2026, 2, 27), household: 31),
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 27),
      );
      expectRange(
        resolve(
          const TransactionFilter(range: RangePreset.lastPeriod),
          DateTime(2026, 3, 15),
          household: 31,
        ),
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 27),
      );
    });

    test('start day 30 and 29 in a leap February', () {
      expectRange(
        resolve(
          const TransactionFilter(),
          DateTime(2028, 2, 29),
          household: 30,
        ),
        DateTime(2028, 2, 29),
        DateTime(2028, 3, 29),
      );
      expectRange(
        resolve(const TransactionFilter(), DateTime(2028, 3, 1), household: 29),
        DateTime(2028, 2, 29),
        DateTime(2028, 3, 28),
      );
    });

    test('Pribadi uses the personal day, Keluarga and Semua the household', () {
      final today = DateTime(2026, 11, 20);
      expectRange(
        resolve(
          const TransactionFilter(scope: ScopeFilter.personal),
          today,
          household: 25,
          personal: 1,
        ),
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 30),
      );
      expectRange(
        resolve(
          const TransactionFilter(scope: ScopeFilter.household),
          today,
          household: 25,
          personal: 1,
        ),
        DateTime(2026, 10, 25),
        DateTime(2026, 11, 24),
      );
      expectRange(
        resolve(const TransactionFilter(), today, household: 25, personal: 1),
        DateTime(2026, 10, 25),
        DateTime(2026, 11, 24),
      );
    });

    test('calendar presets', () {
      final today = DateTime(2026, 2, 10);
      expectRange(
        resolve(const TransactionFilter(range: RangePreset.thisMonth), today),
        DateTime(2026, 2, 1),
        DateTime(2026, 2, 28),
      );
      expectRange(
        resolve(const TransactionFilter(range: RangePreset.last3Months), today),
        DateTime(2025, 12, 1),
        DateTime(2026, 2, 28),
      );
      expectRange(
        resolve(const TransactionFilter(range: RangePreset.thisYear), today),
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 31),
      );
    });

    test('custom range drops the time; missing custom falls back', () {
      final filter = TransactionFilter(
        range: RangePreset.custom,
        customRange: DateRange(
          DateTime(2026, 5, 3, 13),
          DateTime(2026, 5, 9, 23, 59),
        ),
      );
      expectRange(
        resolve(filter, DateTime(2026, 11, 20)),
        DateTime(2026, 5, 3),
        DateTime(2026, 5, 9),
      );
      expectRange(
        resolve(
          const TransactionFilter(range: RangePreset.custom),
          DateTime(2026, 11, 20),
        ),
        DateTime(2026, 10, 25),
        DateTime(2026, 11, 24),
      );
    });
  });

  test('rangeLabel', () {
    final range = DateRange(DateTime(2026, 10, 25), DateTime(2026, 11, 24));
    expect(
      rangeLabel(const TransactionFilter(), range),
      'Periode ini · 25 Okt – 24 Nov',
    );
    expect(
      rangeLabel(
        const TransactionFilter(range: RangePreset.custom),
        DateRange(DateTime(2025, 12, 20), DateTime(2026, 1, 5)),
      ),
      '20 Des 2025 – 5 Jan 2026',
    );
  });

  test('isDefault and copyWith clearing', () {
    const base = TransactionFilter();
    expect(base.isDefault, isTrue);
    final picked = base.copyWith(categoryId: () => 'food');
    expect(picked.isDefault, isFalse);
    expect(picked.copyWith(categoryId: () => null).isDefault, isTrue);
    expect(picked.copyWith(scope: ScopeFilter.household).categoryId, 'food');
  });

  group('applyTransactionFilter', () {
    final range = DateRange(DateTime(2026, 10, 25), DateTime(2026, 11, 24));
    const types = {'bca': 'BANK_ACCOUNT', 'cash': 'CASH', 'gopay': 'E_WALLET'};
    List<String> ids(TransactionFilter filter, List<LocalTransaction> rows) =>
        applyTransactionFilter(
          rows.map(shown).toList(),
          filter,
          range,
          types,
        ).map((item) => item.row.localId).toList();

    test('date bounds are inclusive and ignore the time of day', () {
      final rows = [
        tx('before', date: DateTime(2026, 10, 24, 23)),
        tx('first', date: DateTime(2026, 10, 25)),
        tx('last', date: DateTime(2026, 11, 24, 22)),
        tx('after', date: DateTime(2026, 11, 25)),
      ];
      expect(ids(const TransactionFilter(), rows), ['first', 'last']);
    });

    test('category, scope', () {
      final rows = [
        tx('food'),
        tx('fuel', categoryId: 'fuel'),
        tx('mine', scope: 'PRIVATE', categoryId: 'fuel'),
      ];
      expect(ids(const TransactionFilter(categoryId: 'fuel'), rows), [
        'fuel',
        'mine',
      ]);
      expect(ids(const TransactionFilter(scope: ScopeFilter.personal), rows), [
        'mine',
      ]);
      expect(ids(const TransactionFilter(scope: ScopeFilter.household), rows), [
        'food',
        'fuel',
      ]);
    });

    test('wallet and wallet type match either side of a transfer', () {
      final rows = [
        tx('bca'),
        tx('cash', walletId: 'cash'),
        tx(
          'tarik',
          kind: 'TRANSFER',
          walletId: 'bca',
          counterpartWalletId: 'cash',
          categoryId: null,
        ),
      ];
      expect(ids(const TransactionFilter(walletId: 'cash'), rows), [
        'cash',
        'tarik',
      ]);
      expect(
        ids(const TransactionFilter(walletType: WalletTypeFilter.cash), rows),
        ['cash', 'tarik'],
      );
      expect(
        ids(
          const TransactionFilter(walletType: WalletTypeFilter.nonCash),
          rows,
        ),
        ['bca', 'tarik'],
      );
    });

    test('unknown wallet (credit) counts as Non-tunai', () {
      final rows = [tx('card', walletId: 'kartu')];
      expect(
        ids(
          const TransactionFilter(walletType: WalletTypeFilter.nonCash),
          rows,
        ),
        ['card'],
      );
      expect(
        ids(const TransactionFilter(walletType: WalletTypeFilter.cash), rows),
        isEmpty,
      );
    });

    test('partner summary rows only match date and scope filters', () {
      final summary = tx(
        'partner',
        scope: 'PRIVATE',
        privacy: 'PRIVATE_SUMMARY',
        isOwner: false,
        walletId: null,
        categoryId: null,
      );
      expect(isPartnerSummary(summary), isTrue);
      expect(ids(const TransactionFilter(), [summary]), ['partner']);
      expect(
        ids(const TransactionFilter(scope: ScopeFilter.personal), [summary]),
        ['partner'],
      );
      expect(ids(const TransactionFilter(categoryId: 'food'), [summary]), []);
      expect(ids(const TransactionFilter(walletId: 'bca'), [summary]), []);
      expect(
        ids(const TransactionFilter(walletType: WalletTypeFilter.nonCash), [
          summary,
        ]),
        [],
      );
    });
  });
}
