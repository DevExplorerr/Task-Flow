package com.devexplorerr.task_flow

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "task_flow/restricted_device",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isRestrictedManufacturer" -> {
                    val manufacturer = Build.MANUFACTURER.lowercase(Locale.ROOT)
                    result.success(
                        listOf("tecno", "infinix", "itel")
                            .any { manufacturer.contains(it) },
                    )
                }
                else -> result.notImplemented()
            }
        }
    }
}
