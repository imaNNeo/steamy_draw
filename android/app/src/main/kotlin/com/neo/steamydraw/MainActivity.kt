package com.neo.steamydraw

import android.view.Surface
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "steamy_draw/screen")
            .setMethodCallHandler { call, result ->
                if (call.method == "isTurned") result.success(isTurned()) else result.notImplemented()
            }
    }

    /** Whether the screen is a quarter turn away from how the device was built. */
    private fun isTurned(): Boolean {
        @Suppress("DEPRECATION")
        val rotation = windowManager.defaultDisplay.rotation
        return rotation == Surface.ROTATION_90 || rotation == Surface.ROTATION_270
    }
}
