package com.fixmob.litline

import android.app.UiModeManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.googlemobileads.GoogleMobileAdsPlugin

class MainActivity : FlutterActivity() {
    private companion object {
        /** The app says here how bright its paper is: see launch_paper.dart. */
        const val LAUNCH_PAPER = "litline/launch_paper"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GoogleMobileAdsPlugin.registerNativeAdFactory(flutterEngine, AdCardFactory.NAME, AdCardFactory(this))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LAUNCH_PAPER).setMethodCallHandler { call, result ->
            if (call.method == "setNightMode") {
                keepNightMode(call.arguments as? String)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    /**
     * The system draws the first picture of the next start light or dark by this, before the app runs, and keeps it
     * until it hears something else. Before Android 12 it cannot be told: there the first picture follows the phone.
     */
    private fun keepNightMode(nightMode: String?) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val mode = when (nightMode) {
            "yes" -> UiModeManager.MODE_NIGHT_YES
            "no" -> UiModeManager.MODE_NIGHT_NO
            // Like the phone.
            else -> UiModeManager.MODE_NIGHT_AUTO
        }
        getSystemService(UiModeManager::class.java).setApplicationNightMode(mode)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        GoogleMobileAdsPlugin.unregisterNativeAdFactory(flutterEngine, AdCardFactory.NAME)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
