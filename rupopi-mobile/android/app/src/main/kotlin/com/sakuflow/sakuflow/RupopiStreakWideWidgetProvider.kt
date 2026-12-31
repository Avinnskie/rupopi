package com.sakuflow.sakuflow

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

class RupopiStreakWideWidgetProvider : HomeWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RupopiWidgetSupport.ACTION_TOGGLE_THEME -> {
                RupopiWidgetSupport.toggleThemeAndRefreshAll(context)
                return
            }
            RupopiWidgetSupport.ACTION_POKE_RUPI -> {
                val prefs = HomeWidgetPlugin.getData(context)
                val nextStep = (prefs.getInt(RupopiWidgetSupport.KEY_POKE_STEP, 0) + 1) % 4
                prefs.edit().putInt(RupopiWidgetSupport.KEY_POKE_STEP, nextStep).apply()
                RupopiWidgetSupport.refreshProviders(
                    context,
                    RupopiStreakWidgetProvider::class.java,
                    RupopiStreakWideWidgetProvider::class.java,
                )
                return
            }
        }
        super.onReceive(context, intent)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val widgetData = HomeWidgetPlugin.getData(context)
        val minWidth = newOptions.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val tier = RupopiWidgetSupport.resolveStreakTier(minWidth, defaultWide = true)
        val views = RupopiWidgetSupport.buildStreakRemoteViews(
            context = context,
            widgetData = widgetData,
            tier = tier,
            receiverClass = RupopiStreakWideWidgetProvider::class.java,
        )
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (appWidgetId in appWidgetIds) {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val tier = RupopiWidgetSupport.resolveStreakTier(minWidth, defaultWide = true)
            val views = RupopiWidgetSupport.buildStreakRemoteViews(
                context = context,
                widgetData = widgetData,
                tier = tier,
                receiverClass = RupopiStreakWideWidgetProvider::class.java,
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
