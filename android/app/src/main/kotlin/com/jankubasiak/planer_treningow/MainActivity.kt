package com.jankubasiak.planer_treningow

import android.content.Context
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planer_treningow/signal")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    beep()
                    vibrate()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planer_treningow/screen")
            .setMethodCallHandler { call, result ->
                if (call.method == "keepOn") {
                    // Ekran nie gaśnie, póki ta flaga jest ustawiona na oknie.
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    // Dźwięk idzie tym samym kanałem co muzyka, więc słychać go w słuchawkach.
    private fun beep() {
        val tone = try {
            ToneGenerator(AudioManager.STREAM_MUSIC, ToneGenerator.MAX_VOLUME)
        } catch (_: RuntimeException) {
            return // Urządzenie nie ma wolnego kanału dźwięku, zostaje wibracja.
        }
        tone.startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 750)
        Handler(Looper.getMainLooper()).postDelayed({ tone.release() }, 1000)
    }

    private fun vibrate() {
        val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        val pattern = longArrayOf(0, 250, 120, 250)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(pattern, -1)
        }
    }
}
