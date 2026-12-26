package com.khatma.pro

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * اهتزاز التسميع.
 *
 * Flutter's HapticFeedback goes through performHapticFeedback, which is
 * governed by the system's "touch feedback" setting and is dead on many
 * devices. For a mistake the user must feel, we drive the Vibrator directly.
 */
object TasmeeHaptics {
    fun vibrator(context: Context): Vibrator? = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE)
                as? VibratorManager
            vm?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    } catch (_: Throwable) {
        null
    }

    /** بيرجع false لو مفيش هزّاز، عشان دارت تعمل fallback. */
    fun buzz(context: Context, ms: Long, amplitude: Int): Boolean {
        val v = vibrator(context) ?: return false
        if (!v.hasVibrator()) return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(
                    VibrationEffect.createOneShot(
                        ms.coerceIn(10L, 400L),
                        if (amplitude <= 0) VibrationEffect.DEFAULT_AMPLITUDE
                        else amplitude.coerceIn(1, 255)
                    )
                )
            } else {
                @Suppress("DEPRECATION")
                v.vibrate(ms.coerceIn(10L, 400L))
            }
            true
        } catch (_: Throwable) {
            false
        }
    }
}
