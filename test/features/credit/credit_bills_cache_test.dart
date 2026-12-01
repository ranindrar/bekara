import 'dart:io';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/credit/data/credit_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class _OfflineHttp extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      throw const SocketException('Failed host lookup');
}

void main() {
  late AppDatabase db;
  late CreditService service;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    service = CreditService(
      SupabaseClient('http://localhost', 'key', httpClient: _OfflineHttp()),
      db,
    );
    await db
        .into(db.localCreditBills)
        .insert(
          LocalCreditBillsCompanion.insert(
            id: 'b1',
            creditAccountId: 'a1',
            householdId: 'h1',
            payloadJson: '{"id":"b1","status":"OPEN"}',
            status: 'OPEN',
            serverVersion: const Value(1),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  });
  tearDown(() => db.close());

  test('bills offline falls back to the cache by default', () async {
    final rows = await service.bills('a1', 'h1');
    expect(rows.map((row) => row['id']), ['b1']);
  });

  test('bills offline throws when the cache fallback is off', () async {
    await expectLater(
      service.bills('a1', 'h1', cacheFallback: false),
      throwsA(predicate<Object>((error) => CreditService.looksOffline(error))),
    );
  });
}
