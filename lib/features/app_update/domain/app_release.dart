/// One published release, as described by `latest.json` in the
/// `app-releases` Storage bucket.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.minBuild,
    required this.apk,
    this.notes = '',
    this.releasedAt,
  });

  final String version;
  final int build;

  /// Installed builds below this must update before the app can be used.
  final int minBuild;

  /// File name of the APK inside the bucket.
  final String apk;
  final String notes;
  final DateTime? releasedAt;

  /// Returns null for anything that is not a well-formed manifest, so a
  /// broken upload never prompts an update.
  static AppRelease? tryParse(Object? json) {
    if (json is! Map) return null;
    final version = json['version'];
    final build = json['build'];
    final minBuild = json['min_build'];
    final apk = json['apk'];
    final notes = json['notes'];
    final releasedAt = json['released_at'];
    if (version is! String || version.trim().isEmpty) return null;
    if (build is! int || build <= 0) return null;
    if (minBuild is! int || minBuild <= 0) return null;
    if (apk is! String || apk.isEmpty) return null;
    if (apk.contains('/') || apk.contains('\\') || apk.contains('..')) {
      return null;
    }
    return AppRelease(
      version: version.trim(),
      build: build,
      minBuild: minBuild,
      apk: apk,
      notes: notes is String ? notes : '',
      releasedAt: releasedAt is String ? DateTime.tryParse(releasedAt) : null,
    );
  }
}

enum UpdateDecision { none, optional, required }

UpdateDecision decideUpdate({
  required int installedBuild,
  required AppRelease release,
}) {
  if (installedBuild >= release.build) return UpdateDecision.none;
  if (installedBuild < release.minBuild) return UpdateDecision.required;
  return UpdateDecision.optional;
}
