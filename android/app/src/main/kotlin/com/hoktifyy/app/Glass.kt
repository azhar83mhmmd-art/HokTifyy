package com.hoktifyy.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.os.PowerManager
import android.provider.Settings
import kotlin.math.max
import kotlin.math.min

/** Utilitas gambar bersama untuk widget dan Dynamic Island (efek kaca, warna dari cover). */
internal object Glass {
    const val MINT = 0xFFB7F7D2.toInt()
    const val CYAN = 0xFF8FE8FF.toInt()
    const val VIOLET = 0xFFB69CFF.toInt()
    const val INK = 0xFF0B1210.toInt()
    const val WHITE = 0xFFFFFFFF.toInt()

    fun scaleDown(src: Bitmap, maxSide: Int): Bitmap {
        val m = max(src.width, src.height)
        if (m <= maxSide) return src
        val f = maxSide.toFloat() / m
        return Bitmap.createScaledBitmap(
            src, max(1, (src.width * f).toInt()), max(1, (src.height * f).toInt()), true
        )
    }

    /** Potong persegi dari tengah lalu bulatkan sudutnya. */
    fun roundedArt(src: Bitmap, sizePx: Int, radiusFrac: Float): Bitmap {
        val out = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val c = Canvas(out)
        val p = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val dst = RectF(0f, 0f, sizePx.toFloat(), sizePx.toFloat())
        val r = sizePx * radiusFrac
        c.drawRoundRect(dst, r, r, p)
        p.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        val side = min(src.width, src.height)
        val sx = (src.width - side) / 2
        val sy = (src.height - side) / 2
        c.drawBitmap(src, Rect(sx, sy, sx + side, sy + side), dst, p)
        return out
    }

    /** Warna aksen yang hidup dari cover; CYAN jika cover nyaris abu-abu. */
    fun dominant(src: Bitmap): Int {
        val s = Bitmap.createScaledBitmap(src, 16, 16, true)
        val hsv = FloatArray(3)
        var r = 0f; var g = 0f; var b = 0f; var wSum = 0f
        var satSum = 0f
        for (y in 0 until 16) for (x in 0 until 16) {
            val px = s.getPixel(x, y)
            Color.colorToHSV(px, hsv)
            val w = hsv[1] * hsv[2] + 0.02f
            val w2 = w * w
            r += Color.red(px) * w2; g += Color.green(px) * w2; b += Color.blue(px) * w2
            wSum += w2
            satSum += hsv[1]
        }
        if (s !== src) s.recycle()
        if (wSum <= 0f || satSum / 256f < 0.10f) return CYAN
        val avg = Color.rgb((r / wSum).toInt(), (g / wSum).toInt(), (b / wSum).toInt())
        Color.colorToHSV(avg, hsv)
        hsv[1] = max(hsv[1], 0.40f)
        hsv[2] = hsv[2].coerceIn(0.70f, 1f)
        return Color.HSVToColor(hsv)
    }

    /** Blur sangat halus lewat downscale bertahap, lalu isi persegi w x h (center-crop). */
    fun blurred(src: Bitmap, w: Int, h: Int): Bitmap {
        val half = Bitmap.createScaledBitmap(src, 96, 96, true)
        val tiny = Bitmap.createScaledBitmap(half, 24, 24, true)
        val mid = Bitmap.createScaledBitmap(tiny, 96, 96, true)
        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(out)
        val p = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
        p.colorFilter = ColorMatrixColorFilter(ColorMatrix().apply { setSaturation(1.35f) })
        val s = max(w / 96f, h / 96f)
        val dw = 96f * s
        val dh = 96f * s
        c.drawBitmap(mid, null, RectF((w - dw) / 2f, (h - dh) / 2f, (w + dw) / 2f, (h + dh) / 2f), p)
        if (half !== src) half.recycle()
        if (tiny !== half) tiny.recycle()
        mid.recycle()
        return out
    }

