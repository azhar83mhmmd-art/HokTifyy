package com.vynora.island

import android.animation.ValueAnimator
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.view.animation.LinearInterpolator
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import java.net.URL
import kotlin.math.PI
import kotlin.math.sin

/**
 * Kapsul "Dynamic Island" yang tampil di atas aplikasi lain lewat
 * WindowManager (TYPE_APPLICATION_OVERLAY, izin SYSTEM_ALERT_WINDOW).
 * Renderer sederhana: semua warna & ukuran sudah dihitung di sisi Flutter.
 */
class VynoraIslandOverlay(private val ctx: Context) {

    private val wm = ctx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val main = Handler(Looper.getMainLooper())
    private val density = ctx.resources.displayMetrics.density

    private var root: FrameLayout? = null
    private var params: WindowManager.LayoutParams? = null
    private val s = HashMap<String, Any?>()

    private var expanded = false
    private var lastToken: String? = null
    private var cover: Bitmap? = null
    private var coverLoadedFor: String? = null
    private val collapseRunnable = Runnable { expanded = false; render() }

    /** Dipanggil saat tombol di kartu ditekan: "playPause" | "next" | "prev". */
    var onAction: ((String) -> Unit)? = null

    private fun dp(v: Number): Int = (v.toFloat() * density).toInt()
    private fun int(k: String): Int = (s[k] as? Number)?.toInt() ?: 0
    private fun dbl(k: String): Double = (s[k] as? Number)?.toDouble() ?: 0.0
    private fun bool(k: String): Boolean = s[k] as? Boolean ?: false
    private fun str(k: String): String = s[k] as? String ?: ""

