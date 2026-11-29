import 'dart:convert';
import 'dart:io';

import 'package:bekara/core/config/app_environment.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:bekara/features/app_update/application/app_update_providers.dart';
import 'package:bekara/features/app_update/data/app_update_repository.dart';
import 'package:bekara/features/app_update/domain/app_release.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _json = {
  'version': '0.2.0',
  'build': 3,
  'min_build': 2,
  'apk': 'bekara-0.2.0.apk',
  'notes': 'Edit transaksi',
  'released_at': '2026-11-30T10:00:00Z',
};

AppUpdateRepository repo(
  http.Client client, {
  String url = 'https://x.supabase.co',
}) => AppUpdateRepository(
  supabaseUrl: url,
  client: client,
  now: () => DateTime.fromMillisecondsSinceEpoch(1000),
);

class _FakeRepo extends AppUpdateRepository {
  _FakeRepo(this.result) : super(supabaseUrl: 'https://x.supabase.co');
  final AppRelease? result;
  @override
  Future<AppRelease?> fetchLatest() async => result;
}

ProviderContainer container({AppUpdateRepository? repository}) =>
    ProviderContainer(
      overrides: [
        appUpdateRepositoryProvider.overrideWithValue(repository),
        installedVersionProvider.overrideWith(
          (ref) async => (version: '0.1.0', build: 2),
        ),
      ],
    );

void main() {
  final ok = MockClient((_) async => http.Response(jsonEncode(_json), 200));

  test('manifestUri adds cache-buster', () {
    expect(
      repo(ok).manifestUri().toString(),
      'https://x.supabase.co/storage/v1/object/public/app-releases/latest.json?t=1000',
    );
  });

  test('apkUri points at the bucket file', () {
    expect(
      repo(ok).apkUri(AppRelease.tryParse(_json)!).toString(),
      'https://x.supabase.co/storage/v1/object/public/app-releases/bekara-0.2.0.apk',
    );
  });

  test('supabaseUrl with trailing slash', () {
    final uri = repo(ok, url: 'https://x.supabase.co/').manifestUri();
    expect(uri.toString(), isNot(contains('//storage')));
    expect(uri.path, '/storage/v1/object/public/app-releases/latest.json');
  });

  test('fetchLatest parses 200', () async {
    final r = await repo(ok).fetchLatest();
    expect(r?.build, 3);
    expect(r?.version, '0.2.0');
  });

  test('returns null on network error / bad json / non-200', () async {
    final offline = MockClient((_) async => throw const SocketException('x'));
    final badJson = MockClient((_) async => http.Response('not json', 200));
    final missing = MockClient((_) async => http.Response('{}', 404));
    expect(await repo(offline).fetchLatest(), isNull);
    expect(await repo(badJson).fetchLatest(), isNull);
    expect(await repo(missing).fetchLatest(), isNull);
  });

  test('status optional when manifest is newer', () async {
    final c = container(repository: _FakeRepo(AppRelease.tryParse(_json)));
    addTearDown(c.dispose);
    final s = await c.read(updateStatusProvider.future);
    expect(s.decision, UpdateDecision.optional);
    expect(s.installedBuild, 2);
    expect(s.installedVersion, '0.1.0');
    expect(s.release?.build, 3);
    expect(s.checkFailed, isFalse);
  });

  test('status checkFailed', () async {
    final failed = container(repository: _FakeRepo(null));
    addTearDown(failed.dispose);
    final s = await failed.read(updateStatusProvider.future);
    expect(s.decision, UpdateDecision.none);
    expect(s.checkFailed, isTrue);

    final unconfigured = container();
    addTearDown(unconfigured.dispose);
    final u = await unconfigured.read(updateStatusProvider.future);
    expect(u.decision, UpdateDecision.none);
    expect(u.checkFailed, isFalse);
  });

  test('repository is null without Supabase configuration', () {
    final c = ProviderContainer(
      overrides: [
        appEnvironmentProvider.overrideWithValue(
          const AppEnvironment(supabaseUrl: '', supabasePublishableKey: ''),
        ),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(appUpdateRepositoryProvider), isNull);
  });
}
