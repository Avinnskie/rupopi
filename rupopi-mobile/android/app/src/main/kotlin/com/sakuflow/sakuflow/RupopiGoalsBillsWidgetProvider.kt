package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

class RupopiGoalsBillsWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RupopiWidgetSupport.ACTION_NEXT_GOAL -> {
                val prefs = HomeWidgetPlugin.getData(context)
                val goals = RupopiWidgetSupport.parseSavingsGoals(prefs)
                if (goals.size > 1) {
                    val current = prefs.getInt(RupopiWidgetSupport.KEY_GOAL_INDEX, 0)
                    prefs.edit()
                        .putInt(RupopiWidgetSupport.KEY_GOAL_INDEX, (current + 1) % goals.size)
                        .apply()
                }
                RupopiWidgetSupport.refreshProviders(
                    context,
                    RupopiGoalsBillsWidgetProvider::class.java,
                )
                return
            }
            RupopiWidgetSupport.ACTION_TOGGLE_THEME -> {
                RupopiWidgetSupport.toggleThemeAndRefreshAll(context)
                return
            }
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val globalHidden = widgetData.getBoolean("rupopi_hide_balance", false)
        val localHidden = widgetData.getBoolean(RupopiWidgetSupport.KEY_LOCAL_HIDE_BALANCE, false)
        val isHidden = globalHidden || localHidden
        val isDark = RupopiWidgetSupport.isDarkTheme(widgetData)

        val goals = RupopiWidgetSupport.parseSavingsGoals(widgetData)
        val goalIndex = widgetData.getInt(RupopiWidgetSupport.KEY_GOAL_INDEX, 0)
            .coerceIn(0, (goals.size - 1).coerceAtLeast(0))
        val activeGoal = goals[goalIndex]

        val savingsTitle = if (goals.size > 1) {
            "${activeGoal.title} (${goalIndex + 1}/${goals.size})"
        } else {
            activeGoal.title
        }
        val savingsPct = activeGoal.pct
        val savingsSummary = when {
            isHidden -> "$savingsPct% tercapai"
            activeGoal.target.isNotBlank() -> "${activeGoal.collected} ${activeGoal.target}"
            else -> activeGoal.collected
        }

        val billTitle = widgetData.getString("rupopi_bill_title", "Tagihan") ?: "Tagihan"
        val rawBillDue = widgetData.getString("rupopi_bill_due_text", "Semua tagihan aman") ?: "Semua tagihan aman"
        val billDue = if (isHidden && rawBillDue.contains(" - ")) {
            rawBillDue.substringBefore(" - ")
        } else {
            rawBillDue
        }
        val billUrgent = widgetData.getBoolean("rupopi_bill_is_urgent", false)

        val budgetTitle = widgetData.getString("rupopi_budget_title_text", "Budget") ?: "Budget"
        val rawBudgetSub = widgetData.getString("rupopi_budget_subtitle_text", "Atur limit bulan ini") ?: "Atur limit bulan ini"
        val budgetPct = widgetData.getInt("rupopi_budget_used_pct", 0)
        val budgetSub = if (isHidden && widgetData.getBoolean("rupopi_budget_has_items", false)) {
            "$budgetPct% terpakai"
        } else {
            rawBudgetSub
        }
        val budgetWarning = widgetData.getBoolean("rupopi_budget_is_warning", false)

        val cardBg = if (isDark) R.drawable.widget_minimal_card_dark else R.drawable.widget_minimal_card_light
        val tileBg = if (isDark) R.drawable.widget_minimal_pill_dark else R.drawable.widget_minimal_pill_light
        val primaryTextColor = if (isDark) RupopiWidgetSupport.COLOR_INK_DARK else RupopiWidgetSupport.COLOR_INK_LIGHT
        val mutedTextColor = if (isDark) RupopiWidgetSupport.COLOR_MUTED_DARK else RupopiWidgetSupport.COLOR_MUTED_LIGHT
        val accentTextColor = if (isDark) RupopiWidgetSupport.COLOR_ACCENT else RupopiWidgetSupport.COLOR_ACCENT_LIGHT_TEXT
        val dangerColor = if (isDark) RupopiWidgetSupport.COLOR_DANGER_DARK else RupopiWidgetSupport.COLOR_DANGER_LIGHT

        val chevronIcon = if (isDark) R.drawable.widget_ic_chevron_white else R.drawable.widget_ic_chevron_ink
        val themeIcon = if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark

        val gaugeBitmap = RupopiWidgetChartRenderer.drawArcGauge(
            context = context,
            percent = savingsPct,
            isDark = isDark,
            accentColor = RupopiWidgetSupport.COLOR_ACCENT,
            sizeDp = 96,
        )

        val rupiBgRes = when {
            isHidden -> R.drawable.rupi_bg_shy
            savingsPct >= 50 -> R.drawable.rupi_bg_fire
            else -> R.drawable.rupi_bg_fresh
        }

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_rupopi_goals_bills).apply {
                setInt(R.id.widget_goals_root, "setBackgroundResource", cardBg)
                setImageViewBitmap(R.id.widget_savings_gauge, gaugeBitmap)
                setImageViewResource(R.id.widget_goals_rupi, rupiBgRes)
                setInt(
                    R.id.widget_goals_rupi,
                    "setImageAlpha",
                    if (isDark) RupopiWidgetSupport.RUPI_BG_IMAGE_ALPHA_DARK else RupopiWidgetSupport.RUPI_BG_IMAGE_ALPHA_LIGHT,
                )

                setTextViewText(R.id.widget_savings_title, savingsTitle)
                setTextColor(R.id.widget_savings_title, primaryTextColor)
                setTextViewText(R.id.widget_savings_collected, savingsSummary)
                setTextColor(R.id.widget_savings_collected, mutedTextColor)

                setViewVisibility(R.id.widget_btn_next_goal, if (goals.size > 1) View.VISIBLE else View.GONE)
                setImageViewResource(R.id.widget_btn_next_goal, chevronIcon)
                setImageViewResource(R.id.widget_btn_goals_theme, themeIcon)

                setInt(R.id.widget_bill_section, "setBackgroundResource", tileBg)
                setTextViewText(R.id.widget_bill_title, billTitle)
                setTextColor(R.id.widget_bill_title, primaryTextColor)
                setTextViewText(R.id.widget_bill_due, billDue)
                setTextColor(R.id.widget_bill_due, if (billUrgent) dangerColor else mutedTextColor)

                setInt(R.id.widget_budget_section, "setBackgroundResource", tileBg)
                setTextViewText(R.id.widget_budget_title, budgetTitle)
                setTextColor(R.id.widget_budget_title, primaryTextColor)
                setTextViewText(R.id.widget_budget_subtitle, budgetSub)
                setTextColor(R.id.widget_budget_subtitle, if (budgetWarning) accentTextColor else mutedTextColor)

                setOnClickPendingIntent(
                    R.id.widget_btn_next_goal,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiGoalsBillsWidgetProvider::class.java,
                        action = RupopiWidgetSupport.ACTION_NEXT_GOAL,
                        requestCode = 4301,
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_btn_goals_theme,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiGoalsBillsWidgetProvider::class.java,
                        action = RupopiWidgetSupport.ACTION_TOGGLE_THEME,
                        requestCode = 4302,
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_goals_voice,
                    QuickVoiceActivity.pendingIntent(context),
                )

                setOnClickPendingIntent(
                    R.id.widget_savings_section,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/tabungan?homeWidget"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_bill_section,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/tagihan?homeWidget"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_budget_section,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/budget?homeWidget"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
