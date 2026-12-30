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
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONArray

internal object RupopiWidgetSupport {
    const val ACTION_POKE_RUPI = "com.sakuflow.sakuflow.WIDGET_ACTION_POKE_RUPI"
    const val ACTION_TOGGLE_PRIVACY = "com.sakuflow.sakuflow.WIDGET_ACTION_TOGGLE_PRIVACY"
    const val ACTION_TOGGLE_THEME = "com.sakuflow.sakuflow.WIDGET_ACTION_TOGGLE_THEME"
    const val ACTION_NEXT_GOAL = "com.sakuflow.sakuflow.WIDGET_ACTION_NEXT_GOAL"

    const val KEY_POKE_STEP = "rupopi_widget_poke_step"
    const val KEY_LOCAL_HIDE_BALANCE = "rupopi_widget_local_hide_balance"
    const val KEY_DARK_THEME = "rupopi_widget_dark_theme"
    const val KEY_GOAL_INDEX = "rupopi_widget_goal_index"

    private val POKE_REACTIONS_LOGGED = arrayOf(
        "Hehe makasih udah colek Rupi!",
        "Keuanganmu hari ini makin rapi!",
        "Pertahankan ritme hebatmu ya!",
    )

    private val POKE_REACTIONS_UNLOGGED = arrayOf(
        "Hehe! Yuk catat 1 transaksi dulu!",
        "Rupi siap jagain streakmu hari ini!",
        "Cuma 5 detik buat catat transaksi!",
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
        val isCompact = tier == StreakWidthTier.COMPACT
        val isWide = !isCompact
        val status = widgetData.getString("rupopi_streak_status", "freshStart") ?: "freshStart"
        val headline = widgetData.getString("rupopi_streak_headline", "0 Hari") ?: "0 Hari"
        val compactTagline = widgetData.getString("rupopi_streak_tagline", "Yuk mulai catat!") ?: "Yuk mulai catat!"
        val wideTagline = widgetData.getString("rupopi_streak_wide_tagline", compactTagline) ?: compactTagline
        val mask = widgetData.getString("rupopi_streak_days_mask", "00000") ?: "00000"
        val labelsCsv = widgetData.getString("rupopi_streak_day_labels", "Jm,Sb,Mg,Sn,Sl") ?: "Jm,Sb,Mg,Sn,Sl"
        val loggedToday = widgetData.getBoolean("rupopi_streak_logged_today", false)
        val pokeStep = widgetData.getInt(KEY_POKE_STEP, 0)

        val bgRes = when (status) {
            "onFire" -> R.drawable.widget_card_streak_fire
            "atRisk" -> R.drawable.widget_card_streak_risk
            "broken" -> R.drawable.widget_card_streak_broken
            else -> R.drawable.widget_card_streak_fresh
        }
        val flameRes = when (status) {
            "onFire" -> R.drawable.widget_ic_flame_fire
            "atRisk" -> R.drawable.widget_ic_flame_alert
            "broken" -> R.drawable.widget_ic_flame_broken
            else -> R.drawable.widget_ic_flame_fresh
        }
        val checkRes = when (status) {
            "onFire" -> R.drawable.widget_day_check_fire
            "atRisk" -> R.drawable.widget_day_check_risk
            "broken" -> R.drawable.widget_day_check_broken
            else -> R.drawable.widget_day_check_fresh
        }
        val defaultMascotRes = when (status) {
            "onFire" -> R.drawable.rupi_mood_fire
            "atRisk" -> R.drawable.rupi_mood_risk
            "broken" -> R.drawable.rupi_mood_broken
            else -> R.drawable.rupi_mood_fresh
        }
        val mascotRes = if (pokeStep > 0) R.drawable.rupi_mood_fire else defaultMascotRes

        val titleColor = if (status == "atRisk") Color.parseColor("#FF9B8D") else Color.WHITE
        val subtitleColor = when (status) {
            "onFire" -> Color.parseColor("#FFFFE9CC")
            "atRisk" -> Color.parseColor("#FFE7B6AC")
            "broken" -> Color.parseColor("#FFE6F3FF")
            else -> Color.parseColor("#FFEBD9FF")
        }

        val displayTagline = if (pokeStep > 0) {
            val pool = if (loggedToday) POKE_REACTIONS_LOGGED else POKE_REACTIONS_UNLOGGED
            pool[(pokeStep - 1) % pool.size]
        } else {
            if (isWide) wideTagline else compactTagline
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

        val dotIds = intArrayOf(
            R.id.widget_dot_0,
            R.id.widget_dot_1,
            R.id.widget_dot_2,
            R.id.widget_dot_3,
            R.id.widget_dot_4,
        )

        return RemoteViews(context.packageName, layoutId).apply {
            setInt(R.id.widget_streak_root, "setBackgroundResource", bgRes)
            setViewVisibility(
                R.id.widget_streak_dune,
                if (status == "broken") View.VISIBLE else View.GONE,
            )
            setImageViewResource(R.id.widget_streak_flame, flameRes)
            setTextViewText(R.id.widget_streak_days, headline)
            setTextColor(R.id.widget_streak_days, titleColor)
            setTextViewText(R.id.widget_streak_tagline, displayTagline)
            setTextColor(R.id.widget_streak_tagline, subtitleColor)
            setImageViewResource(R.id.widget_streak_mascot, mascotRes)

            for (i in dotIds.indices) {
                val done = i < mask.length && mask[i] == '1'
                val isToday = i == dotIds.lastIndex
                val res = when {
                    done -> checkRes
                    isToday -> R.drawable.widget_day_today_ring
                    else -> R.drawable.widget_day_pending
                }
                setImageViewResource(dotIds[i], res)
            }

            if (isWide) {
                val labels = labelsCsv.split(",")
                val labelIds = intArrayOf(
                    R.id.widget_day_label_0,
                    R.id.widget_day_label_1,
                    R.id.widget_day_label_2,
                    R.id.widget_day_label_3,
                    R.id.widget_day_label_4,
                )
                for (i in labelIds.indices) {
                    val label = if (i < labels.size && labels[i].isNotBlank()) labels[i].trim() else "-"
                    setTextViewText(labelIds[i], label)
                    setTextColor(
                        labelIds[i],
                        if (i == labelIds.lastIndex) Color.WHITE else subtitleColor,
                    )
                }
                setTextViewText(
                    R.id.widget_streak_quick_log,
                    if (loggedToday) "+ Catat" else "Catat",
                )
            }

            // Root tap opens streak detail or quick record
            setOnClickPendingIntent(
                R.id.widget_streak_root,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    cardTargetUri,
                ),
            )

            // Quick-log button always jumps straight to Catat
            setOnClickPendingIntent(
                R.id.widget_streak_quick_log,
                HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("rupopi://widget/catat?homeWidget"),
                ),
            )

            // Tapping Rupi pokes Rupi right on the home screen (no app launch!)
            setOnClickPendingIntent(
                R.id.widget_streak_mascot,
                broadcastPendingIntent(
                    context = context,
                    receiverClass = receiverClass,
                    action = ACTION_POKE_RUPI,
                    requestCode = if (isWide) 4102 else 4101,
                ),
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
