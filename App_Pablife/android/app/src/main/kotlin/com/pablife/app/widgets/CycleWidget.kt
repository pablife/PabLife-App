package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetProvider

/** Widget "Meu ciclo". Começa no modo discreto (dado de saúde). */
class CycleWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.widget_cycle)
            val cycle = HealthText.cycle(widgetData)
            val logged = WidgetText.logged(widgetData)
            when {
                !logged -> lockOrText(v, "Meu ciclo", "Entre no PabLife", false)
                cycle == null -> lockOrText(v, "Meu ciclo", "Acompanhe seu ciclo na Saúde da Mulher", false)
                !HealthText.visible(widgetData) ->
                    lockOrText(v, "Saúde da Mulher", "Toque para ver no app", true)
                else -> {
                    v.setTextViewText(R.id.cycle_label, "Meu ciclo")
                    v.setTextViewText(R.id.cycle_big, "Dia ${cycle.day}")
                    v.setTextViewText(R.id.cycle_small, HealthText.nextLabel(cycle))
                    v.setViewVisibility(R.id.cycle_big, View.VISIBLE)
                    v.setViewVisibility(R.id.cycle_lock, View.GONE)
                    v.setViewVisibility(R.id.cycle_bar, View.VISIBLE)
                    v.setProgressBar(R.id.cycle_bar, cycle.length, cycle.day, false)
                }
            }
            v.setOnClickPendingIntent(R.id.cycle_root, WidgetLinks.open(context, "ciclo"))
            appWidgetManager.updateAppWidget(id, v)
        }
    }

    private fun lockOrText(v: RemoteViews, label: String, text: String, lock: Boolean) {
        v.setTextViewText(R.id.cycle_label, label)
        v.setTextViewText(R.id.cycle_small, text)
        v.setViewVisibility(R.id.cycle_big, View.GONE)
        v.setViewVisibility(R.id.cycle_bar, View.GONE)
        v.setViewVisibility(R.id.cycle_lock, if (lock) View.VISIBLE else View.GONE)
    }
}
