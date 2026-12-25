package io.lumenfold.lumenfold

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * Native Android tactile haptic bridge delivering finely tuned brass detent ticks,
 * magnetic snap clicks, crystal resonance locks, and victory swells.
 * Uses Android 11+ VibrationEffect.Composition hardware primitives when supported,
 * with amplitude-aware fallback for legacy/budget HALs.
 */
class HapticEngine(context: Context) {
    private val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        val mgr = context.applicationContext.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
        mgr?.defaultVibrator
    } else {
        @Suppress("DEPRECATION")
        context.applicationContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
    }

    fun trigger(kind: String) {
        val v = vibrator ?: return
        if (!v.hasVibrator()) return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && triggerPrimitive(v, kind)) {
                return
            }
            val hasAmp = v.hasAmplitudeControl()
            when (kind) {
                "detent" -> v.vibrate(
                    VibrationEffect.createOneShot(10L, if (hasAmp) 48 else VibrationEffect.DEFAULT_AMPLITUDE)
                )
                "snap" -> v.vibrate(
                    VibrationEffect.createOneShot(16L, if (hasAmp) 96 else VibrationEffect.DEFAULT_AMPLITUDE)
                )
                "crystal" -> v.vibrate(
                    VibrationEffect.createOneShot(26L, if (hasAmp) 148 else VibrationEffect.DEFAULT_AMPLITUDE)
                )
                "victory" -> {
                    val timings = longArrayOf(0L, 22L, 48L, 36L, 45L, 54L)
                    if (hasAmp) {
                        val amps = intArrayOf(0, 90, 0, 145, 0, 210)
                        v.vibrate(VibrationEffect.createWaveform(timings, amps, -1))
                    } else {
                        v.vibrate(VibrationEffect.createWaveform(timings, -1))
                    }
                }
                else -> v.vibrate(
                    VibrationEffect.createOneShot(12L, if (hasAmp) 64 else VibrationEffect.DEFAULT_AMPLITUDE)
                )
            }
        } catch (_: Throwable) {
            // Gracefully ignore restricted vibration environments.
        }
    }

    private fun triggerPrimitive(v: Vibrator, kind: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return when (kind) {
            "detent" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_LOW_TICK)
                ) {
                    val effect = VibrationEffect.startComposition()
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_LOW_TICK, 0.55f)
                        .compose()
                    v.vibrate(effect)
                    true
                } else if (v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_TICK)) {
                    val effect = VibrationEffect.startComposition()
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.45f)
                        .compose()
                    v.vibrate(effect)
                    true
                } else {
                    false
                }
            }
            "snap" -> {
                if (v.areAllPrimitivesSupported(VibrationEffect.Composition.PRIMITIVE_CLICK)) {
                    val effect = VibrationEffect.startComposition()
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.72f)
                        .compose()
                    v.vibrate(effect)
                    true
                } else {
                    false
                }
            }
            "crystal" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    v.areAllPrimitivesSupported(
                        VibrationEffect.Composition.PRIMITIVE_QUICK_RISE,
                        VibrationEffect.Composition.PRIMITIVE_CLICK
                    )
                ) {
                    val effect = VibrationEffect.startComposition()
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_QUICK_RISE, 0.55f)
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 0.85f, 18)
                        .compose()
                    v.vibrate(effect)
                    true
                } else {
                    false
                }
            }
            "victory" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    v.areAllPrimitivesSupported(
                        VibrationEffect.Composition.PRIMITIVE_TICK,
                        VibrationEffect.Composition.PRIMITIVE_QUICK_RISE,
                        VibrationEffect.Composition.PRIMITIVE_THUD
                    )
                ) {
                    val effect = VibrationEffect.startComposition()
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_TICK, 0.55f)
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_QUICK_RISE, 0.75f, 45)
                        .addPrimitive(VibrationEffect.Composition.PRIMITIVE_THUD, 0.90f, 50)
                        .compose()
                    v.vibrate(effect)
                    true
                } else {
                    false
                }
            }
            else -> false
        }
    }
}
