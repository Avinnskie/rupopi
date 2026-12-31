package com.sakuflow.sakuflow

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/** Isi satu tombol. Bentuknya ditulis `QuickLogItem.toJson` di aplikasi. */
internal data class QuickLogItem(
    val title: String,
    val amount: Long,
    val walletId: String,
    val categoryId: String,
) {
    /** Dititipkan di tombolnya, jadi yang tercatat pasti yang sedang terlihat. */
    fun toBundle() = Bundle().apply {
        putString("t", title)
        putLong("a", amount)
        putString("w", walletId)
        putString("c", categoryId)
    }

    companion object {
        fun from(extras: Bundle?): QuickLogItem? {
            if (extras == null) return null
            val item = QuickLogItem(
                title = extras.getString("t") ?: return null,
                amount = extras.getLong("a"),
                walletId = extras.getString("w") ?: return null,
                categoryId = extras.getString("c") ?: return null,
            )
            return item.takeIf { it.amount > 0 }
        }

        fun from(json: JSONObject) = QuickLogItem(
            title = json.optString("t"),
            amount = json.optLong("a"),
            walletId = json.optString("w"),
            categoryId = json.optString("c"),
        )

        fun listIn(state: JSONObject): List<QuickLogItem> =
            state.optJSONArray("items").objects().map { from(it) }.filter { it.amount > 0 }
    }
}

/**
 * Satu yang dicatat dari widget. Bentuknya sama dengan `QuickLogEntry.toJson`
 * di aplikasi.
 */
internal data class QuickLogEntry(
    val id: String,
    val item: QuickLogItem,
    /** Waktu transaksinya. Lewat suara bisa berarti kemarin. */
    val at: Long,
    /** Waktu dicatatnya. */
    val made: Long = at,
    val kind: String = EXPENSE,
    /** Tujuan top up, hemat, dan ucapan aslinya. Hanya dititipkan ke aplikasi. */
    val rest: Map<String, Any> = emptyMap(),
) {
    fun toJson(): JSONObject {
        val json = JSONObject()
            .put("id", id)
            .put("t", item.title)
            .put("a", item.amount)
            .put("w", item.walletId)
            .put("c", item.categoryId)
            .put("at", at)
            .put("made", made)
        if (kind != EXPENSE) json.put("k", kind)
        for ((key, value) in rest) json.put(key, value)
        return json
    }

    companion object {
        const val EXPENSE = "expense"
        const val INCOME = "income"
        private val REST_KEYS = listOf("to", "h", "n")

        fun from(json: JSONObject): QuickLogEntry {
            val at = json.optLong("at")
            return QuickLogEntry(
                id = json.optString("id"),
                item = QuickLogItem.from(json),
                at = at,
                made = json.optLong("made", at),
                kind = json.optString("k", EXPENSE),
                rest = REST_KEYS.filter { json.has(it) }.associateWith { json.get(it) },
            )
        }

        /** Isi yang rusak atau tanpa nominal dilewati. */
        fun listIn(raw: String?): List<QuickLogEntry> {
            val array = try {
                JSONArray(raw ?: "[]")
            } catch (_: JSONException) {
                JSONArray()
            }
            return array.objects()
                .map { from(it) }
                .filter { it.id.isNotEmpty() && it.item.amount > 0 }
        }
    }
}

private fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

/**
 * Antrean yang menunggu dipindahkan ke catatan.
 *
 * Antreannya hanya ditulis di sini, dan daftar yang sudah diambil hanya ditulis
 * aplikasi. Keduanya jadi tidak pernah saling menimpa. Semuanya berjalan di
 * utas utama, jadi dua sentuhan juga tidak berebut.
 */
internal object QuickLogQueue {
    private const val KEY_STATE = "rupopi_quick_state"
    private const val KEY_QUEUE = "rupopi_quick_queue"

    /** Dua sentuhan secepat ini pada tombol yang sama dianggap satu. */
    private const val DOUBLE_TAP_MS = 1000L

