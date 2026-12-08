package com.hoktifyy.app

import android.content.ComponentName
import android.content.pm.PackageManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val iconCount = 25

    private fun alias(i: Int) =
        ComponentName(packageName, "com.hoktifyy.app.Icon" + i.toString().padStart(2, '0'))

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
}
