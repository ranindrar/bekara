package id.bekara.app

import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.bekara.app/privacy")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // With the app lock on, keep the app out of the recent-apps
                    // screenshot. Regular screenshots stay allowed (no
                    // FLAG_SECURE). Below API 33 this is a no-op and the
                    // Flutter privacy cover remains the protection.
                    "setRecentsScreenshotEnabled" -> {
                        val enabled = call.arguments as? Boolean ?: true
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            setRecentsScreenshotEnabled(enabled)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
