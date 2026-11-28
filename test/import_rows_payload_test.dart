import 'package:bekara/features/importer/data/import_service.dart';
import 'package:bekara/features/importer/domain/csv_import_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CsvImportRow row(int number, String kind) => CsvImportRow(
    rowNumber: number,
    date: DateTime(2026, 11, number),
    kind: kind,
    amount: '${number}000',
    description: 'Baris $number',
  );

  final preview = CsvImportPreview(
    sourceHash: 'hash',
    rows: [row(1, 'EXPENSE'), row(2, 'EXPENSE'), row(3, 'INCOME')],
    issues: const [],
  );

  List<Map<String, dynamic>> payload({
    String scope = 'HOUSEHOLD',
    Map<int, String> rowCategoryIds = const {},
  }) {
    var reference = 0;
    return ImportService.rowsPayload(
      preview: preview,
      walletId: 'w1',
      expenseCategoryId: 'c-expense',
      incomeCategoryId: 'c-income',
      scope: scope,
      privacyMode: 'PRIVATE_FULL',
      rowCategoryIds: rowCategoryIds,
      newReference: () => 'ref-${++reference}',
    );
  }

  test('row category overrides the batch default', () {
    final rows = payload(rowCategoryIds: {1: 'c-rumah'});
    expect(rows.map((r) => r['categoryId']), [
      'c-rumah',
      'c-expense',
      'c-income',
    ]);
  });

  test('payload keeps existing fields', () {
    final first = payload().first;
    expect(first['clientReferenceId'], 'ref-1');
    expect(first['walletId'], 'w1');
    expect(first['kind'], 'EXPENSE');
    expect(first['amount'], '1000');
    expect(first['description'], 'Baris 1');
    expect(first['transactionDate'], '2026-11-01');
    expect(first['scope'], 'HOUSEHOLD');
    expect(first['privacyMode'], 'HOUSEHOLD_VISIBLE');
    expect(payload(scope: 'PRIVATE').first['privacyMode'], 'PRIVATE_FULL');
  });
}
