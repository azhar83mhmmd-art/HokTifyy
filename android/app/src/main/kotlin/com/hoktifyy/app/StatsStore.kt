package com.hoktifyy.app

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import java.util.Calendar

/**
 * Pencatat waktu dengar harian, dihitung dari status MediaSession yang sama (tanpa player baru).
 * Dipakai widget Streak dan Hari Ini. Data hanya tersimpan di perangkat.
 */
internal object StatsStore : MediaBridge.Listener {
    const val MIN_SECONDS = 60L          // sehari dianggap "mendengarkan" bila >= 1 menit
    private const val FILE = "vynora_stats"
    private const val KEEP_DAYS = 120

    class Summary(
        val streak: Int,
        val best: Int,
        val todaySeconds: Long,
        val todayTracks: Int,
        val week: LongArray,            // 7 hari, terlama ... hari ini
        val labels: Array<String>,
        val goalMinutes: Int
    ) {
        val todayDone: Boolean get() = week[6] >= StatsStore.MIN_SECONDS
        val atRisk: Boolean get() = streak > 0 && !todayDone
    }

    private var playingSince = 0L
    private var lastTrackKey = ""

    private fun sp(c: Context): SharedPreferences =
        c.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    private fun dayKey(offset: Int): Int {
        val c = Calendar.getInstance()
        c.add(Calendar.DAY_OF_YEAR, -offset)
        return c.get(Calendar.YEAR) * 10000 + (c.get(Calendar.MONTH) + 1) * 100 + c.get(Calendar.DAY_OF_MONTH)
    }

    private fun label(offset: Int): String {
        val c = Calendar.getInstance()
        c.add(Calendar.DAY_OF_YEAR, -offset)
        return when (c.get(Calendar.DAY_OF_WEEK)) {
            Calendar.MONDAY -> "S"
            Calendar.TUESDAY -> "S"
            Calendar.WEDNESDAY -> "R"
            Calendar.THURSDAY -> "K"
            Calendar.FRIDAY -> "J"
            Calendar.SATURDAY -> "S"
            else -> "M"
        }
    }

    // ------------------------------------------------------------------ pencatatan

    override fun onMedia(s: MediaBridge.Snapshot, changes: Int) {
        val c = MediaBridge.app ?: return
        val now = SystemClock.elapsedRealtime()
        val playing = s.hasSession && s.playing
        val wasPlaying = playingSince > 0L
        if (wasPlaying && !playing) {
            flush(c, now)
            playingSince = 0L
        } else if (!wasPlaying && playing) {
            playingSince = now
            countTrack(c, s.trackKey)
        } else if (wasPlaying && playing && (changes and MediaBridge.CH_TRACK) != 0) {
            flush(c, now)
            playingSince = now
            countTrack(c, s.trackKey)
        }
    }

    private fun countTrack(c: Context, key: String) {
        if (key.isEmpty() || key == lastTrackKey) return
        lastTrackKey = key
        val p = sp(c)
        val k = "t_" + dayKey(0)
        p.edit().putInt(k, p.getInt(k, 0) + 1).apply()
    }

    private fun flush(c: Context, now: Long) {
        if (playingSince <= 0L) return
        val secs = ((now - playingSince) / 1000L).coerceIn(0L, 6L * 3600L)
        if (secs <= 0L) return
        val p = sp(c)
        val k = "s_" + dayKey(0)
        p.edit().putLong(k, p.getLong(k, 0L) + secs).apply()
        prune(p)
    }

    private fun prune(p: SharedPreferences) {
        val today = dayKey(0)
        if (p.getInt("pruned", 0) == today) return
        val limit = dayKey(KEEP_DAYS)
        val ed = p.edit()
        for (key in p.all.keys) {
            if (key.length == 10 && (key.startsWith("s_") || key.startsWith("t_"))) {
                val d = key.substring(2).toIntOrNull() ?: continue
                if (d < limit) ed.remove(key)
            }
        }
        ed.putInt("pruned", today).apply()
    }

    // ------------------------------------------------------------------ baca

    fun goalMinutes(c: Context): Int = sp(c).getInt("goal", 30)
    fun setGoalMinutes(c: Context, v: Int) = sp(c).edit().putInt("goal", v.coerceIn(5, 300)).apply()

    fun summary(c: Context): Summary {
        val p = sp(c)
        val live = if (playingSince > 0L) (SystemClock.elapsedRealtime() - playingSince) / 1000L else 0L
        val week = LongArray(7)
        val labels = Array(7) { "" }
        for (i in 0..6) {
            val off = 6 - i
            week[i] = p.getLong("s_" + dayKey(off), 0L) + (if (off == 0) live else 0L)
            labels[i] = label(off)
        }
        var streak = 0
        var off = if (week[6] >= MIN_SECONDS) 0 else 1
        while (off < 400) {
            val sec = p.getLong("s_" + dayKey(off), 0L) + (if (off == 0) live else 0L)
            if (sec >= MIN_SECONDS) { streak++; off++ } else break
        }
        val best = maxOf(p.getInt("best", 0), streak)
        if (best > p.getInt("best", 0)) p.edit().putInt("best", best).apply()
        return Summary(
            streak = streak, best = best, todaySeconds = week[6],
            todayTracks = p.getInt("t_" + dayKey(0), 0), week = week, labels = labels,
            goalMinutes = goalMinutes(c)
        )
    }

    /** Data contoh hanya untuk pratinjau di galeri widget. */
    fun sample(): Summary = Summary(
        streak = 12, best = 21, todaySeconds = 38L * 60L, todayTracks = 9,
        week = longArrayOf(52L * 60, 0L, 31L * 60, 74L * 60, 45L * 60, 22L * 60, 38L * 60),
        labels = arrayOf("J", "S", "M", "S", "S", "R", "K"), goalMinutes = 30
    )
}
