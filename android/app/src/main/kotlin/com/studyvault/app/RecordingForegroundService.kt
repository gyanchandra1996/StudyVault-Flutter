package com.studyvault.app

import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaRecorder
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import java.io.File

class RecordingForegroundService : Service() {

    companion object {
        @Volatile
        var isRecording: Boolean = false
        @Volatile
        var isPaused: Boolean = false
        @Volatile
        var activePath: String? = null
        @Volatile
        var accumulatedMs: Long = 0L
        @Volatile
        var segmentStartEpochMs: Long = 0L
        @Volatile
        var lastError: String? = null

        private var mediaRecorder: MediaRecorder? = null
        private var wakeLock: PowerManager.WakeLock? = null
        private var audioManager: AudioManager? = null
        private var focusRequest: AudioFocusRequest? = null

        @Synchronized
        fun currentElapsedMs(): Long {
            return if (isRecording && !isPaused && segmentStartEpochMs > 0L) {
                accumulatedMs + (System.currentTimeMillis() - segmentStartEpochMs).coerceAtLeast(0L)
            } else {
                accumulatedMs
            }
        }

        fun maxAmplitude(): Int {
            return try {
                if (isRecording && !isPaused) mediaRecorder?.maxAmplitude ?: 0 else 0
            } catch (_: Exception) {
                0
            }
        }

        @Synchronized
        fun getStateMap(): Map<String, Any?> {
            return mapOf(
                "isRecording" to isRecording,
                "isPaused" to isPaused,
                "path" to activePath,
                "elapsedMs" to currentElapsedMs(),
                "error" to lastError
            )
        }

        @Synchronized
        fun startRecordingSync(context: Context, path: String, bitRate: Int): Boolean {
            if (isRecording) {
                stopRecordingInternal(deleteFile = false)
            }
            lastError = null
            val appCtx = context.applicationContext
            return try {
                val outFile = File(path)
                outFile.parentFile?.mkdirs()

                audioManager = appCtx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                        .setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_MEDIA)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                .build()
                        )
                        .setOnAudioFocusChangeListener { change ->
                            if (change == AudioManager.AUDIOFOCUS_LOSS && isRecording && !isPaused) {
                                pauseRecordingSync(appCtx)
                                lastError = "Paused due to audio interruption"
                            }
                        }
                        .build()
                    focusRequest?.let { audioManager?.requestAudioFocus(it) }
                }

