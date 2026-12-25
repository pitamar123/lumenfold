package io.lumenfold.lumenfold

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Process
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.sin
import kotlin.math.tanh

/**
 * Lock-free 16-voice stereo PCM16 crystalline optical synthesizer running on a dedicated
 * low-latency Android AudioTrack thread at the device's native HAL sample rate (typically 48kHz).
 *
 * Timbres:
 *  0 = Brass Detent Click (crisp 16ms damped metallic click for mirror/grid snaps)
 *  1 = Quartz Crystal Chime (glass-harp harmonic bell with shimmer detune + stereo delay)
 *  2 = Harmonic Lock Bloom (warm luminous crystal resonance chord tone)
 */
class OpticalSynthEngine(context: Context) {
    private val appContext = context.applicationContext
    private val audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    // Query device native HAL sample rate to qualify for Android Fast-Track Low-Latency mixer.
    private val sampleRate: Int = run {
        val prop = audioManager
            ?.getProperty(AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE)
            ?.toIntOrNull()
        prop?.coerceIn(44100, 48000) ?: 48000
    }

    private val running = AtomicBoolean(false)
    private val paused = AtomicBoolean(false)
    private val muted = AtomicBoolean(false)
    private val released = AtomicBoolean(false)
    private val hasFocus = AtomicBoolean(false)
    private val focusLock = Any()

    // Lock-free SPSC command ring buffer (capacity 64, power of two).
    private val cmdMask = 63
    private val cmdWrite = AtomicInteger(0)
    private val cmdRead = AtomicInteger(0)
    private val cmdFreq = FloatArray(64)
    private val cmdVel = FloatArray(64)
    private val cmdTimbre = IntArray(64)
    private val cmdPan = FloatArray(64)

    // Pre-allocated 16-voice polyphonic pool (zero allocations inside render loop).
    private val maxVoices = 16
    private val vActive = BooleanArray(maxVoices)
    private val vAge = IntArray(maxVoices)
    private val vTotal = IntArray(maxVoices)
    private val vFreq = DoubleArray(maxVoices)
    private val vVel = FloatArray(maxVoices)
    private val vTimbre = IntArray(maxVoices)
    private val vPanL = FloatArray(maxVoices)
    private val vPanR = FloatArray(maxVoices)
    private val vPhase1 = DoubleArray(maxVoices)
    private val vPhase2 = DoubleArray(maxVoices)
    private val vPhase3 = DoubleArray(maxVoices)

    // Stereo ping-pong shimmer delay (~0.27s L, ~0.39s R scaled to native sample rate).
    private val delayLenL = (sampleRate * 0.27).toInt().coerceAtLeast(1)
    private val delayLenR = (sampleRate * 0.39).toInt().coerceAtLeast(1)
    private val delayBufL = FloatArray(delayLenL)
    private val delayBufR = FloatArray(delayLenR)
    private var delayIdxL = 0
    private var delayIdxR = 0
    private var lpL = 0f
    private var lpR = 0f
    private var dcPrevInL = 0f
    private var dcPrevOutL = 0f
    private var dcPrevInR = 0f
    private var dcPrevOutR = 0f

