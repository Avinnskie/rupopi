package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Locale

/**
 * Catat Cepat Minimalis: satu angka pengeluaran hari ini, grafik tren 7 hari
 * yang bergerak langsung mengikuti catatan, tombol Voice menyala untuk
 * mencatat lewat suara tanpa membuka aplikasi, dan 3 pintasan tersering.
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
        RupopiWidgetSupport.refreshAll(context)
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
        val isDark = RupopiWidgetSupport.isDarkTheme(prefs)

        val now = System.currentTimeMillis()
        val state = QuickLogQueue.state(prefs)
        val pending = QuickLogQueue.pending(prefs)
        val totals = QuickLogTotals.of(state, pending, now)
        val items = QuickLogItem.listIn(state)
        val latest = pending.lastOrNull()?.takeIf { now - it.made in 0..MESSAGE_MS }

        val textColor = if (isDark) RupopiWidgetSupport.COLOR_INK_DARK else RupopiWidgetSupport.COLOR_INK_LIGHT
        val mutedColor = if (isDark) RupopiWidgetSupport.COLOR_MUTED_DARK else RupopiWidgetSupport.COLOR_MUTED_LIGHT
        val accentTextColor = if (isDark) RupopiWidgetSupport.COLOR_ACCENT else RupopiWidgetSupport.COLOR_ACCENT_LIGHT_TEXT
        val cardBg = if (isDark) R.drawable.widget_minimal_card_dark else R.drawable.widget_minimal_card_light
        val pillBg = if (isDark) R.drawable.widget_minimal_pill_dark else R.drawable.widget_minimal_pill_light

        val detail = when {
            latest != null && isHidden -> "${latest.item.title} tercatat"
            latest != null -> "${latest.item.title} ${rupiah(latest.item.amount)} tercatat"
            isHidden -> "Nominal disembunyikan"
            else -> "Bulan ini keluar ${compactRupiah(totals.month)} · masuk ${compactRupiah(totals.income)}"
        }

        val chartBitmap = RupopiWidgetChartRenderer.drawExpenseSparkline(
            context = context,
            values = RupopiWidgetSupport.liveDailyExpenses7d(prefs, now),
            labels = RupopiWidgetSupport.dailyLabels7d(prefs),
            isDark = isDark,
            isHidden = isHidden,
            accentColor = RupopiWidgetSupport.COLOR_ACCENT,
            widthDp = 290,
            heightDp = 50,
        )

        val rupiBgRes = when {
            isHidden -> R.drawable.rupi_bg_shy
            latest != null || totals.today > 0L -> R.drawable.rupi_bg_fire
            else -> R.drawable.rupi_bg_fresh
        }

        return RemoteViews(context.packageName, R.layout.widget_rupopi_quick_log).apply {
            setInt(R.id.widget_quick_root, "setBackgroundResource", cardBg)
            setImageViewResource(R.id.widget_quick_rupi, rupiBgRes)
            setInt(
                R.id.widget_quick_rupi,
                "setImageAlpha",
                if (isDark) RupopiWidgetSupport.RUPI_BG_IMAGE_ALPHA_DARK else RupopiWidgetSupport.RUPI_BG_IMAGE_ALPHA_LIGHT,
            )
            setTextColor(R.id.widget_quick_title, mutedColor)
            setTextColor(R.id.widget_quick_voice_label, mutedColor)
            setTextViewText(R.id.widget_quick_today, if (isHidden) "Rp ------" else rupiah(totals.today))
            setTextColor(R.id.widget_quick_today, textColor)
            setTextViewText(R.id.widget_quick_detail, detail)
            setTextColor(R.id.widget_quick_detail, if (latest != null) accentTextColor else mutedColor)
            setImageViewBitmap(R.id.widget_quick_chart, chartBitmap)

            setImageViewResource(
                R.id.widget_quick_privacy,
                when {
                    isHidden && isDark -> R.drawable.widget_ic_eye_off_white
                    isHidden -> R.drawable.widget_ic_eye_off_ink
                    isDark -> R.drawable.widget_ic_eye_open_white
                    else -> R.drawable.widget_ic_eye_open_ink
                },
            )
            setImageViewResource(
                R.id.widget_quick_theme,
                if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark,
            )
            setOnClickPendingIntent(
                R.id.widget_quick_privacy,
                toggle(context, RupopiWidgetSupport.ACTION_TOGGLE_PRIVACY, 4201),
            )
            setOnClickPendingIntent(
                R.id.widget_quick_theme,
                toggle(context, RupopiWidgetSupport.ACTION_TOGGLE_THEME, 4202),
            )

            // Akses langsung Voice dari widget untuk mencatat pengeluaran
            setOnClickPendingIntent(
                R.id.widget_quick_voice,
                QuickVoiceActivity.pendingIntent(context),
            )

            setInt(R.id.widget_quick_other, "setBackgroundResource", pillBg)
            setImageViewResource(
                R.id.widget_quick_other_icon,
                if (isDark) R.drawable.widget_ic_plus_white else R.drawable.widget_ic_plus_ink,
            )
            setContentDescription(R.id.widget_quick_other, "Catat nominal lain")
            setOnClickPendingIntent(R.id.widget_quick_other, openPage(context, "catat"))
            setOnClickPendingIntent(R.id.widget_quick_root, openPage(context, "home"))

            setViewVisibility(R.id.widget_quick_undo, if (latest != null) View.VISIBLE else View.GONE)
            if (latest != null) {
                setInt(
                    R.id.widget_quick_undo,
                    "setBackgroundResource",
                    if (isDark) R.drawable.widget_minimal_chip_accent_dark else R.drawable.widget_minimal_chip_accent_light,
                )
                setTextColor(R.id.widget_quick_undo, accentTextColor)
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
            for (i in BUTTONS.indices) {
                val ids = BUTTONS[i]
                val item = items.getOrNull(i)
                setViewVisibility(ids.box, if (item != null) View.VISIBLE else View.GONE)
                if (item == null) continue
                setInt(ids.box, "setBackgroundResource", pillBg)
                setTextViewText(ids.title, item.title)
                setTextColor(ids.title, textColor)
                setTextViewText(ids.amount, if (isHidden) "---" else shortAmount(item.amount))
                setTextColor(ids.amount, mutedColor)
                setContentDescription(ids.box, "Catat ${item.title} ${rupiah(item.amount)}")
                setOnClickPendingIntent(
                    ids.box,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiQuickLogWidgetProvider::class.java,
                        action = ACTION_LOG,
                        requestCode = 4510 + i,
                        payload = item.toBundle(),
                    ),
                )
            }
        }
    }

    private fun toggle(context: Context, action: String, code: Int) =
        RupopiWidgetSupport.broadcastPendingIntent(
            context = context,
            receiverClass = RupopiQuickSummaryWidgetProvider::class.java,
            action = action,
            requestCode = code,
        )

    private fun openPage(context: Context, page: String) =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("rupopi://widget/$page?homeWidget"),
        )

    private data class ButtonIds(val box: Int, val title: Int, val amount: Int)

    companion object {
        const val ACTION_LOG = "com.sakuflow.sakuflow.WIDGET_ACTION_QUICK_LOG"
        const val ACTION_UNDO = "com.sakuflow.sakuflow.WIDGET_ACTION_QUICK_LOG_UNDO"
        private const val EXTRA_ID = "id"
        private const val MESSAGE_MS = 10 * 60 * 1000L

        private val BUTTONS = listOf(
            ButtonIds(R.id.widget_quick_item_0, R.id.widget_quick_item_0_title, R.id.widget_quick_item_0_amount),
            ButtonIds(R.id.widget_quick_item_1, R.id.widget_quick_item_1_title, R.id.widget_quick_item_1_amount),
            ButtonIds(R.id.widget_quick_item_2, R.id.widget_quick_item_2_title, R.id.widget_quick_item_2_amount),
        )

        private fun rupiah(amount: Long): String {
            val digits = amount.toString()
            val grouped = digits.reversed().chunked(3).joinToString(".").reversed()
            return "Rp $grouped"
        }

        private fun compactRupiah(amount: Long): String = when {
            amount >= 1_000_000_000L -> "Rp ${decimal(amount / 1_000_000_000.0)}M"
            amount >= 1_000_000L -> "Rp ${decimal(amount / 1_000_000.0)}jt"
            amount >= 1_000L -> "Rp ${amount / 1_000L}rb"
            else -> rupiah(amount)
        }

        private fun shortAmount(amount: Long): String = when {
            amount >= 1_000_000L -> "${decimal(amount / 1_000_000.0)}jt"
            amount >= 1_000L -> "${amount / 1_000L}rb"
            else -> "$amount"
        }

        private fun decimal(value: Double): String =
            String.format(Locale.US, "%.1f", value).removeSuffix(".0")
    }
}
