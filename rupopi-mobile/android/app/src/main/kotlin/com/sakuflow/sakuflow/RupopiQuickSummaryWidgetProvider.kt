package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class RupopiQuickSummaryWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RupopiWidgetSupport.ACTION_TOGGLE_PRIVACY -> {
                RupopiWidgetSupport.togglePrivacyAndRefreshAll(context)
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

        val rawBalance = widgetData.getString("rupopi_total_balance_text", "Rp 0") ?: "Rp 0"
        val rawSafe = widgetData.getString("rupopi_safe_to_spend_text", "Rupopi") ?: "Rupopi"
        val rawExpense = widgetData.getString("rupopi_monthly_expense_text", "Keluar Rp 0") ?: "Keluar Rp 0"
        val rawVoucher = widgetData.getString("rupopi_voucher_savings_text", "") ?: ""

        val balanceText = if (isHidden) "Rp ------" else rawBalance
        val highlightText = when {
            isHidden -> "Saldo disembunyikan"
            rawVoucher.isNotBlank() -> rawVoucher
            else -> rawSafe
        }

        val cardBg = if (isDark) R.drawable.widget_minimal_card_dark else R.drawable.widget_minimal_card_light
        val pillBg = if (isDark) R.drawable.widget_minimal_pill_dark else R.drawable.widget_minimal_pill_light
        val textColor = if (isDark) RupopiWidgetSupport.COLOR_INK_DARK else RupopiWidgetSupport.COLOR_INK_LIGHT
        val mutedColor = if (isDark) RupopiWidgetSupport.COLOR_MUTED_DARK else RupopiWidgetSupport.COLOR_MUTED_LIGHT
        val accentTextColor = if (isDark) RupopiWidgetSupport.COLOR_ACCENT else RupopiWidgetSupport.COLOR_ACCENT_LIGHT_TEXT

        val eyeIcon = when {
            isHidden && isDark -> R.drawable.widget_ic_eye_off_white
            isHidden && !isDark -> R.drawable.widget_ic_eye_off_ink
            !isHidden && isDark -> R.drawable.widget_ic_eye_open_white
            else -> R.drawable.widget_ic_eye_open_ink
        }
        val themeIcon = if (isDark) R.drawable.widget_ic_theme_to_light else R.drawable.widget_ic_theme_to_dark

        val chartBitmap = RupopiWidgetChartRenderer.drawExpenseSparkline(
            context = context,
            values = RupopiWidgetSupport.liveDailyExpenses7d(widgetData, System.currentTimeMillis()),
            labels = RupopiWidgetSupport.dailyLabels7d(widgetData),
            isDark = isDark,
            isHidden = isHidden,
            accentColor = RupopiWidgetSupport.COLOR_ACCENT,
            widthDp = 290,
            heightDp = 48,
        )

        val rupiBgRes = if (isHidden) R.drawable.rupi_bg_shy else R.drawable.rupi_bg_fresh

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_rupopi_quick_summary).apply {
                setInt(R.id.widget_summary_root, "setBackgroundResource", cardBg)
                setImageViewResource(R.id.widget_summary_rupi, rupiBgRes)
                setInt(
                    R.id.widget_summary_rupi,
                    "setImageAlpha",
                    if (isDark) RupopiWidgetSupport.RUPI_BG_IMAGE_ALPHA_DARK else RupopiWidgetSupport.RUPI_BG_IMAGE_ALPHA_LIGHT,
                )
                setTextColor(R.id.widget_summary_title, mutedColor)
                setTextColor(R.id.widget_btn_suara_label, mutedColor)
                setTextViewText(R.id.widget_summary_balance, balanceText)
                setTextColor(R.id.widget_summary_balance, textColor)
                setTextViewText(R.id.widget_summary_safe, highlightText)
                setTextColor(R.id.widget_summary_safe, if (isHidden) mutedColor else accentTextColor)
                setViewVisibility(R.id.widget_summary_expense, if (isHidden) View.GONE else View.VISIBLE)
                setTextViewText(R.id.widget_summary_expense, "· $rawExpense")
                setTextColor(R.id.widget_summary_expense, mutedColor)

                setImageViewResource(R.id.widget_btn_privacy, eyeIcon)
                setImageViewResource(R.id.widget_btn_theme, themeIcon)
                setImageViewBitmap(R.id.widget_summary_chart, chartBitmap)

                setInt(R.id.widget_btn_catat, "setBackgroundResource", pillBg)
                setTextColor(R.id.widget_btn_catat, textColor)
                setInt(R.id.widget_btn_scan, "setBackgroundResource", pillBg)
                setTextColor(R.id.widget_btn_scan, textColor)
                setInt(R.id.widget_btn_isi_saldo, "setBackgroundResource", pillBg)
                setTextColor(R.id.widget_btn_isi_saldo, textColor)

                // Kontrol interaktif langsung di widget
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

                // Akses langsung Voice dari tombol menyala
                setOnClickPendingIntent(
                    R.id.widget_btn_suara,
                    QuickVoiceActivity.pendingIntent(context),
                )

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
