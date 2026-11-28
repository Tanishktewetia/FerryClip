package com.clipsync.android.history

import java.util.Calendar
import java.util.TimeZone

internal enum class HistoryDatePreset(val label: String) {
    ANY("Any time"), TODAY("Today"), YESTERDAY("Yesterday"), LAST_7_DAYS("Last 7 days"), LAST_30_DAYS("Last 30 days"), CUSTOM("Custom range")
}

/** Shared filtering policy for the history list and its source-count chips. */
internal object HistoryFilter {
    fun apply(
        entries: List<HistoryEntry>,
        query: String,
        source: String,
        date: HistoryDatePreset = HistoryDatePreset.ANY,
        customFrom: Long? = null,
        customTo: Long? = null,
        pinnedOnly: Boolean = false,
        now: Long = System.currentTimeMillis(),
    ): List<HistoryEntry> {
        val normalized = query.trim()
        val range = dateRange(date, now, customFrom, customTo)
        return entries.filter { entry ->
            (source == ALL || entry.direction == source) &&
                (!pinnedOnly || entry.pinned) &&
                (range == null || (entry.timestamp >= range.first && entry.timestamp < range.second)) &&
                (normalized.isEmpty() || entry.searchableText.contains(normalized, ignoreCase = true))
        }
    }

    /**
     * Half-open `[start, end)` range in local time, or null when every date matches. Windows and Mac use the same rules:
     * presets count whole local calendar days including today, and a custom range includes both end days.
     * [customFrom] and [customTo] may be any time within the chosen local days.
     */
    fun dateRange(preset: HistoryDatePreset, now: Long, customFrom: Long? = null, customTo: Long? = null): Pair<Long, Long>? {
        val today = startOfDay(now)
        return when (preset) {
            HistoryDatePreset.ANY -> null
            HistoryDatePreset.TODAY -> today to addDays(today, 1)
            HistoryDatePreset.YESTERDAY -> addDays(today, -1) to today
            HistoryDatePreset.LAST_7_DAYS -> addDays(today, -6) to addDays(today, 1)
            HistoryDatePreset.LAST_30_DAYS -> addDays(today, -29) to addDays(today, 1)
            HistoryDatePreset.CUSTOM -> {
                if (customFrom == null && customTo == null) return null
                var first = customFrom?.let(::startOfDay)
                var last = customTo?.let(::startOfDay)
                if (first != null && last != null && first > last) { val swap = first; first = last; last = swap }
                (first ?: Long.MIN_VALUE) to (last?.let { addDays(it, 1) } ?: Long.MAX_VALUE)
            }
        }
    }

    /** Material date pickers report UTC midnight of the chosen day; convert to local midnight of the same calendar day. */
    fun pickerDayToLocal(utcMillis: Long): Long {
        val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply { timeInMillis = utcMillis }
        return Calendar.getInstance().apply {
            clear(); set(utc.get(Calendar.YEAR), utc.get(Calendar.MONTH), utc.get(Calendar.DAY_OF_MONTH))
        }.timeInMillis
    }

    /** The reverse of [pickerDayToLocal], used to preselect the current range in the picker. */
    fun localDayToPicker(localMillis: Long): Long {
        val local = Calendar.getInstance().apply { timeInMillis = localMillis }
        return Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            clear(); set(local.get(Calendar.YEAR), local.get(Calendar.MONTH), local.get(Calendar.DAY_OF_MONTH))
        }.timeInMillis
    }

    fun startOfDay(millis: Long): Long = Calendar.getInstance().apply {
        timeInMillis = millis
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    fun addDays(localMidnight: Long, days: Int): Long = Calendar.getInstance().apply {
        timeInMillis = localMidnight
        add(Calendar.DAY_OF_YEAR, days)
    }.timeInMillis

    fun todayGroup(timestamp: Long, now: Long = System.currentTimeMillis()): String {
        val item = Calendar.getInstance().apply { timeInMillis = timestamp }
        val current = Calendar.getInstance().apply { timeInMillis = now }
        if (sameDay(item, current)) return "Today"
        current.add(Calendar.DAY_OF_YEAR, -1)
        if (sameDay(item, current)) return "Yesterday"
        return "Earlier"
    }

    private fun sameDay(left: Calendar, right: Calendar) =
        left.get(Calendar.YEAR) == right.get(Calendar.YEAR) &&
            left.get(Calendar.DAY_OF_YEAR) == right.get(Calendar.DAY_OF_YEAR)

    const val ALL = "All"
}
