package com.hoktifyy.app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.SurfaceTexture
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.MediaPlayer
import android.util.TypedValue
import android.view.Gravity
import android.view.Surface
import android.view.TextureView
import android.view.ViewGroup
import android.view.animation.PathInterpolator
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Animasi masuk aplikasi: memutar vynora_intro.webm di atas tampilan Flutter, lalu memudar.
 * Latar video transparan didecode sebagai hitam, jadi hasilnya logo putih di atas hitam polos.
 * Ketuk untuk melewati. Dilewati bila animasi sistem dimatikan.
 */
internal class IntroOverlay(private val activity: Activity) {
    private var root: FrameLayout? = null
    private var player: MediaPlayer? = null
    private var done = false
    private var onDone: (() -> Unit)? = null
    private var videoW = 720
    private var videoH = 1600

    fun show(onDone: () -> Unit) {
        this.onDone = onDone
        val r = FrameLayout(activity)
        r.setBackgroundColor(Color.BLACK)
        r.isClickable = true
        val tv = TextureView(activity)
        r.addView(tv, FrameLayout.LayoutParams(-1, -1))
        r.setOnClickListener { finish() }
        tv.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(st: SurfaceTexture, w: Int, h: Int) { start(tv, st) }
            override fun onSurfaceTextureSizeChanged(st: SurfaceTexture, w: Int, h: Int) { fit(tv) }
            override fun onSurfaceTextureDestroyed(st: SurfaceTexture): Boolean { release(); return true }
            override fun onSurfaceTextureUpdated(st: SurfaceTexture) {}
        }
        r.elevation = 1000f
        activity.addContentView(r, ViewGroup.LayoutParams(-1, -1))
        root = r
        r.postDelayed({ finish() }, 6000)
    }

    private fun start(tv: TextureView, st: SurfaceTexture) {
        try {
            val mp = MediaPlayer()
            player = mp
            val afd = activity.resources.openRawResourceFd(R.raw.vynora_intro)
            mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            mp.setSurface(Surface(st))
            mp.setVolume(0f, 0f)
            mp.setOnVideoSizeChangedListener { _, w, h ->
                if (w > 0 && h > 0) { videoW = w; videoH = h; fit(tv) }
            }
            mp.setOnPreparedListener { it.start() }
            mp.setOnCompletionListener { finish() }
            mp.setOnErrorListener { _, _, _ -> finish(); true }
            mp.prepareAsync()
        } catch (_: Throwable) {
            finish()
        }
    }

    /** TextureView meregangkan video ke seluruh layar; matriks ini mengembalikan rasio aslinya. */
    private fun fit(tv: TextureView) {
        val vw = tv.width.toFloat()
        val vh = tv.height.toFloat()
        if (vw <= 0f || vh <= 0f) return
        val va = videoW.toFloat() / videoH
        val ra = vw / vh
        val m = Matrix()
        if (ra > va) m.setScale(va / ra, 1f, vw / 2f, vh / 2f)
        else m.setScale(1f, ra / va, vw / 2f, vh / 2f)
        tv.setTransform(m)
    }

    private fun finish() {
        if (done) return
        done = true
        val r = root
        if (r == null) { release(); onDone?.invoke(); return }
        r.animate().alpha(0f).setDuration(380).withEndAction {
            (r.parent as? ViewGroup)?.removeView(r)
            release()
            onDone?.invoke()
        }.start()
    }

    private fun release() {
        try { player?.release() } catch (_: Throwable) {}
        player = null
    }
}

/** Kartu pengantar satu kali supaya pengaturan Dynamic Island & Widget mudah ditemukan. */
internal object Promo {
    private const val FLAG = "promo_v1"

    fun maybeShow(a: Activity) {
        val sp = a.getSharedPreferences("vynora_island", Context.MODE_PRIVATE)
        if (sp.getBoolean(FLAG, false)) return
        val d = a.resources.displayMetrics.density
        fun dp(v: Float) = (v * d).toInt()

        val wrap = FrameLayout(a)
        val card = LinearLayout(a)
        card.orientation = LinearLayout.VERTICAL
        card.setPadding(dp(20f), dp(18f), dp(20f), dp(16f))
        card.background = GradientDrawable().apply {
            setCornerRadius(dp(26f).toFloat())
            setColor(0xE6141A1E.toInt())
            setStroke(dp(1f), 0x40FFFFFF)
        }

        fun label(txt: String, size: Float, color: Int, bold: Boolean): TextView {
            val t = TextView(a)
            t.text = txt
            t.setTextSize(TypedValue.COMPLEX_UNIT_SP, size)
            t.setTextColor(color)
            t.typeface = Typeface.create(if (bold) "sans-serif-medium" else "sans-serif", Typeface.NORMAL)
            return t
        }

        card.addView(label("Baru: Dynamic Island & Widget", 16f, Glass.WHITE, true))
        val body = label("Kapsul musik melayang dan 4 widget layar utama, termasuk streak. Atur sekarang.", 12.5f, 0xBFFFFFFF.toInt(), false)
        card.addView(body, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6f) })

        val row = LinearLayout(a)
        row.gravity = Gravity.END or Gravity.CENTER_VERTICAL
        val later = label("Nanti", 13.5f, 0xB3FFFFFF.toInt(), true)
        later.setPadding(dp(14f), dp(10f), dp(14f), dp(10f))
        val go = label("Atur sekarang", 13.5f, Glass.INK, true)
        go.setPadding(dp(18f), dp(10f), dp(18f), dp(10f))
        go.background = GradientDrawable().apply {
            setOrientation(GradientDrawable.Orientation.LEFT_RIGHT)
            setColors(intArrayOf(0xFFFFFFFF.toInt(), 0xFFE3E8E6.toInt()))
            setCornerRadius(dp(20f).toFloat())
        }
        row.addView(later)
        row.addView(go)
        card.addView(row, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12f) })
        wrap.addView(card, FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM).apply {
            setMargins(dp(16f), 0, dp(16f), dp(28f))
        })

        fun dismiss() {
            sp.edit().putBoolean(FLAG, true).apply()
            card.animate().alpha(0f).translationY(dp(40f).toFloat()).setDuration(260).withEndAction {
                (wrap.parent as? ViewGroup)?.removeView(wrap)
            }.start()
        }
        later.setOnClickListener { dismiss() }
        go.setOnClickListener {
            dismiss()
            a.startActivity(Intent(a, HomeSettingsActivity::class.java))
        }

        a.addContentView(wrap, ViewGroup.LayoutParams(-1, -1))
        wrap.isClickable = false
        card.alpha = 0f
        card.translationY = dp(60f).toFloat()
        card.animate().alpha(1f).translationY(0f).setDuration(480)
            .setInterpolator(PathInterpolator(0.34f, 1.3f, 0.64f, 1f)).start()
    }
}
