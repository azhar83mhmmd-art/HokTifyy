package com.hoktifyy.app

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ArgbEvaluator
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.animation.DecelerateInterpolator
import android.view.animation.PathInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * Kapsul Dynamic Island. Satu view: ukuran, radius, dan isi dimorf lewat satu nilai `progress`
 * (0 = compact, 1 = expanded). Latar dilukis manual: bayangan lembut, kaca tembus pandang,
 * blur cover, sorot, dan border holografik cyan-violet.
 */
@SuppressLint("ViewConstructor", "ClickableViewAccessibility")
internal class IslandView(context: Context, private val host: Host) : FrameLayout(context) {

    interface Host {
        fun snapshot(): MediaBridge.Snapshot
        fun onPrev()
        fun onToggle()
        fun onNext()
        fun onSeek(ms: Long)
        fun onOpenApp()
        fun onDismiss()
    }

    companion object {
        const val PAD_DP = 12f
        const val COMPACT_H_DP = 44f
        private val BORDER_COLORS = intArrayOf(
            0xB8FFFFFF.toInt(), 0x1AFFFFFF.toInt(), 0x59FFFFFF.toInt(), 0x14FFFFFF.toInt(), 0xB8FFFFFF.toInt()
        )
        private val BORDER_POS = floatArrayOf(0f, 0.25f, 0.5f, 0.75f, 1f)
        private const val AUTO_COLLAPSE_MS = 6500L
    }

    private val d = resources.displayMetrics.density
    private fun dp(v: Float) = v * d
    private val pad = dp(PAD_DP)
    private val compactH = dp(COMPACT_H_DP)
    private var compactW = dp(180f)
    private var expandedW = dp(330f)
    private var expandedH = dp(168f)
    private var islandStyle = 0

    private var progress = 0f
    var expanded = false
        private set
    var hiding = false
        private set
    private var screenOn = true
    private var accent = Glass.CYAN
    private var blurCur: Bitmap? = null
    private var blurPrev: Bitmap? = null
    private var blurMix = 1f
    private var borderAngle = 0f
    private var press = 0f
    private var lastTrackKey: String? = null
    private var lastPlaying: Boolean? = null
    private var lastSecond = -1L
    private var seeking = false

    private var expandAnim: ValueAnimator? = null
    private var sizeAnim: ValueAnimator? = null
    private var accentAnim: ValueAnimator? = null
    private var blurAnim: ValueAnimator? = null
    private var shimmerAnim: ValueAnimator? = null
    private var pressAnim: ValueAnimator? = null

