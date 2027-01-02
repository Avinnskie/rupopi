package com.sakuflow.sakuflow

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

/**
 * Listener notifikasi opt-in 100% on-device untuk fitur Auto-Catat Notifikasi
 * (Rupopi Pro).
 *
 * Keamanan & Privasi:
 * - Tidak aktif sampai pengguna menyalakan fitur di dalam Rupopi DAN memberi
 *   izin Notification Access di Pengaturan Android.
 * - Hanya membaca paket allowlist bank/e-wallet Indonesia.
 * - Langsung membuang notifikasi yang memuat OTP, PIN, password, atau promo
 *   sebelum menyimpannya ke antrean lokal SharedPreferences.
 * - Tidak pernah mengirim teks notifikasi mentah ke server.
 */
class RupopiNotificationCaptureService : NotificationListenerService() {
    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val prefs = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return

        val pkg = sbn.packageName ?: return
        val allowed = prefs.getStringSet(KEY_ALLOWLIST, DEFAULT_PACKAGES) ?: DEFAULT_PACKAGES
        if (!allowed.contains(pkg)) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val body = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString()?.trim().orEmpty()
        val combined = "$title $body".trim()
        if (combined.isEmpty()) return

        // Filter keras anti-OTP / anti-PIN / anti-promo langsung di native
        if (SENSITIVE_OR_PROMO.containsMatchIn(combined)) return
        if (!AMOUNT_CUE.containsMatchIn(combined)) return

        val item = JSONObject().apply {
            put("id", "nc_${sbn.postTime}_${pkg.hashCode()}")
            put("packageName", pkg)
            put("notifTitle", title.take(120))
            put("notifBody", body.take(280))
            put("timestamp", sbn.postTime)
        }

        synchronized(LOCK) {
            val current = readQueue(prefs)
            val dup = (0 until current.length()).any { i ->
                val obj = current.optJSONObject(i)
                obj?.optString("packageName") == pkg &&
                    obj.optString("notifBody") == body.take(280) &&
                    kotlin.math.abs(obj.optLong("timestamp", 0L) - sbn.postTime) < 5_000L
            }
            if (dup) return

            val next = JSONArray()
            next.put(item)
            val limit = minOf(current.length(), MAX_QUEUE_SIZE - 1)
            for (i in 0 until limit) {
                next.put(current.getJSONObject(i))
            }
            prefs.edit().putString(KEY_QUEUE, next.toString()).apply()
        }
    }

    companion object {
        private val LOCK = Any()
        private const val PREFS_NAME = "rupopi_notif_capture_prefs"
        private const val KEY_ENABLED = "enabled"
        private const val KEY_ALLOWLIST = "allowlist"
        private const val KEY_QUEUE = "pending_queue"
        private const val MAX_QUEUE_SIZE = 30

        private val DEFAULT_PACKAGES = setOf(
            "com.bca",
            "com.bca.mybca.omni.android",
            "id.bmri.livin",
            "id.co.bri.brimo",
            "id.bni.wondr",
            "id.co.bankbkemobile.digitalbank",
            "com.jago.digitalBanking",
            "com.gojek.gopay",
            "com.gojek.app",
            "ovo.id",
            "id.dana",
            "com.shopee.id",
        )

        private val SENSITIVE_OR_PROMO = Regex(
            """\b(otp|kode\s*verifikasi|verification\s*code|kode\s*rahasia|pin\b|password|kata\s*sandi|jangan\s*berikan|promo|cashback\s*hingga|voucher\s*menanti)\b""",
            RegexOption.IGNORE_CASE,
        )

        private val AMOUNT_CUE = Regex("""(?:Rp\.?|IDR)\s*[0-9]""", RegexOption.IGNORE_CASE)

        fun isPermissionGranted(context: Context): Boolean {
            val enabled = Settings.Secure.getString(
                context.contentResolver,
                "enabled_notification_listeners",
            ) ?: return false
            val target = ComponentName(context, RupopiNotificationCaptureService::class.java)
            return enabled.contains(target.flattenToString()) ||
                enabled.contains(target.flattenToShortString())
        }

        fun openAccessSettings(context: Context): Boolean {
            return try {
                val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                true
            } catch (_: Exception) {
                false
            }
        }

        fun isEnabled(context: Context): Boolean =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(KEY_ENABLED, false)

        fun setEnabled(context: Context, enabled: Boolean) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_ENABLED, enabled)
                .apply()
        }

        fun setAllowlist(context: Context, packages: List<String>) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putStringSet(KEY_ALLOWLIST, packages.toSet())
                .apply()
        }

        fun getAllowlist(context: Context): List<String> {
            val saved = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getStringSet(KEY_ALLOWLIST, DEFAULT_PACKAGES)
            return (saved ?: DEFAULT_PACKAGES).toList()
        }

        fun readQueueJson(context: Context): String {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getString(KEY_QUEUE, "[]") ?: "[]"
        }

        fun removeQueueItem(context: Context, id: String) {
            synchronized(LOCK) {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val current = readQueue(prefs)
                val next = JSONArray()
                for (i in 0 until current.length()) {
                    val obj = current.optJSONObject(i) ?: continue
                    if (obj.optString("id") != id) next.put(obj)
                }
                prefs.edit().putString(KEY_QUEUE, next.toString()).apply()
            }
        }

        fun clearQueue(context: Context) {
            synchronized(LOCK) {
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
                    .putString(KEY_QUEUE, "[]")
                    .apply()
            }
        }

        private fun readQueue(prefs: android.content.SharedPreferences): JSONArray {
            val raw = prefs.getString(KEY_QUEUE, "[]") ?: "[]"
            return try {
                JSONArray(raw)
            } catch (_: Exception) {
                JSONArray()
            }
        }
    }
}
