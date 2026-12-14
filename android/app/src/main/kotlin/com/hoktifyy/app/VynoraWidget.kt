package com.hoktifyy.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import kotlin.math.max
import kotlin.math.min

/** Provider widget layar utama. Semua data datang dari MediaBridge (MediaSession audio_service). */
class VynoraWidget : AppWidgetProvider() {

    override fun onEnabled(context: Context) {
        MediaBridge.connect(context)
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        MediaBridge.connect(context)
        WidgetRenderer.requestRender(0)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle?
    ) {
        WidgetRenderer.forget(appWidgetId)
        MediaBridge.connect(context)
        WidgetRenderer.requestRender(0)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        appWidgetIds.forEach { WidgetRenderer.forget(it) }
    }

    override fun onDisabled(context: Context) {
        WidgetRenderer.shutdown()
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_PREV -> { MediaBridge.connect(context); MediaBridge.prev(context) }
            ACTION_PLAY -> { MediaBridge.connect(context); MediaBridge.togglePlay(context) }
            ACTION_NEXT -> { MediaBridge.connect(context); MediaBridge.next(context) }
            else -> super.onReceive(context, intent)
        }
    }

    companion object {
        const val ACTION_PREV = "com.hoktifyy.app.widget.PREV"
        const val ACTION_PLAY = "com.hoktifyy.app.widget.PLAY"
        const val ACTION_NEXT = "com.hoktifyy.app.widget.NEXT"

        /** Dipertahankan agar MainActivity lama tetap kompatibel. */
        fun connect(context: Context) = MediaBridge.connect(context)
    }
}

internal object WidgetRenderer : MediaBridge.Listener {
    private enum class Kind { COMPACT, MEDIUM, LARGE }

    private val handler = Handler(Looper.getMainLooper())
    private val kinds = HashMap<Int, Kind>()
    private val bgCache = HashMap<Int, Pair<String, Bitmap>>()
    private val artCache = HashMap<Int, Pair<String, Bitmap>>()
    private val renderRun = Runnable { renderNow() }
    private val tickRun = Runnable { tick() }

    override fun onMedia(s: MediaBridge.Snapshot, changes: Int) = requestRender(60)
    override fun onEnvironment() = requestRender(0)

    /** Gabungkan banyak callback beruntun jadi satu render (hindari refresh berlebihan). */
    fun requestRender(delayMs: Long) {
        handler.removeCallbacks(renderRun)
        handler.postDelayed(renderRun, delayMs)
    }

    fun forget(id: Int) {
        kinds.remove(id); bgCache.remove(id); artCache.remove(id)
    }

    fun shutdown() {
        handler.removeCallbacks(renderRun)
        handler.removeCallbacks(tickRun)
        kinds.clear(); bgCache.clear(); artCache.clear()
    }

    private fun layoutFor(k: Kind) = when (k) {
        Kind.COMPACT -> R.layout.vynora_widget_compact
        Kind.MEDIUM -> R.layout.vynora_widget
        Kind.LARGE -> R.layout.vynora_widget_large
    }

    private fun ids(c: Context, mgr: AppWidgetManager) =
        mgr.getAppWidgetIds(ComponentName(c, VynoraWidget::class.java))

    private fun renderNow() {
        val c = MediaBridge.app ?: return
        val mgr = AppWidgetManager.getInstance(c)
        val players = ids(c, mgr)
        val covers = mgr.getAppWidgetIds(ComponentName(c, VynoraCoverWidget::class.java))
        val stats = mgr.getAppWidgetIds(ComponentName(c, StreakWidget::class.java)).size +
            mgr.getAppWidgetIds(ComponentName(c, TodayWidget::class.java)).size
        if (players.isEmpty() && covers.isEmpty() && stats == 0) { shutdown(); return }
        if (!MediaBridge.screenOn) { handler.removeCallbacks(tickRun); return }
        val s = MediaBridge.snapshot
        for (id in players) {
            try { renderOne(c, mgr, id, s) } catch (t: Throwable) { Log.w("VynoraWidget", "render gagal", t) }
        }
        try { CoverRenderer.renderAll(c, mgr, covers, s) } catch (t: Throwable) { Log.w("VynoraWidget", "sampul gagal", t) }
        if (stats > 0) {
            try { StatRenderer.renderAll(c) } catch (t: Throwable) { Log.w("VynoraWidget", "statistik gagal", t) }
        }
        scheduleTick(s)
    }

