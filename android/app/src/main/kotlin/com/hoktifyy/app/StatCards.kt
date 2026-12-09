package com.hoktifyy.app

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.Typeface
import kotlin.math.max
import kotlin.math.min

/** Menggambar kartu widget Streak dan Hari Ini langsung di Canvas (u = piksel per dp). */
internal object StatCards {
    private const val FLAME_TOP = 0xFFFFB347.toInt()
    private const val FLAME_BOTTOM = 0xFFFF4D7D.toInt()
    private const val FLAME_CORE = 0xFFFFE29A.toInt()
    private const val DIM = 0xB3FFFFFF.toInt()
    private const val FAINT = 0x99FFFFFF.toInt()

    private fun paint(
        size: Float, color: Int, family: String = "sans-serif-medium",
        spacing: Float = 0f, align: Paint.Align = Paint.Align.LEFT
    ): Paint {
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.textSize = size
        p.color = color
        p.typeface = Typeface.create(family, Typeface.NORMAL)
        p.letterSpacing = spacing
        p.textAlign = align
        return p
    }

    private fun flame(c: Canvas, x: Float, y: Float, size: Float, lit: Boolean) {
        c.save()
        c.translate(x, y)
        c.scale(size / 100f, size / 100f)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        if (lit) {
            p.shader = RadialGradient(50f, 62f, 74f, intArrayOf(0x55FF4D7D, 0x00FF4D7D), null, Shader.TileMode.CLAMP)
            c.drawCircle(50f, 62f, 74f, p)
        }
        val outer = Path()
        outer.moveTo(50f, 2f)
        outer.cubicTo(58f, 22f, 86f, 38f, 82f, 68f)
        outer.cubicTo(80f, 88f, 64f, 98f, 50f, 98f)
        outer.cubicTo(34f, 98f, 18f, 88f, 18f, 68f)
        outer.cubicTo(18f, 52f, 28f, 44f, 34f, 34f)
        outer.cubicTo(38f, 42f, 42f, 46f, 46f, 46f)
        outer.cubicTo(44f, 30f, 46f, 14f, 50f, 2f)
        outer.close()
        if (lit) p.shader = LinearGradient(0f, 0f, 0f, 100f, FLAME_TOP, FLAME_BOTTOM, Shader.TileMode.CLAMP)
        else { p.shader = null; p.color = 0x33FFFFFF }
        c.drawPath(outer, p)
        if (lit) {
            val inner = Path()
            inner.moveTo(50f, 48f)
            inner.cubicTo(56f, 60f, 68f, 66f, 66f, 80f)
            inner.cubicTo(65f, 90f, 57f, 94f, 50f, 94f)
            inner.cubicTo(43f, 94f, 35f, 90f, 34f, 80f)
            inner.cubicTo(33f, 68f, 44f, 62f, 50f, 48f)
            inner.close()
            p.shader = LinearGradient(0f, 48f, 0f, 94f, FLAME_CORE, FLAME_TOP, Shader.TileMode.CLAMP)
            c.drawPath(inner, p)
        }
        c.restore()
    }

    private fun weekRow(
        c: Canvas, x0: Float, x1: Float, cy: Float, dot: Float, u: Float,
        s: StatsStore.Summary, labels: Boolean
    ) {
        val r = dot / 2f
        val lab = paint(9.5f * u, FAINT, "sans-serif-medium", 0.04f, Paint.Align.CENTER)
        val labToday = paint(9.5f * u, Glass.WHITE, "sans-serif-medium", 0.04f, Paint.Align.CENTER)
        val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        val line = Paint(Paint.ANTI_ALIAS_FLAG)
        line.style = Paint.Style.STROKE; line.strokeWidth = 1.5f * u; line.color = 0x40FFFFFF
        val ring = Paint(Paint.ANTI_ALIAS_FLAG)
        ring.style = Paint.Style.STROKE; ring.strokeWidth = 1.6f * u; ring.color = Glass.CYAN
        val tick = Paint(Paint.ANTI_ALIAS_FLAG)
        tick.style = Paint.Style.STROKE; tick.strokeWidth = 1.9f * u; tick.color = Glass.INK
        tick.strokeCap = Paint.Cap.ROUND; tick.strokeJoin = Paint.Join.ROUND
        for (i in 0..6) {
            val cx = x0 + (x1 - x0) * (i + 0.5f) / 7f
            val today = i == 6
            val done = s.week[i] >= StatsStore.MIN_SECONDS
            if (labels) c.drawText(s.labels[i], cx, cy - r - 5f * u, if (today) labToday else lab)
            if (done) {
                fill.shader = LinearGradient(cx - r, cy - r, cx + r, cy + r, Glass.MINT, Glass.CYAN, Shader.TileMode.CLAMP)
                c.drawCircle(cx, cy, r, fill)
                val path = Path()
                path.moveTo(cx - r * 0.38f, cy + r * 0.02f)
                path.lineTo(cx - r * 0.08f, cy + r * 0.32f)
                path.lineTo(cx + r * 0.40f, cy - r * 0.28f)
                c.drawPath(path, tick)
            } else {
                c.drawCircle(cx, cy, r - 0.75f * u, line)
            }
            if (today) c.drawCircle(cx, cy, r + 3.5f * u, ring)
        }
    }

