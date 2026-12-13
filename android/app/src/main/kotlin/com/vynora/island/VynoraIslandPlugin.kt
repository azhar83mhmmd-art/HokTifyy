package com.vynora.island

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Plugin kecil untuk Dynamic Island + pemasangan widget.
 * Daftarkan di MainActivity.configureFlutterEngine:
 *     flutterEngine.plugins.add(com.vynora.island.VynoraIslandPlugin())
 */
class VynoraIslandPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
    private var activity: Activity? = null

    private lateinit var channel: MethodChannel
    private lateinit var overlay: VynoraIslandOverlay
    private lateinit var appCtx: android.content.Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appCtx = binding.applicationContext
        overlay = VynoraIslandOverlay(appCtx)
        channel = MethodChannel(binding.binaryMessenger, "vynora/dynamic_island")
        channel.setMethodCallHandler(this)
        overlay.onAction = { action -> channel.invokeMethod("action", action) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        overlay.remove()
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) { activity = binding.activity }
    override fun onDetachedFromActivityForConfigChanges() { activity = null }
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) { activity = binding.activity }
    override fun onDetachedFromActivity() { activity = null }

    private fun displayOf(act: Activity): android.view.Display? = runCatching {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) act.display
        else @Suppress("DEPRECATION") act.windowManager.defaultDisplay
    }.getOrNull()

    /** Mode layar dengan resolusi fisik yang sama dengan mode aktif. */
    private fun sameResolutionModes(d: android.view.Display): List<android.view.Display.Mode> {
        val cur = d.mode
        return d.supportedModes.filter {
            it.physicalWidth == cur.physicalWidth && it.physicalHeight == cur.physicalHeight
        }
    }

    @Suppress("UNCHECKED_CAST")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasPermission" -> result.success(overlay.canDraw())

            "requestPermission" -> {
                val i = Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:${appCtx.packageName}"),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                runCatching { appCtx.startActivity(i) }
                result.success(null)
            }

            "update" -> {
                overlay.update(call.arguments as Map<String, Any?>)
                result.success(null)
            }

            "hide" -> {
                overlay.remove()
                result.success(null)
            }

            "listWidgets" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                    result.success(emptyList<Map<String, String>>())
                    return
                }
                val mgr = AppWidgetManager.getInstance(appCtx)
                val list = mgr.getInstalledProvidersForPackage(appCtx.packageName, null).map {
                    mapOf(
                        "label" to it.loadLabel(appCtx.packageManager),
                        "className" to it.provider.className,
                    )
                }
                result.success(list)
            }

            "pinWidget" -> {
                val cls = (call.arguments as? Map<String, Any?>)?.get("className") as? String
                if (cls == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                    result.success(false)
                    return
                }
                val mgr = AppWidgetManager.getInstance(appCtx)
                val ok = mgr.isRequestPinAppWidgetSupported &&
                    mgr.requestPinAppWidget(ComponentName(appCtx.packageName, cls), null, null)
                result.success(ok)
            }

            "refreshInfo" -> {
                val d = activity?.let { displayOf(it) }
                if (d == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                    result.success(null)
                } else {
                    val max = sameResolutionModes(d).maxOfOrNull { it.refreshRate } ?: d.refreshRate
                    result.success(mapOf("current" to d.refreshRate.toDouble(), "max" to max.toDouble()))
                }
            }

            // true = izinkan laju tertinggi layar; false = batasi ke sekitar 60 Hz.
            "setHighRefresh" -> {
                val enabled = (call.arguments as? Map<String, Any?>)?.get("enabled") as? Boolean ?: true
                val act = activity
                val d = act?.let { displayOf(it) }
                if (act == null || d == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                    result.success(false)
                    return
                }
                val modes = sameResolutionModes(d)
                val target = if (enabled) modes.maxByOrNull { it.refreshRate }
                else modes.minByOrNull { kotlin.math.abs(it.refreshRate - 60f) }
                if (target == null) {
                    result.success(false)
                    return
                }
                act.runOnUiThread {
                    val lp = act.window.attributes
                    lp.preferredDisplayModeId = target.modeId
                    act.window.attributes = lp
                    result.success(true)
                }
            }

            else -> result.notImplemented()
        }
    }
}
