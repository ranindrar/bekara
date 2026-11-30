import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/logging/app_logger.dart';
import '../domain/app_release.dart';

/// Reads the release manifest from the public `app-releases` bucket.
class AppUpdateRepository {
  AppUpdateRepository({
    required String supabaseUrl,
    http.Client? client,
    DateTime Function()? now,
  }) : _base = supabaseUrl.replaceAll(RegExp(r'/+$'), ''),
       _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  static const bucket = 'app-releases';
  static const _timeout = Duration(seconds: 8);

  final String _base;
  final http.Client _client;
  final DateTime Function() _now;

  Uri _object(String name) =>
      Uri.parse('$_base/storage/v1/object/public/$bucket/$name');

  /// The `t` query defeats stale CDN copies right after a release.
  Uri manifestUri() => _object(
    'latest.json',
  ).replace(queryParameters: {'t': '${_now().millisecondsSinceEpoch}'});

  Uri apkUri(AppRelease release) => _object(release.apk);

  /// Null when offline, timed out, missing or malformed: the app carries on.
  Future<AppRelease?> fetchLatest() async {
    try {
      final response = await _client.get(manifestUri()).timeout(_timeout);
      if (response.statusCode != 200) {
        AppLogger.info('update manifest HTTP ${response.statusCode}');
        return null;
      }
      final release = AppRelease.tryParse(jsonDecode(response.body));
      if (release == null) AppLogger.info('update manifest is malformed');
      return release;
    } catch (error, stackTrace) {
      AppLogger.error('update manifest fetch failed', error, stackTrace);
      return null;
    }
  }
}
