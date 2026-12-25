package io.lumenfold.lumenfold

import android.os.Build
import android.os.Bundle
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "io.lumenfold/native"
    }

    private val synthEngine by lazy { OpticalSynthEngine(applicationContext) }
    private val hapticEngine by lazy { HapticEngine(applicationContext) }
    private val storageBridge by lazy { StorageBridge(applicationContext) }
    private var methodChannel: MethodChannel? = null
    private var synthInitialized = false
    private var storageInitialized = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
            window.isStatusBarContrastEnforced = false
        }
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.isAppearanceLightStatusBars = false
        controller.isAppearanceLightNavigationBars = false
    }

    private fun safeReply(result: MethodChannel.Result, value: Any?) {
        if (isDestroyed || isFinishing) return
        try {
            result.success(value)
        } catch (_: Throwable) {
            // Ignore detached Flutter engine replies during Activity teardown.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "playNote" -> {
                    val freq = (call.argument<Number>("freq") ?: 440.0).toFloat()
                    val vel = (call.argument<Number>("vel") ?: 0.7).toFloat()
                    val timbre = (call.argument<Number>("timbre") ?: 1).toInt()
                    val pan = (call.argument<Number>("pan") ?: 0.0).toFloat()
                    synthInitialized = true
                    synthEngine.triggerNote(freq, vel, timbre, pan)
                    safeReply(result, null)
                }
                "setAudioMuted" -> {
                    val muted = call.argument<Boolean>("muted") ?: false
                    synthInitialized = true
                    synthEngine.setMuted(muted)
                    safeReply(result, null)
                }
                "pauseAudio" -> {
                    if (synthInitialized) synthEngine.pause()
                    safeReply(result, null)
                }
                "resumeAudio" -> {
                    if (synthInitialized) synthEngine.resume()
                    safeReply(result, null)
                }
                "haptic" -> {
                    val kind = call.argument<String>("kind") ?: "detent"
                    hapticEngine.trigger(kind)
                    safeReply(result, null)
                }
                "storageGet" -> {
                    val key = call.argument<String>("key")
                    if (key == null) {
                        safeReply(result, null)
                    } else {
                        storageInitialized = true
                        storageBridge.getStringAsync(key) { value -> safeReply(result, value) }
                    }
                }
                "storagePut" -> {
                    val key = call.argument<String>("key")
                    val value = call.argument<String>("value")
                    if (key == null || value == null) {
                        safeReply(result, false)
                    } else {
                        storageInitialized = true
                        storageBridge.putStringAsync(key, value) { ok -> safeReply(result, ok) }
                    }
                }
                "storageRemove" -> {
                    val key = call.argument<String>("key")
                    if (key == null) {
                        safeReply(result, false)
                    } else {
                        storageInitialized = true
                        storageBridge.removeAsync(key) { ok -> safeReply(result, ok) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onPause() {
        super.onPause()
        if (synthInitialized) {
            synthEngine.pause()
        }
    }

    override fun onResume() {
        super.onResume()
        if (synthInitialized) {
            synthEngine.resume()
        }
    }

    override fun onDestroy() {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        if (synthInitialized) {
            synthEngine.release()
        }
        if (storageInitialized) {
            storageBridge.shutdown()
        }
        super.onDestroy()
    }
}
