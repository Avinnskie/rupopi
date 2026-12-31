package com.sakuflow.sakuflow

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

internal object RupopiWidgetSupport {
    const val ACTION_POKE_RUPI = "com.sakuflow.sakuflow.WIDGET_ACTION_POKE_RUPI"
    const val ACTION_TOGGLE_PRIVACY = "com.sakuflow.sakuflow.WIDGET_ACTION_TOGGLE_PRIVACY"
    const val ACTION_TOGGLE_THEME = "com.sakuflow.sakuflow.WIDGET_ACTION_TOGGLE_THEME"
    const val ACTION_NEXT_GOAL = "com.sakuflow.sakuflow.WIDGET_ACTION_NEXT_GOAL"

    const val KEY_POKE_STEP = "rupopi_widget_poke_step"
    const val KEY_LOCAL_HIDE_BALANCE = "rupopi_widget_local_hide_balance"
    const val KEY_DARK_THEME = "rupopi_widget_dark_theme"
    const val KEY_GOAL_INDEX = "rupopi_widget_goal_index"

    const val KEY_DAILY_EXPENSES_7D = "rupopi_daily_expenses_7d"
    const val KEY_DAILY_LABELS_7D = "rupopi_daily_labels_7d"

    val COLOR_INK_DARK: Int = Color.parseColor("#F6F1F8")
    val COLOR_INK_LIGHT: Int = Color.parseColor("#1D1922")
    val COLOR_MUTED_DARK: Int = Color.parseColor("#8E8899")
    val COLOR_MUTED_LIGHT: Int = Color.parseColor("#756E7F")
    val COLOR_ACCENT: Int = Color.parseColor("#FFC546")
    val COLOR_ACCENT_LIGHT_TEXT: Int = Color.parseColor("#A36A00")
    val COLOR_DANGER_DARK: Int = Color.parseColor("#FF837A")
    val COLOR_DANGER_LIGHT: Int = Color.parseColor("#C62828")

    fun isDarkTheme(prefs: SharedPreferences): Boolean =
        prefs.getBoolean(KEY_DARK_THEME, true)

    fun toggleThemeAndRefreshAll(context: Context) {
        val prefs = HomeWidgetPlugin.getData(context)
        prefs.edit().putBoolean(KEY_DARK_THEME, !isDarkTheme(prefs)).apply()
        refreshAll(context)
    }

    fun togglePrivacyAndRefreshAll(context: Context) {
        val prefs = HomeWidgetPlugin.getData(context)
        val current = prefs.getBoolean(KEY_LOCAL_HIDE_BALANCE, false)
        prefs.edit().putBoolean(KEY_LOCAL_HIDE_BALANCE, !current).apply()
        refreshAll(context)
    }

    fun refreshAll(context: Context) {
        refreshProviders(
            context,
            RupopiQuickLogWidgetProvider::class.java,
            RupopiQuickSummaryWidgetProvider::class.java,
            RupopiGoalsBillsWidgetProvider::class.java,
            RupopiStreakWidgetProvider::class.java,
            RupopiStreakWideWidgetProvider::class.java,
        )
    }

