package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.view.View
import android.widget.RemoteViews
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/** Widget "Minha gestação". Começa no modo discreto (dado de saúde). */
class PregnancyWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.widget_pregnancy)
            val p = HealthText.pregnancy(widgetData)
            val logged = WidgetText.logged(widgetData)
            when {
                !logged -> text(v, "Minha gestação", "Entre no PabLife", false)
                p == null -> text(v, "Minha gestação", "Registre sua gestação na Saúde da Mulher", false)
                !HealthText.visible(widgetData) -> text(v, "Minha jornada", "Toque para ver no app", true)
                else -> {
                    v.setTextViewText(R.id.preg_label, "Minha gestação")
                    v.setTextViewText(R.id.preg_big, "Semana ${p.week}")
                    v.setTextViewText(R.id.preg_small, HealthText.trimester(p.week))
                    v.setTextViewText(R.id.preg_left, HealthText.weeksLeftLabel(p))
                    v.setViewVisibility(R.id.preg_big, View.VISIBLE)
                    v.setViewVisibility(R.id.preg_left, View.VISIBLE)
                    v.setViewVisibility(R.id.preg_bar, View.VISIBLE)
                    v.setViewVisibility(R.id.preg_lock, View.GONE)
                    v.setProgressBar(R.id.preg_bar, 40, p.week.coerceIn(0, 40), false)
                    val img = baby(widgetData, HealthText.refWeek(p.week))
                    if (img != null) {
                        v.setImageViewBitmap(R.id.preg_image, img)
                        v.setViewVisibility(R.id.preg_image, View.VISIBLE)
                    } else {
                        v.setViewVisibility(R.id.preg_image, View.GONE)
                    }
                }
            }
            v.setOnClickPendingIntent(R.id.preg_root, WidgetLinks.open(context, "gestacao"))
            appWidgetManager.updateAppWidget(id, v)
        }
    }

    private fun text(v: RemoteViews, label: String, small: String, lock: Boolean) {
        v.setTextViewText(R.id.preg_label, label)
        v.setTextViewText(R.id.preg_small, small)
        v.setViewVisibility(R.id.preg_big, View.GONE)
        v.setViewVisibility(R.id.preg_left, View.GONE)
        v.setViewVisibility(R.id.preg_bar, View.GONE)
        v.setViewVisibility(R.id.preg_image, View.GONE)
        v.setViewVisibility(R.id.preg_lock, if (lock) View.VISIBLE else View.GONE)
    }

    /** Ilustração guardada pelo app, recortada em círculo. */
    private fun baby(prefs: SharedPreferences, refWeek: Int): Bitmap? {
        val path = prefs.getString("pab_baby_$refWeek", null) ?: return null
        if (!File(path).exists()) return null
        val src = BitmapFactory.decodeFile(path) ?: return null
        val size = minOf(src.width, src.height)
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        canvas.drawCircle(size / 2f, size / 2f, size / 2f, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(src, ((size - src.width) / 2).toFloat(), ((size - src.height) / 2).toFloat(), paint)
        return out
    }
}