    /** Pinggiran kaca: kilau putih di sudut kiri atas, redup di tengah, pantulan lembut di kanan bawah. */
    fun rim(c: Canvas, w: Int, h: Int, radius: Float, strokePx: Float) {
        val sp = Paint(Paint.ANTI_ALIAS_FLAG)
        sp.style = Paint.Style.STROKE
        sp.strokeWidth = strokePx
        sp.shader = LinearGradient(
            0f, 0f, w.toFloat(), h.toFloat(),
            intArrayOf(0xCCFFFFFF.toInt(), 0x33FFFFFF, 0x14FFFFFF, 0x66FFFFFF),
            floatArrayOf(0f, 0.32f, 0.7f, 1f), Shader.TileMode.CLAMP
        )
        val half = strokePx / 2f
        c.drawRoundRect(RectF(half, half, w - half, h - half), radius - half, radius - half, sp)
        // garis dalam tipis supaya ketebalan kaca terasa
        sp.shader = null
        sp.color = 0x0FFFFFFF
        sp.strokeWidth = strokePx * 0.8f
        val g = strokePx * 1.6f
        c.drawRoundRect(RectF(g, g, w - g, h - g), radius - g, radius - g, sp)
    }

    /** Latar widget: kaca beku natural (blur cover + tint warna lagu), sorot lembut, rim putih halus. */
    fun widgetBackground(w: Int, h: Int, radius: Float, strokePx: Float, art: Bitmap?, accent: Int): Bitmap {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val clip = Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) }
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        c.save()
        c.clipPath(clip)
        if (art != null) {
            p.color = 0xB30B1210.toInt()
            c.drawRect(rect, p)
            val blur = blurred(art, 96, 96)
            val bp = Paint(Paint.FILTER_BITMAP_FLAG)
            bp.alpha = 0x8C
            val s = max(w / 96f, h / 96f)
            val dw = 96f * s
            val dh = 96f * s
            c.drawBitmap(blur, null, RectF((w - dw) / 2f, (h - dh) / 2f, (w + dw) / 2f, (h + dh) / 2f), bp)
            blur.recycle()
            p.color = (accent and 0x00FFFFFF) or (0x1F shl 24)
            c.drawRect(rect, p)
        } else {
            p.shader = LinearGradient(
                0f, 0f, w.toFloat(), h.toFloat(),
                intArrayOf(0xEB1B2A26.toInt(), 0xEB141A1E.toInt(), 0xEB1C1B2A.toInt()),
                floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP
            )
            c.drawRect(rect, p)
            p.shader = RadialGradient(
                w * 0.15f, h * 0.05f, max(w, h) * 0.75f,
                intArrayOf(0x2EFFFFFF, 0x00FFFFFF), null, Shader.TileMode.CLAMP
            )
            c.drawRect(rect, p)
        }
        // lapisan frosted: putih sangat tipis
        p.shader = null
        p.color = 0x0DFFFFFF
        c.drawRect(rect, p)
        // sorot cahaya lembut dari kiri atas
        p.shader = RadialGradient(
            w * 0.12f, 0f, max(w, h) * 0.9f,
            intArrayOf(0x40FFFFFF, 0x00FFFFFF), null, Shader.TileMode.CLAMP
        )
        c.drawRect(rect, p)
        // bayangan dalam bawah supaya teks terbaca
        p.shader = LinearGradient(
            0f, h * 0.4f, 0f, h.toFloat(), 0x00000000, 0x59000000, Shader.TileMode.CLAMP
        )
        c.drawRect(rect, p)
        p.shader = null
        c.restore()
        rim(c, w, h, radius, strokePx)
        return bmp
    }
}

internal object Motion {
    /** false jika pengguna mematikan animasi (skala durasi animator = 0). */
    fun enabled(c: Context): Boolean = try {
        Settings.Global.getFloat(c.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f
    } catch (_: Throwable) { true }

    /** Animasi yang berjalan terus (equalizer) mati saat hemat baterai. */
    fun ambient(c: Context): Boolean {
        if (!enabled(c)) return false
        return try {
            val pm = c.getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isPowerSaveMode.not()
        } catch (_: Throwable) { true }
    }
}

internal object Fmt {
    fun time(ms: Long): String {
        val total = (ms.coerceAtLeast(0L) / 1000L)
        val h = total / 3600
        val m = (total % 3600) / 60
        val s = total % 60
        return if (h > 0) String.format("%d:%02d:%02d", h, m, s) else String.format("%d:%02d", m, s)
    }
}
