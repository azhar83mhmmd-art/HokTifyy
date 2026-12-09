package com.hoktifyy.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import kotlin.math.max
import kotlin.math.min

// ======================================================================== tema widget

/** Palet kaca untuk semua widget Vynora. Semua warna ARGB. */
internal class WidgetTheme(
    val id: Int, val name: String,
    val bg1: Int, val bg2: Int, val bg3: Int,
    val glowA: Int, val glowB: Int,
    val s1: Int, val s2: Int, val s3: Int,
    val accent: Int, val accent2: Int
)

internal object WidgetThemes {
    private fun a(v: Long) = v.toInt()

    val all: List<WidgetTheme> = listOf(
        WidgetTheme(0, "Aurora",
            a(0xE61A3A30), a(0xE6141A1E), a(0xE62A2044), a(0x40B7F7D2), a(0x44B69CFF),
            a(0xE08FE8FF), a(0xE0B69CFF), a(0x99B7F7D2), a(0xFFB7F7D2), a(0xFF8FE8FF)),
        WidgetTheme(1, "Midnight",
            a(0xE6101A3A), a(0xE60B0F1E), a(0xE61E1650), a(0x405A8CFF), a(0x449C6BFF),
            a(0xE07FB2FF), a(0xE0A58BFF), a(0x995AD7FF), a(0xFF8FB4FF), a(0xFFB69CFF)),
        WidgetTheme(2, "Ocean",
            a(0xE60E3A44), a(0xE0081A22), a(0xE60F2E5A), a(0x4040E0D0), a(0x443FA9FF),
            a(0xE07CF2E6), a(0xE06FB8FF), a(0x9940E0D0), a(0xFF7CF2E6), a(0xFF8FE8FF)),
        WidgetTheme(3, "Rose",
            a(0xE63A1630), a(0xE01A0E1A), a(0xE62A1650), a(0x40FF8FC8), a(0x44B69CFF),
            a(0xE0FFA6D5), a(0xE0B69CFF), a(0x99FF8FB8), a(0xFFFFA6D5), a(0xFFB69CFF)),
        WidgetTheme(4, "Mono",
            a(0xE61C1C1E), a(0xE0101012), a(0xE62A2A2E), a(0x30FFFFFF), a(0x20FFFFFF),
            a(0xB0FFFFFF), a(0x60FFFFFF), a(0x90FFFFFF), a(0xFFFFFFFF), a(0xFFD0D0D6))
    )

    private fun sp(c: Context) =
        c.applicationContext.getSharedPreferences("vynora_widgets", Context.MODE_PRIVATE)

    fun currentId(c: Context) = sp(c).getInt("theme", 0).coerceIn(0, all.size - 1)
    fun current(c: Context): WidgetTheme = all[currentId(c)]
    fun set(c: Context, id: Int) = sp(c).edit().putInt("theme", id.coerceIn(0, all.size - 1)).apply()
}

// ======================================================================== statistik dengar & streak

/**
 * Mencatat lama mendengarkan per hari (di perangkat, tanpa jaringan). Satu hari dihitung
 * untuk streak bila mendengarkan minimal 1 menit. Dihidupkan oleh MediaBridge.
 */
internal object ListenStats {
    const val GOAL_MS = 60_000L
    private const val CAP_MS = 20 * 60_000L

    class Summary(
        val streak: Int,
        val best: Int,
        val todayMs: Long,
        val weekMs: LongArray,      // 7 hari, terlama -> hari ini
        val weekInitials: CharArray, // inisial hari untuk weekMs
        val totalMs: Long
    ) {
        val weekTotalMs: Long get() = weekMs.sum()
        val countedToday: Boolean get() = todayMs >= GOAL_MS
    }

    private var lastAt = 0L
    private var wasPlaying = false

    private fun sp(c: Context) =
        c.applicationContext.getSharedPreferences("vynora_stats", Context.MODE_PRIVATE)

