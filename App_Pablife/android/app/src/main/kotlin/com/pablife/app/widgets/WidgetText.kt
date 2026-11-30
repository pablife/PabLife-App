package com.pablife.app.widgets

import android.content.SharedPreferences
import java.util.Calendar
import java.util.concurrent.TimeUnit

/** Textos dos widgets, montados aqui para não ficarem velhos. */
object WidgetText {
    private val days = arrayOf("Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb")
    private val months =
        arrayOf("jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez")

    data class Next(val id: String, val startMs: Long, val area: String)

    fun logged(prefs: SharedPreferences) = prefs.getString("pab_logged", null) == "1"

    fun discreet(prefs: SharedPreferences) = prefs.getString("pab_discreet", null) == "1"

    /** Próxima consulta gravada pelo app, se ainda não terminou. */
    fun next(prefs: SharedPreferences, nowMs: Long = System.currentTimeMillis()): Next? {
        val id = prefs.getString("pab_next_id", null) ?: return null
        val start = prefs.getString("pab_next_start_ms", null)?.toLongOrNull() ?: return null
        if (nowMs > start + TimeUnit.HOURS.toMillis(1)) return null
        return Next(id, start, prefs.getString("pab_next_area", null) ?: "Consulta")
    }

    /** "Qui, 3 dez" */
    fun day(startMs: Long): String {
        val c = Calendar.getInstance().apply { timeInMillis = startMs }
        return "${days[c.get(Calendar.DAY_OF_WEEK) - 1]}, ${c.get(Calendar.DAY_OF_MONTH)} ${months[c.get(Calendar.MONTH)]}"
    }

    /** "15h" ou "15h30" */
    fun hour(startMs: Long): String {
        val c = Calendar.getInstance().apply { timeInMillis = startMs }
        val m = c.get(Calendar.MINUTE)
        return "${c.get(Calendar.HOUR_OF_DAY)}h" + if (m == 0) "" else "%02d".format(m)
    }

    /** "hoje", "amanhã", "faltam 4 dias" ou "agora" */
    fun countdown(startMs: Long, nowMs: Long = System.currentTimeMillis()): String {
        if (nowMs >= startMs) return "agora"
        val today = startOfDay(nowMs)
        val target = startOfDay(startMs)
        val diff = TimeUnit.MILLISECONDS.toDays(target - today + TimeUnit.HOURS.toMillis(12))
        return when (diff) {
            0L -> "hoje"
            1L -> "amanhã"
            else -> "faltam $diff dias"
        }
    }

    private fun startOfDay(ms: Long): Long =
        Calendar.getInstance().apply {
            timeInMillis = ms
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
}