    private fun renderOne(c: Context, mgr: AppWidgetManager, id: Int, s: MediaBridge.Snapshot) {
        val opt = mgr.getAppWidgetOptions(id)
        val land = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        var wDp = opt.getInt(
            if (land) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        var hDp = opt.getInt(
            if (land) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        if (wDp <= 0) wDp = 250
        if (hDp <= 0) hDp = 110

        val kind = when {
            hDp < 100 || (wDp < 230 && hDp < 150) -> Kind.COMPACT
            hDp >= 215 || wDp < 230 -> Kind.LARGE
            else -> Kind.MEDIUM
        }
        kinds[id] = kind
        val dens = c.resources.displayMetrics.density
        val v = RemoteViews(c.packageName, layoutFor(kind))

        // --- latar kaca: dibuat sekali per (lagu, ukuran), bukan tiap refresh
        val sc = min(1f, 720f / max(wDp * dens, hDp * dens))
        val wPx = max(64, (wDp * dens * sc).toInt())
        val hPx = max(64, (hDp * dens * sc).toInt())
        val bgKey = s.trackKey + "|" + (s.art?.hashCode() ?: 0) + "|" + wPx + "x" + hPx
        var bg = bgCache[id]?.takeIf { it.first == bgKey }?.second
        if (bg == null) {
            val accent = s.art?.let { Glass.dominant(it) } ?: Glass.CYAN
            bg = Glass.widgetBackground(wPx, hPx, 26f * dens * sc, 1.4f * dens * sc, s.art, accent)
            bgCache[id] = Pair(bgKey, bg)
        }
        v.setImageViewBitmap(R.id.w_bg, bg)
        // transparansi latar kaca (diatur di Pengaturan > Dynamic Island dan widget)
        val wp = c.applicationContext.getSharedPreferences("vynora_island", Context.MODE_PRIVATE)
        val bgAlpha = wp.getInt("widget_bg_alpha", 100).coerceIn(20, 100)
        v.setInt(R.id.w_bg, "setImageAlpha", bgAlpha * 255 / 100)
        // tinta warna di atas kaca (0 = otomatis dari cover)
        val tint = wp.getInt("widget_tint", 0)
        v.setInt(R.id.w_bg, "setColorFilter", if (tint == 0) 0 else ((tint and 0x00FFFFFF) or 0x59000000))

        // --- cover bulat
        val artDp = when (kind) {
            Kind.COMPACT -> 36f
            Kind.MEDIUM -> 84f
            Kind.LARGE -> (min(wDp - 32f, hDp - 140f)).coerceIn(80f, 200f)
        }
        val artPx = (artDp * dens).toInt().coerceIn(96, 384)
        val art = s.art
        if (art != null) {
            val key = s.trackKey + "|" + art.hashCode() + "|" + artPx
            var r = artCache[id]?.takeIf { it.first == key }?.second
            if (r == null) {
                r = Glass.roundedArt(art, artPx, if (kind == Kind.COMPACT) 0.28f else 0.22f)
                artCache[id] = Pair(key, r)
            }
            v.setImageViewBitmap(R.id.w_art, r)
        } else {
            v.setImageViewResource(R.id.w_art, R.drawable.vynora_art_placeholder)
        }

        // --- teks & indikator
        val has = s.hasSession
        v.setTextViewText(R.id.w_title, if (has) s.title else "Vynora")
        v.setTextViewText(R.id.w_artist,
            if (has) s.artist.ifEmpty { "Artis tidak diketahui" } else "Ketuk untuk memutar musik")
        v.setViewVisibility(R.id.w_eq, if (has && s.playing) View.VISIBLE else View.GONE)
        v.setImageViewResource(R.id.w_play, if (s.playing) R.drawable.ic_vy_pause else R.drawable.ic_vy_play)
        v.setInt(R.id.w_play, "setColorFilter", Glass.INK)

        // --- progres: Chronometer jalan sendiri di launcher, bar disegarkan berkala
        val pos = if (has) s.positionNow() else 0L
        val permille = if (has && s.durationMs > 0) (pos * 1000L / s.durationMs).toInt() else 0
        v.setProgressBar(R.id.w_progress, 1000, permille, false)
        if (kind != Kind.COMPACT) {
            v.setChronometer(R.id.w_chrono, SystemClock.elapsedRealtime() - pos, null, has && s.playing)
            v.setTextViewText(R.id.w_duration, if (has && s.durationMs > 0) Fmt.time(s.durationMs) else "--:--")
        } else {
            v.setViewVisibility(R.id.w_progress, if (hDp >= 56) View.VISIBLE else View.GONE)
            v.setViewVisibility(R.id.w_prev, if (wDp >= 260) View.VISIBLE else View.GONE)
        }

        // --- tombol: saat belum ada sesi, membuka aplikasi
        val open = openApp(c)
        if (open != null) v.setOnClickPendingIntent(R.id.w_root, open)
        v.setOnClickPendingIntent(R.id.w_prev, if (has) bcast(c, VynoraWidget.ACTION_PREV, 1) else open)
        v.setOnClickPendingIntent(R.id.w_play, if (has) bcast(c, VynoraWidget.ACTION_PLAY, 2) else open)
        v.setOnClickPendingIntent(R.id.w_next, if (has) bcast(c, VynoraWidget.ACTION_NEXT, 3) else open)

        mgr.updateAppWidget(id, v)
    }

    private fun bcast(c: Context, action: String, rc: Int): PendingIntent =
        PendingIntent.getBroadcast(
            c, rc, Intent(c, VynoraWidget::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

    private fun openApp(c: Context): PendingIntent? {
        val i = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return null
        return PendingIntent.getActivity(c, 100, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    // ------------------------------------------------------------------ tick progres (hanya saat memutar & layar menyala)

    private fun scheduleTick(s: MediaBridge.Snapshot) {
        handler.removeCallbacks(tickRun)
        if (s.hasSession && s.playing && s.durationMs > 0 && MediaBridge.screenOn) {
            handler.postDelayed(tickRun, 4000)
        }
    }

    private fun tick() {
        val c = MediaBridge.app ?: return
        val s = MediaBridge.snapshot
        if (!s.playing || !MediaBridge.screenOn || s.durationMs <= 0) return
        if (Build.VERSION.SDK_INT < 26) { renderNow(); return }
        val mgr = AppWidgetManager.getInstance(c)
        val permille = (s.positionNow() * 1000L / s.durationMs).toInt().coerceIn(0, 1000)
        for (id in ids(c, mgr)) {
            val k = kinds[id] ?: continue
            val pv = RemoteViews(c.packageName, layoutFor(k))
            pv.setProgressBar(R.id.w_progress, 1000, permille, false)
            try { mgr.partiallyUpdateAppWidget(id, pv) } catch (_: Throwable) {}
        }
        scheduleTick(s)
    }
}