    fun state(prefs: SharedPreferences): JSONObject = try {
        JSONObject(prefs.getString(KEY_STATE, null) ?: "{}")
    } catch (_: JSONException) {
        JSONObject()
    }

    fun pending(prefs: SharedPreferences): List<QuickLogEntry> {
        val done = state(prefs).optJSONArray("done") ?: JSONArray()
        val doneIds = (0 until done.length()).map { done.optString(it) }.toSet()
        return QuickLogEntry.listIn(prefs.getString(KEY_QUEUE, null)).filter { it.id !in doneIds }
    }

    /** False kalau dianggap sentuhan ganda. */
    fun add(prefs: SharedPreferences, item: QuickLogItem): Boolean {
        val pending = pending(prefs)
        val now = System.currentTimeMillis()
        val last = pending.lastOrNull()
        if (last != null && last.item == item && now - last.made in 0 until DOUBLE_TAP_MS) return false
        return save(prefs, pending + QuickLogEntry(UUID.randomUUID().toString(), item, now))
    }

    fun addAll(prefs: SharedPreferences, entries: List<QuickLogEntry>): Boolean {
        val pending = pending(prefs)
        val known = pending.map { it.id }.toSet()
        return save(prefs, pending + entries.filter { it.id !in known })
    }

    fun remove(prefs: SharedPreferences, vararg ids: String) =
        save(prefs, pending(prefs).filter { it.id !in ids })

    private fun save(prefs: SharedPreferences, entries: List<QuickLogEntry>): Boolean {
        val array = JSONArray()
        for (entry in entries) array.put(entry.toJson())
        // Ditunggu sampai tersimpan, karena prosesnya bisa langsung dihentikan.
        return prefs.edit().putString(KEY_QUEUE, array.toString()).commit()
    }
}

/** Total dari aplikasi ditambah antrean yang belum sampai ke sana. */
internal data class QuickLogTotals(val today: Long, val month: Long, val income: Long) {
    companion object {
        fun of(state: JSONObject, pending: List<QuickLogEntry>, now: Long): QuickLogTotals {
            val today = dayOf(now)
            val month = today.take(7)
            val counted = state.optString("day")
            val isSameMonth = counted.take(7) == month
            fun sum(kind: String, day: String) = pending
                .filter { it.kind == kind && dayOf(it.at).startsWith(day) }
                .sumOf { it.item.amount }
            return QuickLogTotals(
                today = (if (counted == today) state.optLong("today") else 0L) +
                    sum(QuickLogEntry.EXPENSE, today),
                month = (if (isSameMonth) state.optLong("month") else 0L) +
                    sum(QuickLogEntry.EXPENSE, month),
                income = (if (isSameMonth) state.optLong("income") else 0L) +
                    sum(QuickLogEntry.INCOME, month),
            )
        }

        private fun dayOf(at: Long): String =
            SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(at))
    }
}

/**
 * Ajakan mencatat yang sudah dijadwalkan aplikasi. Yang tidak perlu lagi
 * dibatalkan di sini, karena aplikasinya belum tahu ada catatan dari widget.
 */
internal object RupopiReminders {
    /** Ditulis `FlutterLocalNotificationService` di aplikasi. */
    private const val KEY = "rupopi_log_reminders"
    private const val RECEIVER = "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"

    fun skipAfter(context: Context, loggedAt: Long) {
        val raw = HomeWidgetPlugin.getData(context).getString(KEY, null) ?: return
        val reminders = try {
            JSONArray(raw).objects()
        } catch (_: JSONException) {
            return
        }
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (reminder in reminders) {
            if (loggedAt !in reminder.optLong("since") until reminder.optLong("at")) continue
            // Sama dengan yang dibuat plugin notifikasinya, jadi alarmnya cocok.
            val alarm = PendingIntent.getBroadcast(
                context,
                reminder.optInt("id"),
                Intent().setClassName(context, RECEIVER),
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
                } else {
                    PendingIntent.FLAG_NO_CREATE
                },
            ) ?: continue
            alarms.cancel(alarm)
            alarm.cancel()
        }
    }
}
