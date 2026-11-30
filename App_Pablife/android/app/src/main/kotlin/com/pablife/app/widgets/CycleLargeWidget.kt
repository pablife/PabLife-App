package com.pablife.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Typeface
import android.text.SpannableString
import android.text.Spanned
import android.text.style.StyleSpan
import android.text.style.UnderlineSpan
import android.view.View
import android.widget.RemoteViews
import com.pablife.app.R
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar

/**
 * "Meu ciclo" grande: fase, próxima menstruação, janela fértil e as próximas
 * 4 semanas com as fases (estimativas, mesmas contas do app). Começa no modo
 * discreto (dado de saúde).
 */
class CycleLargeWidget : HomeWidgetProvider() {
    private val cells = intArrayOf(
        R.id.day_0,
        R.id.day_1,
        R.id.day_2,
        R.id.day_3,
        R.id.day_4,
        R.id.day_5,
        R.id.day_6,
        R.id.day_7,
        R.id.day_8,
        R.id.day_9,
        R.id.day_10,
        R.id.day_11,
        R.id.day_12,
        R.id.day_13,
        R.id.day_14,
        R.id.day_15,
        R.id.day_16,
        R.id.day_17,
        R.id.day_18,
        R.id.day_19,
        R.id.day_20,
        R.id.day_21,
        R.id.day_22,
        R.id.day_23,
        R.id.day_24,
        R.id.day_25,
        R.id.day_26,
        R.id.day_27,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val v = RemoteViews(context.packageName, R.layout.widget_cycle_large)
            val cycle = HealthText.cycle(widgetData)
            when {
                !WidgetText.logged(widgetData) -> message(v, "Entre no PabLife", false)
                cycle == null -> message(v, "Acompanhe seu ciclo na Saúde da Mulher", false)
                !HealthText.visible(widgetData) -> message(v, "Toque para ver no app", true)
                else -> fill(v, cycle)
            }
            v.setOnClickPendingIntent(R.id.cyclel_root, WidgetLinks.open(context, "ciclo"))
            appWidgetManager.updateAppWidget(id, v)
        }
    }

    private fun message(v: RemoteViews, text: String, lock: Boolean) {
        v.setTextViewText(R.id.cyclel_label, if (lock) "Saúde da Mulher" else "Meu ciclo")
        v.setTextViewText(R.id.cyclel_message, text)
        v.setViewVisibility(R.id.cyclel_message, View.VISIBLE)
        v.setViewVisibility(R.id.cyclel_content, View.GONE)
        v.setViewVisibility(R.id.cyclel_lock, if (lock) View.VISIBLE else View.GONE)
    }

    private fun fill(v: RemoteViews, c: HealthText.Cycle) {
        v.setTextViewText(R.id.cyclel_label, "Meu ciclo")
        v.setViewVisibility(R.id.cyclel_message, View.GONE)
        v.setViewVisibility(R.id.cyclel_lock, View.GONE)
        v.setViewVisibility(R.id.cyclel_content, View.VISIBLE)

        val today = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
        }
        val elapsed = c.elapsed
        fun plus(days: Int) = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, days) }

        val next = plus(c.daysToNext)
        val ov = (next.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -14) }
        val fStart = (ov.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -5) }
        val fEnd = (ov.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) }

        v.setTextViewText(R.id.cyclel_day, "Dia ${c.day}")
        v.setTextViewText(R.id.cyclel_phase, "de ${c.length} · ${phaseTitle(c.day, c.length)}")
        v.setTextViewText(
            R.id.cyclel_next,
            "${short(next)} · " + if (c.daysToNext == 1) "amanhã" else "em ${c.daysToNext} dias",
        )
        v.setTextViewText(R.id.cyclel_fertile, "${short(fStart)} a ${short(fEnd)}")

        // Grade: começa na segunda-feira desta semana.
        val back = (today.get(Calendar.DAY_OF_WEEK) + 5) % 7
        for (i in cells.indices) {
            val offset = i - back
            val date = plus(offset)
            val e = elapsed + offset
            val bg = if (e < 0) R.drawable.widget_day_none else when (phase(e % c.length + 1, c.length)) {
                0 -> R.drawable.widget_day_menstrual
                1 -> R.drawable.widget_day_fertile
                2 -> R.drawable.widget_day_ovulation
                else -> R.drawable.widget_day_none
            }
            v.setInt(cells[i], "setBackgroundResource", bg)
            val text = SpannableString(date.get(Calendar.DAY_OF_MONTH).toString())
            if (offset == 0) {
                text.setSpan(StyleSpan(Typeface.BOLD), 0, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                text.setSpan(UnderlineSpan(), 0, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            v.setTextViewText(cells[i], text)
        }
    }

    /** 0 menstruação, 1 fértil, 2 ovulação, 3 folicular, 4 lútea. */
    private fun phase(day: Int, len: Int): Int {
        val ov = len - 14
        return when {
            day <= 5 -> 0
            day == ov -> 2
            day >= ov - 5 && day <= ov + 1 -> 1
            day < ov -> 3
            else -> 4
        }
    }

    private fun phaseTitle(day: Int, len: Int) = when (phase(day, len)) {
        0 -> "Fase menstrual"
        1 -> "Janela fértil estimada"
        2 -> "Ovulação estimada"
        3 -> "Fase folicular"
        else -> "Fase lútea"
    }

    private val months = arrayOf("jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez")

    private fun short(c: Calendar) = "${c.get(Calendar.DAY_OF_MONTH)} ${months[c.get(Calendar.MONTH)]}"
}