    private fun key(cal: Calendar) = String.format(
        "%04d%02d%02d", cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH)
    )

    /** Panggil tiap state pemutar berubah dan saat tick: kredit waktu putar sejak panggilan terakhir. */
    @Synchronized
    fun tick(c: Context, playing: Boolean) {
        val now = System.currentTimeMillis()
        if (wasPlaying && lastAt > 0L) {
            val d = (now - lastAt).coerceIn(0L, CAP_MS)
            if (d >= 1000L) {
                val k = "d:" + key(Calendar.getInstance())
                val s = sp(c)
                s.edit().putLong(k, s.getLong(k, 0L) + d).apply()
            }
        }
        wasPlaying = playing
        lastAt = now
    }

    private fun dayNumber(y: Int, m: Int, d: Int): Long {
        val cal = Calendar.getInstance()
        cal.clear()
        cal.set(y, m - 1, d, 12, 0, 0)
        return Math.floorDiv(cal.timeInMillis + cal.timeZone.getOffset(cal.timeInMillis), 86_400_000L)
    }

    @Synchronized
    fun summary(c: Context): Summary {
        val days = HashMap<String, Long>()
        for ((k, v) in sp(c).all) {
            if (k.startsWith("d:") && v is Long) days[k.substring(2)] = v
        }
        val cal = Calendar.getInstance()
        val todayMs = days[key(cal)] ?: 0L

        // streak berjalan: mulai hari ini jika sudah tercatat, kalau belum mulai dari kemarin
        val back = Calendar.getInstance()
        if (todayMs < GOAL_MS) back.add(Calendar.DAY_OF_MONTH, -1)
        var streak = 0
        while ((days[key(back)] ?: 0L) >= GOAL_MS) { streak++; back.add(Calendar.DAY_OF_MONTH, -1) }

        // streak terbaik
        var best = 0
        var run = 0
        var prev = Long.MIN_VALUE
        for (k in days.keys.filter { (days[it] ?: 0L) >= GOAL_MS }.sorted()) {
            val n = dayNumber(k.substring(0, 4).toInt(), k.substring(4, 6).toInt(), k.substring(6, 8).toInt())
            run = if (prev != Long.MIN_VALUE && n == prev + 1) run + 1 else 1
            prev = n
            if (run > best) best = run
        }
        best = max(best, streak)

        val week = LongArray(7)
        val initials = CharArray(7)
        val letters = charArrayOf('M', 'S', 'S', 'R', 'K', 'J', 'S') // Min Sen Sel Rab Kam Jum Sab
        for (i in 6 downTo 0) {
            val d = Calendar.getInstance()
            d.add(Calendar.DAY_OF_MONTH, -i)
            week[6 - i] = days[key(d)] ?: 0L
            initials[6 - i] = letters[d.get(Calendar.DAY_OF_WEEK) - 1]
        }
        return Summary(streak, best, todayMs, week, initials, days.values.sum())
    }

    fun minutes(ms: Long) = (ms / 60_000L).toInt()

    fun dur(ms: Long): String {
        val m = minutes(ms)
        return if (m < 60) "$m mnt" else "${m / 60} j ${m % 60} mnt"
    }
}

// ======================================================================== provider

open class KitProvider : AppWidgetProvider() {
    override fun onEnabled(context: Context) { MediaBridge.connect(context) }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        MediaBridge.connect(context)
        KitRenderer.requestRender(0)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle?
    ) {
        MediaBridge.connect(context)
        KitRenderer.requestRender(0)
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_PLAY) {
            MediaBridge.connect(context)
            MediaBridge.togglePlay(context)
        } else super.onReceive(context, intent)
    }

    companion object { const val ACTION_PLAY = "com.hoktifyy.app.kit.PLAY" }
}

class VynoraStreakWidget : KitProvider()
class VynoraStatsWidget : KitProvider()
class VynoraClockWidget : KitProvider()
class VynoraCoverWidget : KitProvider()

// ======================================================================== renderer

internal object KitRenderer : MediaBridge.Listener {

    enum class Kind(val cls: Class<*>, val layout: Int) {
        STREAK(VynoraStreakWidget::class.java, R.layout.vynora_widget_streak),
        STATS(VynoraStatsWidget::class.java, R.layout.vynora_widget_stats),
        CLOCK(VynoraClockWidget::class.java, R.layout.vynora_widget_clock),
        COVER(VynoraCoverWidget::class.java, R.layout.vynora_widget_cover)
    }

    private val handler = Handler(Looper.getMainLooper())
    private val renderRun = Runnable { renderNow() }
    private val bgCache = HashMap<Int, Pair<String, Bitmap>>()
    private val chartCache = HashMap<Int, Pair<String, Bitmap>>()
    private val artCache = HashMap<Int, Pair<String, Bitmap>>()

