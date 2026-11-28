import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';

/// Controls whether Android may keep a screenshot of the app for the
/// recent-apps screen. Regular screenshots stay allowed (no FLAG_SECURE).
abstract class RecentsPrivacy {
  Future<void> setScreenshotEnabled(bool enabled);
}

class NoopRecentsPrivacy implements RecentsPrivacy {
  const NoopRecentsPrivacy();

  @override
  Future<void> setScreenshotEnabled(bool enabled) async {}
}

/// Android: `Activity.setRecentsScreenshotEnabled` (API 33+; MainActivity
/// ignores the call below that, where the Flutter privacy cover remains).
class AndroidRecentsPrivacy implements RecentsPrivacy {
  const AndroidRecentsPrivacy();

  static const _channel = MethodChannel('id.bekara.app/privacy');

  @override
  Future<void> setScreenshotEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setRecentsScreenshotEnabled', enabled);
    } on Object catch (error, stackTrace) {
      AppLogger.error(
        'Recents screenshot setting failed',
        error,
        stackTrace,
        name: 'bekara.security',
      );
    }
  }
}

final recentsPrivacyProvider = Provider<RecentsPrivacy>(
  (_) => const NoopRecentsPrivacy(),
);
