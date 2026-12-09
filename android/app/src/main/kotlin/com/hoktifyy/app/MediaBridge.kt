package com.hoktifyy.app

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadata
import android.media.browse.MediaBrowser
import android.media.session.MediaController
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.LruCache
import android.view.KeyEvent
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Satu-satunya jembatan ke MediaSession milik audio_service (pemutar yang sama dengan aplikasi).
 * Widget dan Dynamic Island hanya MEMBACA state dari sini dan MENGIRIM kontrol lewat sini,
 * jadi tidak ada audio player kedua dan semuanya otomatis sinkron.
 */
internal object MediaBridge {
    const val CH_TRACK = 1
    const val CH_PLAY = 2
    const val CH_ART = 4
    const val CH_POS = 8
    const val CH_SESSION = 16

    data class Snapshot(
        val hasSession: Boolean = false,
        val title: String = "",
        val artist: String = "",
        val trackKey: String = "",
        val art: Bitmap? = null,
        val durationMs: Long = 0L,
        val positionMs: Long = 0L,
        val updatedAt: Long = 0L,
        val speed: Float = 1f,
        val playing: Boolean = false,
        val buffering: Boolean = false
    ) {
        fun positionNow(): Long {
            var p = positionMs
            if (playing && updatedAt > 0L) {
                p += ((SystemClock.elapsedRealtime() - updatedAt) * speed).toLong()
            }
            val max = if (durationMs > 0L) durationMs else Long.MAX_VALUE
            return p.coerceIn(0L, max)
        }
    }

    interface Listener {
        fun onMedia(s: Snapshot, changes: Int)
        fun onEnvironment() {}
    }

    private val main = Handler(Looper.getMainLooper())
    private val listeners = LinkedHashSet<Listener>()
    private var browser: MediaBrowser? = null
    private var controller: MediaController? = null
    private var connecting = false
    private var screenReceiver: BroadcastReceiver? = null
    private var lastRaw: Bitmap? = null
    private var lastScaled: Bitmap? = null
    private var loadingUri: String? = null
    private val artCache = LruCache<String, Bitmap>(6)
    private val io by lazy { Executors.newSingleThreadExecutor() }

    var app: Context? = null
        private set
    @Volatile var snapshot: Snapshot = Snapshot()
        private set
    @Volatile var screenOn: Boolean = true
        private set
    @Volatile var appForeground: Boolean = false
        private set

    // ------------------------------------------------------------------ koneksi

    fun connect(context: Context) {
        val ctx = context.applicationContext
        if (Looper.myLooper() != Looper.getMainLooper()) { main.post { connect(ctx) }; return }
        app = ctx
        registerScreenReceiver(ctx)
        addListener(WidgetRenderer)
        addListener(KitRenderer)
        if (controller != null || connecting) return
        try {
            connecting = true
            val service = ComponentName(ctx, "com.ryanheise.audioservice.AudioService")
            val b = MediaBrowser(ctx, service, object : MediaBrowser.ConnectionCallback() {
                override fun onConnected() {
                    connecting = false
                    val token = browser?.sessionToken ?: return
                    val c = MediaController(ctx, token)
                    controller = c
                    c.registerCallback(callback, main)
                    refresh()
                }

                override fun onConnectionFailed() {
                    connecting = false
                    releaseBrowser()
                }

                override fun onConnectionSuspended() {
                    detachController()
                    publish(Snapshot())
                }
            }, null)
            browser = b
            b.connect()
        } catch (_: Throwable) {
            connecting = false
            browser = null
        }
    }

    private val callback = object : MediaController.Callback() {
        override fun onMetadataChanged(metadata: MediaMetadata?) = refresh()
        override fun onPlaybackStateChanged(state: PlaybackState?) = refresh()
        override fun onSessionDestroyed() {
            detachController()
            releaseBrowser()
            publish(Snapshot())
        }
    }