    override fun onMedia(s: MediaBridge.Snapshot, changes: Int) {
        if (changes and (MediaBridge.CH_TRACK or MediaBridge.CH_PLAY or MediaBridge.CH_ART or MediaBridge.CH_SESSION) != 0) {
            requestRender(80)
        }
    }

    override fun onEnvironment() = requestRender(0)

    fun requestRender(delayMs: Long) {
        handler.removeCallbacks(renderRun)
        handler.postDelayed(renderRun, delayMs)
    }

    /** Dipanggil saat tema berubah: buang cache gambar lalu gambar ulang. */
    fun invalidate() {
        bgCache.clear(); chartCache.clear(); artCache.clear()
        requestRender(0)
        WidgetRenderer.forgetAll()
        WidgetRenderer.requestRender(0)
    }

    fun count(c: Context, k: Kind): Int =
        AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c, k.cls)).size

    private fun renderNow() {
        val c = MediaBridge.app ?: return
        handler.removeCallbacks(renderRun)
        val mgr = AppWidgetManager.getInstance(c)
        var any = false
        val screen = MediaBridge.screenOn
        if (screen) ListenStats.tick(c, MediaBridge.snapshot.playing)
        val s = MediaBridge.snapshot
        val st = ListenStats.summary(c)
        val th = WidgetThemes.current(c)
        for (k in Kind.values()) {
            for (id in mgr.getAppWidgetIds(ComponentName(c, k.cls))) {
                any = true
                if (!screen) continue
                try { renderOne(c, mgr, id, k, s, st, th) } catch (t: Throwable) {
                    Log.w("VynoraKit", "render gagal", t)
                }
            }
        }
        // menit & jam berjalan: segarkan tiap menit selama layar menyala
        if (any && screen) handler.postDelayed(renderRun, 60_000L)
    }

    // ---------------------------------------------------------------- umum

    private fun dims(c: Context, mgr: AppWidgetManager, id: Int, defW: Int, defH: Int): IntArray {
        val o = mgr.getAppWidgetOptions(id)
        val land = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        var w = o.getInt(if (land) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        var h = o.getInt(if (land) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        if (w <= 0) w = defW
        if (h <= 0) h = defH
        return intArrayOf(w, h)
    }

    private fun openApp(c: Context): PendingIntent? {
        val i = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return null
        return PendingIntent.getActivity(c, 100, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    private fun playIntent(c: Context, k: Kind): PendingIntent =
        PendingIntent.getBroadcast(
            c, 300 + k.ordinal, Intent(c, k.cls).setAction(KitProvider.ACTION_PLAY),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

    private fun background(
        c: Context, id: Int, tag: String, wPx: Int, hPx: Int, dens: Float, sc: Float, th: WidgetTheme
    ): Bitmap {
        val key = tag + "|" + wPx + "x" + hPx + "|t" + th.id
        bgCache[id]?.takeIf { it.first == key }?.let { return it.second }
        val b = Glass.widgetBackground(wPx, hPx, 26f * dens * sc, 1.4f * dens * sc, null, th.accent, th)
        bgCache[id] = Pair(key, b)
        return b
    }

    private fun bindCommon(c: Context, v: RemoteViews) {
        openApp(c)?.let { v.setOnClickPendingIntent(R.id.w_root, it) }
    }

    private fun renderOne(
        c: Context, mgr: AppWidgetManager, id: Int, k: Kind,
        s: MediaBridge.Snapshot, st: ListenStats.Summary, th: WidgetTheme
    ) {
        val dens = c.resources.displayMetrics.density
        val v = RemoteViews(c.packageName, k.layout)
        when (k) {
            Kind.STREAK -> renderStreak(c, mgr, id, v, st, th, dens)
            Kind.STATS -> renderStats(c, mgr, id, v, st, th, dens)
            Kind.CLOCK -> renderClock(c, mgr, id, v, s, st, th, dens)
            Kind.COVER -> renderCover(c, mgr, id, v, s, th, dens)
        }
        bindCommon(c, v)
        if (k == Kind.CLOCK || k == Kind.COVER) {
            val has = s.hasSession
            v.setOnClickPendingIntent(R.id.w_play, if (has) playIntent(c, k) else openApp(c))
        }
        mgr.updateAppWidget(id, v)
    }

    // ---------------------------------------------------------------- streak

    private fun renderStreak(
        c: Context, mgr: AppWidgetManager, id: Int, v: RemoteViews,
        st: ListenStats.Summary, th: WidgetTheme, dens: Float
    ) {
        val d = dims(c, mgr, id, 110, 110)
        val wDp = d[0]; val hDp = d[1]
        val sc = min(1f, 640f / max(wDp * dens, hDp * dens))
        val wPx = max(64, (wDp * dens * sc).toInt())
        val hPx = max(64, (hDp * dens * sc).toInt())
        v.setImageViewBitmap(R.id.w_bg, background(c, id, "streak", wPx, hPx, dens, sc, th))

        val active = st.streak > 0
        v.setInt(R.id.w_flame, "setColorFilter", if (active) th.accent else 0x66FFFFFF)
        v.setTextViewText(R.id.w_num, st.streak.toString())
        v.setTextColor(R.id.w_num, if (active) 0xFFFFFFFF.toInt() else 0x99FFFFFF.toInt())
        v.setTextViewText(R.id.w_unit, if (active) "hari beruntun" else "belum ada streak")
        v.setTextViewText(
            R.id.w_sub,
            when {
                st.countedToday -> "Hari ini " + ListenStats.dur(st.todayMs)
                active -> "Putar lagu hari ini agar api tetap menyala"
                else -> "Putar lagu 1 menit untuk memulai"
            }
        )

        val showChart = hDp >= 120
        v.setViewVisibility(R.id.w_chart, if (showChart) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.w_sub, if (hDp >= 100) View.VISIBLE else View.GONE)
        if (showChart) {
            val cw = max(48, ((wDp - 28) * dens * sc).toInt())
            val ch = max(24, (30f * dens * sc).toInt())
            val key = "dots|" + cw + "x" + ch + "|t" + th.id + "|" + st.weekMs.joinToString(",") { (it >= ListenStats.GOAL_MS).toString() } +
                String(st.weekInitials)
            var b = chartCache[id]?.takeIf { it.first == key }?.second
            if (b == null) {
                b = drawDots(cw, ch, st, th, dens * sc)
                chartCache[id] = Pair(key, b)
            }
            v.setImageViewBitmap(R.id.w_chart, b)
        }
    }

    private fun drawDots(w: Int, h: Int, st: ListenStats.Summary, th: WidgetTheme, u: Float): Bitmap {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER; textSize = 9f * u; typeface = Typeface.DEFAULT_BOLD
            color = 0x99FFFFFF.toInt()
        }
        val r = min(w / 7f * 0.30f, h * 0.30f)
        val cy = r + 1f * u
        for (i in 0 until 7) {
            val cx = w * (i + 0.5f) / 7f
            val done = st.weekMs[i] >= ListenStats.GOAL_MS
            if (done) {
                p.style = Paint.Style.FILL
                p.shader = LinearGradient(cx - r, cy - r, cx + r, cy + r, th.accent, th.accent2, Shader.TileMode.CLAMP)
                cv.drawCircle(cx, cy, r, p)
                p.shader = null
            } else {
                p.style = Paint.Style.STROKE
                p.strokeWidth = 1.4f * u
                p.color = 0x55FFFFFF
                cv.drawCircle(cx, cy, r - 0.7f * u, p)
            }
            if (i == 6) {
                p.style = Paint.Style.STROKE
                p.strokeWidth = 1.2f * u
                p.color = th.accent
                cv.drawCircle(cx, cy, r + 2.6f * u, p)
            }
            tp.color = if (i == 6) 0xFFFFFFFF.toInt() else 0x99FFFFFF.toInt()
            cv.drawText(st.weekInitials[i].toString(), cx, h - 1.5f * u, tp)
        }
        return bmp
    }

    // ---------------------------------------------------------------- statistik

    private fun renderStats(
        c: Context, mgr: AppWidgetManager, id: Int, v: RemoteViews,
        st: ListenStats.Summary, th: WidgetTheme, dens: Float
    ) {
        val d = dims(c, mgr, id, 250, 110)
        val wDp = d[0]; val hDp = d[1]
        val sc = min(1f, 640f / max(wDp * dens, hDp * dens))
        val wPx = max(64, (wDp * dens * sc).toInt())
        val hPx = max(64, (hDp * dens * sc).toInt())
        v.setImageViewBitmap(R.id.w_bg, background(c, id, "stats", wPx, hPx, dens, sc, th))

        v.setTextViewText(R.id.w_num, ListenStats.minutes(st.todayMs).toString())
        v.setTextViewText(R.id.w_sub, "Minggu ini " + ListenStats.dur(st.weekTotalMs))
        v.setTextViewText(R.id.w_pill, if (st.streak > 0) "${st.streak} hari" else "Mulai streak")
        v.setInt(R.id.w_flame, "setColorFilter", if (st.streak > 0) th.accent else 0x66FFFFFF)

        val cw = max(64, ((wDp - 28) * 0.52f * dens * sc).toInt())
        val ch = max(48, ((hDp - 28) * dens * sc).toInt())
        val key = "bars|" + cw + "x" + ch + "|t" + th.id + "|" + st.weekMs.joinToString(",") { (it / 60_000L).toString() } +
            String(st.weekInitials)
        var b = chartCache[id]?.takeIf { it.first == key }?.second
        if (b == null) {
            b = drawBars(cw, ch, st, th, dens * sc)
            chartCache[id] = Pair(key, b)
        }
        v.setImageViewBitmap(R.id.w_chart, b)
    }

    private fun drawBars(w: Int, h: Int, st: ListenStats.Summary, th: WidgetTheme, u: Float): Bitmap {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textAlign = Paint.Align.CENTER; textSize = 9f * u; typeface = Typeface.DEFAULT_BOLD
        }
        val labelH = 14f * u
        val top = 4f * u
        val baseY = h - labelH
        val avail = baseY - top
        val maxMs = max(st.weekMs.maxOrNull() ?: 0L, 10 * 60_000L).toFloat()
        val slot = w / 7f
        val bw = slot * 0.52f
        for (i in 0 until 7) {
            val cx = slot * (i + 0.5f)
            val frac = (st.weekMs[i] / maxMs).coerceIn(0f, 1f)
            val bh = max(bw, avail * frac)
            val rect = RectF(cx - bw / 2f, baseY - bh, cx + bw / 2f, baseY)
            val rad = bw / 2f
            if (i == 6) {
                p.shader = LinearGradient(0f, rect.top, 0f, rect.bottom, th.accent, th.accent2, Shader.TileMode.CLAMP)
            } else {
                p.shader = null
                p.color = if (st.weekMs[i] > 0) 0x66FFFFFF else 0x26FFFFFF
            }
            cv.drawRoundRect(rect, rad, rad, p)
            p.shader = null
            tp.color = if (i == 6) 0xFFFFFFFF.toInt() else 0x88FFFFFF.toInt()
            cv.drawText(st.weekInitials[i].toString(), cx, h - 2f * u, tp)
        }
        return bmp
    }

    // ---------------------------------------------------------------- jam + pemutar mini

    private fun renderClock(
        c: Context, mgr: AppWidgetManager, id: Int, v: RemoteViews,
        s: MediaBridge.Snapshot, st: ListenStats.Summary, th: WidgetTheme, dens: Float
    ) {
        val d = dims(c, mgr, id, 250, 110)
        val wDp = d[0]; val hDp = d[1]
        val sc = min(1f, 640f / max(wDp * dens, hDp * dens))
        val wPx = max(64, (wDp * dens * sc).toInt())
        val hPx = max(64, (hDp * dens * sc).toInt())
        v.setImageViewBitmap(R.id.w_bg, background(c, id, "clock", wPx, hPx, dens, sc, th))

        v.setTextViewText(R.id.w_pill, if (st.streak > 0) "${st.streak}" else "0")
        v.setInt(R.id.w_flame, "setColorFilter", if (st.streak > 0) th.accent else 0x66FFFFFF)
        v.setViewVisibility(R.id.w_streak_box, if (wDp >= 200) View.VISIBLE else View.GONE)

        val has = s.hasSession
        v.setTextViewText(R.id.w_title, if (has) s.title else "Vynora")
        v.setTextViewText(R.id.w_artist, if (has) s.artist.ifEmpty { "Artis tidak diketahui" } else "Ketuk untuk memutar musik")
        v.setImageViewResource(R.id.w_play, if (s.playing) R.drawable.ic_vy_pause else R.drawable.ic_vy_play)
        v.setInt(R.id.w_play, "setColorFilter", Glass.INK)
        v.setViewVisibility(R.id.w_eq, if (has && s.playing) View.VISIBLE else View.GONE)

        val art = s.art
        val artPx = (40f * dens).toInt().coerceIn(64, 192)
        if (art != null) {
            val key = s.trackKey + "|" + art.hashCode() + "|" + artPx
            var r = artCache[id]?.takeIf { it.first == key }?.second
            if (r == null) {
                r = Glass.roundedArt(art, artPx, 0.28f)
                artCache[id] = Pair(key, r)
            }
            v.setImageViewBitmap(R.id.w_art, r)
        } else {
            v.setImageViewResource(R.id.w_art, R.drawable.vynora_art_placeholder)
        }
    }

    // ---------------------------------------------------------------- sampul penuh

    private fun renderCover(
        c: Context, mgr: AppWidgetManager, id: Int, v: RemoteViews,
        s: MediaBridge.Snapshot, th: WidgetTheme, dens: Float
    ) {
        val d = dims(c, mgr, id, 110, 110)
        val wDp = d[0]; val hDp = d[1]
        val sc = min(1f, 640f / max(wDp * dens, hDp * dens))
        val wPx = max(64, (wDp * dens * sc).toInt())
        val hPx = max(64, (hDp * dens * sc).toInt())

        val key = "cover|" + s.trackKey + "|" + (s.art?.hashCode() ?: 0) + "|" + wPx + "x" + hPx + "|t" + th.id
        var bg = bgCache[id]?.takeIf { it.first == key }?.second
        if (bg == null) {
            bg = drawCoverCard(wPx, hPx, 26f * dens * sc, 1.4f * dens * sc, s.art, th)
            bgCache[id] = Pair(key, bg)
        }
        v.setImageViewBitmap(R.id.w_bg, bg)

        val has = s.hasSession
        v.setTextViewText(R.id.w_title, if (has) s.title else "Vynora")
        v.setTextViewText(R.id.w_artist, if (has) s.artist.ifEmpty { "Artis tidak diketahui" } else "Ketuk untuk memutar")
        v.setImageViewResource(R.id.w_play, if (s.playing) R.drawable.ic_vy_pause else R.drawable.ic_vy_play)
        v.setInt(R.id.w_play, "setColorFilter", Glass.INK)
        v.setViewVisibility(R.id.w_eq, if (has && s.playing) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.w_artist, if (hDp >= 100) View.VISIBLE else View.GONE)
    }

    /** Sampul memenuhi widget, gelap di bawah agar teks terbaca, tepi kaca bergradien. */
    private fun drawCoverCard(w: Int, h: Int, radius: Float, strokePx: Float, art: Bitmap?, th: WidgetTheme): Bitmap {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val cv = Canvas(bmp)
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val clip = Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) }
        val p = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        cv.save()
        cv.clipPath(clip)
        if (art != null) {
            val side = min(art.width, art.height)
            val sx = (art.width - side) / 2
            val sy = (art.height - side) / 2
            // isi penuh (center-crop) pada rasio widget
            val ar = w.toFloat() / h.toFloat()
            val srcW: Int; val srcH: Int
            if (ar >= 1f) { srcW = side; srcH = (side / ar).toInt().coerceAtLeast(1) } else { srcH = side; srcW = (side * ar).toInt().coerceAtLeast(1) }
            val l = sx + (side - srcW) / 2
            val t = sy + (side - srcH) / 2
            cv.drawBitmap(art, android.graphics.Rect(l, t, l + srcW, t + srcH), rect, p)
        } else {
            p.shader = LinearGradient(0f, 0f, w.toFloat(), h.toFloat(), intArrayOf(th.bg1, th.bg2, th.bg3), floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP)
            cv.drawRect(rect, p)
            p.shader = null
        }
        // gelapkan bagian bawah untuk teks
        p.shader = LinearGradient(0f, h * 0.30f, 0f, h.toFloat(), 0x00000000, 0xCC000000.toInt(), Shader.TileMode.CLAMP)
        cv.drawRect(rect, p)
        p.shader = LinearGradient(0f, 0f, 0f, h * 0.35f, 0x55000000, 0x00000000, Shader.TileMode.CLAMP)
        cv.drawRect(rect, p)
        p.shader = null
        cv.restore()

        val sp = Paint(Paint.ANTI_ALIAS_FLAG)
        sp.style = Paint.Style.STROKE
        sp.strokeWidth = strokePx
        sp.shader = LinearGradient(0f, 0f, w.toFloat(), h.toFloat(), intArrayOf(th.s1, th.s2, th.s3, th.s1), floatArrayOf(0f, 0.38f, 0.7f, 1f), Shader.TileMode.CLAMP)
        val half = strokePx / 2f
        cv.drawRoundRect(RectF(half, half, w - half, h - half), radius - half, radius - half, sp)
        return bmp
    }
}
