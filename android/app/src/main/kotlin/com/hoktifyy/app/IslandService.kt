package com.hoktifyy.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.PixelFormat
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.WindowInsets
import android.view.WindowManager
import kotlin.math.max

internal object IslandPrefs {
    private fun sp(c: Context): SharedPreferences =
        c.applicationContext.getSharedPreferences("vynora_island", Context.MODE_PRIVATE)

    fun enabled(c: Context) = sp(c).getBoolean("enabled", false)
    fun setEnabled(c: Context, v: Boolean) = sp(c).edit().putBoolean("enabled", v).apply()
    fun offsetDp(c: Context) = sp(c).getInt("offset_dp", 0)
    fun setOffset(c: Context, v: Int) = sp(c).edit().putInt("offset_dp", v.coerceIn(-8, 48)).apply()

    /** 0 = sembunyi 8 dtk setelah dijeda, 1 = 30 dtk, 2 = selalu tampil selama ada sesi. */
    fun pauseMode(c: Context) = sp(c).getInt("pause_mode", 0)
    fun setPauseMode(c: Context, v: Int) = sp(c).edit().putInt("pause_mode", v.coerceIn(0, 2)).apply()
    fun pauseDelayMs(c: Context): Long = when (pauseMode(c)) { 0 -> 8_000L; 1 -> 30_000L; else -> -1L }

    /** Izin tampil di atas aplikasi lain; sebelum Android 6 diberikan saat instal. */
    fun canDraw(c: Context) = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c)
}

/**
 * Menampung jendela overlay Dynamic Island. Tidak ada player di sini: semua data dan kontrol
 * lewat MediaBridge. Layanan hanya hidup saat ada sesi musik, aplikasi di latar belakang,
 * fitur dinyalakan pengguna, dan izin overlay diberikan.
 */
internal class IslandService : Service(), MediaBridge.Listener, IslandView.Host {