    fun streak(w: Int, h: Int, u: Float, s: StatsStore.Summary): Bitmap {
        val bmp = Glass.widgetBackground(w, h, 26f * u, 1.4f * u, null, Glass.CYAN)
        val c = Canvas(bmp)
        val hd = h / u
        val wd = w / u
        val lit = s.streak > 0
        val num = s.streak.toString()
        if (hd < 120f) {
            val pad = 14f * u
            val fs = min(h - 2 * pad, 46f * u)
            flame(c, pad, (h - fs) / 2f, fs, lit)
            val baseY = h / 2f + fs * 0.30f
            val numP = paint(fs * 0.92f, Glass.WHITE, "sans-serif-black")
            val numX = pad + fs + 8f * u
            c.drawText(num, numX, baseY, numP)
            val nx = numX + numP.measureText(num) + 8f * u
            c.drawText(if (lit) "hari beruntun" else "Mulai hari ini", nx, baseY - fs * 0.30f,
                paint(12.5f * u, Glass.WHITE))
            val sub = if (s.atRisk) "Dengarkan hari ini" else "Rekor " + s.best + " hari"
            c.drawText(sub, nx, baseY + 1f * u, paint(10.5f * u, if (s.atRisk) FLAME_TOP else DIM))
            if (wd > 400f) weekRow(c, w - pad - 168f * u, w - pad, h / 2f + 6f * u, 18f * u, u, s, true)
            return bmp
        }
        val pad = 16f * u
        c.drawText("STREAK MENDENGARKAN", pad, pad + 9f * u, paint(9.5f * u, FAINT, "sans-serif-medium", 0.14f))
        val tag = when {
            s.atRisk -> "Hari ini belum"
            s.streak > 0 && s.streak >= s.best -> "Rekor baru"
            else -> "Rekor " + s.best
        }
        c.drawText(tag, w - pad, pad + 9f * u,
            paint(10f * u, if (s.atRisk) FLAME_TOP else Glass.MINT, "sans-serif-medium", 0f, Paint.Align.RIGHT))
        val weekCy = h - pad - 11f * u
        val top = pad + 20f * u
        val fs = ((weekCy - 28f * u) - top).coerceIn(30f * u, 54f * u)
        flame(c, pad, top, fs, lit)
        val numP = paint(fs, Glass.WHITE, "sans-serif-black")
        val baseY = top + fs * 0.9f
        val numX = pad + fs + 10f * u
        c.drawText(num, numX, baseY, numP)
        val nx = numX + numP.measureText(num) + 8f * u
        c.drawText(if (lit) "hari beruntun" else "Mulai hari ini", nx, baseY - fs * 0.34f, paint(13f * u, Glass.WHITE))
        c.drawText(if (s.atRisk) "Dengarkan hari ini agar tidak putus" else "Terus dengarkan setiap hari",
            nx, baseY - fs * 0.34f + 15f * u, paint(10.5f * u, DIM))
        weekRow(c, pad, w - pad, weekCy, 22f * u, u, s, true)
        return bmp
    }

