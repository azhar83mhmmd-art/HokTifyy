package com.hoktifyy.app

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import android.widget.Toast

/**
 * Pengaturan native Dynamic Island + galeri widget. Berdiri sendiri (tidak butuh halaman Flutter),
 * dibuka dari shortcut ikon aplikasi, kartu pengantar, atau MethodChannel `openSettings`.
 */
class HomeSettingsActivity : Activity() {

    private lateinit var swIsland: Switch
    private lateinit var tvStatus: TextView
    private lateinit var seekOffset: SeekBar
    private lateinit var tvOffset: TextView
    private lateinit var tvGoal: TextView
    private var syncing = false

    private val d by lazy { resources.displayMetrics.density }
    private fun dp(v: Float): Int = (v * d).toInt()
    private fun dpf(v: Float): Float = v * d

    // ------------------------------------------------------------------ pembuat view

    private fun label(txt: String, sp: Float, color: Int, bold: Boolean = false): TextView {
        val t = TextView(this)
        t.text = txt
        t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
        t.setTextColor(color)
        t.typeface = Typeface.create(if (bold) "sans-serif-medium" else "sans-serif", Typeface.NORMAL)
        return t
    }

    private fun card(): LinearLayout {
        val l = LinearLayout(this)
        l.orientation = LinearLayout.VERTICAL
        l.setPadding(dp(18f), dp(16f), dp(18f), dp(16f))
        l.background = GradientDrawable().apply {
            setCornerRadius(dpf(24f))
            setColor(0x1AFFFFFF)
            setStroke(dp(1f), 0x33FFFFFF)
        }
        return l
    }

