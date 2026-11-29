package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.pablife.app.MainActivity
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Widget "Próxima consulta" (com modo discreto). */
class NextConsultationWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, build(context, widgetData))
        }
    }

    private fun build(context: Context, data: SharedPreferences): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_next_consultation)
        val next = WidgetText.next(data)
        val logged = WidgetText.logged(data)

        val link: String
        when {
            !logged -> {
                views.setTextViewText(R.id.widget_title, "Entre no PabLife")
                views.setTextViewText(R.id.widget_subtitle, "para ver sua próxima consulta")
                views.setViewVisibility(R.id.widget_button, View.GONE)
                link = "pablife://widget?abrir=inicio"
            }
            next == null -> {
                views.setTextViewText(R.id.widget_title, "Nenhuma consulta marcada")
                views.setTextViewText(R.id.widget_subtitle, "Toque para agendar")
                views.setViewVisibility(R.id.widget_button, View.GONE)
                link = "pablife://widget?abrir=agendar"
            }
            WidgetText.discreet(data) -> {
                views.setTextViewText(R.id.widget_title, WidgetText.day(next.startMs))
                views.setTextViewText(R.id.widget_subtitle, "Você tem um compromisso")
                views.setViewVisibility(R.id.widget_button, View.GONE)
                link = "pablife://widget?abrir=consulta&id=${Uri.encode(next.id)}"
            }
            else -> {
                views.setTextViewText(
                    R.id.widget_title,
                    "${WidgetText.day(next.startMs)} · ${WidgetText.hour(next.startMs)}",
                )
                views.setTextViewText(
                    R.id.widget_subtitle,
                    "${next.area} · ${WidgetText.countdown(next.startMs)}",
                )
                views.setViewVisibility(R.id.widget_button, View.VISIBLE)
                link = "pablife://widget?abrir=consulta&id=${Uri.encode(next.id)}"
            }
        }

        views.setOnClickPendingIntent(
            R.id.widget_root,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(link)),
        )
        return views
    }
}
