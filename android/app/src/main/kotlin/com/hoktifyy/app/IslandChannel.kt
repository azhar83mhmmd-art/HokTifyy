package com.hoktifyy.app

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Jembatan Flutter <-> native untuk pengaturan Dynamic Island dan pemasangan widget. */
internal object IslandChannel {
    const val NAME = "vynora/home"

    private fun pinSupported(app: Context): Boolean =
        Build.VERSION.SDK_INT >= 26 && AppWidgetManager.getInstance(app).isRequestPinAppWidgetSupported

    private fun widgetClass(kind: String?): Class<*> = when (kind) {
        "streak" -> VynoraStreakWidget::class.java
        "stats" -> VynoraStatsWidget::class.java
        "clock" -> VynoraClockWidget::class.java
        "cover" -> VynoraCoverWidget::class.java
        else -> VynoraWidget::class.java
    }

    private fun countOf(app: Context, cls: Class<*>): Int =
        AppWidgetManager.getInstance(app).getAppWidgetIds(ComponentName(app, cls)).size

    private fun status(app: Context): Map<String, Any> {
        val perKind = mapOf(
            "player" to countOf(app, VynoraWidget::class.java),
            "streak" to countOf(app, VynoraStreakWidget::class.java),
            "stats" to countOf(app, VynoraStatsWidget::class.java),
            "clock" to countOf(app, VynoraClockWidget::class.java),
            "cover" to countOf(app, VynoraCoverWidget::class.java)
        )
        return mapOf(
            "supported" to true,
            "hasPermission" to IslandPrefs.canDraw(app),
            "enabled" to IslandPrefs.enabled(app),
            "running" to IslandService.running,
            "offsetDp" to IslandPrefs.offsetDp(app),
            "canPinWidget" to pinSupported(app),
            "widgetCount" to perKind.values.sum(),
            "widgets" to perKind,
            "themeId" to WidgetThemes.currentId(app),
            "pauseMode" to IslandPrefs.pauseMode(app)
        )
    }

    fun register(activity: Activity, messenger: BinaryMessenger) {
        val app = activity.applicationContext
        MethodChannel(messenger, NAME).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(status(app))
                    "setEnabled" -> {
                        val on = call.argument<Boolean>("enabled") ?: false
                        IslandPrefs.setEnabled(app, on)
                        if (on) { MediaBridge.connect(app); IslandService.ensureRunning(app) }
                        else IslandService.stop(app)
                        result.success(status(app))
                    }
                    "requestPermission" -> {
                        val i = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + app.packageName))
                        activity.startActivity(i)
                        result.success(true)
                    }
                    "openAppSettings" -> {
                        val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + app.packageName))
                        activity.startActivity(i)
                        result.success(true)
                    }
                    "setOffset" -> {
                        IslandPrefs.setOffset(app, call.argument<Int>("offsetDp") ?: 0)
                        IslandService.refresh(app)
                        result.success(status(app))
                    }
                    "preview" -> result.success(IslandService.preview(app))
                    "pinWidget" -> {
                        if (pinSupported(app)) {
                            val cls = widgetClass(call.argument<String>("kind"))
                            AppWidgetManager.getInstance(app)
                                .requestPinAppWidget(ComponentName(app, cls), null, null)
                            result.success(true)
                        } else result.success(false)
                    }
                    "setTheme" -> {
                        WidgetThemes.set(app, call.argument<Int>("id") ?: 0)
                        KitRenderer.invalidate()
                        result.success(status(app))
                    }
                    "setPauseMode" -> {
                        IslandPrefs.setPauseMode(app, call.argument<Int>("mode") ?: 0)
                        result.success(status(app))
                    }
                    "stats" -> {
                        ListenStats.tick(app, MediaBridge.snapshot.playing)
                        val st = ListenStats.summary(app)
                        result.success(mapOf(
                            "streak" to st.streak,
                            "best" to st.best,
                            "todayMs" to st.todayMs,
                            "totalMs" to st.totalMs,
                            "weekMs" to st.weekMs.toList(),
                            "weekInitials" to st.weekInitials.map { it.toString() },
                            "goalMs" to ListenStats.GOAL_MS
                        ))
                    }
                    else -> result.notImplemented()
                }
            } catch (t: Throwable) {
                result.error("vynora_home", t.message, null)
            }
        }
    }
}