    fun today(w: Int, h: Int, u: Float, s: StatsStore.Summary): Bitmap {
        val bmp = Glass.widgetBackground(w, h, 26f * u, 1.4f * u, null, Glass.CYAN)
        val c = Canvas(bmp)
        val pad = 16f * u
        val goalSec = max(1, s.goalMinutes) * 60f
        val frac = min(1f, s.todaySeconds / goalSec)
        val reached = s.todaySeconds >= goalSec
        val wide = (w / u) >= 200f
        val ringD = if (wide) min(h - 2 * pad, w * 0.44f) else min(h - 2 * pad, w - 2 * pad)
        val cx = if (wide) pad + ringD / 2f else w / 2f
        val cy = h / 2f
        val rw = ringD * 0.13f
        val oval = RectF(cx - ringD / 2f + rw / 2f, cy - ringD / 2f + rw / 2f, cx + ringD / 2f - rw / 2f, cy + ringD / 2f - rw / 2f)
        val track = Paint(Paint.ANTI_ALIAS_FLAG)
        track.style = Paint.Style.STROKE; track.strokeWidth = rw; track.color = 0x24FFFFFF
        c.drawOval(oval, track)
        if (frac > 0f) {
            val arc = Paint(Paint.ANTI_ALIAS_FLAG)
            arc.style = Paint.Style.STROKE; arc.strokeWidth = rw; arc.strokeCap = Paint.Cap.ROUND
            val sg = SweepGradient(cx, cy, intArrayOf(Glass.MINT, Glass.CYAN, Glass.VIOLET, Glass.MINT), null)
            val m = Matrix()
            m.setRotate(-90f, cx, cy)
            sg.setLocalMatrix(m)
            arc.shader = sg
            c.drawArc(oval, -90f, 360f * frac, false, arc)
        }
        val mins = (s.todaySeconds / 60L).toString()
        val numP = paint(ringD * 0.30f, Glass.WHITE, "sans-serif-black", 0f, Paint.Align.CENTER)
        c.drawText(mins, cx, cy + ringD * 0.06f, numP)
        c.drawText(if (reached) "tercapai" else "menit", cx, cy + ringD * 0.06f + ringD * 0.16f,
            paint(ringD * 0.115f, if (reached) Glass.MINT else DIM, "sans-serif-medium", 0f, Paint.Align.CENTER))
        if (!wide) return bmp

        val x = pad + ringD + 18f * u
        val right = w - pad
        c.drawText("HARI INI", x, pad + 9f * u, paint(9.5f * u, FAINT, "sans-serif-medium", 0.14f))
        c.drawText(s.todayTracks.toString() + " lagu", x, pad + 32f * u, paint(18f * u, Glass.WHITE, "sans-serif-medium"))
        c.drawText("Tujuan " + s.goalMinutes + " menit", x, pad + 48f * u, paint(11f * u, DIM))
        val chartH = 34f * u
        val maxV = max(goalSec, (s.week.maxOrNull() ?: 0L).toFloat())
        val gap = 5f * u
        val bw = min(12f * u, (right - x - 6 * gap) / 7f)
        val base = h - pad
        val bar = Paint(Paint.ANTI_ALIAS_FLAG)
        for (i in 0..6) {
            val bh = max(bw, chartH * (s.week[i] / maxV))
            val bx = x + i * (bw + gap)
            if (i == 6) bar.shader = LinearGradient(0f, base - bh, 0f, base, Glass.CYAN, Glass.VIOLET, Shader.TileMode.CLAMP)
            else { bar.shader = null; bar.color = 0x40FFFFFF }
            c.drawRoundRect(RectF(bx, base - bh, bx + bw, base), bw / 2f, bw / 2f, bar)
        }
        return bmp
    }

    /** Pratinjau widget sampul untuk galeri pengaturan. */
    fun coverPreview(ctx: android.content.Context, w: Int, h: Int, u: Float): Bitmap {
        val bmp = Surfaces.coverBackground(ctx, w, h, 26f * u, 1.4f * u, null)
        val c = Canvas(bmp)
        val pad = 16f * u
        c.drawText("Judul Lagu", pad, h - pad - 18f * u, paint(15f * u, Glass.WHITE))
        c.drawText("Nama Artis", pad, h - pad, paint(11f * u, 0xC8FFFFFF.toInt()))
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.shader = LinearGradient(w - pad - 40f * u, 0f, w - pad, 0f, Glass.CYAN, Glass.VIOLET, Shader.TileMode.CLAMP)
        c.drawCircle(w - pad - 20f * u, h - pad - 10f * u, 20f * u, p)
        return bmp
    }
}
