package com.hoktifyy.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import kotlin.math.max

internal object Surfaces {
    private fun border(c: Canvas, w: Int, h: Int, radius: Float, strokePx: Float) =
        Glass.rim(c, w, h, radius, strokePx)

    /** Latar widget sampul: cover memenuhi kartu, sorot atas, scrim bawah, border holografik. */
    fun coverBackground(ctx: Context, w: Int, h: Int, radius: Float, strokePx: Float, art: Bitmap?): Bitmap {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        c.save()
        c.clipPath(Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) })
        val p = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        if (art != null) {
            val s = max(w.toFloat() / art.width, h.toFloat() / art.height)
            val dw = art.width * s
            val dh = art.height * s
            c.drawBitmap(art, null, RectF((w - dw) / 2f, (h - dh) / 2f, (w + dw) / 2f, (h + dh) / 2f), p)
        } else {
            p.shader = LinearGradient(
                0f, 0f, w.toFloat(), h.toFloat(),
                intArrayOf(0xFF2A2044.toInt(), 0xFF1A3A30.toInt(), 0xFF143040.toInt()),
                floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP
            )
            c.drawRect(rect, p)
            p.shader = null
            val note = ctx.getDrawable(R.drawable.ic_vy_note)?.mutate()
            if (note != null) {
                val sz = (minOf(w, h) * 0.34f).toInt()
                val l = (w - sz) / 2
                val t = (h * 0.40f - sz / 2f).toInt()
                note.setBounds(l, t, l + sz, t + sz)
                note.setAlpha(150)
                note.draw(c)
            }
        }
        p.shader = LinearGradient(0f, 0f, 0f, h * 0.35f, 0x30FFFFFF, 0x00FFFFFF, Shader.TileMode.CLAMP)
        c.drawRect(rect, p)
        p.shader = LinearGradient(0f, h * 0.42f, 0f, h.toFloat(), 0x00000000, 0xD9000000.toInt(), Shader.TileMode.CLAMP)
        c.drawRect(rect, p)
        p.shader = null
        c.restore()
        border(c, w, h, radius, strokePx)
        return bmp
    }

    /** Ikon bulat gradien untuk shortcut aplikasi. */
    fun badge(ctx: Context, size: Int): Bitmap {
        val b = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(b)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.shader = LinearGradient(0f, 0f, size.toFloat(), size.toFloat(), Glass.CYAN, Glass.VIOLET, Shader.TileMode.CLAMP)
        c.drawCircle(size / 2f, size / 2f, size / 2f, p)
        val note = ctx.getDrawable(R.drawable.ic_vy_note)?.mutate()
        if (note != null) {
            note.setTint(Glass.INK)
            val s = (size * 0.5f).toInt()
            val o = (size - s) / 2
            note.setBounds(o, o, o + s, o + s)
            note.draw(c)
        }
        return b
    }
}
