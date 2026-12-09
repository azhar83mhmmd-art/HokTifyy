package com.hoktifyy.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import kotlin.math.max
import kotlin.math.min

/** Widget Streak: hari beruntun mendengarkan + 7 hari terakhir. Data dibaca dari penyimpanan lokal. */
class StreakWidget : AppWidgetProvider() {
    override fun onEnabled(context: Context) { MediaBridge.connect(context) }
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        MediaBridge.connect(context)
        StatRenderer.renderAll(context)
    }
    override fun onAppWidgetOptionsChanged(
        context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle?
    ) { StatRenderer.renderAll(context) }
}

/** Widget Hari Ini: cincin target menit, jumlah lagu, grafik 7 hari. */
class TodayWidget : AppWidgetProvider() {
    override fun onEnabled(context: Context) { MediaBridge.connect(context) }
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        MediaBridge.connect(context)
        StatRenderer.renderAll(context)
    }
    override fun onAppWidgetOptionsChanged(
        context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle?
    ) { StatRenderer.renderAll(context) }
}

/** Widget Sampul: cover memenuhi kartu dengan kontrol play dan next. */
class VynoraCoverWidget : AppWidgetProvider() {
    override fun onEnabled(context: Context) { MediaBridge.connect(context) }
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        MediaBridge.connect(context)
        WidgetRenderer.requestRender(0)
    }
    override fun onAppWidgetOptionsChanged(
        context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle?
    ) { WidgetRenderer.requestRender(0) }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            VynoraWidget.ACTION_PLAY -> { MediaBridge.connect(context); MediaBridge.togglePlay(context) }
            VynoraWidget.ACTION_NEXT -> { MediaBridge.connect(context); MediaBridge.next(context) }
            else -> super.onReceive(context, intent)
        }
    }
}

internal object WidgetSize {
    /** Ukuran widget dalam dp (portrait: lebar min / tinggi maks; landscape: sebaliknya). */
    fun of(c: Context, mgr: AppWidgetManager, id: Int): Pair<Int, Int> {
        val opt = mgr.getAppWidgetOptions(id)
        val land = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        var w = opt.getInt(
            if (land) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        var h = opt.getInt(
            if (land) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        if (w <= 0) w = 250
        if (h <= 0) h = 110
        return Pair(w, h)
    }

    /** Skala piksel agar bitmap tidak melebihi batas memori RemoteViews. */
    fun scale(c: Context, wDp: Int, hDp: Int): Float {
        val dens = c.resources.displayMetrics.density
        return dens * min(1f, 720f / max(wDp * dens, hDp * dens))
    }

    fun openApp(c: Context): PendingIntent? {
        val i = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return null
        return PendingIntent.getActivity(c, 100, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }
}

internal object StatRenderer {
    fun renderAll(c: Context) {
        val mgr = AppWidgetManager.getInstance(c)
        val streakIds = mgr.getAppWidgetIds(ComponentName(c, StreakWidget::class.java))
        val todayIds = mgr.getAppWidgetIds(ComponentName(c, TodayWidget::class.java))
        if (streakIds.isEmpty() && todayIds.isEmpty()) return
        val sum = StatsStore.summary(c)
        for (id in streakIds) draw(c, mgr, id, true, sum)
        for (id in todayIds) draw(c, mgr, id, false, sum)
    }

    private fun draw(c: Context, mgr: AppWidgetManager, id: Int, streak: Boolean, sum: StatsStore.Summary) {
        val (wDp, hDp) = WidgetSize.of(c, mgr, id)
        val u = WidgetSize.scale(c, wDp, hDp)
        val w = max(64, (wDp * u).toInt())
        val h = max(64, (hDp * u).toInt())
        val bmp = if (streak) StatCards.streak(w, h, u, sum) else StatCards.today(w, h, u, sum)
        val v = RemoteViews(c.packageName, R.layout.vynora_widget_image)
        v.setImageViewBitmap(R.id.w_img, bmp)
        v.setContentDescription(
            R.id.w_img,
            if (streak) "Streak mendengarkan " + sum.streak + " hari"
            else "Hari ini " + (sum.todaySeconds / 60L) + " dari " + sum.goalMinutes + " menit"
        )
        val open = WidgetSize.openApp(c)
        if (open != null) v.setOnClickPendingIntent(R.id.w_root, open)
        mgr.updateAppWidget(id, v)
    }
}

internal object CoverRenderer {
    fun renderAll(c: Context, mgr: AppWidgetManager, ids: IntArray, s: MediaBridge.Snapshot) {
        for (id in ids) {
            val (wDp, hDp) = WidgetSize.of(c, mgr, id)
            val u = WidgetSize.scale(c, wDp, hDp)
            val w = max(64, (wDp * u).toInt())
            val h = max(64, (hDp * u).toInt())
            val v = RemoteViews(c.packageName, R.layout.vynora_widget_cover)
            v.setImageViewBitmap(R.id.w_bg, Surfaces.coverBackground(c, w, h, 26f * u, 1.4f * u, s.art))
            val has = s.hasSession
            v.setTextViewText(R.id.w_title, if (has) s.title else "Vynora")
            v.setTextViewText(R.id.w_artist,
                if (has) s.artist.ifEmpty { "Artis tidak diketahui" } else "Ketuk untuk memutar musik")
            v.setViewVisibility(R.id.w_eq, if (has && s.playing) View.VISIBLE else View.GONE)
            v.setImageViewResource(R.id.w_play, if (s.playing) R.drawable.ic_vy_pause else R.drawable.ic_vy_play)
            v.setInt(R.id.w_play, "setColorFilter", Glass.INK)
            v.setViewVisibility(R.id.w_next, if (wDp >= 150) View.VISIBLE else View.GONE)
            val open = WidgetSize.openApp(c)
            if (open != null) v.setOnClickPendingIntent(R.id.w_root, open)
            v.setOnClickPendingIntent(R.id.w_play, if (has) bcast(c, VynoraWidget.ACTION_PLAY, 12) else open)
            v.setOnClickPendingIntent(R.id.w_next, if (has) bcast(c, VynoraWidget.ACTION_NEXT, 13) else open)
            mgr.updateAppWidget(id, v)
        }
    }

    private fun bcast(c: Context, action: String, rc: Int): PendingIntent =
        PendingIntent.getBroadcast(
            c, rc, Intent(c, VynoraCoverWidget::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
}