    private fun detachController() {
        try { controller?.unregisterCallback(callback) } catch (_: Throwable) {}
        controller = null
    }

    private fun releaseBrowser() {
        try { browser?.disconnect() } catch (_: Throwable) {}
        browser = null
    }

    // ------------------------------------------------------------------ state

    private fun refresh() {
        val c = controller
        if (c == null) { publish(Snapshot()); return }
        val m = c.metadata
        val st = c.playbackState
        if (m == null && st == null) { publish(Snapshot()); return }

        val title = m?.getString(MediaMetadata.METADATA_KEY_TITLE)
            ?: m?.getString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE) ?: ""
        val artist = m?.getString(MediaMetadata.METADATA_KEY_ARTIST)
            ?: m?.getString(MediaMetadata.METADATA_KEY_DISPLAY_SUBTITLE) ?: ""
        val duration = m?.getLong(MediaMetadata.METADATA_KEY_DURATION) ?: 0L
        val uri = m?.getString(MediaMetadata.METADATA_KEY_ALBUM_ART_URI)
            ?: m?.getString(MediaMetadata.METADATA_KEY_ART_URI)
            ?: m?.getString(MediaMetadata.METADATA_KEY_DISPLAY_ICON_URI) ?: ""
        val trackKey = (m?.getString(MediaMetadata.METADATA_KEY_MEDIA_ID) ?: "") + "|" + title + "|" + artist + "|" + uri

        var art: Bitmap? = null
        val raw = m?.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
            ?: m?.getBitmap(MediaMetadata.METADATA_KEY_ART)
            ?: m?.getBitmap(MediaMetadata.METADATA_KEY_DISPLAY_ICON)
        if (raw != null) {
            if (raw !== lastRaw) { lastRaw = raw; lastScaled = Glass.scaleDown(raw, 512) }
            art = lastScaled
        } else if (uri.isNotEmpty()) {
            art = artCache.get(uri)
            if (art == null) loadArt(uri, trackKey)
        }

