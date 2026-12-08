package com.hoktifyy.app

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.view.MotionEvent
import android.view.View
import android.view.animation.DecelerateInterpolator
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** Cover album bersudut bulat dengan crossfade + zoom halus saat lagu berganti. */
internal class ArtView(context: Context, private val radiusDp: Float) : View(context) {
    private val d = resources.displayMetrics.density
    private var cur: Bitmap? = null
    private var prev: Bitmap? = null
    private var t = 1f
    private var anim: ValueAnimator? = null
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = 0x24FFFFFF }
    private val path = Path()
    private val dst = RectF()
    private val src = Rect()
    private val note = context.getDrawable(R.drawable.ic_vy_note)?.mutate()
    private val ph = Paint(Paint.ANTI_ALIAS_FLAG)

    fun setArt(b: Bitmap?, animate: Boolean) {
        if (b === cur) return
        prev = cur
        cur = b
        anim?.cancel()
        if (!animate || !Motion.enabled(context)) { t = 1f; prev = null; invalidate(); return }
        t = 0f
        anim = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 380
            interpolator = DecelerateInterpolator()
            addUpdateListener { t = it.animatedValue as Float; invalidate() }
            addListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(a: Animator) { prev = null; invalidate() }
            })
            start()
        }
    }

    override fun onSizeChanged(w: Int, h: Int, ow: Int, oh: Int) {
        ph.shader = LinearGradient(
            0f, 0f, w.toFloat(), h.toFloat(), 0xCCB69CFF.toInt(), 0xCC8FE8FF.toInt(), Shader.TileMode.CLAMP
        )
        line.strokeWidth = d
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val r = radiusDp * d
        path.rewind()
        path.addRoundRect(0f, 0f, w, h, r, r, Path.Direction.CW)
        canvas.save()
        canvas.clipPath(path)
        if (t < 1f && prev != null) drawOne(canvas, prev, 255, 1f)
        if (t < 1f) drawOne(canvas, cur, (255 * t).toInt(), 0.9f + 0.1f * t)
        else drawOne(canvas, cur, 255, 1f)
        canvas.restore()
        canvas.drawRoundRect(0.5f, 0.5f, w - 0.5f, h - 0.5f, r, r, line)
    }

    private fun drawOne(c: Canvas, b: Bitmap?, alpha: Int, scale: Float) {
        val w = width.toFloat()
        val h = height.toFloat()
        c.save()
        c.scale(scale, scale, w / 2f, h / 2f)
        if (b == null) {
            ph.alpha = alpha
            c.drawRect(0f, 0f, w, h, ph)
            note?.let {
                val s = (min(w, h) * 0.46f).toInt()
                val l = ((w - s) / 2f).toInt()
                val tp = ((h - s) / 2f).toInt()
                it.setBounds(l, tp, l + s, tp + s)
                it.alpha = alpha
                it.draw(c)
            }
        } else {
            val side = min(b.width, b.height)
            val sx = (b.width - side) / 2
            val sy = (b.height - side) / 2
            src.set(sx, sy, sx + side, sy + side)
            dst.set(0f, 0f, w, h)
            paint.alpha = alpha
            c.drawBitmap(b, src, dst, paint)
        }
        c.restore()
    }

    override fun onDetachedFromWindow() {
        anim?.cancel()
        super.onDetachedFromWindow()
    }
}

