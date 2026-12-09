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

    private fun status(app: Context): Map<String, Any> {
        val ids = AppWidgetManager.getInstance(app)
            .getAppWidgetIds(ComponentName(app, VynoraWidget::class.java))
        return mapOf(
            "supported" to true,
            "hasPermission" to IslandPrefs.canDraw(app),
            "enabled" to IslandPrefs.enabled(app),
            "running" to IslandService.running,
            "offsetDp" to IslandPrefs.offsetDp(app),
            "style" to IslandPrefs.style(app),
            "canPinWidget" to pinSupported(app),
            "widgetCount" to ids.size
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
                    "setStyle" -> {
                        IslandPrefs.setStyle(app, call.argument<Int>("style") ?: 0)
                        IslandService.refresh(app)
                        result.success(status(app))
                    }
                    "preview" -> result.success(IslandService.preview(app))
                    "openSettings" -> {
                        activity.startActivity(Intent(activity, HomeSettingsActivity::class.java))
                        result.success(true)
                    }
                    "pinWidget" -> {
                        if (pinSupported(app)) {
                            AppWidgetManager.getInstance(app)
                                .requestPinAppWidget(ComponentName(app, VynoraWidget::class.java), null, null)
                            result.success(true)
                        } else result.success(false)
                    }
                    else -> result.notImplemented()
                }
            } catch (t: Throwable) {
                result.error("vynora_home", t.message, null)
            }
        }
    }
}
