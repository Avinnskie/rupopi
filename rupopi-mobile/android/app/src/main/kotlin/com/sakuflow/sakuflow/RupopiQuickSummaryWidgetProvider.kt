package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

class RupopiQuickSummaryWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RupopiWidgetSupport.ACTION_TOGGLE_PRIVACY -> {
                val prefs = HomeWidgetPlugin.getData(context)
                val current = prefs.getBoolean(RupopiWidgetSupport.KEY_LOCAL_HIDE_BALANCE, false)
                prefs.edit().putBoolean(RupopiWidgetSupport.KEY_LOCAL_HIDE_BALANCE, !current).apply()
                RupopiWidgetSupport.refreshProviders(
                    context,
                    RupopiQuickSummaryWidgetProvider::class.java,
                    RupopiGoalsBillsWidgetProvider::class.java,
                    RupopiQuickLogWidgetProvider::class.java,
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

        val rawBalance = widgetData.getString("rupopi_total_balance_text", "Rp 0") ?: "Rp 0"
        val rawSafe = widgetData.getString("rupopi_safe_to_spend_text", "Rupopi") ?: "Rupopi"
        val rawExpense = widgetData.getString("rupopi_monthly_expense_text", "Keluar Rp 0") ?: "Keluar Rp 0"
        val rawVoucher = widgetData.getString("rupopi_voucher_savings_text", "") ?: ""

        val balanceText = if (isHidden) "Rp ------" else rawBalance
        val expenseText = if (isHidden) "Mode privasi aktif" else rawExpense
        val badgeText = when {
            isHidden -> "Saldo disembunyikan"
            rawVoucher.isNotBlank() -> rawVoucher
            else -> rawSafe
        }

        val cardBg = if (isDark) R.drawable.widget_card_summary_dark else R.drawable.widget_card_summary_light
        val circleBg = if (isDark) R.drawable.widget_circle_dark else R.drawable.widget_circle_light
        val titleColor = if (isDark) Color.parseColor("#B9ADBF") else Color.parseColor("#716878")
        val balanceColor = if (isDark) Color.WHITE else Color.parseColor("#29222E")
        val expenseColor = if (isDark) Color.parseColor("#B9ADBF") else Color.parseColor("#716878")
        val mascotRes = when {
            isHidden -> R.drawable.rupi_mood_fresh
            rawVoucher.isNotBlank() -> R.drawable.rupi_widget_sparkle
            else -> R.drawable.rupi_widget_default
        }
        val eyeIcon = when {
            isHidden && isDark -> R.drawable.widget_ic_eye_off_white
            isHidden && !isDark -> R.drawable.widget_ic_eye_off_ink
            !isHidden && isDark -> R.drawable.widget_ic_eye_open_white
            else -> R.drawable.widget_ic_eye_open_ink
        }
        val themeIcon = if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark

        val primaryBtnBg = if (isDark) R.drawable.widget_action_tile_lime else R.drawable.widget_action_tile_dark
        val primaryBtnText = if (isDark) Color.parseColor("#29222E") else Color.WHITE
        val secondaryBtnBg = if (isDark) R.drawable.widget_action_tile_soft_dark else R.drawable.widget_action_tile_soft_light
        val secondaryBtnText = if (isDark) Color.parseColor("#F7F5F2") else Color.parseColor("#29222E")
        val voiceBtnBg = if (isDark) R.drawable.widget_action_tile_lime_dark else R.drawable.widget_action_tile_lime
        val voiceBtnText = if (isDark) Color.parseColor("#FFC546") else Color.parseColor("#29222E")
        val voiceMicIcon = if (isDark) R.drawable.widget_ic_mic_badge_dark else R.drawable.widget_ic_mic_badge_light

        val safePillBg = if (isDark) R.drawable.widget_pill_dark_subtle else R.drawable.widget_pill_lime_soft
        val safePillText = if (isDark) Color.parseColor("#FFC546") else Color.parseColor("#29222E")

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_rupopi_quick_summary).apply {
                setInt(R.id.widget_summary_root, "setBackgroundResource", cardBg)
                setImageViewResource(R.id.widget_summary_mascot, mascotRes)
                setTextColor(R.id.widget_summary_title, titleColor)
                setTextViewText(R.id.widget_summary_balance, balanceText)
                setTextColor(R.id.widget_summary_balance, balanceColor)
                setTextViewText(R.id.widget_summary_expense, expenseText)
                setTextColor(R.id.widget_summary_expense, expenseColor)
                setTextViewText(R.id.widget_summary_safe, badgeText)
                setInt(R.id.widget_summary_safe, "setBackgroundResource", safePillBg)
                setTextColor(R.id.widget_summary_safe, safePillText)

                setInt(R.id.widget_btn_privacy, "setBackgroundResource", circleBg)
                setImageViewResource(R.id.widget_btn_privacy, eyeIcon)
                setInt(R.id.widget_btn_theme, "setBackgroundResource", circleBg)
                setImageViewResource(R.id.widget_btn_theme, themeIcon)

                setInt(R.id.widget_btn_catat, "setBackgroundResource", primaryBtnBg)
                setTextColor(R.id.widget_btn_catat_label, primaryBtnText)
                setInt(R.id.widget_btn_scan, "setBackgroundResource", secondaryBtnBg)
                setTextColor(R.id.widget_btn_scan_label, secondaryBtnText)
                setInt(R.id.widget_btn_suara, "setBackgroundResource", voiceBtnBg)
                setImageViewResource(R.id.widget_btn_suara_icon, voiceMicIcon)
                setTextColor(R.id.widget_btn_suara_label, voiceBtnText)
                setInt(R.id.widget_btn_isi_saldo, "setBackgroundResource", secondaryBtnBg)
                setTextColor(R.id.widget_btn_isi_saldo_label, secondaryBtnText)

                // Interactive in-widget toggles (no app launch needed!)
                setOnClickPendingIntent(
                    R.id.widget_btn_privacy,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiQuickSummaryWidgetProvider::class.java,
                        action = RupopiWidgetSupport.ACTION_TOGGLE_PRIVACY,
                        requestCode = 4201,
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_btn_theme,
                    RupopiWidgetSupport.broadcastPendingIntent(
                        context = context,
                        receiverClass = RupopiQuickSummaryWidgetProvider::class.java,
                        action = RupopiWidgetSupport.ACTION_TOGGLE_THEME,
                        requestCode = 4202,
                    ),
                )

                // Deep-link shortcuts
                setOnClickPendingIntent(
                    R.id.widget_summary_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/home?homeWidget"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_btn_catat,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/catat?homeWidget"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_btn_scan,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/scan?homeWidget"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_btn_suara,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/suara?homeWidget"),
                    ),
                )
                setOnClickPendingIntent(
                    R.id.widget_btn_isi_saldo,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("rupopi://widget/isi_saldo?homeWidget"),
                    ),
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