    fun canDraw(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(ctx)

    fun update(map: Map<String, Any?>) {
        main.post {
            s.putAll(map)
            val token = str("trackToken")
            val changed = lastToken != null && lastToken != token
            lastToken = token
            if (changed && bool("flashOnChange") && !bool("foreground")) {
                expanded = true
                scheduleCollapse(3500)
            }
            loadCoverIfNeeded()
            render()
        }
    }

    fun remove() {
        main.post { removeNow() }
    }

    private fun removeNow() {
        main.removeCallbacks(collapseRunnable)
        root?.let { runCatching { wm.removeViewImmediate(it) } }
        root = null
        params = null
    }

    private fun shouldShow(): Boolean {
        if (!bool("enabled") || bool("foreground") || !bool("hasTrack") || !canDraw()) return false
        if (!bool("playing") && str("onPause") == "hide") return false
        return true
    }

    private fun scheduleCollapse(ms: Long) {
        main.removeCallbacks(collapseRunnable)
        main.postDelayed(collapseRunnable, ms)
    }

    private fun render() {
        if (!shouldShow()) {
            removeNow()
            return
        }
        val first = root == null
        if (first) {
            root = FrameLayout(ctx)
            params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
                else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT,
            ).apply { gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL }
        }
        val p = params!!
        p.y = dp(dbl("topDp"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (bool("blur")) {
                p.flags = p.flags or WindowManager.LayoutParams.FLAG_BLUR_BEHIND
                p.blurBehindRadius = dp(24)
            } else {
                p.flags = p.flags and WindowManager.LayoutParams.FLAG_BLUR_BEHIND.inv()
                p.blurBehindRadius = 0
            }
        }
        val r = root!!
        r.removeAllViews()
        val content = if (expanded) buildCard() else buildCapsule()
        r.addView(content)
        if (first) {
            runCatching { wm.addView(r, p) }
            if (bool("animate")) animateIn(content)
        } else {
            runCatching { wm.updateViewLayout(r, p) }
            if (bool("animate")) animateIn(content, 160)
        }
    }

    private fun animateIn(v: View, duration: Long = 240) {
        v.alpha = 0f
        v.scaleX = 0.88f
        v.scaleY = 0.88f
        v.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(duration).start()
    }

    private fun makeBg(radiusDp: Float): GradientDrawable {
        val bg = int("bg")
        val bg2 = int("bg2")
        return GradientDrawable().apply {
            if (bg2 != 0) {
                orientation = GradientDrawable.Orientation.LEFT_RIGHT
                colors = intArrayOf(bg, bg2)
            } else {
                setColor(bg)
            }
            cornerRadius = radiusDp * density
            setStroke(dp(1), int("stroke"))
        }
    }

    private fun coverView(sizeDp: Int): View {
        val size = dp(sizeDp)
        val shape = str("coverShape")
        val radius = when (shape) {
            "circle" -> size / 2f
            "soft" -> size * 0.3f
            else -> size * 0.18f
        }
        return ImageView(ctx).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            layoutParams = LinearLayout.LayoutParams(size, size)
            val b = cover
            if (b != null) setImageBitmap(b) else setBackgroundColor(Color.argb(90, 128, 128, 128))
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setRoundRect(0, 0, view.width, view.height, radius)
                }
            }
            clipToOutline = true
        }
    }

    private fun buildCapsule(): View {
        val h = dbl("heightDp")
        val shrink = !bool("playing") && str("onPause") == "shrink"
        val w = if (shrink) h + 14 else dbl("widthDp")
        val pad = 5
        val row = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(pad), 0, dp(if (shrink) pad else 14), 0)
            background = makeBg(dbl("cornerDp").toFloat())
            layoutParams = FrameLayout.LayoutParams(dp(w), dp(h))
            elevation = dp(6).toFloat()
        }
        row.addView(coverView((h - pad * 2).toInt()))
        if (!shrink) {
            row.addView(View(ctx), LinearLayout.LayoutParams(0, 1, 1f))
            row.addView(WaveformView(ctx, int("accent"), bool("playing"), bool("animate")))
        }
        row.setOnClickListener {
            when (str("touch")) {
                "openApp" -> openApp()
                "playPause" -> onAction?.invoke("playPause")
                else -> {
                    expanded = true
                    scheduleCollapse(7000)
                    render()
                }
            }
        }
        row.setOnLongClickListener { openApp(); true }
        return row
    }

    private fun buildCard(): View {
        val fg = int("fg")
        val showControls = str("card") == "card"
        val screenW = ctx.resources.displayMetrics.widthPixels
        val width = minOf(dp(320), screenW - dp(24))
        val col = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(14), dp(14), dp(if (showControls) 8 else 14))
            background = makeBg(26f)
            layoutParams = FrameLayout.LayoutParams(width, FrameLayout.LayoutParams.WRAP_CONTENT)
            elevation = dp(8).toFloat()
        }
        val top = LinearLayout(ctx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        top.addView(coverView(56))
        val texts = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
                .apply { marginStart = dp(12); marginEnd = dp(8) }
        }
        texts.addView(TextView(ctx).apply {
            text = str("title")
            setTextColor(fg)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        })
        texts.addView(TextView(ctx).apply {
            text = str("artist")
            setTextColor((fg and 0x00FFFFFF) or (0xB3 shl 24))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        })
        top.addView(texts)
        top.addView(WaveformView(ctx, int("accent"), bool("playing"), bool("animate")))
        top.setOnClickListener { expanded = false; main.removeCallbacks(collapseRunnable); render() }
        col.addView(top)

        if (showControls) {
            val controls = LinearLayout(ctx).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            fun btn(icon: Int, action: String): ImageButton = ImageButton(ctx).apply {
                setImageResource(icon)
                setColorFilter(fg)
                setBackgroundColor(Color.TRANSPARENT)
                layoutParams = LinearLayout.LayoutParams(dp(56), dp(48))
                setOnClickListener {
                    onAction?.invoke(action)
                    scheduleCollapse(7000)
                }
            }
            controls.addView(btn(android.R.drawable.ic_media_previous, "prev"))
            controls.addView(
                btn(
                    if (bool("playing")) android.R.drawable.ic_media_pause
                    else android.R.drawable.ic_media_play,
                    "playPause",
                ),
            )
            controls.addView(btn(android.R.drawable.ic_media_next, "next"))
            col.addView(controls)
        }
        return col
    }

    private fun openApp() {
        val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        ctx.startActivity(i)
        expanded = false
        render()
    }

    private fun loadCoverIfNeeded() {
        val url = str("coverUrl")
        if (url.isEmpty() || url == coverLoadedFor) return
        coverLoadedFor = url
        Thread {
            val bmp = runCatching { decode(url) }.getOrNull()
            main.post {
                if (coverLoadedFor == url) {
                    cover = bmp
                    render()
                }
            }
        }.start()
    }

    private fun decode(url: String): Bitmap? {
        val raw: Bitmap? = when {
            url.startsWith("http") ->
                URL(url).openStream().use { BitmapFactory.decodeStream(it) }
            url.startsWith("content:") ->
                ctx.contentResolver.openInputStream(Uri.parse(url))?.use { BitmapFactory.decodeStream(it) }
            url.startsWith("file:") -> BitmapFactory.decodeFile(Uri.parse(url).path)
            else -> BitmapFactory.decodeFile(url)
        }
        return raw?.let { Bitmap.createScaledBitmap(it, 192, 192, true) }
    }
}

/** Waveform 5 batang; bergerak hanya saat musik diputar. */
private class WaveformView(
    ctx: Context,
    color: Int,
    private val playing: Boolean,
    private val animate: Boolean,
) : View(ctx) {
    private val d = ctx.resources.displayMetrics.density
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
    private val bars = 5
    private val barW = 3 * d
    private val gap = 2.2f * d
    private val anim = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 1100
        repeatCount = ValueAnimator.INFINITE
        interpolator = LinearInterpolator()
        addUpdateListener { invalidate() }
    }

    override fun onMeasure(w: Int, h: Int) {
        setMeasuredDimension(((bars * barW) + (bars - 1) * gap).toInt(), (18 * d).toInt())
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        if (playing && animate) anim.start()
    }

    override fun onDetachedFromWindow() {
        anim.cancel()
        super.onDetachedFromWindow()
    }

    override fun onDraw(c: Canvas) {
        val running = playing && animate
        val t = if (running) anim.animatedFraction else 0f
        for (i in 0 until bars) {
            val f = if (running) 0.3f + 0.7f * (0.5f + 0.5f * sin(t * 2 * PI + i * 1.15).toFloat()) else 0.3f
            val bh = height * f
            val x = i * (barW + gap)
            val top = (height - bh) / 2f
            c.drawRoundRect(RectF(x, top, x + barW, top + bh), barW, barW, paint)
        }
    }
}
