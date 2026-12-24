package com.sakuflow.sakuflow

import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity dibutuhkan local_auth untuk menampilkan dialog sidik jari.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rupopi/privacy")
            .setMethodCallHandler { call, result ->
                if (call.method != "hideInRecents") {
                    result.notImplemented()
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    // Saldo tidak ikut terlihat di layar aplikasi terbaru.
                    setRecentsScreenshotEnabled(call.arguments != true)
                    result.success(true)
                } else {
                    result.success(false)
                }
            }
    }
}