/** Equalizer: hanya beranimasi saat benar-benar memutar, terlihat, dan layar menyala. */
internal class EqualizerView(context: Context, private val bars: Int) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    private var level = 0.16f
    private var playing = false
    private var running = false
    private var u = 0.35f
    private var driver: ValueAnimator? = null
    private var levelAnim: ValueAnimator? = null
    private var topColor = Glass.CYAN
    private val freq = intArrayOf(3, 5, 4, 6, 2, 5)
    private val phase = floatArrayOf(0f, 1.9f, 3.4f, 5.1f, 0.7f, 2.6f)

    fun setAccent(c: Int) { topColor = c; rebuild(); invalidate() }

    fun setPlaying(p: Boolean) {
        if (playing == p) return
        playing = p
        levelAnim?.cancel()
        val to = if (p) 1f else 0.16f
        if (!Motion.enabled(context) || !isAttachedToWindow) { level = to; invalidate(); sync(); return }
        levelAnim = ValueAnimator.ofFloat(level, to).apply {
            duration = 320
            addUpdateListener { level = it.animatedValue as Float; invalidate() }
            start()
        }
        sync()
    }

    fun setRunning(r: Boolean) {
        if (running == r) return
        running = r
        sync()
    }

    private fun sync() {
        val need = running && playing && isAttachedToWindow
        if (need && driver == null) {
            driver = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 1600
                repeatCount = ValueAnimator.INFINITE
                interpolator = LinearInterpolator()
                addUpdateListener { u = it.animatedValue as Float; invalidate() }
                start()
            }
        } else if (!need && driver != null) {
            driver?.cancel()
            driver = null
        }
    }

    private fun rebuild() {
        if (height > 0) paint.shader = LinearGradient(0f, 0f, 0f, height.toFloat(), topColor, Glass.VIOLET, Shader.TileMode.CLAMP)
    }

    override fun onSizeChanged(w: Int, h: Int, ow: Int, oh: Int) = rebuild()
    override fun onAttachedToWindow() { super.onAttachedToWindow(); sync() }
    override fun onDetachedFromWindow() {
        driver?.cancel(); driver = null
        levelAnim?.cancel()
        super.onDetachedFromWindow()
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        val bw = w / (bars * 1.6f - 0.6f)
        val gap = bw * 0.6f
        for (i in 0 until bars) {
            val ang = (2f * PI.toFloat()) * (freq[i % freq.size] * u) + phase[i % phase.size]
            val f = 0.5f + 0.5f * sin(ang)
            val amp = ((0.22f + 0.78f * f) * level).coerceIn(0.1f, 1f)
            val bh = max(bw, h * amp)
            val x = i * (bw + gap)
            rect.set(x, (h - bh) / 2f, x + bw, (h + bh) / 2f)
            canvas.drawRoundRect(rect, bw / 2f, bw / 2f, paint)
        }
    }
}

/** Bar progres dengan glow; bisa digeser untuk seek. */
@SuppressLint("ClickableViewAccessibility")
internal class SeekBarView(context: Context) : View(context) {
    private val d = resources.displayMetrics.density
    private val track = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0x38FFFFFF }
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val thumb = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Glass.WHITE }
    private val glow = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rect = RectF()
    private var fraction = 0f
    private var dragging = false
    var accent: Int = Glass.CYAN
        set(v) { field = v; invalidate() }
    var onChange: ((f: Float, dragging: Boolean, ended: Boolean) -> Unit)? = null

    fun setProgress(f: Float) {
        if (dragging) return
        fraction = f.coerceIn(0f, 1f)
        invalidate()
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val cy = height / 2f
        val th = 4f * d
        val padX = 6f * d
        val len = w - 2 * padX
        rect.set(padX, cy - th / 2, padX + len, cy + th / 2)
        canvas.drawRoundRect(rect, th / 2, th / 2, track)
        val fx = padX + len * fraction
        if (fx > padX) {
            fill.shader = LinearGradient(padX, 0f, max(fx, padX + 1f), 0f, accent, Glass.VIOLET, Shader.TileMode.CLAMP)
            rect.set(padX, cy - th / 2, fx, cy + th / 2)
            canvas.drawRoundRect(rect, th / 2, th / 2, fill)
        }
        val r = (if (dragging) 6.5f else 4.5f) * d
        glow.color = (accent and 0x00FFFFFF) or (0x44 shl 24)
        canvas.drawCircle(fx, cy, r * 2f, glow)
        canvas.drawCircle(fx, cy, r, thumb)
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        val padX = 6f * d
        val len = max(1f, width - 2 * padX)
        val f = ((e.x - padX) / len).coerceIn(0f, 1f)
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                parent?.requestDisallowInterceptTouchEvent(true)
                dragging = true; fraction = f
                onChange?.invoke(f, true, false); invalidate()
            }
            MotionEvent.ACTION_MOVE -> {
                if (dragging) { fraction = f; onChange?.invoke(f, true, false); invalidate() }
            }
            MotionEvent.ACTION_UP -> {
                if (dragging) { dragging = false; fraction = f; onChange?.invoke(f, false, true); invalidate() }
            }
            MotionEvent.ACTION_CANCEL -> {
                dragging = false; onChange?.invoke(fraction, false, false); invalidate()
            }
        }
        return true
    }
}