    /**
     * Mengambil deret pengeluaran 7 hari terakhir dari Flutter, ditambah
     * pengeluaran yang baru saja dicatat dari widget hari ini agar grafik
     * langsung naik tanpa menunggu aplikasi dibuka.
     */
    fun liveDailyExpenses7d(prefs: SharedPreferences, nowMs: Long): List<Long> {
        val base = RupopiWidgetChartRenderer.parseLongSeries(
            prefs.getString(KEY_DAILY_EXPENSES_7D, null),
            fallbackSize = 7,
        ).toMutableList()
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(nowMs))
        val pendingToday = QuickLogQueue.pending(prefs)
            .filter {
                it.kind == QuickLogEntry.EXPENSE &&
                    SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(it.at)) == today
            }
            .sumOf { it.item.amount }
        if (base.isNotEmpty() && pendingToday > 0L) {
            base[base.lastIndex] = base.last() + pendingToday
        }
        return base
    }

    fun dailyLabels7d(prefs: SharedPreferences): List<String> =
        RupopiWidgetChartRenderer.parseLabels(
            prefs.getString(KEY_DAILY_LABELS_7D, null),
            expected = 7,
        )

    fun broadcastPendingIntent(
        context: Context,
        receiverClass: Class<*>,
        action: String,
        requestCode: Int,
        payload: Bundle? = null,
    ): PendingIntent {
        val intent = Intent(context, receiverClass).apply {
            this.action = action
            if (payload != null) putExtras(payload)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    fun refreshProviders(context: Context, vararg providerClasses: Class<*>) {
        val manager = AppWidgetManager.getInstance(context)
        val widgetData = HomeWidgetPlugin.getData(context)
        for (clazz in providerClasses) {
            val ids = manager.getAppWidgetIds(ComponentName(context, clazz))
            if (ids.isEmpty()) continue
            when (clazz) {
                RupopiStreakWidgetProvider::class.java -> {
                    RupopiStreakWidgetProvider().onUpdate(context, manager, ids, widgetData)
                }
                RupopiStreakWideWidgetProvider::class.java -> {
                    RupopiStreakWideWidgetProvider().onUpdate(context, manager, ids, widgetData)
                }
                RupopiQuickSummaryWidgetProvider::class.java -> {
                    RupopiQuickSummaryWidgetProvider().onUpdate(context, manager, ids, widgetData)
                }
                RupopiGoalsBillsWidgetProvider::class.java -> {
                    RupopiGoalsBillsWidgetProvider().onUpdate(context, manager, ids, widgetData)
                }
                RupopiQuickLogWidgetProvider::class.java -> {
                    RupopiQuickLogWidgetProvider().onUpdate(context, manager, ids, widgetData)
                }
            }
        }
    }

    enum class StreakWidthTier {
        COMPACT,
        MEDIUM,
        WIDE,
    }

    fun resolveStreakTier(minWidthDp: Int, defaultWide: Boolean): StreakWidthTier {
        val width = if (minWidthDp > 0) minWidthDp else if (defaultWide) 320 else 160
        return when {
            width < 205 -> StreakWidthTier.COMPACT
            width < 290 -> StreakWidthTier.MEDIUM
            else -> StreakWidthTier.WIDE
        }
    }

    fun buildStreakRemoteViews(
        context: Context,
        widgetData: SharedPreferences,
        tier: StreakWidthTier,
        receiverClass: Class<*>,
    ): RemoteViews {
        val isDark = isDarkTheme(widgetData)
        val isCompact = tier == StreakWidthTier.COMPACT
        val isWide = tier == StreakWidthTier.WIDE

        val status = widgetData.getString("rupopi_streak_status", "freshStart") ?: "freshStart"
        val headline = widgetData.getString("rupopi_streak_headline", "0 Hari") ?: "0 Hari"
        val compactTagline = widgetData.getString("rupopi_streak_tagline", "Yuk mulai catat") ?: "Yuk mulai catat"
        val wideTagline = widgetData.getString("rupopi_streak_wide_tagline", compactTagline) ?: compactTagline
        val rawMask = widgetData.getString("rupopi_streak_days_mask", "00000") ?: "00000"
        val labelsCsv = widgetData.getString("rupopi_streak_day_labels", "Jm,Sb,Mg,Sn,Sl") ?: "Jm,Sb,Mg,Sn,Sl"
        val pendingToday = QuickLogQueue.pending(widgetData).isNotEmpty()
        val loggedToday = widgetData.getBoolean("rupopi_streak_logged_today", false) || pendingToday

        val mask = if (pendingToday && rawMask.length == 5 && rawMask.last() != '1') {
            rawMask.substring(0, 4) + "1"
        } else {
            rawMask
        }

        val cardBg = if (isDark) R.drawable.widget_minimal_card_dark else R.drawable.widget_minimal_card_light
        val mutedColor = if (isDark) COLOR_MUTED_DARK else COLOR_MUTED_LIGHT
        val accentColor = when {
            status == "atRisk" && !loggedToday -> if (isDark) COLOR_DANGER_DARK else COLOR_DANGER_LIGHT
            isDark -> COLOR_ACCENT
            else -> COLOR_INK_LIGHT
        }
        val stripAccent = when {
            status == "atRisk" && !loggedToday -> if (isDark) COLOR_DANGER_DARK else COLOR_DANGER_LIGHT
            else -> COLOR_ACCENT
        }

        val layoutId = when (tier) {
            StreakWidthTier.COMPACT -> R.layout.widget_rupopi_streak
            StreakWidthTier.MEDIUM -> R.layout.widget_rupopi_streak_medium
            StreakWidthTier.WIDE -> R.layout.widget_rupopi_streak_wide
        }
        val cardTargetUri = if (loggedToday) {
            Uri.parse("rupopi://widget/streak?homeWidget")
        } else {
            Uri.parse("rupopi://widget/catat?homeWidget")
        }
        val labels = labelsCsv.split(",").map { it.trim() }
        val stripBitmap = RupopiWidgetChartRenderer.drawStreakStrip(
            context = context,
            mask = mask,
            labels = labels,
            showLabels = !isCompact,
            isDark = isDark,
            accentColor = stripAccent,
            widthDp = if (isCompact) 140 else 280,
            heightDp = if (isCompact) 22 else 46,
        )

        return RemoteViews(context.packageName, layoutId).apply {
            setInt(R.id.widget_streak_root, "setBackgroundResource", cardBg)
            setTextColor(R.id.widget_streak_label, mutedColor)
            setTextViewText(R.id.widget_streak_days, headline)
            setTextColor(R.id.widget_streak_days, accentColor)
            setTextViewText(R.id.widget_streak_tagline, if (isWide) wideTagline else compactTagline)
            setTextColor(R.id.widget_streak_tagline, mutedColor)
            setImageViewBitmap(R.id.widget_streak_strip, stripBitmap)

            if (isWide) {
                setImageViewResource(
                    R.id.widget_streak_theme,
                    if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark,
                )
                setOnClickPendingIntent(
                    R.id.widget_streak_theme,
                    broadcastPendingIntent(
                        context = context,
                        receiverClass = receiverClass,
                        action = ACTION_TOGGLE_THEME,
                        requestCode = 4103,
                    ),
                )
            }

            setOnClickPendingIntent(
                R.id.widget_streak_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    cardTargetUri,
                ),
            )
            // Sentuh tombol mikrofon untuk langsung mencatat pengeluaran lewat suara.
            setOnClickPendingIntent(
                R.id.widget_streak_voice,
                QuickVoiceActivity.pendingIntent(context),
            )
        }
    }

    data class SavingsGoalSlice(
        val title: String,
        val pct: Int,
        val collected: String,
        val target: String,
        val iconKey: String = "savings",
    )

    fun goalIconDrawableRes(iconKey: String): Int = when (iconKey) {
        "shield" -> R.drawable.widget_ip_shield
        "flight" -> R.drawable.widget_ip_flight
        "laptop" -> R.drawable.widget_ip_laptop
        "home" -> R.drawable.widget_ip_home
        "car" -> R.drawable.widget_ip_car
        "education" -> R.drawable.widget_ip_education
        "ring" -> R.drawable.widget_ip_ring
        "target" -> R.drawable.widget_ip_target
        else -> R.drawable.widget_ip_savings
    }

    fun parseSavingsGoals(widgetData: SharedPreferences): List<SavingsGoalSlice> {
        val raw = widgetData.getString("rupopi_savings_goals_json", null)
        if (!raw.isNullOrBlank()) {
            try {
                val arr = JSONArray(raw)
                val list = mutableListOf<SavingsGoalSlice>()
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    list.add(
                        SavingsGoalSlice(
                            title = obj.optString("title", "Target Tabungan"),
                            pct = obj.optInt("pct", 0).coerceIn(0, 100),
                            collected = obj.optString("collected", "Rp 0"),
                            target = obj.optString("target", ""),
                            iconKey = obj.optString("icon", "savings"),
                        ),
                    )
                }
                if (list.isNotEmpty()) return list
            } catch (_: Exception) {
                // Fall back to primary goal fields below.
            }
        }
        return listOf(
            SavingsGoalSlice(
                title = widgetData.getString("rupopi_savings_title", "Belum ada target") ?: "Belum ada target",
                pct = widgetData.getInt("rupopi_savings_progress_pct", 0).coerceIn(0, 100),
                collected = widgetData.getString("rupopi_savings_collected_text", "Rp 0") ?: "Rp 0",
                target = widgetData.getString("rupopi_savings_target_text", "Buat target di Rupopi") ?: "Buat target di Rupopi",
                iconKey = widgetData.getString("rupopi_savings_icon_key", "target") ?: "target",
            ),
        )
    }
}
