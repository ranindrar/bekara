import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/cash_flow/domain/cash_flow_rules.dart';
import 'package:bekara/features/finance/domain/report_csv.dart';
import 'package:bekara/features/finance/domain/transaction_folding.dart';
import 'package:flutter_test/flutter_test.dart';

LocalTransaction tx(
  String id, {
  String kind = 'EXPENSE',
  String status = 'POSTED',
  String scope = 'HOUSEHOLD',
  String amount = '1500000.00',
  String? direction = 'DEBIT',
  String? description = 'Belanja',
  String? walletId = 'bca',
  String? walletName = 'BCA',
  String? counterpartWalletId,
  String? counterpartWalletName,
  String? categoryId = 'food',
  String? categoryName = 'Makanan',
  String privacy = 'HOUSEHOLD_VISIBLE',
  bool isOwner = true,
  String syncState = 'SYNCED',
  DateTime? date,
}) => LocalTransaction(
  localId: id,
  serverId: id,
  ownerUserId: isOwner ? 'me' : 'partner',
  kind: kind,
  status: status,
  scope: scope,
  privacy: privacy,
  isOwner: isOwner,
  transactionDate: date ?? DateTime(2026, 11, 5, 14),
  amount: amount,
  direction: direction,
  description: description,
  walletId: walletId,
  walletName: walletName,
  counterpartWalletId: counterpartWalletId,
  counterpartWalletName: counterpartWalletName,
  categoryId: categoryId,
  categoryName: categoryName,
  syncState: syncState,
  serverVersion: 1,
  updatedAt: DateTime(2026, 11, 5),
);

const types = {'bca': 'BANK_ACCOUNT', 'cash': 'CASH'};

List<String> lines(String csv) => csv.split('\r\n');

void main() {
  test('header, date format, plain number, oldest first', () {
    final csv = buildReportCsv(
      foldForDisplay([
        tx('b', date: DateTime(2026, 11, 7), description: 'Bakso'),
        tx('a', walletId: 'cash', walletName: 'Dompet', scope: 'PRIVATE'),
      ]),
      walletTypes: types,
    );
    expect(lines(csv), [
      'Tanggal,Jenis,Dompet,Jenis dompet,Kategori,Keterangan,Cakupan,Nominal',
      '2026-11-05,Pengeluaran,Dompet,Tunai,Makanan,Belanja,Pribadi,1500000',
      '2026-11-07,Pengeluaran,BCA,Non-tunai,Makanan,Bakso,Keluarga,1500000',
      '',
    ]);
  });

  test('escapes commas, quotes and new lines', () {
    final csv = buildReportCsv(
      foldForDisplay([
        tx('a', description: 'Nasi, "spesial"\nlauk', categoryName: 'A,B'),
      ]),
      walletTypes: types,
    );
    expect(
      csv,
      contains(',"A,B","Nasi, ""spesial""\nlauk",Keluarga,1500000\r\n'),
    );
  });

  test('text that looks like a formula is neutralised', () {
    final csv = buildReportCsv(
      foldForDisplay([
        tx('a', description: '=SUM(A1)'),
        tx('b', description: '+62 pulsa'),
      ]),
      walletTypes: types,
    );
    expect(csv, contains(",'=SUM(A1),"));
    expect(csv, contains(",'+62 pulsa,"));
  });

  test('rounds decimals; skips cancelled; transfer and partner rows', () {
    final csv = buildReportCsv(
      foldForDisplay([
        tx('half', amount: '1000.50', description: 'Parkir'),
        tx('gone', status: 'REVERSED', description: 'Batal'),
        tx('refused', syncState: 'FAILED', description: 'Ditolak'),
        tx(
          'tarik',
          kind: 'TRANSFER',
          walletId: 'bca',
          walletName: 'BCA',
          counterpartWalletId: 'cash',
          counterpartWalletName: 'Dompet',
          categoryId: null,
          categoryName: null,
          description: null,
          amount: '200000',
        ),
        tx(
          'masuk',
          kind: 'TRANSFER',
          direction: 'CREDIT',
          walletId: 'cash',
          walletName: 'Dompet',
          counterpartWalletId: 'bca',
          counterpartWalletName: 'BCA',
          categoryId: null,
          categoryName: null,
          description: null,
          amount: '50000',
        ),
        tx(
          'partner',
          scope: 'PRIVATE',
          privacy: 'PRIVATE_SUMMARY',
          isOwner: false,
          direction: null,
          description: null,
          walletId: null,
          walletName: null,
          categoryId: null,
          categoryName: null,
          amount: '75000',
        ),
      ]),
      walletTypes: types,
    );
    expect(csv, isNot(contains('Batal')));
    expect(csv, isNot(contains('Ditolak')));
    expect(csv, contains(',Parkir,Keluarga,1001\r\n'));
    expect(
      csv,
      contains('Transfer,BCA → Dompet,Non-tunai → Tunai,,,Keluarga,200000'),
    );
    expect(
      csv,
      contains('Transfer,BCA → Dompet,Non-tunai → Tunai,,,Keluarga,50000'),
    );
    expect(csv, contains('Pengeluaran,,,Pribadi pasangan,,Pribadi,75000'));
  });

  test('file name uses the range dates', () {
    expect(
      reportFileName(DateRange(DateTime(2026, 10, 25), DateTime(2026, 11, 24))),
      'laporan-2026-10-25-2026-11-24.csv',
    );
  });
}
