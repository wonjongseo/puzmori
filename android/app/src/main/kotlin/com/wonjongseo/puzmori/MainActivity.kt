package com.wonjongseo.puzmori

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.HapticFeedbackConstants
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private val playing = mutableListOf<AudioTrack>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "puzmori/feedback")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "stop" -> { stopSounds(); result.success(null) }
                    "play" -> {
                        val cue = call.argument<String>("cue") ?: "select"
                        if (call.argument<Boolean>("haptic") == true) {
                            val kind = when (cue) {
                                "win", "match" -> if (Build.VERSION.SDK_INT >= 30)
                                    HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.LONG_PRESS
                                "loss" -> if (Build.VERSION.SDK_INT >= 30)
                                    HapticFeedbackConstants.REJECT else HapticFeedbackConstants.LONG_PRESS
                                "move", "hint" -> HapticFeedbackConstants.VIRTUAL_KEY
                                else -> HapticFeedbackConstants.CLOCK_TICK
                            }
                            window.decorView.performHapticFeedback(kind)
                        }
                        call.argument<ByteArray>("sound")?.let { playSound(it) }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun playSound(wav: ByteArray) {
        if (wav.size <= 44 || wav.size > 100000 || (wav.size - 44) % 2 != 0) return
        var track: AudioTrack? = null
        try {
            if (playing.size >= 4) release(playing.first())
            val length = wav.size - 44
            val audio = AudioTrack.Builder()
                .setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                .setAudioFormat(AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(22050).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(length).build()
            track = audio
            if (audio.write(wav, 44, length) != length) {
                audio.release()
                return
            }
            audio.play()
            playing.add(audio)
            handler.postDelayed({ release(audio) }, length * 1000L / 44100L + 150L)
        } catch (_: Exception) {
            track?.release()
        }
    }

    private fun release(track: AudioTrack) {
        if (playing.remove(track)) {
            try { track.stop() } catch (_: IllegalStateException) {}
            track.release()
        }
    }

    private fun stopSounds() {
        handler.removeCallbacksAndMessages(null)
        playing.toList().forEach { release(it) }
    }

    override fun onPause() {
        stopSounds()
        super.onPause()
    }

    override fun onDestroy() {
        stopSounds()
        super.onDestroy()
    }
}