    companion object {
        const val ACTION_PREVIEW = "com.hoktifyy.app.island.PREVIEW"
        const val ACTION_REFRESH = "com.hoktifyy.app.island.REFRESH"
        @Volatile var running = false

        fun ensureRunning(c: Context) {
            val app = c.applicationContext
            if (running) return
            if (!IslandPrefs.enabled(app) || !IslandPrefs.canDraw(app)) return
            if (!MediaBridge.snapshot.hasSession || MediaBridge.appForeground) return
            startSafe(app, null)
        }

        fun stop(c: Context) {
            try { c.applicationContext.stopService(Intent(c.applicationContext, IslandService::class.java)) } catch (_: Throwable) {}
        }

        fun refresh(c: Context) {
            if (running) startSafe(c.applicationContext, ACTION_REFRESH) else ensureRunning(c)
        }

        fun preview(c: Context): Boolean {
            val app = c.applicationContext
            if (!IslandPrefs.canDraw(app)) return false
            return startSafe(app, ACTION_PREVIEW)
        }

        private fun startSafe(app: Context, action: String?): Boolean = try {
            val i = Intent(app, IslandService::class.java)
            if (action != null) i.action = action
            app.startService(i)
            true
        } catch (t: Throwable) {
            Log.w("VynoraIsland", "tidak bisa memulai layanan", t)
            false
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var wm: WindowManager
    private var island: IslandView? = null
    private var attached = false
    private var userDismissed = false
    private var pausedHidden = false
    private var previewUntil = 0L
    private var demoSnap: MediaBridge.Snapshot? = null

    private val pauseHide = Runnable {
        if (island?.expanded == true) { handler.postDelayed(pauseHideAgain, 4000); return@Runnable }
        pausedHidden = true
        evaluate()
    }
    private val pauseHideAgain: Runnable = object : Runnable {
        override fun run() {
            pauseHide.run()
        }
    }
    private val idleStop = Runnable { removeNow(); stopSelf() }
    private val previewEnd = Runnable { demoSnap = null; evaluate() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = true
        wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        MediaBridge.connect(this)
        MediaBridge.addListener(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PREVIEW -> {
                previewUntil = SystemClock.elapsedRealtime() + 6000
                demoSnap = MediaBridge.Snapshot(
                    hasSession = true, title = "Dynamic Island Vynora", artist = "Pratinjau tampilan",
                    trackKey = "demo", durationMs = 200_000L, positionMs = 64_000L,
                    updatedAt = SystemClock.elapsedRealtime(), playing = true
                )
                userDismissed = false
                handler.removeCallbacks(previewEnd)
                handler.postDelayed(previewEnd, 6100)
                evaluate()
            }
            ACTION_REFRESH -> {
                val v = island
                if (v != null && attached) {
                    try { wm.updateViewLayout(v, params()) } catch (_: Throwable) {}
                }
                evaluate()
            }
            else -> evaluate()
        }
        return START_NOT_STICKY
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val v = island ?: return
        v.computeSizes()
        if (attached) try { wm.updateViewLayout(v, params()) } catch (_: Throwable) {}
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        MediaBridge.removeListener(this)
        removeNow()
        running = false
        super.onDestroy()
    }

    // ------------------------------------------------------------------ keputusan tampil/sembunyi

    override fun onMedia(s: MediaBridge.Snapshot, changes: Int) {
        if (changes and MediaBridge.CH_TRACK != 0 && s.hasSession) userDismissed = false
        if (changes and MediaBridge.CH_PLAY != 0 && s.playing) { userDismissed = false; pausedHidden = false }
        if (changes and (MediaBridge.CH_TRACK or MediaBridge.CH_PLAY or MediaBridge.CH_SESSION) != 0) {
            handler.removeCallbacks(pauseHide)
            handler.removeCallbacks(pauseHideAgain)
            pausedHidden = false
            val pd = IslandPrefs.pauseDelayMs(this)
            if (pd > 0 && s.hasSession && !s.playing && !s.buffering) handler.postDelayed(pauseHide, pd)
        }
        evaluate(changes)
    }

    override fun onEnvironment() {
        island?.setScreenOn(MediaBridge.screenOn)
        evaluate()
    }

    private fun previewActive() = SystemClock.elapsedRealtime() < previewUntil

    private fun evaluate(changes: Int = 0) {
        val preview = previewActive()
        if (!IslandPrefs.canDraw(this) || (!IslandPrefs.enabled(this) && !preview)) {
            removeNow(); stopSelf(); return
        }
        val s = snapshot()
        val show = preview || (s.hasSession && !MediaBridge.appForeground && !userDismissed && !pausedHidden)
        if (show) showOrUpdate(s, changes) else hide()
        handler.removeCallbacks(idleStop)
        if (!s.hasSession && !preview) handler.postDelayed(idleStop, 15_000)
    }

    private fun showOrUpdate(s: MediaBridge.Snapshot, changes: Int) {
        var v = island
        if (v == null) {
            v = IslandView(this, this)
            island = v
            v.setScreenOn(MediaBridge.screenOn)
            v.bind(s, MediaBridge.CH_TRACK or MediaBridge.CH_ART, true)
            v.computeSizes()
        }
        if (!attached) {
            try {
                wm.addView(v, params())
                attached = true
                v.playIn()
            } catch (t: Throwable) {
                Log.w("VynoraIsland", "overlay ditolak sistem", t)
                island = null
                stopSelf()
            }
        } else if (v.hiding) {
            v.cancelHide()
            v.bind(s, changes, false)
            v.playIn()
        } else {
            v.bind(s, changes, false)
        }
    }

    private fun hide() {
        val v = island ?: return
        if (!attached || v.hiding) return
        v.playOut { removeNow() }
    }

    private fun removeNow() {
        val v = island ?: return
        try { if (attached) wm.removeViewImmediate(v) } catch (_: Throwable) {}
        attached = false
        v.release()
        island = null
    }

    // ------------------------------------------------------------------ jendela

    @Suppress("DEPRECATION")
    private fun params(): WindowManager.LayoutParams {
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else WindowManager.LayoutParams.TYPE_PHONE
        val flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
            type, flags, PixelFormat.TRANSLUCENT
        )
        lp.gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
        lp.y = topY()
        lp.title = "VynoraIsland"
        if (Build.VERSION.SDK_INT >= 30) {
            lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        } else if (Build.VERSION.SDK_INT >= 28) {
            lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        return lp
    }

    /** Pusatkan kapsul di bar status; pengguna bisa menggeser lewat pengaturan (offset). */
    private fun topY(): Int {
        val d = resources.displayMetrics.density
        val pad = IslandView.PAD_DP * d
        val pill = IslandView.COMPACT_H_DP * d
        val yPill = max(4f * d, (statusBarPx() - pill) / 2f) + IslandPrefs.offsetDp(this) * d
        return (max(0f, yPill) - pad).toInt()
    }

    private fun statusBarPx(): Float {
        val d = resources.displayMetrics.density
        try {
            if (Build.VERSION.SDK_INT >= 30) {
                val i = wm.currentWindowMetrics.windowInsets
                    .getInsetsIgnoringVisibility(WindowInsets.Type.statusBars() or WindowInsets.Type.displayCutout())
                if (i.top > 0) return i.top.toFloat()
            }
        } catch (_: Throwable) {}
        val id = resources.getIdentifier("status_bar_height", "dimen", "android")
        return if (id > 0) resources.getDimensionPixelSize(id).toFloat() else 24f * d
    }

    // ------------------------------------------------------------------ Host (aksi dari kapsul)

    override fun snapshot(): MediaBridge.Snapshot = demoSnap?.takeIf { previewActive() && !MediaBridge.snapshot.hasSession }
        ?: MediaBridge.snapshot

    private fun isDemo() = demoSnap != null && previewActive() && !MediaBridge.snapshot.hasSession

    override fun onPrev() { if (!isDemo()) MediaBridge.prev(this) }
    override fun onToggle() { if (!isDemo()) MediaBridge.togglePlay(this) }
    override fun onNext() { if (!isDemo()) MediaBridge.next(this) }
    override fun onSeek(ms: Long) { if (!isDemo()) MediaBridge.seekTo(ms) }

    override fun onOpenApp() {
        try {
            val i = packageManager.getLaunchIntentForPackage(packageName) ?: return
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            startActivity(i)
        } catch (t: Throwable) {
            Log.w("VynoraIsland", "gagal membuka aplikasi", t)
        }
    }

    override fun onDismiss() {
        userDismissed = true
        evaluate()
    }
}