    private fun pill(txt: String, primary: Boolean, onClick: () -> Unit): TextView {
        val t = label(txt, 13.5f, if (primary) Glass.INK else Glass.WHITE, true)
        t.gravity = Gravity.CENTER
        t.setPadding(dp(18f), dp(11f), dp(18f), dp(11f))
        t.background = GradientDrawable().apply {
            setCornerRadius(dpf(22f))
            if (primary) {
                setOrientation(GradientDrawable.Orientation.LEFT_RIGHT)
                setColors(intArrayOf(0xFFFFFFFF.toInt(), 0xFFE3E8E6.toInt()))
            } else {
                setColor(0x1FFFFFFF)
                setStroke(dp(1f), 0x33FFFFFF)
            }
        }
        t.isClickable = true
        t.setOnClickListener { onClick() }
        t.setOnTouchListener { v, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> v.animate().scaleX(0.95f).scaleY(0.95f).setDuration(90).start()
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL ->
                    v.animate().scaleX(1f).scaleY(1f).setDuration(150).start()
            }
            false
        }
        return t
    }

    private fun styleSeek(s: SeekBar) {
        if (Build.VERSION.SDK_INT >= 21) {
            s.progressTintList = ColorStateList.valueOf(Glass.CYAN)
            s.progressBackgroundTintList = ColorStateList.valueOf(0x33FFFFFF)
            s.thumbTintList = ColorStateList.valueOf(Glass.WHITE)
        }
    }

    private fun styleSwitch(s: Switch) {
        if (Build.VERSION.SDK_INT >= 23) {
            val states = arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf())
            s.thumbTintList = ColorStateList(states, intArrayOf(Glass.CYAN, 0xFFB5BFBA.toInt()))
            s.trackTintList = ColorStateList(states, intArrayOf(0x668FE8FF, 0x44FFFFFF))
        }
    }

    // ------------------------------------------------------------------ layar

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = 0xFF0B1210.toInt()
        window.navigationBarColor = 0xFF10161A.toInt()
        MediaBridge.connect(this)

        val root = FrameLayout(this)
        root.background = GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(0xFF0B1210.toInt(), 0xFF10161A.toInt(), 0xFF1A1330.toInt())
        )
        val scroll = ScrollView(this)
        scroll.isVerticalScrollBarEnabled = false
        val col = LinearLayout(this)
        col.orientation = LinearLayout.VERTICAL
        col.setPadding(dp(20f), dp(14f), dp(20f), dp(40f))
        scroll.addView(col)
        root.addView(scroll, FrameLayout.LayoutParams(-1, -1))
        setContentView(root)

        val sections = ArrayList<View>()

        // --- header
        val header = LinearLayout(this)
        header.gravity = Gravity.CENTER_VERTICAL
        val back = ImageView(this)
        back.setImageResource(R.drawable.ic_vy_back)
        back.scaleType = ImageView.ScaleType.CENTER_INSIDE
        back.setPadding(dp(10f), dp(10f), dp(10f), dp(10f))
        back.contentDescription = "Kembali"
        back.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(0x1FFFFFFF)
            setStroke(dp(1f), 0x33FFFFFF)
        }
        back.setOnClickListener { finish() }
        header.addView(back, LinearLayout.LayoutParams(dp(42f), dp(42f)))
        val titles = LinearLayout(this)
        titles.orientation = LinearLayout.VERTICAL
        titles.addView(label("Dynamic Island & Widget", 21f, Glass.WHITE, true))
        titles.addView(label("Kontrol musik dari mana saja", 12.5f, 0xB3FFFFFF.toInt()))
        header.addView(titles, LinearLayout.LayoutParams(0, -2, 1f).apply { marginStart = dp(14f) })
        col.addView(header)
        sections.add(header)

        // --- Dynamic Island
        col.addView(label("DYNAMIC ISLAND", 10.5f, Glass.MINT, true).apply {
            letterSpacing = 0.16f
            setPadding(dp(4f), dp(26f), 0, dp(10f))
        })
        val island = card()
        val top = LinearLayout(this)
        top.gravity = Gravity.CENTER_VERTICAL
        val tcol = LinearLayout(this)
        tcol.orientation = LinearLayout.VERTICAL
        tcol.addView(label("Kapsul musik melayang", 16f, Glass.WHITE, true))
        tvStatus = label("", 12.5f, 0xB3FFFFFF.toInt())
        tcol.addView(tvStatus, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(3f) })
        top.addView(tcol, LinearLayout.LayoutParams(0, -2, 1f))
        swIsland = Switch(this)
        styleSwitch(swIsland)
        top.addView(swIsland)
        island.addView(top)

        island.addView(label("Posisi vertikal", 12f, 0xB3FFFFFF.toInt()).apply { setPadding(0, dp(16f), 0, 0) })
        tvOffset = label("", 12f, Glass.CYAN, true)
        island.addView(tvOffset)
        seekOffset = SeekBar(this)
        seekOffset.max = 56
        styleSeek(seekOffset)
        island.addView(seekOffset, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(2f) })

        val btns = LinearLayout(this)
        btns.setPadding(0, dp(14f), 0, 0)
        btns.addView(pill("Tes tampilan", true) { testIsland() })
        btns.addView(pill("Info aplikasi", false) { openAppInfo() },
            LinearLayout.LayoutParams(-2, -2).apply { marginStart = dp(10f) })
        island.addView(btns)
        island.addView(label(
            "Tidak muncul di Xiaomi, Oppo, atau Vivo? Di info aplikasi izinkan \"Tampilkan jendela pop-up saat berjalan di latar belakang\" dan mulai otomatis.",
            11f, 0x8CFFFFFF.toInt()
        ).apply { setPadding(0, dp(12f), 0, 0) })
        col.addView(island)
        sections.add(island)

        swIsland.setOnCheckedChangeListener { btn, on ->
            if (!syncing) {
                if (on) {
                    if (IslandPrefs.canDraw(this)) {
                        IslandPrefs.setEnabled(this, true)
                        IslandService.ensureRunning(this)
                    } else {
                        syncing = true; btn.isChecked = false; syncing = false
                        askPermission()
                    }
                } else {
                    IslandPrefs.setEnabled(this, false)
                    IslandService.stop(this)
                }
                refresh()
            }
        }
        seekOffset.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(s: SeekBar, p: Int, fromUser: Boolean) { tvOffset.text = (p - 8).toString() + " dp" }
            override fun onStartTrackingTouch(s: SeekBar) {}
            override fun onStopTrackingTouch(s: SeekBar) {
                IslandPrefs.setOffset(this@HomeSettingsActivity, s.progress - 8)
                IslandService.refresh(this@HomeSettingsActivity)
                testIsland()
            }
        })

        // --- Widget
        col.addView(label("WIDGET LAYAR UTAMA", 10.5f, Glass.MINT, true).apply {
            letterSpacing = 0.16f
            setPadding(dp(4f), dp(26f), 0, dp(4f))
        })
        col.addView(label("Pilih gaya, lalu tekan Pasang. Ukuran bisa diubah setelah terpasang.", 12f, 0xB3FFFFFF.toInt()).apply {
            setPadding(dp(4f), 0, 0, dp(12f))
        })
        val hs = HorizontalScrollView(this)
        hs.isHorizontalScrollBarEnabled = false
        hs.clipToPadding = false
        val strip = LinearLayout(this)
        hs.addView(strip)
        val u = 2.4f
        val sample = StatsStore.sample()
        addWidgetCard(strip, "Pemutar", "Cover, progres, dan kontrol lengkap. Tiga ukuran otomatis.",
            null, VynoraWidget::class.java)
        addWidgetCard(strip, "Sampul", "Cover penuh dengan tombol play dan next.",
            StatCards.coverPreview(this, 300, 300, u), VynoraCoverWidget::class.java)
        addWidgetCard(strip, "Streak", "Hari beruntun mendengarkan dan 7 hari terakhir.",
            StatCards.streak(600, 360, u, sample), StreakWidget::class.java)
        addWidgetCard(strip, "Hari Ini", "Cincin target menit, jumlah lagu, grafik mingguan.",
            StatCards.today(600, 360, u, sample), TodayWidget::class.java)
        col.addView(hs)
        sections.add(hs)

        // --- target harian
        col.addView(label("TARGET HARIAN", 10.5f, Glass.MINT, true).apply {
            letterSpacing = 0.16f
            setPadding(dp(4f), dp(26f), 0, dp(10f))
        })
        val goal = card()
        goal.addView(label("Menit mendengarkan per hari", 15f, Glass.WHITE, true))
        tvGoal = label("", 12.5f, Glass.CYAN, true)
        goal.addView(tvGoal, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(3f) })
        val seekGoal = SeekBar(this)
        seekGoal.max = 34
        seekGoal.progress = ((StatsStore.goalMinutes(this) - 10) / 5).coerceIn(0, 34)
        styleSeek(seekGoal)
        goal.addView(seekGoal, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(4f) })
        goal.addView(label("Dipakai widget Hari Ini. Streak dihitung bila kamu mendengarkan minimal 1 menit sehari.",
            11f, 0x8CFFFFFF.toInt()).apply { setPadding(0, dp(8f), 0, 0) })
        col.addView(goal)
        sections.add(goal)
        tvGoal.text = StatsStore.goalMinutes(this).toString() + " menit"
        seekGoal.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(s: SeekBar, p: Int, fromUser: Boolean) { tvGoal.text = (10 + p * 5).toString() + " menit" }
            override fun onStartTrackingTouch(s: SeekBar) {}
            override fun onStopTrackingTouch(s: SeekBar) {
                StatsStore.setGoalMinutes(this@HomeSettingsActivity, 10 + s.progress * 5)
                StatRenderer.renderAll(this@HomeSettingsActivity)
            }
        })

        // --- transparansi latar widget Pemutar
        col.addView(label("TRANSPARANSI DAN WARNA WIDGET", 10.5f, Glass.MINT, true).apply {
            letterSpacing = 0.16f
            setPadding(dp(4f), dp(26f), 0, dp(10f))
        })
        val alphaCard = card()
        alphaCard.addView(label("Latar kaca widget Pemutar", 15f, Glass.WHITE, true))
        val tvAlpha = label("", 12.5f, Glass.CYAN, true)
        alphaCard.addView(tvAlpha, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(3f) })
        val seekAlpha = SeekBar(this)
        seekAlpha.max = 80
        val curAlpha = getSharedPreferences("vynora_island", MODE_PRIVATE)
            .getInt("widget_bg_alpha", 100).coerceIn(20, 100)
        seekAlpha.progress = curAlpha - 20
        styleSeek(seekAlpha)
        alphaCard.addView(seekAlpha, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(4f) })
        alphaCard.addView(label("Makin kecil, makin tembus pandang. Berlaku untuk widget Pemutar.",
            11f, 0x8CFFFFFF.toInt()).apply { setPadding(0, dp(8f), 0, 0) })
        alphaCard.addView(label("Warna tinta", 13f, Glass.WHITE, true),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(16f) })
        val tintValues = intArrayOf(0, 0xFF7C5CFF.toInt(), 0xFF2DD4BF.toInt(),
            0xFFFF4D8D.toInt(), 0xFFFFB04D.toInt(), 0xFF38BDF8.toInt())
        val tintNames = arrayOf("Otomatis", "Violet", "Teal", "Rose", "Amber", "Biru")
        val tintPrefs = getSharedPreferences("vynora_island", MODE_PRIVATE)
        val tintRow = LinearLayout(this)
        tintRow.orientation = LinearLayout.HORIZONTAL
        val tintChips = ArrayList<TextView>()
        val paintChips = {
            val cur = tintPrefs.getInt("widget_tint", 0)
            for (i in tintChips.indices) tintChips[i].alpha = if (tintValues[i] == cur) 1f else 0.45f
        }
        for (i in tintValues.indices) {
            val chip = label(tintNames[i], 12f,
                if (tintValues[i] == 0) Glass.WHITE else 0xFF101216.toInt(), true)
            chip.gravity = Gravity.CENTER
            chip.setPadding(dp(14f), dp(9f), dp(14f), dp(9f))
            chip.background = GradientDrawable().apply {
                cornerRadius = dpf(99f)
                setColor(if (tintValues[i] == 0) 0x33FFFFFF else tintValues[i])
            }
            chip.setOnClickListener {
                tintPrefs.edit().putInt("widget_tint", tintValues[i]).apply()
                paintChips()
                WidgetRenderer.requestRender(0)
            }
            tintChips.add(chip)
            tintRow.addView(chip, LinearLayout.LayoutParams(-2, -2).apply { marginEnd = dp(8f) })
        }
        paintChips()
        val tintScroll = HorizontalScrollView(this)
        tintScroll.isHorizontalScrollBarEnabled = false
        tintScroll.addView(tintRow)
        alphaCard.addView(tintScroll, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8f) })

        col.addView(alphaCard)
        sections.add(alphaCard)
        tvAlpha.text = curAlpha.toString() + "%"
        seekAlpha.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(s: SeekBar, p: Int, fromUser: Boolean) { tvAlpha.text = (p + 20).toString() + "%" }
            override fun onStartTrackingTouch(s: SeekBar) {}
            override fun onStopTrackingTouch(s: SeekBar) {
                getSharedPreferences("vynora_island", MODE_PRIVATE).edit()
                    .putInt("widget_bg_alpha", s.progress + 20).apply()
                WidgetRenderer.requestRender(0)
            }
        })

        refresh()
        reveal(sections)
    }

    private fun addWidgetCard(strip: LinearLayout, name: String, desc: String, preview: android.graphics.Bitmap?, cls: Class<*>) {
        val c = card()
        val img = ImageView(this)
        img.adjustViewBounds = true
        img.scaleType = ImageView.ScaleType.FIT_CENTER
        if (preview != null) img.setImageBitmap(preview) else img.setImageResource(R.drawable.vynora_widget_preview_image)
        c.addView(img, LinearLayout.LayoutParams(-1, -2))
        c.addView(label(name, 16f, Glass.WHITE, true), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12f) })
        c.addView(label(desc, 12f, 0xB3FFFFFF.toInt()), LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(2f) })
        c.addView(pill("Pasang", true) { pin(cls) }, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12f) })
        strip.addView(c, LinearLayout.LayoutParams(dp(270f), -2).apply { marginEnd = dp(12f) })
    }

    // ------------------------------------------------------------------ aksi

    override fun onResume() {
        super.onResume()
        refresh()
    }

    private fun refresh() {
        val can = IslandPrefs.canDraw(this)
        val en = IslandPrefs.enabled(this)
        syncing = true
        swIsland.isChecked = en && can
        syncing = false
        tvStatus.text = when {
            en && can -> "Aktif. Muncul saat Vynora di latar belakang."
            en -> "Menunggu izin tampil di atas aplikasi lain."
            else -> "Nonaktif. Kontrol musik tetap ada di notifikasi."
        }
        val off = IslandPrefs.offsetDp(this)
        seekOffset.progress = off + 8
        tvOffset.text = off.toString() + " dp"
        seekOffset.isEnabled = en && can
        seekOffset.alpha = if (en && can) 1f else 0.4f
    }

    private fun askPermission() {
        AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle("Izin tampil di atas aplikasi lain")
            .setMessage(
                "Dynamic Island adalah kapsul kecil yang melayang di atas aplikasi lain, " +
                    "supaya kamu bisa mengganti lagu tanpa membuka Vynora. Android mewajibkan izin ini.\n\n" +
                    "Izin hanya dipakai untuk kapsul musik dan bisa dicabut kapan saja. " +
                    "Tanpa izin, kontrol musik tetap ada di notifikasi."
            )
            .setNegativeButton("Nanti", null)
            .setPositiveButton("Lanjutkan") { _, _ ->
                IslandPrefs.setEnabled(this, true)
                try {
                    startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + packageName)))
                } catch (_: Throwable) {
                    openAppInfo()
                }
            }
            .show()
    }

    private fun testIsland() {
        if (!IslandService.preview(this)) {
            Toast.makeText(this, "Beri izin dulu untuk melihat kapsul.", Toast.LENGTH_SHORT).show()
        }
    }

    private fun openAppInfo() {
        try {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + packageName)))
        } catch (_: Throwable) {}
    }

    private fun pin(cls: Class<*>) {
        val mgr = AppWidgetManager.getInstance(this)
        if (Build.VERSION.SDK_INT >= 26 && mgr.isRequestPinAppWidgetSupported) {
            mgr.requestPinAppWidget(ComponentName(this, cls), null, null)
        } else {
            Toast.makeText(this, "Tekan lama layar utama, pilih Widget, lalu cari Vynora.", Toast.LENGTH_LONG).show()
        }
    }

    private fun reveal(views: List<View>) {
        if (!Motion.enabled(this)) return
        views.forEachIndexed { i, v ->
            v.alpha = 0f
            v.translationY = dpf(22f)
            v.animate().alpha(1f).translationY(0f).setStartDelay(i * 70L).setDuration(420)
                .setInterpolator(DecelerateInterpolator()).start()
        }
    }
}
