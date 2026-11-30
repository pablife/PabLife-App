package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import com.pablife.app.MainActivity
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Widget "Atalhos rápidos": Meu diário, Agendar e Saúde da Mulher. */
class ShortcutsWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_shortcuts)
            fun link(viewId: Int, target: String) =
                views.setOnClickPendingIntent(
                    viewId,
                    HomeWidgetLaunchIntent.getActivity(
                        context,
                        MainActivity::class.java,
                        Uri.parse("pablife://widget?abrir=$target"),
                    ),
                )
            link(R.id.shortcut_diary, "diario")
            link(R.id.shortcut_book, "agendar")
            link(R.id.shortcut_women, "saude")
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
