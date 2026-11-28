import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../domain/csv_import_parser.dart';

class ImportService {
  ImportService(this.client);
  final SupabaseClient client;
  static const _uuid = Uuid();

  /// Rows for `commit_import_batch`. [rowCategoryIds] (by row number) wins
  /// over the batch default for the row's kind.
  static List<Map<String, dynamic>> rowsPayload({
    required CsvImportPreview preview,
    required String walletId,
    required String expenseCategoryId,
    required String incomeCategoryId,
    required String scope,
    required String privacyMode,
    Map<int, String> rowCategoryIds = const {},
    required String Function() newReference,
  }) => [
    for (final row in preview.rows)
      {
        'clientReferenceId': newReference(),
        'walletId': walletId,
        'categoryId':
            rowCategoryIds[row.rowNumber] ??
            (row.kind == 'EXPENSE' ? expenseCategoryId : incomeCategoryId),
        'kind': row.kind,
        'amount': row.amount,
        'description': row.description,
        'transactionDate': DateFormat('yyyy-MM-dd').format(row.date),
        'scope': scope,
        'privacyMode': scope == 'HOUSEHOLD' ? 'HOUSEHOLD_VISIBLE' : privacyMode,
      },
  ];

  Future<Map<String, dynamic>> commit({
    required String fileName,
    required CsvImportPreview preview,
    required String walletId,
    required String expenseCategoryId,
    required String incomeCategoryId,
    required String scope,
    required String privacyMode,
    Map<int, String> rowCategoryIds = const {},
  }) async => Map<String, dynamic>.from(
    await client.rpc(
          'commit_import_batch',
          params: {
            'payload': {
              'fileName': fileName,
              'sourceHash': preview.sourceHash,
              'rows': rowsPayload(
                preview: preview,
                walletId: walletId,
                expenseCategoryId: expenseCategoryId,
                incomeCategoryId: incomeCategoryId,
                scope: scope,
                privacyMode: privacyMode,
                rowCategoryIds: rowCategoryIds,
                newReference: _uuid.v4,
              ),
            },
          },
        )
        as Map,
  );

  Future<List<Map<String, dynamic>>> batches() async =>
      (await client.rpc('list_import_batches') as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
}
