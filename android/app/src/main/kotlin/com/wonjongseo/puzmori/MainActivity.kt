package com.wonjongseo.puzmori

import android.Manifest
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.content.Intent
import android.net.Uri
import com.google.android.play.core.review.ReviewManagerFactory
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.MediaDataSource
import android.media.MediaPlayer
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.HapticFeedbackConstants
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private val playing = mutableListOf<AudioTrack>()
    private var lanChannel: LanChannel? = null
    private var nearbyChannel: NearbyChannel? = null
    private var musicPlayer: MediaPlayer? = null
    private var purchases: RemoveAdsBilling? = null
    private var reminderPermission: Triple<String, String, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        purchases = RemoveAdsBilling(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "puzmori/purchase")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status", "restore" -> purchases?.status(result) ?: result.success(null)
                    "buy" -> purchases?.purchase(result) ?: result.success(null)
                    else -> result.notImplemented()
                }
            }
        lanChannel = LanChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        nearbyChannel = NearbyChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "puzmori/support")
            .setMethodCallHandler { call, result ->
                if (call.method == "setReminder") {
                    val enabled = call.argument<Boolean>("enabled") == true
                    val title = call.argument<String>("title") ?: "Puzmori"
                    val body = call.argument<String>("body") ?: ""
                    if (!enabled) {
                        result.success(DailyReminderReceiver.configure(this, false, title, body))
                    } else if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        if (reminderPermission != null) {
                            result.success(false)
                        } else {
                            reminderPermission = Triple(title, body, result)
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 8061)
                        }
                    } else {
                        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                        result.success(manager.areNotificationsEnabled() &&
                            DailyReminderReceiver.configure(this, true, title, body))
                    }
                } else if (call.method == "shareResult") {
                    try {
                        val text = call.argument<String>("text")
                        if (text.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(intent, null))
                            result.success(true)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else if (call.method == "requestReview") {
                    try {
                        val manager = ReviewManagerFactory.create(this)
                        manager.requestReviewFlow().addOnCompleteListener { task ->
                            if (task.isSuccessful && !isFinishing && !isDestroyed) {
                                manager.launchReviewFlow(this, task.result)
                            }
                        }
                    } catch (_: Exception) {
                        // Store review availability never blocks play.
                    }
                    result.success(null)
                } else if (call.method == "openPrivacy") {
                    try {
                        val uri = Uri.parse(call.argument<String>("uri") ?: "")
                        if (uri.scheme == "https" && uri.host == "wonjongseo.github.io" &&
                            uri.path == "/puzmori/privacy.html") {
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                } else if (call.method != "openEmail") {
                    result.notImplemented()
                } else {
                    val raw = call.argument<String>("uri")
                    try {
                        val uri = raw?.let { Uri.parse(it) }
                        if (uri?.scheme != "mailto") {
                            result.success(false)
                        } else {
                            val intent = Intent(Intent.ACTION_SENDTO, uri)
                            intent.putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                            intent.putExtra(Intent.EXTRA_TEXT, call.argument<String>("body"))
                            startActivity(intent)
                            result.success(true)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
            }
        volumeControlStream = AudioManager.STREAM_MUSIC
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "puzmori/feedback")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "stop" -> { stopSounds(); result.success(null) }
                    "stopMusic" -> { stopMusic(); result.success(null) }
                    "stopEffects" -> { stopEffects(); result.success(null) }
                    "startMusic" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null) result.error("music_data", "Missing music asset", null)
                        else try {
                            startMusic(bytes)
                            result.success(null)
                        } catch (e: Exception) {
                            stopMusic()
                            result.error("audio_error", e.message, null)
                        }
                    }
                    "play" -> {
                        val cue = call.argument<String>("cue") ?: "select"
                        if (call.argument<Boolean>("haptic") == true) {
                            val kind = when (cue) {
                                "win", "match" -> if (Build.VERSION.SDK_INT >= 30)
                                    HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.LONG_PRESS
                                "loss" -> if (Build.VERSION.SDK_INT >= 30)
                                    HapticFeedbackConstants.REJECT else HapticFeedbackConstants.LONG_PRESS
                                "drop" -> HapticFeedbackConstants.LONG_PRESS
                                "bounce" -> if (Build.VERSION.SDK_INT >= 27)
                                    HapticFeedbackConstants.TEXT_HANDLE_MOVE else HapticFeedbackConstants.VIRTUAL_KEY
                                "move" -> if (call.argument<String>("game") == "nuts_bolts")
                                    HapticFeedbackConstants.CLOCK_TICK else HapticFeedbackConstants.VIRTUAL_KEY
                                "hint", "swipe", "ready" -> HapticFeedbackConstants.VIRTUAL_KEY
                                else -> HapticFeedbackConstants.CLOCK_TICK
                            }
                            window.decorView.performHapticFeedback(kind)
                        }
                        try {
                            call.argument<ByteArray>("sound")?.let { playSound(it) }
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("audio_error", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 8061) {
            val pending = reminderPermission
            reminderPermission = null
            if (pending != null) {
                val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
                pending.third.success(granted && DailyReminderReceiver.configure(this, true, pending.first, pending.second))
            }
            return
        }
        nearbyChannel?.onPermissions(requestCode, grantResults)
        lanChannel?.onPermissions(requestCode, grantResults)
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
            val pcm = ShortArray(length / 2) { i ->
                val low = wav[44 + i * 2].toInt() and 0xff
                val high = wav[45 + i * 2].toInt() shl 8
                (high or low).toShort()
            }
            if (audio.write(pcm, 0, pcm.size) != pcm.size) {
                throw IllegalStateException("Could not write game audio")
            }
            audio.setVolume(0.92f)
            audio.play()
            playing.add(audio)
            handler.postDelayed({ release(audio) }, length * 1000L / 44100L + 150L)
        } catch (e: Exception) {
            track?.release()
            throw e
        }
    }

    private fun release(track: AudioTrack) {
        if (playing.remove(track)) {
            try { track.stop() } catch (_: IllegalStateException) {}
            track.release()
        }
    }

    private fun startMusic(bytes: ByteArray) {
        stopMusic()
        val player = MediaPlayer()
        musicPlayer = player
        // MediaDataSource supports the project's API 23+ baseline. No temp
        // file, storage permission or additional dependency is necessary.
        player.setDataSource(object : MediaDataSource() {
            override fun getSize(): Long = bytes.size.toLong()
            override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
                if (position >= bytes.size || position < 0) return -1
                val amount = minOf(size, bytes.size - position.toInt())
                System.arraycopy(bytes, position.toInt(), buffer, offset, amount)
                return amount
            }
            override fun close() {}
        })
        player.setAudioAttributes(AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
        player.isLooping = true
        player.setVolume(0.40f, 0.40f)
        player.setOnPreparedListener { prepared ->
            if (musicPlayer === prepared && !isFinishing) prepared.start()
        }
        player.setOnErrorListener { failed, what, extra ->
            Log.w("PuzmoriAudio", "Music playback error: $what/$extra")
            if (musicPlayer === failed) stopMusic()
            true
        }
        player.prepareAsync()
    }

    private fun stopMusic() {
        val player = musicPlayer
        musicPlayer = null
        player?.release()
    }

    private fun stopEffects() {
        handler.removeCallbacksAndMessages(null)
        playing.toList().forEach { release(it) }
    }

    private fun stopSounds() {
        stopMusic()
        stopEffects()
    }

    override fun onPause() {
        stopSounds()
        super.onPause()
    }

    override fun onDestroy() {
        purchases?.close()
        purchases = null
        lanChannel?.stop()
        nearbyChannel?.stop()
        stopSounds()
        super.onDestroy()
    }
}
