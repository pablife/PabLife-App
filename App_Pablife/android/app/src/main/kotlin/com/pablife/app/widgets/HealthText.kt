package com.pablife.app.widgets

import android.content.SharedPreferences
import java.util.Calendar
import java.util.concurrent.TimeUnit

/** Ciclo, gestação e metas: contas feitas no widget, para não ficarem velhas. */
object HealthText {
    fun visible(prefs: SharedPreferences) = prefs.getString("pab_health_visible", null) == "1"

    fun trail(prefs: SharedPreferences): String? = prefs.getString("pab_trail", null)

    /** Dias desde a última menstruação (hoje = 0), ou null. */
    fun daysSincePeriod(prefs: SharedPreferences, nowMs: Long = System.currentTimeMillis()): Int? {
        val raw = prefs.getString("pab_last_period", null) ?: return null
        val parts = raw.split("-").mapNotNull { it.toIntOrNull() }
        if (parts.size != 3) return null
        val start = Calendar.getInstance().apply {
            clear()
            set(parts[0], parts[1] - 1, parts[2])
        }.timeInMillis
        val today = Calendar.getInstance().apply {
            timeInMillis = nowMs
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val days = TimeUnit.MILLISECONDS.toDays(today - start + TimeUnit.HOURS.toMillis(12)).toInt()
        return if (days < 0) null else days
    }

    fun cycleLength(prefs: SharedPreferences): Int =
        prefs.getString("pab_cycle_len", null)?.toIntOrNull()?.takeIf { it in 15..60 } ?: 28

    data class Cycle(val day: Int, val length: Int, val daysToNext: Int, val elapsed: Int)

    fun cycle(prefs: SharedPreferences): Cycle? {
        val t = trail(prefs)
        if (t != "cycle" && t != "conceive") return null
        val elapsed = daysSincePeriod(prefs) ?: return null
        val len = cycleLength(prefs)
        return Cycle(elapsed % len + 1, len, len - elapsed % len, elapsed)
    }

    fun nextLabel(c: Cycle) = when (c.daysToNext) {
        1 -> "Próxima amanhã"
        else -> "Próxima em ${c.daysToNext} dias"
    }

    data class Pregnancy(val week: Int, val elapsedDays: Int)

    fun pregnancy(prefs: SharedPreferences): Pregnancy? {
        if (trail(prefs) != "pregnancy") return null
        val elapsed = daysSincePeriod(prefs) ?: return null
        return Pregnancy(elapsed / 7, elapsed)
    }

    fun trimester(week: Int) = when {
        week <= 13 -> "1º trimestre"
        week <= 27 -> "2º trimestre"
        else -> "3º trimestre"
    }

    fun weeksLeftLabel(p: Pregnancy): String {
        val left = (280 - p.elapsedDays + 6) / 7
        return when {
            left <= 0 -> "Data provável do parto chegou"
            left == 1 -> "Falta 1 semana"
            else -> "Faltam $left semanas"
        }
    }

    /** Semana de referência da ilustração (8, 12, ..., 40), como no app. */
    fun refWeek(week: Int): Int = (Math.round(week / 4.0) * 4).toInt().coerceIn(8, 40)

    data class Goal(val id: String?, val title: String?, val done: Int?, val total: Int?, val count: Int, val doneToday: Boolean)

    fun goal(prefs: SharedPreferences): Goal {
        val id = prefs.getString("pab_goal_id", null)
        val today = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date())
        val doneToday = id != null && prefs.getString("pab_goal_done_day", null) == "$id|$today"
        return Goal(
        id,
        prefs.getString("pab_goal_title", null),
        prefs.getString("pab_goal_done", null)?.toIntOrNull(),
        prefs.getString("pab_goal_total", null)?.toIntOrNull(),
        prefs.getString("pab_goals_count", null)?.toIntOrNull() ?: 0,
        doneToday,
    )
    }
}
