package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetProvider

/** Widget "Minhas metas". No modo discreto mostra só quantas estão ativas. */
class GoalsWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.widget_goals)
            val g = HealthText.goal(widgetData)
            when {
                !WidgetText.logged(widgetData) ->
                    simple(v, "Minhas metas", "Entre no PabLife", null)
                g.title == null ->
                    simple(v, "Minhas metas", "Nenhuma meta em andamento", "Toque para criar")
                WidgetText.discreet(widgetData) ->
                    simple(v, "Minhas metas", "${g.count}", if (g.count == 1) "meta em andamento" else "metas em andamento")
                else -> {
                    v.setTextViewText(R.id.goal_label, "Meta em andamento")
                    v.setTextViewText(R.id.goal_title, g.title)
                    if (g.done != null && g.total != null && g.total > 0) {
                        v.setTextViewText(R.id.goal_small, "${g.done} de ${g.total} dias cumpridos")
                        v.setViewVisibility(R.id.goal_bar, View.VISIBLE)
                        v.setProgressBar(R.id.goal_bar, g.total, g.done.coerceIn(0, g.total), false)
                    } else {
                        v.setTextViewText(R.id.goal_small, "Toque para ver no app")
                        v.setViewVisibility(R.id.goal_bar, View.GONE)
                    }
                    v.setViewVisibility(R.id.goal_small, View.VISIBLE)
                    when {
                        g.id == null -> v.setViewVisibility(R.id.goal_button, View.GONE)
                        g.doneToday -> {
                            v.setTextViewText(R.id.goal_button, "Feito hoje ✓")
                            v.setViewVisibility(R.id.goal_button, View.VISIBLE)
                            v.setOnClickPendingIntent(R.id.goal_button, WidgetLinks.open(context, "metas"))
                        }
                        else -> {
                            v.setTextViewText(R.id.goal_button, "Marcar hoje")
                            v.setViewVisibility(R.id.goal_button, View.VISIBLE)
                            v.setOnClickPendingIntent(
                                R.id.goal_button,
                                WidgetLinks.open(context, "meta_hoje&id=" + android.net.Uri.encode(g.id)),
                            )
                        }
                    }
                }
            }
            v.setOnClickPendingIntent(R.id.goal_root, WidgetLinks.open(context, "metas"))
            appWidgetManager.updateAppWidget(id, v)
        }
    }

    private fun simple(v: RemoteViews, label: String, title: String, small: String?) {
        v.setTextViewText(R.id.goal_label, label)
        v.setTextViewText(R.id.goal_title, title)
        v.setViewVisibility(R.id.goal_bar, View.GONE)
        v.setViewVisibility(R.id.goal_button, View.GONE)
        if (small == null) {
            v.setViewVisibility(R.id.goal_small, View.GONE)
        } else {
            v.setTextViewText(R.id.goal_small, small)
            v.setViewVisibility(R.id.goal_small, View.VISIBLE)
        }
    }
}