        val state = st?.state ?: PlaybackState.STATE_NONE
        val live = state != PlaybackState.STATE_NONE && state != PlaybackState.STATE_STOPPED &&
            state != PlaybackState.STATE_ERROR
        val pos = st?.position ?: 0L
        publish(
            Snapshot(
                hasSession = live && title.isNotEmpty(),
                title = title, artist = artist, trackKey = trackKey, art = art,
                durationMs = duration.coerceAtLeast(0L),
                positionMs = if (pos < 0L) 0L else pos,
                updatedAt = st?.lastPositionUpdateTime ?: 0L,
                speed = st?.playbackSpeed ?: 1f,
                playing = state == PlaybackState.STATE_PLAYING,
                buffering = state == PlaybackState.STATE_BUFFERING || state == PlaybackState.STATE_CONNECTING
            )
        )
    }

    private fun publish(next: Snapshot) {
        val old = snapshot
        var ch = 0
        if (next.hasSession != old.hasSession) ch = ch or CH_SESSION or CH_TRACK or CH_PLAY
        if (next.trackKey != old.trackKey) ch = ch or CH_TRACK
        if (next.playing != old.playing || next.buffering != old.buffering) ch = ch or CH_PLAY
        if (next.art !== old.art) ch = ch or CH_ART
        if (next.positionMs != old.positionMs || next.updatedAt != old.updatedAt ||
            next.durationMs != old.durationMs || next.speed != old.speed) ch = ch or CH_POS
        snapshot = next
        app?.let { ListenStats.tick(it, next.playing) }
        if (ch == 0) return
        for (l in ArrayList(listeners)) {
            try { l.onMedia(next, ch) } catch (_: Throwable) {}
        }
        if (next.hasSession) app?.let { IslandService.ensureRunning(it) }
    }

    // ------------------------------------------------------------------ cover dari URI (cadangan)

    private fun loadArt(uri: String, key: String) {
        if (loadingUri == uri) return
        loadingUri = uri
        val ctx = app ?: return
        io.execute {
            val bmp = try { decode(ctx, uri) } catch (_: Throwable) { null }
            main.post {
                loadingUri = null
                if (bmp != null) {
                    artCache.put(uri, bmp)
                    if (snapshot.trackKey == key) refresh()
                }
            }
        }
    }

    private fun decode(ctx: Context, uri: String): Bitmap? {
        val u = Uri.parse(uri)
        val bytes: ByteArray = when (u.scheme) {
            "http", "https" -> {
                val con = URL(uri).openConnection() as HttpURLConnection
                con.connectTimeout = 6000
                con.readTimeout = 6000
                try { con.inputStream.use { it.readBytes() } } finally { con.disconnect() }
            }
            "file" -> java.io.File(u.path ?: return null).readBytes()
            else -> ctx.contentResolver.openInputStream(u)?.use { it.readBytes() } ?: return null
        }
        if (bytes.size > 8_000_000) return null
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, o)
        var s = 1
        while (o.outWidth / s > 1024 || o.outHeight / s > 1024) s *= 2
        val full = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = s })
            ?: return null
        return Glass.scaleDown(full, 512)
    }

    // ------------------------------------------------------------------ listener & lingkungan

    fun addListener(l: Listener) {
        if (!listeners.add(l)) return
        try { l.onMedia(snapshot, CH_TRACK or CH_PLAY or CH_ART or CH_POS or CH_SESSION) } catch (_: Throwable) {}
    }

    fun removeListener(l: Listener) { listeners.remove(l) }

    private fun notifyEnv() {
        for (l in ArrayList(listeners)) {
            try { l.onEnvironment() } catch (_: Throwable) {}
        }
    }

    fun setAppForeground(ctx: Context, fg: Boolean) {
        app = ctx.applicationContext
        if (appForeground == fg) return
        appForeground = fg
        notifyEnv()
        if (!fg) app?.let { IslandService.ensureRunning(it) }
    }

    private fun registerScreenReceiver(ctx: Context) {
        if (screenReceiver != null) return
        try {
            screenOn = (ctx.getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        } catch (_: Throwable) {}
        val r = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) {
                screenOn = i.action == Intent.ACTION_SCREEN_ON
                notifyEnv()
                if (screenOn) refresh()
            }
        }
        try {
            ctx.registerReceiver(r, IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_SCREEN_OFF)
            })
            screenReceiver = r
        } catch (_: Throwable) {}
    }

    // ------------------------------------------------------------------ kontrol

    fun togglePlay(ctx: Context) {
        val c = controller
        if (c != null) { if (snapshot.playing) c.transportControls.pause() else c.transportControls.play() }
        else sendKey(ctx, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE)
    }

    fun next(ctx: Context) {
        val c = controller
        if (c != null) c.transportControls.skipToNext() else sendKey(ctx, KeyEvent.KEYCODE_MEDIA_NEXT)
    }

    fun prev(ctx: Context) {
        val c = controller
        if (c != null) c.transportControls.skipToPrevious() else sendKey(ctx, KeyEvent.KEYCODE_MEDIA_PREVIOUS)
    }

    fun seekTo(ms: Long) { controller?.transportControls?.seekTo(ms) }

    /** Cadangan bila belum terhubung: kirim tombol media ke receiver audio_service. */
    private fun sendKey(ctx: Context, code: Int) {
        val a = ctx.applicationContext
        for (action in intArrayOf(KeyEvent.ACTION_DOWN, KeyEvent.ACTION_UP)) {
            val i = Intent(Intent.ACTION_MEDIA_BUTTON)
                .setComponent(ComponentName(a, "com.ryanheise.audioservice.MediaButtonReceiver"))
                .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(action, code))
            try { a.sendBroadcast(i) } catch (_: Throwable) {}
        }
    }
}
