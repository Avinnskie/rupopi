package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * Catat Cepat: pengeluaran yang paling sering dicatat jadi tombol, dan sekali
 * sentuh langsung tercatat tanpa membuka aplikasi.
 *
 * Yang disentuh masuk antrean di HP. Aplikasi memindahkannya ke catatan saat
 * dibuka, lihat `HomeWidgetSyncService.takeQuickLogs`.
 */
class RupopiQuickLogWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = HomeWidgetPlugin.getData(context)
        when (intent.action) {
            ACTION_LOG -> {
                val item = QuickLogItem.from(intent.extras) ?: return
                QuickLogQueue.add(prefs, item)
            }
            ACTION_UNDO -> {
                val id = intent.getStringExtra(EXTRA_ID) ?: return
                QuickLogQueue.remove(prefs, id)
            }
            else -> {
                super.onReceive(context, intent)
                return
            }
        }
        RupopiWidgetSupport.refreshProviders(context, RupopiQuickLogWidgetProvider::class.java)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val views = buildViews(context, widgetData)
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    private fun buildViews(context: Context, prefs: SharedPreferences): RemoteViews {
        val isHidden = prefs.getBoolean("rupopi_hide_balance", false) ||
            prefs.getBoolean(RupopiWidgetSupport.KEY_LOCAL_HIDE_BALANCE, false)
        val isDark = prefs.getBoolean(RupopiWidgetSupport.KEY_DARK_THEME, false)

        val now = System.currentTimeMillis()
        val state = QuickLogQueue.state(prefs)
        val pending = QuickLogQueue.pending(prefs)
        val totals = QuickLogTotals.of(state, pending, now)
        val items = QuickLogItem.listIn(state)
        // Pesan "tercatat" cukup sebentar, lalu kembali ke total bulan ini.
        val latest = pending.lastOrNull()?.takeIf { now - it.at in 0..MESSAGE_MS }

        val ink = Color.parseColor("#29222E")
        val textColor = if (isDark) Color.WHITE else ink
        val mutedColor = Color.parseColor(if (isDark) "#B9ADBF" else "#716878")
        val accentText = if (isDark) Color.parseColor("#FFC546") else ink
        val circleBg = if (isDark) R.drawable.widget_circle_dark else R.drawable.widget_circle_light
        val pillBg = if (isDark) R.drawable.widget_pill_dark_subtle else R.drawable.widget_pill_lime_soft
        val tileBg = if (isDark) R.drawable.widget_action_tile_soft_dark else R.drawable.widget_action_tile_soft_light

        val detail = when {
            latest != null && isHidden -> "${latest.item.title} tercatat"
            latest != null -> "${latest.item.title} ${rupiah(latest.item.amount)} tercatat"
            isHidden -> "Nominal disembunyikan"
            else -> "Bulan ini masuk ${compactRupiah(totals.income)}, keluar ${compactRupiah(totals.month)}"
        }

        return RemoteViews(context.packageName, R.layout.widget_rupopi_quick_log).apply {
            setInt(
                R.id.widget_quick_root,
                "setBackgroundResource",
                if (isDark) R.drawable.widget_card_summary_dark else R.drawable.widget_card_summary_light,
            )
            setTextColor(R.id.widget_quick_title, mutedColor)
            setTextViewText(R.id.widget_quick_today, if (isHidden) "Rp ------" else rupiah(totals.today))
            setTextColor(R.id.widget_quick_today, textColor)
            setTextViewText(R.id.widget_quick_detail, detail)
            setTextColor(R.id.widget_quick_detail, mutedColor)

            setInt(R.id.widget_quick_privacy, "setBackgroundResource", circleBg)
            setImageViewResource(
                R.id.widget_quick_privacy,
                when {
                    isHidden && isDark -> R.drawable.widget_ic_eye_off_white
                    isHidden -> R.drawable.widget_ic_eye_off_ink
                    isDark -> R.drawable.widget_ic_eye_open_white
                    else -> R.drawable.widget_ic_eye_open_ink
                },
            )
            setInt(R.id.widget_quick_theme, "setBackgroundResource", circleBg)
            setImageViewResource(
                R.id.widget_quick_theme,
                if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark,
            )
            // Pilihannya sama dengan widget saldo, jadi memakai penerima yang sama.
            setOnClickPendingIntent(
                R.id.widget_quick_privacy,
                toggle(context, RupopiWidgetSupport.ACTION_TOGGLE_PRIVACY, 4201),
            )
            setOnClickPendingIntent(
                R.id.widget_quick_theme,
                toggle(context, RupopiWidgetSupport.ACTION_TOGGLE_THEME, 4202),
            )

            setInt(R.id.widget_quick_other, "setBackgroundResource", pillBg)
            setTextColor(R.id.widget_quick_other, accentText)
            setOnClickPendingIntent(R.id.widget_quick_other, openPage(context, "catat"))
            setOnClickPendingIntent(R.id.widget_quick_root, openPage(context, "home"))

            setViewVisibility(R.id.widget_quick_undo, if (latest != null) View.VISIBLE else View.GONE)
            if (latest != null) {
                setInt(R.id.widget_quick_undo, "setBackgroundResource", pillBg)
                setTextColor(R.id.widget_quick_undo, accentText)
                setOnClickPendingIntent(
                    R.id.widget_quick_undo,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiQuickLogWidgetProvider::class.java,
                        action = ACTION_UNDO,
                        requestCode = 4500,
                        payload = Bundle().apply { putString(EXTRA_ID, latest.id) },
                    ),
                )
            }

            setViewVisibility(R.id.widget_quick_hint, if (items.isEmpty()) View.VISIBLE else View.GONE)
            setTextColor(R.id.widget_quick_hint, mutedColor)
            for ((index, tile) in TILES.withIndex()) {
                val item = items.getOrNull(index)
                setViewVisibility(tile.root, if (item != null) View.VISIBLE else View.GONE)
                if (item == null) continue
                setInt(tile.root, "setBackgroundResource", tileBg)
                setTextViewText(tile.title, item.title)
                setTextColor(tile.title, textColor)
                setTextViewText(tile.amount, rupiah(item.amount))
                setTextColor(tile.amount, mutedColor)
                setViewVisibility(tile.amount, if (isHidden) View.GONE else View.VISIBLE)
                setContentDescription(
                    tile.root,
                    if (isHidden) "Catat ${item.title}" else "Catat ${item.title} ${rupiah(item.amount)}",
                )
                setOnClickPendingIntent(
                    tile.root,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiQuickLogWidgetProvider::class.java,
                        action = ACTION_LOG,
                        requestCode = 4501 + index,
                        payload = item.toBundle(),
                    ),
                )
            }

            setInt(
                R.id.widget_quick_voice,
                "setBackgroundResource",
                if (isDark) R.drawable.widget_action_tile_lime_dark else R.drawable.widget_action_tile_lime,
            )
            setImageViewResource(
                R.id.widget_quick_voice_icon,
                if (isDark) R.drawable.widget_ic_mic_badge_dark else R.drawable.widget_ic_mic_badge_light,
            )
            setTextColor(R.id.widget_quick_voice_label, accentText)
            setOnClickPendingIntent(R.id.widget_quick_voice, openPage(context, "suara"))
        }
    }

    private fun openPage(context: Context, page: String) = HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        Uri.parse("rupopi://widget/$page?homeWidget"),
    )

    private fun toggle(context: Context, action: String, requestCode: Int) =
        RupopiWidgetSupport.broadcastPendingIntent(
            context = context,
            receiverClass = RupopiQuickSummaryWidgetProvider::class.java,
            action = action,
            requestCode = requestCode,
        )

    private class Tile(val root: Int, val title: Int, val amount: Int)

    private companion object {
        const val ACTION_LOG = "com.sakuflow.sakuflow.WIDGET_ACTION_QUICK_LOG"
        const val ACTION_UNDO = "com.sakuflow.sakuflow.WIDGET_ACTION_QUICK_LOG_UNDO"
        const val EXTRA_ID = "id"
        const val MESSAGE_MS = 10 * 60 * 1000L

        val TILES = listOf(
            Tile(R.id.widget_quick_item_0, R.id.widget_quick_item_0_title, R.id.widget_quick_item_0_amount),
            Tile(R.id.widget_quick_item_1, R.id.widget_quick_item_1_title, R.id.widget_quick_item_1_amount),
            Tile(R.id.widget_quick_item_2, R.id.widget_quick_item_2_title, R.id.widget_quick_item_2_amount),
        )

        fun rupiah(amount: Long): String =
            "Rp " + String.format(Locale.US, "%,d", amount).replace(',', '.')

        /** Sama dengan `SakuFormatters.compactRupiah`. */
        fun compactRupiah(amount: Long): String = when {
            amount >= 1_000_000_000L -> "Rp " + String.format(Locale.US, "%.1fM", amount / 1e9)
            amount >= 1_000_000L -> "Rp " + String.format(Locale.US, "%.1fjt", amount / 1e6)
            amount >= 1_000L -> "Rp " + String.format(Locale.US, "%.0frb", amount / 1e3)
            else -> "Rp $amount"
        }
    }
}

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

        fun listIn(state: JSONObject): List<QuickLogItem> {
            val array = state.optJSONArray("items") ?: return emptyList()
            return (0 until array.length())
                .mapNotNull { array.optJSONObject(it) }
                .map { from(it) }
                .filter { it.amount > 0 }
        }
    }
}

