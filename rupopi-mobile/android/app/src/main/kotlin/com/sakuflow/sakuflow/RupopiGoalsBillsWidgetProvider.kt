package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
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
                val prefs = HomeWidgetPlugin.getData(context)
                val currentDark = prefs.getBoolean(RupopiWidgetSupport.KEY_DARK_THEME, false)
                prefs.edit().putBoolean(RupopiWidgetSupport.KEY_DARK_THEME, !currentDark).apply()
                RupopiWidgetSupport.refreshProviders(
                    context,
                    RupopiQuickSummaryWidgetProvider::class.java,
                    RupopiGoalsBillsWidgetProvider::class.java,
                    RupopiQuickLogWidgetProvider::class.java,
                )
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
        val isDark = widgetData.getBoolean(RupopiWidgetSupport.KEY_DARK_THEME, false)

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
        val savingsCollected = if (isHidden) "Rp ---" else activeGoal.collected
        val savingsTarget = if (isHidden) "$savingsPct% tercapai" else activeGoal.target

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

        val cardBg = if (isDark) R.drawable.widget_card_goals_dark else R.drawable.widget_card_goals_light
        val circleBg = if (isDark) R.drawable.widget_circle_dark else R.drawable.widget_circle_light
        val primaryTextColor = if (isDark) Color.WHITE else Color.parseColor("#29222E")
        val accentTextColor = if (isDark) Color.parseColor("#FFC546") else Color.parseColor("#8A5A00")
        val mutedTextColor = if (isDark) Color.parseColor("#B9ADBF") else Color.parseColor("#716878")
        val chevronIcon = if (isDark) R.drawable.widget_ic_chevron_white else R.drawable.widget_ic_chevron_ink
        val themeIcon = if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark
        val goalIconRes = RupopiWidgetSupport.goalIconDrawableRes(activeGoal.iconKey)

        val billTileBg = when {
            billUrgent && isDark -> R.drawable.widget_tile_danger_dark
            billUrgent && !isDark -> R.drawable.widget_pill_danger_soft
            isDark -> R.drawable.widget_tile_bill_dark
            else -> R.drawable.widget_tile_bill_light
        }
        val billDueColor = when {
            billUrgent && isDark -> Color.parseColor("#FCA5A5")
            billUrgent -> Color.parseColor("#DC2626")
            else -> mutedTextColor
        }

        val budgetTileBg = when {
            budgetWarning && isDark -> R.drawable.widget_tile_warning_dark
            budgetWarning && !isDark -> R.drawable.widget_tile_warning_light
            isDark -> R.drawable.widget_tile_budget_dark
            else -> R.drawable.widget_tile_budget_light
        }
        val budgetSubColor = when {
            budgetWarning && isDark -> Color.parseColor("#FCD34D")
            budgetWarning -> Color.parseColor("#D97706")
            else -> mutedTextColor
        }

        val displayProgress = if (savingsPct <= 0) 4 else savingsPct.coerceIn(5, 100)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_rupopi_goals_bills).apply {
                setInt(R.id.widget_goals_root, "setBackgroundResource", cardBg)
                setImageViewResource(R.id.widget_savings_icon, goalIconRes)

                setTextViewText(R.id.widget_savings_title, savingsTitle)
                setTextColor(R.id.widget_savings_title, primaryTextColor)
                setTextViewText(R.id.widget_savings_pct, "$savingsPct%")
                setTextViewText(R.id.widget_savings_collected, savingsCollected)
                setTextColor(R.id.widget_savings_collected, accentTextColor)
                setTextViewText(R.id.widget_savings_target, savingsTarget)
                setTextColor(R.id.widget_savings_target, mutedTextColor)

                setViewVisibility(R.id.widget_savings_progress, if (isDark) View.GONE else View.VISIBLE)
                setViewVisibility(R.id.widget_savings_progress_dark, if (isDark) View.VISIBLE else View.GONE)
                setProgressBar(R.id.widget_savings_progress, 100, displayProgress, false)
                setProgressBar(R.id.widget_savings_progress_dark, 100, displayProgress, false)

                setViewVisibility(R.id.widget_btn_next_goal, if (goals.size > 1) View.VISIBLE else View.GONE)
                setInt(R.id.widget_btn_next_goal, "setBackgroundResource", circleBg)
                setImageViewResource(R.id.widget_btn_next_goal, chevronIcon)

                setInt(R.id.widget_btn_goals_theme, "setBackgroundResource", circleBg)
                setImageViewResource(R.id.widget_btn_goals_theme, themeIcon)

                // Left Bento: Tagihan
                setInt(R.id.widget_bill_section, "setBackgroundResource", billTileBg)
                setTextViewText(R.id.widget_bill_title, billTitle)
                setTextColor(R.id.widget_bill_title, primaryTextColor)
                setTextViewText(R.id.widget_bill_due, billDue)
                setTextColor(R.id.widget_bill_due, billDueColor)

                // Right Bento: Budget
                setInt(R.id.widget_budget_section, "setBackgroundResource", budgetTileBg)
                setTextViewText(R.id.widget_budget_title, budgetTitle)
                setTextColor(R.id.widget_budget_title, primaryTextColor)
                setTextViewText(R.id.widget_budget_subtitle, budgetSub)
                setTextColor(R.id.widget_budget_subtitle, budgetSubColor)

                // Interactive in-widget controls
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

                // Deep-link targets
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
