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
                when (call.method) {
                    // Ostatnie sekundy przygotowania.
                    "tick" -> {
                        beep(ToneGenerator.TONE_PROP_BEEP, 90)
                        result.success(null)
                    }
                    // Początek ćwiczenia: jeden dłuższy dźwięk.
                    "start" -> {
                        beep(ToneGenerator.TONE_PROP_PROMPT, 500)
                        vibrate(longArrayOf(0, 350))
                        result.success(null)
                    }
                    "end" -> {
                        beep(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, 750)
                        vibrate(longArrayOf(0, 250, 120, 250))
                        result.success(null)
                    }
                    else -> result.notImplemented()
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
    private fun beep(type: Int, milliseconds: Int) {
        val tone = try {
            ToneGenerator(AudioManager.STREAM_MUSIC, ToneGenerator.MAX_VOLUME)
        } catch (_: RuntimeException) {
            return // Urządzenie nie ma wolnego kanału dźwięku, zostaje wibracja.
        }
        tone.startTone(type, milliseconds)
        Handler(Looper.getMainLooper()).postDelayed({ tone.release() }, milliseconds + 250L)
    }

    private fun vibrate(pattern: LongArray) {
        val vibrator = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(pattern, -1)
        }
    }
}
