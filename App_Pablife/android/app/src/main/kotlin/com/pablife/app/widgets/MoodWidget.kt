package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.BitmapFactory
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * "Como você está hoje?" com a PABI. Tocar num rosto abre o app, que
 * registra o humor e mostra a resposta da PABI.
 */
class MoodWidget : HomeWidgetProvider() {
    private val moods = listOf(
        Triple(R.id.mood_bem, "Bem", "bem"),
        Triple(R.id.mood_cansada, "Cansada", "cansada"),
        Triple(R.id.mood_sensivel, "Sensível", "sensivel"),
        Triple(R.id.mood_triste, "Triste", "triste"),
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.widget_mood)
            val logged = WidgetText.logged(widgetData)
            val active = HealthText.trail(widgetData) != null
            val today = todayMood(widgetData)

            pabi(widgetData, today?.let { m -> moods.firstOrNull { it.second == m }?.third } ?: "feliz")
                ?.let { v.setImageViewBitmap(R.id.mood_pabi, it) }

            when {
                !logged -> message(context, v, "Entre no PabLife", "inicio")
                !active -> message(context, v, "Ative a Saúde da Mulher para registrar", "saude")
                WidgetText.discreet(widgetData) -> message(context, v, "Toque para contar", "humor")
                else -> {
                    v.setTextViewText(R.id.mood_title, "Como você está hoje?")
                    v.setViewVisibility(R.id.mood_faces, View.VISIBLE)
                    v.setTextViewText(
                        R.id.mood_small,
                        if (today != null) "Hoje: $today" else "Toque em um rosto",
                    )
                    for ((viewId, label, _) in moods) {
                        v.setOnClickPendingIntent(
                            viewId,
                            WidgetLinks.open(context, "humor&valor=${Uri.encode(label)}"),
                        )
                    }
                    v.setOnClickPendingIntent(R.id.mood_root, WidgetLinks.open(context, "humor"))
                }
            }
            appWidgetManager.updateAppWidget(id, v)
        }
    }

    private fun message(context: Context, v: RemoteViews, text: String, target: String) {
        v.setTextViewText(R.id.mood_title, "Como você está hoje?")
        v.setTextViewText(R.id.mood_small, text)
        v.setViewVisibility(R.id.mood_faces, View.GONE)
        v.setOnClickPendingIntent(R.id.mood_root, WidgetLinks.open(context, target))
    }

    private fun todayMood(prefs: SharedPreferences): String? {
        val raw = prefs.getString("pab_mood_today", null) ?: return null
        val parts = raw.split("|")
        if (parts.size != 2) return null
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        return if (parts[0] == today) parts[1] else null
    }

    private fun pabi(prefs: SharedPreferences, name: String) =
        prefs.getString("pab_pabi_$name", null)
            ?.takeIf { File(it).exists() }
            ?.let { BitmapFactory.decodeFile(it) }
}