                val pm = appCtx.getSystemService(Context.POWER_SERVICE) as PowerManager
                if (wakeLock == null) {
                    wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "SmartDesk::RecWakeLock")
                }
                if (wakeLock?.isHeld == false) {
                    wakeLock?.acquire(4 * 60 * 60 * 1000L)
                }

                val rec = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    MediaRecorder(appCtx)
                } else {
                    @Suppress("DEPRECATION")
                    MediaRecorder()
                }
                rec.setAudioSource(MediaRecorder.AudioSource.MIC)
                rec.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                rec.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                rec.setAudioSamplingRate(44100)
                rec.setAudioEncodingBitRate(bitRate)
                rec.setOutputFile(path)
                rec.setOnErrorListener { _, what, _ ->
                    lastError = "Recorder error ($what)"
                    stopRecordingInternal(deleteFile = false)
                }
                rec.prepare()
                rec.start()

                mediaRecorder = rec
                activePath = path
                isRecording = true
                isPaused = false
                accumulatedMs = 0L
                segmentStartEpochMs = System.currentTimeMillis()

                notifyServiceState(appCtx, "UPDATE_NOTIFICATION")
                true
            } catch (e: Exception) {
                lastError = e.message ?: "Failed to start microphone"
                stopRecordingInternal(deleteFile = true)
                false
            }
        }

        @Synchronized
        fun pauseRecordingSync(context: Context): Boolean {
            if (!isRecording || isPaused) return false
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false
            return try {
                mediaRecorder?.pause()
                accumulatedMs += (System.currentTimeMillis() - segmentStartEpochMs).coerceAtLeast(0L)
                segmentStartEpochMs = 0L
                isPaused = true
                notifyServiceState(context.applicationContext, "UPDATE_NOTIFICATION")
                true
            } catch (e: Exception) {
                lastError = e.message
                false
            }
        }

        @Synchronized
        fun resumeRecordingSync(context: Context): Boolean {
            if (!isRecording || !isPaused) return false
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false
            return try {
                mediaRecorder?.resume()
                segmentStartEpochMs = System.currentTimeMillis()
                isPaused = false
                notifyServiceState(context.applicationContext, "UPDATE_NOTIFICATION")
                true
            } catch (e: Exception) {
                lastError = e.message
                false
            }
        }

        @Synchronized
        fun stopRecordingSync(context: Context, deleteFile: Boolean): String? {
            val path = stopRecordingInternal(deleteFile)
            try {
                context.applicationContext.stopService(Intent(context, RecordingForegroundService::class.java))
            } catch (_: Exception) {}
            return path
        }

        @Synchronized
        private fun stopRecordingInternal(deleteFile: Boolean): String? {
            if (isRecording && !isPaused && segmentStartEpochMs > 0L) {
                accumulatedMs += (System.currentTimeMillis() - segmentStartEpochMs).coerceAtLeast(0L)
            }
            val path = activePath
            try {
                mediaRecorder?.apply {
                    try { stop() } catch (_: Exception) {}
                    try { reset() } catch (_: Exception) {}
                    try { release() } catch (_: Exception) {}
                }
            } catch (_: Exception) {
            } finally {
                mediaRecorder = null
                isRecording = false
                isPaused = false
                segmentStartEpochMs = 0L
                activePath = null
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try { focusRequest?.let { audioManager?.abandonAudioFocusRequest(it) } } catch (_: Exception) {}
            }
            try {
                if (wakeLock?.isHeld == true) wakeLock?.release()
            } catch (_: Exception) {}

            if (deleteFile && path != null) {
                try { File(path).delete() } catch (_: Exception) {}
                accumulatedMs = 0L
                return null
            }
            return path
        }

        private fun notifyServiceState(context: Context, actionStr: String) {
            try {
                val svcIntent = Intent(context, RecordingForegroundService::class.java).apply {
                    action = actionStr
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(svcIntent)
                } else {
                    context.startService(svcIntent)
                }
            } catch (_: Exception) {}
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == AlarmConstants.ACTION_STOP_RECORDING) {
            val savedPath = stopRecordingInternal(deleteFile = false)
            sendBroadcast(
                Intent(AlarmConstants.BROADCAST_STATE_CHANGED).apply {
                    setPackage(packageName)
                    putExtra("event", "recording_stopped")
                    putExtra("path", savedPath ?: "")
                    putExtra("elapsedMs", accumulatedMs)
                }
            )
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        if (!isRecording) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        startForegroundNotification()
        return START_NOT_STICKY
    }

    private fun startForegroundNotification() {
        AlarmSchedulerHelper.ensureChannels(this)
        val isHindi = AlarmDbHelper.getAppLocale(this) == "hi"
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPi = PendingIntent.getActivity(this, 399100, openIntent, piFlags)

        val stopIntent = Intent(this, RecordingForegroundService::class.java).apply {
            action = AlarmConstants.ACTION_STOP_RECORDING
        }
        val stopPi = PendingIntent.getService(this, 399101, stopIntent, piFlags)

        val title = if (isPaused) {
            if (isHindi) "ऑडियो रिकॉर्डिंग रुकी हुई है" else "Audio Recording Paused"
        } else {
            if (isHindi) "SmartDesk ऑडियो रिकॉर्डिंग चालू है" else "SmartDesk Recording Audio"
        }
        val body = if (isHindi) "बैकग्राउंड में सुरक्षित रूप से रिकॉर्ड हो रहा है" else "Recording lecture / voice note reliably"
        val stopLabel = if (isHindi) "रोकें" else "Stop"

        val notif = NotificationCompat.Builder(this, AlarmConstants.CHANNEL_RECORDING)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setOngoing(true)
            .setUsesChronometer(!isPaused)
            .setWhen(System.currentTimeMillis() - currentElapsedMs())
            .setContentIntent(openPi)
            .addAction(0, stopLabel, stopPi)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            startForeground(
                AlarmConstants.SERVICE_RECORDING_FG_ID,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            )
        } else {
            startForeground(AlarmConstants.SERVICE_RECORDING_FG_ID, notif)
        }
    }

    override fun onDestroy() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }
}
