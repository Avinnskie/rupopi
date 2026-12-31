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
import java.util.Locale

/**
 * Catat Cepat: pengeluaran yang paling sering dicatat jadi tombol, dan sekali
 * sentuh langsung tercatat tanpa membuka aplikasi. Yang lain cukup diucapkan,
 * lihat [QuickVoiceActivity].
 *
 * Yang dicatat masuk [QuickLogQueue] di HP. Aplikasi memindahkannya ke catatan
 * saat dibuka, lihat `HomeWidgetSyncService.takeQuickLogs`.
 */
class RupopiQuickLogWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = HomeWidgetPlugin.getData(context)
        when (intent.action) {
            ACTION_LOG -> {
                val item = QuickLogItem.from(intent.extras) ?: return
                if (QuickLogQueue.add(prefs, item)) {
                    RupopiReminders.skipAfter(context, System.currentTimeMillis())
                }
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
        val latest = pending.lastOrNull()?.takeIf { now - it.made in 0..MESSAGE_MS }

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
            setOnClickPendingIntent(R.id.widget_quick_voice, QuickVoiceActivity.pendingIntent(context))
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
