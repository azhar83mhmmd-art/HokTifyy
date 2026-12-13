package com.hoktifyy.app

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val iconCount = 25

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Animasi masuk: hanya saat dibuka baru dan belum ada musik yang berjalan.
        if (savedInstanceState == null && !MediaBridge.snapshot.hasSession && Motion.enabled(this)) {
            IntroOverlay(this).show { Promo.maybeShow(this) }
        }
        publishShortcut()
    }

    /** Tekan lama ikon aplikasi untuk membuka Dynamic Island & Widget. */
    private fun publishShortcut() {
        if (Build.VERSION.SDK_INT < 25) return
        try {
            val sm = getSystemService(ShortcutManager::class.java) ?: return
            val intent = Intent(this, HomeSettingsActivity::class.java).setAction(Intent.ACTION_VIEW)
            val sc = ShortcutInfo.Builder(this, "home_settings")
                .setShortLabel("Island & Widget")
                .setLongLabel("Dynamic Island & Widget")
                .setIcon(Icon.createWithBitmap(Surfaces.badge(this, 192)))
                .setIntent(intent)
                .build()
            sm.dynamicShortcuts = listOf(sc)
        } catch (_: Throwable) {}
    }

    private fun alias(i: Int) =
        ComponentName(packageName, "com.hoktifyy.app.Icon" + i.toString().padStart(2, '0'))

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(com.vynora.island.VynoraIslandPlugin())
        // Satu jembatan ke MediaSession audio_service dipakai widget dan Dynamic Island.
        VynoraWidget.connect(applicationContext)
        IslandChannel.register(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vynora/app_icon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "get" -> {
                        var current = 1
                        for (i in 1..iconCount) {
                            val st = packageManager.getComponentEnabledSetting(alias(i))
                            if (st == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) { current = i; break }
                        }
                        result.success(current)
                    }
                    "set" -> {
                        val target = call.argument<Int>("index") ?: 1
                        if (target < 1 || target > iconCount) { result.error("range", "index", null); return@setMethodCallHandler }
                        packageManager.setComponentEnabledSetting(alias(target),
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP)
                        for (i in 1..iconCount) if (i != target) {
                            packageManager.setComponentEnabledSetting(alias(i),
                                PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // Island disembunyikan selama Vynora terlihat (aplikasi punya mini player sendiri).
    override fun onStart() {
        super.onStart()
        MediaBridge.setAppForeground(applicationContext, true)
    }

    override fun onStop() {
        MediaBridge.setAppForeground(applicationContext, false)
        super.onStop()
    }
}
