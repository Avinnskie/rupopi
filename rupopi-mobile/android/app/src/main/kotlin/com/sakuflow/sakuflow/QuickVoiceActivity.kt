package com.sakuflow.sakuflow

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

/**
 * Catat Suara dari widget. Widget sendiri tidak boleh memakai mikrofon, jadi
 * yang merekam adalah kartu kecil di atas layar utama ini.
 *
 * Isinya `quickVoiceMain` di `main.dart`, bukan aplikasi penuh, supaya cepat
 * terbuka dan tidak pernah memuat saldo atau catatan. Hasilnya masuk
 * [QuickLogQueue], sama seperti tombol di widget.
 */
class QuickVoiceActivity : FlutterActivity() {
    override fun getDartEntrypointFunctionName(): String = "quickVoiceMain"

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rupopi/quick_voice")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save" -> result.success(save(QuickLogEntry.listIn(call.arguments as? String)))
                    "undo" -> result.success(undo(JSONArray(call.arguments as? String ?: "[]")))
                    "openApp" -> {
                        startActivity(
                            Intent(this, MainActivity::class.java)
                                .setAction(Intent.ACTION_MAIN)
                                .addCategory(Intent.CATEGORY_LAUNCHER)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                        )
                        finish()
                        result.success(null)
                    }
                    "close" -> {
                        finish()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun save(entries: List<QuickLogEntry>): Boolean {
        if (entries.isEmpty()) return false
        if (!QuickLogQueue.addAll(HomeWidgetPlugin.getData(this), entries)) return false
        for (entry in entries) RupopiReminders.skipAfter(this, entry.at)
        refresh()
        return true
    }

    private fun undo(ids: JSONArray): Boolean {
        val removed = (0 until ids.length()).map { ids.optString(it) }.toTypedArray()
        val isSaved = QuickLogQueue.remove(HomeWidgetPlugin.getData(this), *removed)
        refresh()
        return isSaved
    }

    private fun refresh() =
        RupopiWidgetSupport.refreshProviders(this, RupopiQuickLogWidgetProvider::class.java)

    companion object {
        private const val REQUEST_CODE = 4601

        fun pendingIntent(context: Context): PendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE,
            // Kartu yang tertinggal dari sebelumnya diganti yang baru.
            Intent(context, QuickVoiceActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            },
        )
    }
}
