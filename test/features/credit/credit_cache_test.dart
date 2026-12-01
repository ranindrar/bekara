import 'dart:convert';

import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/features/credit/data/credit_service.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeHttp extends http.BaseClient {
  Object? response;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    expect(request.url.path, endsWith('/rpc/credit_dashboard'));
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(response))),
      200,
      request: request,
      headers: {'content-type': 'application/json'},
    );
  }
}

Map<String, dynamic> _account(
  String id,
  String name, {
  String status = 'ACTIVE',
}) => {
  'id': id,
  'walletId': 'w-$id',
  'accountType': 'CREDIT_CARD',
  'scope': 'PRIVATE',
  'accountName': name,
  'status': status,
  'remainingLimit': '1000',
  'outstanding': '0',
  'statementDay': 5,
  'dueDay': 20,
};

void main() {
  late AppDatabase db;
  late _FakeHttp client;
  late CreditService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    client = _FakeHttp();
    service = CreditService(
      SupabaseClient('http://localhost', 'key', httpClient: client),
      db,
    );
  });
  tearDown(() => db.close());

  test('dashboard refresh replaces cached accounts of the household', () async {
    client.response = {
      'accounts': [_account('b', 'Beta'), _account('a', 'Alpha')],
    };
    await service.dashboard('h1');
    expect((await service.cachedAccounts('h1')).map((e) => e.id), ['a', 'b']);

    client.response = {
      'accounts': [_account('a', 'Alpha')],
    };
    await service.dashboard('h1');
    expect((await service.cachedAccounts('h1')).map((e) => e.id), ['a']);
  });

  test('inactive accounts are not returned', () async {
    client.response = {
      'accounts': [
        _account('a', 'Alpha'),
        _account('x', 'Old', status: 'INACTIVE'),
      ],
    };
    await service.dashboard('h1');
    expect((await service.cachedAccounts('h1')).map((e) => e.id), ['a']);
  });

  test('other households are untouched', () async {
    await db
        .into(db.localCreditAccounts)
        .insert(
          LocalCreditAccountsCompanion.insert(
            id: 'z',
            householdId: 'h2',
            payloadJson:
                '{"id":"z","walletId":"w","accountType":"CREDIT_CARD","scope":"PRIVATE","accountName":"Zed","status":"ACTIVE"}',
            updatedAt: DateTime.now().toUtc(),
            serverVersion: const Value(1),
          ),
        );
    client.response = {
      'accounts': [_account('a', 'Alpha')],
    };
    await service.dashboard('h1');
    expect((await service.cachedAccounts('h2')).map((e) => e.id), ['z']);
  });
}
