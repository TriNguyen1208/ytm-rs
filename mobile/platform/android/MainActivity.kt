package io.github.grapedjuice.ytmrs.ytm_mobile

import android.webkit.CookieManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val channelName = "ytm_rs/cookies"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getYoutubeCookies" -> {
                        val cm = CookieManager.getInstance()
                        cm.flush()
                        val ytCookies = cm.getCookie("https://music.youtube.com") ?: ""
                        result.success(ytCookies)
                    }
                    "clearAllCookies" -> {
                        val cm = CookieManager.getInstance()
                        cm.removeAllCookies { _ ->
                            cm.flush()
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