    private var audioThread: Thread? = null
    private var focusRequest: AudioFocusRequest? = null

    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                paused.set(true)
                hasFocus.set(false)
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (!released.get()) {
                    hasFocus.set(true)
                    paused.set(false)
                }
            }
        }
    }

    fun setMuted(isMuted: Boolean) {
        muted.set(isMuted)
    }

    fun triggerNote(freqHz: Float, velocity: Float, timbre: Int, pan: Float) {
        if (released.get() || muted.get() || paused.get()) return
        if (!freqHz.isFinite() || freqHz < 40f || freqHz > 8000f) return
        if (!hasFocus.get()) {
            requestFocus()
        }
        ensureStarted()

        val w = cmdWrite.get()
        val r = cmdRead.get()
        if ((w - r) >= 63) return // Buffer full; drop safely without blocking UI thread.

        val idx = w and cmdMask
        cmdFreq[idx] = freqHz
        cmdVel[idx] = velocity.coerceIn(0.05f, 1.0f)
        cmdTimbre[idx] = timbre.coerceIn(0, 2)
        cmdPan[idx] = pan.coerceIn(-1.0f, 1.0f)
        cmdWrite.lazySet(w + 1)
    }

    fun pause() {
        paused.set(true)
        abandonFocus()
    }

    fun resume() {
        if (released.get()) return
        if (!muted.get()) {
            requestFocus()
        }
        paused.set(false)
    }

    fun release() {
        if (!released.compareAndSet(false, true)) return
        paused.set(true)
        running.set(false)
        abandonFocus()
        try {
            audioThread?.join(250)
        } catch (_: InterruptedException) {
            // Best-effort cleanup on destroy.
        }
        audioThread = null
    }

    @Synchronized
    private fun ensureStarted() {
        if (running.get() || released.get()) return
        requestFocus()
        running.set(true)
        audioThread = Thread({ renderLoop() }, "LumenfoldSynth").apply {
            isDaemon = true
            start()
        }
    }

    private fun requestFocus() {
        val am = audioManager ?: return
        synchronized(focusLock) {
            if (hasFocus.get() || released.get()) return
            try {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(attrs)
                    .setOnAudioFocusChangeListener(focusChangeListener)
                    .build()
                focusRequest = req
                hasFocus.set(am.requestAudioFocus(req) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
            } catch (_: Throwable) {
                hasFocus.set(false)
            }
        }
    }

    private fun abandonFocus() {
        val am = audioManager ?: return
        synchronized(focusLock) {
            val req = focusRequest ?: return
            try {
                am.abandonAudioFocusRequest(req)
            } catch (_: Throwable) {
                // Ignore audio manager state edge cases.
            }
            focusRequest = null
            hasFocus.set(false)
        }
    }

    private fun allocateVoice(freq: Float, vel: Float, timbre: Int, pan: Float) {
        var slot = -1
        var oldestAge = -1
        for (i in 0 until maxVoices) {
            if (!vActive[i]) {
                slot = i
                break
            }
            if (vAge[i] > oldestAge) {
                oldestAge = vAge[i]
                slot = i
            }
        }
        if (slot < 0) return

        val clampedPan = pan.coerceIn(-1f, 1f)
        val normPan = (clampedPan + 1f) * 0.5f
        vActive[slot] = true
        vAge[slot] = 0
        vTotal[slot] = when (timbre) {
            0 -> (sampleRate * 0.032).toInt()
            1 -> (sampleRate * 1.15).toInt()
            else -> (sampleRate * 1.85).toInt()
        }
        vFreq[slot] = freq.toDouble()
        vVel[slot] = vel
        vTimbre[slot] = timbre
        vPanL[slot] = kotlin.math.sqrt(1f - normPan)
        vPanR[slot] = kotlin.math.sqrt(normPan)
        vPhase1[slot] = 0.0
        vPhase2[slot] = 0.0
        vPhase3[slot] = 0.0
    }

    private fun renderLoop() {
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
        } catch (_: Throwable) {
            // Continue at default priority if thread elevation is restricted.
        }

        val framesPerChunk = 256
        val pcmBuffer = ShortArray(framesPerChunk * 2)
        val minBufBytes = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_STEREO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(framesPerChunk * 4 * 2)

        val track: AudioTrack = try {
            AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setSampleRate(sampleRate)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                        .build()
                )
                .setBufferSizeInBytes(minBufBytes)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY)
                .build()
        } catch (_: Throwable) {
            running.set(false)
            return
        }

        val twoPiOverSr = (2.0 * PI) / sampleRate.toDouble()
        val chimeAttackSamples = (sampleRate * 0.004).toInt().coerceAtLeast(1)
        val bloomAttackSamples = (sampleRate * 0.020).toInt().coerceAtLeast(1)
        var isPlaying = false
        var silentChunks = 0

        try {
            while (running.get() && !released.get()) {
                if (paused.get() || muted.get()) {
                    if (isPlaying) {
                        track.pause()
                        track.flush()
                        isPlaying = false
                    }
                    clearState()
                    Thread.sleep(30)
                    continue
                }

                // Drain queued note commands lock-free using wraparound-safe inequality.
                var r = cmdRead.get()
                val w = cmdWrite.get()
                while (r != w) {
                    val idx = r and cmdMask
                    allocateVoice(cmdFreq[idx], cmdVel[idx], cmdTimbre[idx], cmdPan[idx])
                    r++
                }
                cmdRead.lazySet(r)

                var anyEnergy = false
                for (f in 0 until framesPerChunk) {
                    var mixL = 0f
                    var mixR = 0f
                    var wetSendL = 0f
                    var wetSendR = 0f

                    for (i in 0 until maxVoices) {
                        if (!vActive[i]) continue
                        val age = vAge[i]
                        val total = vTotal[i]
                        if (age >= total) {
                            vActive[i] = false
                            continue
                        }
                        anyEnergy = true
                        val tSec = age.toDouble() / sampleRate.toDouble()
                        val freq = vFreq[i]
                        val vel = vVel[i]
                        val timbre = vTimbre[i]

                        val sample: Float = when (timbre) {
                            0 -> {
                                val env = exp(-tSec * 145.0)
                                val p1 = vPhase1[i] + freq * twoPiOverSr
                                val p2 = vPhase2[i] + (freq * 2.41) * twoPiOverSr
                                vPhase1[i] = p1
                                vPhase2[i] = p2
                                ((sin(p1) * 0.65 + sin(p2) * 0.35) * env * vel * 0.38).toFloat()
                            }
                            1 -> {
                                val attack = if (age < chimeAttackSamples) age.toDouble() / chimeAttackSamples else 1.0
                                val env = attack * exp(-tSec * 3.8)
                                val p1 = vPhase1[i] + freq * twoPiOverSr
                                val p2 = vPhase2[i] + (freq * 2.0) * twoPiOverSr
                                val p3 = vPhase3[i] + (freq * 3.985) * twoPiOverSr
                                vPhase1[i] = p1
                                vPhase2[i] = p2
                                vPhase3[i] = p3
                                val fm = sin(p3) * 0.22 * exp(-tSec * 7.0)
                                ((sin(p1 + fm) * 0.68 + sin(p2) * 0.24 + sin(p3) * 0.08 * exp(-tSec * 5.0)) * env * vel * 0.42).toFloat()
                            }
                            else -> {
                                val attack = if (age < bloomAttackSamples) age.toDouble() / bloomAttackSamples else 1.0
                                val env = attack * exp(-tSec * 2.15)
                                val p1 = vPhase1[i] + freq * twoPiOverSr
                                val p2 = vPhase2[i] + (freq * 1.003) * twoPiOverSr
                                val p3 = vPhase3[i] + (freq * 2.0) * twoPiOverSr
                                vPhase1[i] = p1
                                vPhase2[i] = p2
                                vPhase3[i] = p3
                                ((sin(p1) * 0.48 + sin(p2) * 0.34 + sin(p3) * 0.18) * env * vel * 0.38).toFloat()
                            }
                        }

                        val sL = sample * vPanL[i]
                        val sR = sample * vPanR[i]
                        mixL += sL
                        mixR += sR
                        if (timbre != 0) {
                            wetSendL += sL
                            wetSendR += sR
                        }
                        vAge[i] = age + 1
                    }

                    val dL = delayBufL[delayIdxL]
                    val dR = delayBufR[delayIdxR]
                    lpL = lpL * 0.72f + dL * 0.28f
                    lpR = lpR * 0.72f + dR * 0.28f
                    delayBufL[delayIdxL] = wetSendL * 0.32f + lpR * 0.38f
                    delayBufR[delayIdxR] = wetSendR * 0.32f + lpL * 0.38f
                    delayIdxL = (delayIdxL + 1) % delayLenL
                    delayIdxR = (delayIdxR + 1) % delayLenR

                    val rawL = mixL + lpL * 0.45f
                    val rawR = mixR + lpR * 0.45f
                    if (kotlin.math.abs(rawL) > 1e-4f || kotlin.math.abs(rawR) > 1e-4f) {
                        anyEnergy = true
                    }

                    val dcL = rawL - dcPrevInL + 0.995f * dcPrevOutL
                    dcPrevInL = rawL
                    dcPrevOutL = dcL
                    val dcR = rawR - dcPrevInR + 0.995f * dcPrevOutR
                    dcPrevInR = rawR
                    dcPrevOutR = dcR

                    val outL = tanh(dcL.toDouble()).toFloat()
                    val outR = tanh(dcR.toDouble()).toFloat()

                    val outIdx = f * 2
                    pcmBuffer[outIdx] = (outL * 32767f).toInt().coerceIn(-32768, 32767).toShort()
                    pcmBuffer[outIdx + 1] = (outR * 32767f).toInt().coerceIn(-32768, 32767).toShort()
                }

                if (!anyEnergy) {
                    silentChunks++
                    if (silentChunks > 180) {
                        if (isPlaying) {
                            track.pause()
                            track.flush()
                            isPlaying = false
                        }
                        Thread.sleep(20)
                        continue
                    }
                } else {
                    silentChunks = 0
                }

                if (!isPlaying) {
                    track.play()
                    isPlaying = true
                }
                track.write(pcmBuffer, 0, pcmBuffer.size)
            }
        } catch (_: Throwable) {
            // Audio thread exits cleanly on interruption or device error.
        } finally {
            try {
                track.pause()
                track.flush()
                track.release()
            } catch (_: Throwable) {
                // Best-effort release.
            }
            running.set(false)
        }
    }

    private fun clearState() {
        for (i in 0 until maxVoices) vActive[i] = false
        delayBufL.fill(0f)
        delayBufR.fill(0f)
        lpL = 0f
        lpR = 0f
        dcPrevInL = 0f
        dcPrevOutL = 0f
        dcPrevInR = 0f
        dcPrevOutR = 0f
        cmdRead.lazySet(cmdWrite.get())
    }
}