    // ---- paint & geometri
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val clearPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR) }
    private val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = dp(1.3f) }
    private val edgePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 1f; color = 0x1AFFFFFF }
    private val bmpPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val pillRect = RectF()
    private val borderRect = RectF()
    private val pillPath = Path()
    private val srcR = Rect()
    private val rotMatrix = Matrix()

    // ---- view compact
    private val cArt = ArtView(context, 10f)
    private val cTitle = text(12.5f, true, Glass.WHITE)
    private val cArtist = text(10.5f, false, 0xB3FFFFFF.toInt())
    private val cEq = EqualizerView(context, 4)
    private val cBox = LinearLayout(context)

    // ---- view expanded
    private val eArt = ArtView(context, 22f)
    private val eEq = EqualizerView(context, 4)
    private val eLabel = text(9.5f, true, Glass.MINT)
    private val eTitle = text(16f, true, Glass.WHITE)
    private val eArtist = text(12.5f, false, 0xB8FFFFFF.toInt())
    private val eSeek = SeekBarView(context)
    private val eElapsed = text(11f, false, 0xB8FFFFFF.toInt())
    private val eDuration = text(11f, false, 0xB8FFFFFF.toInt())
    private val ePrev = iconButton(R.drawable.ic_vy_prev, 38f, "Sebelumnya", false)
    private val ePlay = iconButton(R.drawable.ic_vy_play, 46f, "Putar atau jeda", true)
    private val eNext = iconButton(R.drawable.ic_vy_next, 38f, "Berikutnya", false)
    private val eOpen = iconButton(R.drawable.ic_vy_open, 30f, "Buka Vynora", false)
    private val eBox = LinearLayout(context)

    // ---- sentuhan
    private val slop = ViewConfiguration.get(context).scaledTouchSlop
    private var downX = 0f
    private var downY = 0f
    private var swiping = false
    private var longFired = false
    private val longRun = Runnable {
        longFired = true
        performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
        host.onOpenApp()
    }
    private val collapseRun = Runnable { if (expanded && !seeking) setExpanded(false, true) }
    private val ticker = object : Runnable {
        override fun run() { updateProgressUI(); scheduleTick() }
    }

    init {
        clipChildren = false
        clipToPadding = false
        eEq.setPlaying(false)

        // compact: [cover] [judul / artis] [equalizer]
        cBox.orientation = LinearLayout.HORIZONTAL
        cBox.gravity = Gravity.CENTER_VERTICAL
        cBox.setPadding(dp(7f).toInt(), 0, dp(12f).toInt(), 0)
        cBox.addView(cArt, LinearLayout.LayoutParams(dp(32f).toInt(), dp(32f).toInt()))
        val col = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER_VERTICAL }
        col.addView(cTitle, LinearLayout.LayoutParams(-1, -2))
        col.addView(cArtist, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(1f).toInt() })
        cBox.addView(col, LinearLayout.LayoutParams(0, -2, 1f).apply { marginStart = dp(9f).toInt() })
        cBox.addView(cEq, LinearLayout.LayoutParams(dp(18f).toInt(), dp(16f).toInt()).apply { marginStart = dp(10f).toInt() })
        addView(cBox, FrameLayout.LayoutParams(-2, -2))

        // expanded
        eBox.orientation = LinearLayout.VERTICAL
        eBox.setPadding(dp(16f).toInt(), dp(14f).toInt(), dp(16f).toInt(), dp(12f).toInt())
        val head = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL }
        head.addView(eArt, LinearLayout.LayoutParams(dp(58f).toInt(), dp(58f).toInt()))
        val info = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER_VERTICAL }
        val labelRow = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        labelRow.addView(eEq, LinearLayout.LayoutParams(dp(14f).toInt(), dp(12f).toInt()).apply { marginEnd = dp(6f).toInt() })
        labelRow.addView(eLabel, LinearLayout.LayoutParams(-2, -2))
        eLabel.letterSpacing = 0.16f
        info.addView(labelRow, LinearLayout.LayoutParams(-1, -2))
        info.addView(eTitle, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(3f).toInt() })
        info.addView(eArtist, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(2f).toInt() })
        head.addView(info, LinearLayout.LayoutParams(0, dp(58f).toInt(), 1f).apply { marginStart = dp(12f).toInt() })
        head.addView(eOpen, LinearLayout.LayoutParams(dp(30f).toInt(), dp(30f).toInt()).apply { marginStart = dp(8f).toInt() })
        eBox.addView(head, LinearLayout.LayoutParams(-1, -2))
        eBox.addView(eSeek, LinearLayout.LayoutParams(-1, dp(22f).toInt()).apply { topMargin = dp(6f).toInt() })
        val times = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL }
        eElapsed.text = "0:00"
        eDuration.text = "0:00"
        eDuration.gravity = Gravity.END
        times.addView(eElapsed, LinearLayout.LayoutParams(0, -2, 1f))
        times.addView(eDuration, LinearLayout.LayoutParams(0, -2, 1f))
        times.setPadding(dp(6f).toInt(), 0, dp(6f).toInt(), 0)
        eBox.addView(times, LinearLayout.LayoutParams(-1, -2))
        val ctrl = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER }
        ctrl.addView(ePrev, LinearLayout.LayoutParams(dp(38f).toInt(), dp(38f).toInt()))
        ctrl.addView(ePlay, LinearLayout.LayoutParams(dp(46f).toInt(), dp(46f).toInt()).apply {
            marginStart = dp(18f).toInt(); marginEnd = dp(18f).toInt()
        })
        ctrl.addView(eNext, LinearLayout.LayoutParams(dp(38f).toInt(), dp(38f).toInt()))
        eBox.addView(ctrl, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(2f).toInt() })
        addView(eBox, FrameLayout.LayoutParams(-2, -2))

        ePrev.setOnClickListener { bumpCollapse(); host.onPrev() }
        ePlay.setOnClickListener { bumpCollapse(); host.onToggle() }
        eNext.setOnClickListener { bumpCollapse(); host.onNext() }
        eOpen.setOnClickListener { host.onOpenApp() }
        eSeek.onChange = { f, dragging, ended ->
            seeking = dragging && !ended
            val s = host.snapshot()
            val pos = (f * s.durationMs).toLong()
            if (dragging || ended) eElapsed.text = Fmt.time(pos)
            if (ended && s.durationMs > 0) host.onSeek(pos)
            bumpCollapse()
        }
        applyProgress(0f)
    }

    // ------------------------------------------------------------------ pembuat view kecil

    private fun text(sp: Float, bold: Boolean, color: Int): TextView = TextView(context).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
        setTextColor(color)
        typeface = Typeface.create(if (bold) "sans-serif-medium" else "sans-serif", Typeface.NORMAL)
        setSingleLine(true)
        ellipsize = TextUtils.TruncateAt.END
        includeFontPadding = false
    }

    private fun iconButton(res: Int, sizeDp: Float, desc: String, play: Boolean): ImageView = ImageView(context).apply {
        scaleType = ImageView.ScaleType.CENTER_INSIDE
        val p = dp(sizeDp * 0.28f).toInt()
        setPadding(p, p, p, p)
        setImageResource(res)
        contentDescription = desc
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            if (play) {
                setOrientation(GradientDrawable.Orientation.TL_BR)
                setColors(intArrayOf(Glass.CYAN, Glass.VIOLET))
            } else {
                setColor(0x24FFFFFF)
                setStroke(dp(1f).toInt(), 0x33FFFFFF)
            }
        }
        if (play) setColorFilter(Glass.INK)
        isClickable = true
        setOnTouchListener { v, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> v.animate().scaleX(0.88f).scaleY(0.88f).setDuration(90).start()
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL ->
                    v.animate().scaleX(1f).scaleY(1f).setDuration(160).start()
            }
            false
        }
    }

    // ------------------------------------------------------------------ ukuran

    private fun curW() = compactW + (expandedW - compactW) * progress
    private fun curH() = compactH + (expandedH - compactH) * progress

    fun computeSizes() {
        val sw = resources.displayMetrics.widthPixels.toFloat()
        islandStyle = IslandPrefs.style(context)
        expandedW = min(dp(336f), (sw - 2 * pad) / 1.07f - dp(2f))
        eBox.measure(
            MeasureSpec.makeMeasureSpec(expandedW.toInt(), MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED)
        )
        expandedH = max(eBox.measuredHeight.toFloat(), dp(130f))
        compactW = targetCompactW(cTitle.text.toString(), cArtist.text.toString())
        requestLayout()
    }

    private fun targetCompactW(title: String, artist: String): Float {
        val tw = max(cTitle.paint.measureText(title), cArtist.paint.measureText(artist))
        return dp(88f) + tw.coerceIn(dp(64f), dp(150f)) + dp(4f)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        cBox.measure(
            MeasureSpec.makeMeasureSpec(compactW.toInt(), MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(compactH.toInt(), MeasureSpec.EXACTLY)
        )
        eBox.measure(
            MeasureSpec.makeMeasureSpec(expandedW.toInt(), MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(expandedH.toInt(), MeasureSpec.EXACTLY)
        )
        setMeasuredDimension((curW() + 2 * pad).toInt(), (curH() + 2 * pad).toInt())
    }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        val cx = pad + curW() / 2f
        cBox.layout((cx - compactW / 2f).toInt(), pad.toInt(), (cx + compactW / 2f).toInt(), (pad + compactH).toInt())
        eBox.layout((cx - expandedW / 2f).toInt(), pad.toInt(), (cx + expandedW / 2f).toInt(), (pad + expandedH).toInt())
        pivotX = (r - l) / 2f
        pivotY = pad + compactH / 2f
        eBox.pivotX = expandedW / 2f
        eBox.pivotY = 0f
    }

    private fun applyProgress(p: Float) {
        progress = p
        cBox.alpha = (1f - p * 2.4f).coerceIn(0f, 1f)
        cBox.visibility = if (p > 0.45f) INVISIBLE else VISIBLE
        val ea = ((p - 0.3f) / 0.7f).coerceIn(0f, 1f)
        eBox.alpha = ea
        eBox.scaleX = 0.94f + 0.06f * ea
        eBox.scaleY = 0.94f + 0.06f * ea
        eBox.visibility = if (p < 0.02f) INVISIBLE else VISIBLE
        requestLayout()
        invalidate()
    }

    // ------------------------------------------------------------------ expand / collapse

    fun setExpanded(e: Boolean, animate: Boolean) {
        if (expanded == e) return
        expanded = e
        expandAnim?.cancel()
        removeCallbacks(collapseRun)
        val to = if (e) 1f else 0f
        if (e) {
            updateProgressUI()
            postDelayed(collapseRun, AUTO_COLLAPSE_MS)
        }
        eTitle.isSelected = e
        eTitle.ellipsize = if (e) TextUtils.TruncateAt.MARQUEE else TextUtils.TruncateAt.END
        if (!animate || !Motion.enabled(context)) {
            applyProgress(to); syncEq(); scheduleTick(); return
        }
        expandAnim = ValueAnimator.ofFloat(progress, to).apply {
            duration = if (e) 440 else 320
            interpolator = if (e) PathInterpolator(0.34f, 1.25f, 0.64f, 1f) else PathInterpolator(0.4f, 0f, 0.2f, 1f)
            addUpdateListener { applyProgress(it.animatedValue as Float) }
            addListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(a: Animator) { applyProgress(to); syncEq(); scheduleTick() }
            })
            start()
        }
        shimmer()
        syncEq()
        scheduleTick()
    }

    private fun bumpCollapse() {
        removeCallbacks(collapseRun)
        if (expanded) postDelayed(collapseRun, AUTO_COLLAPSE_MS)
    }

    // ------------------------------------------------------------------ data

    fun bind(s: MediaBridge.Snapshot, changes: Int, first: Boolean) {
        val trackChanged = first || lastTrackKey != s.trackKey
        val animate = !first && !hiding
        if (trackChanged) {
            lastTrackKey = s.trackKey
            val title = s.title.ifEmpty { "Vynora" }
            val artist = s.artist.ifEmpty { "Artis tidak diketahui" }
            swapText(cTitle, title, animate)
            swapText(cArtist, artist, animate)
            swapText(eTitle, title, animate)
            swapText(eArtist, artist, animate)
            animateCompactWidth(targetCompactW(title, artist), animate)
            lastSecond = -1L
            if (animate) shimmer()
        }
        if (trackChanged || (changes and MediaBridge.CH_ART) != 0) {
            cArt.setArt(s.art, animate)
            eArt.setArt(s.art, animate)
            setAccent(s.art?.let { Glass.dominant(it) } ?: Glass.CYAN, animate)
            setBlur(s.art, animate)
        }
        eDuration.text = if (s.durationMs > 0) Fmt.time(s.durationMs) else "--:--"
        updatePlayState(s, animate)
        updateProgressUI()
    }

    private fun swapText(tv: TextView, value: String, animate: Boolean) {
        if (tv.text.toString() == value) return
        tv.animate().cancel()
        if (!animate || !Motion.enabled(context)) { tv.text = value; tv.alpha = 1f; tv.translationY = 0f; return }
        tv.animate().alpha(0f).translationY(-dp(6f)).setDuration(110).withEndAction {
            tv.text = value
            tv.translationY = dp(7f)
            tv.animate().alpha(1f).translationY(0f).setDuration(190)
                .setInterpolator(DecelerateInterpolator()).start()
        }.start()
    }

    private fun animateCompactWidth(target: Float, animate: Boolean) {
        if (abs(target - compactW) < 1f) return
        sizeAnim?.cancel()
        if (!animate || !Motion.enabled(context)) { compactW = target; requestLayout(); return }
        sizeAnim = ValueAnimator.ofFloat(compactW, target).apply {
            duration = 300
            interpolator = PathInterpolator(0.2f, 0f, 0f, 1f)
            addUpdateListener { compactW = it.animatedValue as Float; requestLayout() }
            start()
        }
    }

    private fun setAccent(target: Int, animate: Boolean) {
        accentAnim?.cancel()
        if (!animate || !Motion.enabled(context)) { applyAccent(target); return }
        accentAnim = ValueAnimator.ofObject(ArgbEvaluator(), accent, target).apply {
            duration = 450
            addUpdateListener { applyAccent(it.animatedValue as Int) }
            start()
        }
    }

    private fun applyAccent(c: Int) {
        accent = c
        eSeek.accent = c
        cEq.setAccent(c)
        eEq.setAccent(c)
        invalidate()
    }

    private fun setBlur(art: Bitmap?, animate: Boolean) {
        val nb = art?.let { Glass.blurred(it, 96, 96) }
        blurPrev = blurCur
        blurCur = nb
        blurAnim?.cancel()
        if (!animate || !Motion.enabled(context)) { blurPrev = null; blurMix = 1f; invalidate(); return }
        blurMix = 0f
        blurAnim = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 420
            addUpdateListener { blurMix = it.animatedValue as Float; invalidate() }
            addListener(object : AnimatorListenerAdapter() {
                override fun onAnimationEnd(a: Animator) { blurPrev = null; invalidate() }
            })
            start()
        }
    }

    private fun updatePlayState(s: MediaBridge.Snapshot, animate: Boolean) {
        val playing = s.playing
        cEq.setPlaying(playing)
        eEq.setPlaying(playing)
        eLabel.text = when {
            s.buffering -> "MEMUAT"
            playing -> "SEDANG DIPUTAR"
            else -> "DIJEDA"
        }
        if (lastPlaying != playing) {
            ePlay.setImageResource(if (playing) R.drawable.ic_vy_pause else R.drawable.ic_vy_play)
            if (animate && lastPlaying != null && Motion.enabled(context)) {
                ePlay.scaleX = 0.8f; ePlay.scaleY = 0.8f
                ePlay.animate().scaleX(1f).scaleY(1f).setDuration(220)
                    .setInterpolator(PathInterpolator(0.34f, 1.5f, 0.64f, 1f)).start()
            }
            lastPlaying = playing
        }
        syncEq()
        scheduleTick()
    }

    fun setScreenOn(on: Boolean) {
        screenOn = on
        syncEq()
        scheduleTick()
    }

    private fun syncEq() {
        val run = screenOn && !hiding && isAttachedToWindow && Motion.ambient(context)
        cEq.setRunning(run && !expanded)
        eEq.setRunning(run && expanded)
    }

    // ------------------------------------------------------------------ progres

    private fun updateProgressUI() {
        val s = host.snapshot()
        val pos = s.positionNow()
        if (!seeking) {
            eSeek.setProgress(if (s.durationMs > 0) pos.toFloat() / s.durationMs else 0f)
            val sec = pos / 1000L
            if (sec != lastSecond) { lastSecond = sec; eElapsed.text = Fmt.time(pos) }
        }
    }

    private fun shouldTick() =
        isAttachedToWindow && expanded && screenOn && !hiding && host.snapshot().playing

    private fun scheduleTick() {
        removeCallbacks(ticker)
        if (shouldTick()) postDelayed(ticker, 300)
    }

    // ------------------------------------------------------------------ animasi masuk/keluar

    private fun shimmer() {
        if (!Motion.enabled(context)) return
        shimmerAnim?.cancel()
        shimmerAnim = ValueAnimator.ofFloat(borderAngle, borderAngle + 360f).apply {
            duration = 900
            interpolator = DecelerateInterpolator()
            addUpdateListener { borderAngle = (it.animatedValue as Float) % 360f; invalidate() }
            start()
        }
    }

    fun playIn() {
        hiding = false
        animate().cancel()
        if (!Motion.enabled(context)) { alpha = 1f; scaleX = 1f; scaleY = 1f; translationY = 0f; syncEq(); return }
        alpha = 0f; scaleX = 0.6f; scaleY = 0.6f; translationY = -dp(10f)
        animate().alpha(1f).scaleX(1f).scaleY(1f).translationY(0f).setDuration(380)
            .setInterpolator(PathInterpolator(0.34f, 1.4f, 0.64f, 1f)).start()
        shimmer()
        syncEq()
    }

    fun playOut(onEnd: () -> Unit) {
        hiding = true
        removeCallbacks(collapseRun)
        removeCallbacks(ticker)
        syncEq()
        animate().cancel()
        if (!Motion.enabled(context)) { onEnd(); return }
        animate().alpha(0f).scaleX(0.7f).scaleY(0.7f).translationY(-dp(8f)).setDuration(240)
            .setInterpolator(DecelerateInterpolator()).withEndAction { onEnd() }.start()
    }

    fun cancelHide() {
        animate().cancel()
        hiding = false
    }

    fun release() {
        removeCallbacks(collapseRun)
        removeCallbacks(ticker)
        removeCallbacks(longRun)
        animate().cancel()
        listOf(expandAnim, sizeAnim, accentAnim, blurAnim, shimmerAnim, pressAnim).forEach { it?.cancel() }
    }

    override fun onAttachedToWindow() { super.onAttachedToWindow(); syncEq(); scheduleTick() }
    override fun onDetachedFromWindow() { release(); super.onDetachedFromWindow() }

    // ------------------------------------------------------------------ gambar

    override fun dispatchDraw(canvas: Canvas) {
        val cw = curW()
        val ch = curH()
        val inset = press * dp(2.2f)
        pillRect.set(pad + inset, pad + inset * 0.5f, pad + cw - inset, pad + ch - inset * 0.5f)
        val rad = min(pillRect.height() / 2f, compactH / 2f + (dp(32f) - compactH / 2f) * progress.coerceIn(0f, 1f))
        pillPath.rewind()
        pillPath.addRoundRect(pillRect, rad, rad, Path.Direction.CW)

        if (Build.VERSION.SDK_INT >= 28) {
            val sc = canvas.saveLayer(0f, 0f, width.toFloat(), height.toFloat(), null)
            shadowPaint.color = Color.BLACK
            shadowPaint.setShadowLayer(dp(11f), 0f, dp(3.5f), 0x66000000)
            canvas.drawPath(pillPath, shadowPaint)
            canvas.drawPath(pillPath, clearPaint)
            canvas.restoreToCount(sc)
        }

        canvas.save()
        canvas.clipPath(pillPath)
        fillPaint.shader = null
        val baseColor = when (islandStyle) { 0 -> 0xFF000000.toInt(); 1 -> 0x590D1311; else -> 0xA00D1311.toInt() }
        val coverA = when (islandStyle) { 0 -> 0; 1 -> 0x70; else -> 0x9A }
        val tintA = when (islandStyle) { 0 -> 0; 1 -> 0x1A; else -> 0x26 }
        fillPaint.color = baseColor
        canvas.drawRect(pillRect, fillPaint)
        if (coverA > 0) {
            blurPrev?.let { drawCover(canvas, it, (coverA * (1f - blurMix)).toInt()) }
            blurCur?.let { drawCover(canvas, it, (coverA * blurMix).toInt()) }
        }
        if (tintA > 0) {
            fillPaint.color = (accent and 0x00FFFFFF) or (tintA shl 24)
            canvas.drawRect(pillRect, fillPaint)
        }
        fillPaint.shader = LinearGradient(
            0f, pillRect.top, 0f, pillRect.top + pillRect.height() * 0.6f,
            if (islandStyle == 0) 0x0DFFFFFF else 0x33FFFFFF, 0x00FFFFFF, Shader.TileMode.CLAMP
        )
        canvas.drawRect(pillRect, fillPaint)
        val sa = (0x30 + 0x40 * progress.coerceIn(0f, 1f)).toInt()
        fillPaint.shader = LinearGradient(
            0f, pillRect.top + pillRect.height() * 0.4f, 0f, pillRect.bottom,
            0x00000000, sa shl 24, Shader.TileMode.CLAMP
        )
        canvas.drawRect(pillRect, fillPaint)
        fillPaint.shader = null
        canvas.restore()

        canvas.save()
        canvas.clipPath(pillPath)
        super.dispatchDraw(canvas)
        canvas.restore()

        val half = borderPaint.strokeWidth / 2f
        borderRect.set(pillRect.left + half, pillRect.top + half, pillRect.right - half, pillRect.bottom - half)
        val cx = pillRect.centerX()
        val cy = pillRect.centerY()
        val sg = SweepGradient(cx, cy, BORDER_COLORS, BORDER_POS)
        rotMatrix.setRotate(borderAngle, cx, cy)
        sg.setLocalMatrix(rotMatrix)
        borderPaint.shader = sg
        canvas.drawRoundRect(borderRect, max(0f, rad - half), max(0f, rad - half), borderPaint)
        val g = dp(1.3f)
        borderRect.inset(g, g)
        canvas.drawRoundRect(borderRect, max(0f, rad - half - g), max(0f, rad - half - g), edgePaint)
    }

    private fun drawCover(c: Canvas, b: Bitmap, alpha: Int) {
        if (alpha <= 0) return
        val bw = b.width.toFloat()
        val bh = b.height.toFloat()
        val s = max(pillRect.width() / bw, pillRect.height() / bh)
        val sw = pillRect.width() / s
        val sh = pillRect.height() / s
        val sx = (bw - sw) / 2f
        val sy = (bh - sh) / 2f
        srcR.set(sx.toInt(), sy.toInt(), (sx + sw).toInt(), (sy + sh).toInt())
        bmpPaint.alpha = alpha
        c.drawBitmap(b, srcR, pillRect, bmpPaint)
    }

    // ------------------------------------------------------------------ sentuhan

    private fun pressTo(v: Float) {
        pressAnim?.cancel()
        if (!Motion.enabled(context)) { press = v; invalidate(); return }
        pressAnim = ValueAnimator.ofFloat(press, v).apply {
            duration = 120
            addUpdateListener { press = it.animatedValue as Float; invalidate() }
            start()
        }
    }

    override fun dispatchTouchEvent(e: MotionEvent): Boolean {
        if (e.actionMasked == MotionEvent.ACTION_OUTSIDE) {
            if (expanded) setExpanded(false, true)
            return true
        }
        return super.dispatchTouchEvent(e)
    }

    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downX = e.rawX; downY = e.rawY; swiping = false; longFired = false
                pressTo(1f)
                bumpCollapse()
                if (!expanded) postDelayed(longRun, ViewConfiguration.getLongPressTimeout().toLong())
            }
            MotionEvent.ACTION_MOVE -> {
                val dy = e.rawY - downY
                if (abs(dy) > slop || abs(e.rawX - downX) > slop) removeCallbacks(longRun)
                if (dy < -slop) {
                    swiping = true
                    translationY = (dy * 0.45f).coerceIn(-pad, 0f)
                }
            }
            MotionEvent.ACTION_UP -> {
                removeCallbacks(longRun)
                pressTo(0f)
                val dy = e.rawY - downY
                if (swiping) {
                    animate().translationY(0f).setDuration(160).start()
                    if (dy < -dp(26f)) { if (expanded) setExpanded(false, true) else host.onDismiss() }
                } else if (!longFired && abs(e.rawX - downX) < slop * 2 && abs(dy) < slop * 2) {
                    setExpanded(!expanded, true)
                }
            }
            MotionEvent.ACTION_CANCEL -> {
                removeCallbacks(longRun)
                pressTo(0f)
                animate().translationY(0f).setDuration(160).start()
            }
        }
        return true
    }
}