internal data class QuickLogEntry(val id: String, val item: QuickLogItem, val at: Long)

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
        val queue = try {
            JSONArray(prefs.getString(KEY_QUEUE, null) ?: "[]")
        } catch (_: JSONException) {
            JSONArray()
        }
        return (0 until queue.length())
            .mapNotNull { queue.optJSONObject(it) }
            .map { QuickLogEntry(it.optString("id"), QuickLogItem.from(it), it.optLong("at")) }
            .filter { it.id.isNotEmpty() && it.id !in doneIds }
    }

    fun add(prefs: SharedPreferences, item: QuickLogItem) {
        val pending = pending(prefs)
        val now = System.currentTimeMillis()
        val last = pending.lastOrNull()
        if (last != null && last.item == item && now - last.at in 0 until DOUBLE_TAP_MS) return
        save(prefs, pending + QuickLogEntry(UUID.randomUUID().toString(), item, now))
    }

    fun remove(prefs: SharedPreferences, id: String) =
        save(prefs, pending(prefs).filter { it.id != id })

    private fun save(prefs: SharedPreferences, entries: List<QuickLogEntry>) {
        val array = JSONArray()
        for (entry in entries) {
            array.put(
                JSONObject()
                    .put("id", entry.id)
                    .put("t", entry.item.title)
                    .put("a", entry.item.amount)
                    .put("w", entry.item.walletId)
                    .put("c", entry.item.categoryId)
                    .put("at", entry.at),
            )
        }
        // Ditunggu sampai tersimpan, karena prosesnya bisa langsung dihentikan.
        prefs.edit().putString(KEY_QUEUE, array.toString()).commit()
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
            return QuickLogTotals(
                today = (if (counted == today) state.optLong("today") else 0L) +
                    pending.filter { dayOf(it.at) == today }.sumOf { it.item.amount },
                month = (if (isSameMonth) state.optLong("month") else 0L) +
                    pending.filter { dayOf(it.at).take(7) == month }.sumOf { it.item.amount },
                income = if (isSameMonth) state.optLong("income") else 0L,
            )
        }

        private fun dayOf(at: Long): String =
            SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(at))
    }
}
