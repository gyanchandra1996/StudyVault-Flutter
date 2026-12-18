package com.studyvault.app

import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat

class AlarmForegroundService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioManager: AudioManager? = null
    private var focusRequest: AudioFocusRequest? = null
    private var vibrator: Vibrator? = null
    private val autoStopHandler = Handler(Looper.getMainLooper())
    private val autoStopRunnable = Runnable { stopAlarmPlaybackAndService() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == AlarmConstants.ACTION_STOP_ALARM) {
            stopAlarmPlaybackAndService()
            return START_NOT_STICKY
        }

        val itemId = intent?.getStringExtra(AlarmConstants.EXTRA_ITEM_ID) ?: ""
        val isAlarm = intent?.getBooleanExtra(AlarmConstants.EXTRA_IS_ALARM, true) ?: true
        val notifId = intent?.getIntExtra(AlarmConstants.EXTRA_NOTIF_ID, AlarmConstants.SERVICE_ALARM_FG_ID)
            ?: AlarmConstants.SERVICE_ALARM_FG_ID
        val title = intent?.getStringExtra(AlarmConstants.EXTRA_TITLE) ?: "SmartDesk Alarm"
        val body = intent?.getStringExtra(AlarmConstants.EXTRA_BODY) ?: "Scheduled alert"
        val ringtoneUri = intent?.getStringExtra(AlarmConstants.EXTRA_RINGTONE_URI) ?: "default"
        val volume = (intent?.getFloatExtra(AlarmConstants.EXTRA_VOLUME, 0.85f) ?: 0.85f).coerceIn(0.1f, 1.0f)
        val vibrate = intent?.getBooleanExtra(AlarmConstants.EXTRA_VIBRATE, true) ?: true
        val snoozeMins = (intent?.getIntExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, 5) ?: 5).coerceIn(1, 60)

        AlarmSchedulerHelper.ensureChannels(this)
        val notif = buildNotification(itemId, isAlarm, notifId, title, body, snoozeMins)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                AlarmConstants.SERVICE_ALARM_FG_ID,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(AlarmConstants.SERVICE_ALARM_FG_ID, notif)
        }

        acquireWakeLock()
        startRinging(ringtoneUri, volume, isAlarm)
        if (vibrate) startVibrating()

        autoStopHandler.removeCallbacks(autoStopRunnable)
        autoStopHandler.postDelayed(autoStopRunnable, if (isAlarm) 120_000L else 25_000L)
        return START_NOT_STICKY
    }

    private fun buildNotification(
        itemId: String,
        isAlarm: Boolean,
        notifId: Int,
        title: String,
        body: String,
        snoozeMins: Int
    ): android.app.Notification {
        val isHindi = AlarmDbHelper.getAppLocale(this) == "hi"
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val openPi = PendingIntent.getActivity(this, notifId + 500000, openIntent, piFlags)

        fun actionPi(action: String, codeOffset: Int): PendingIntent {
            val actIntent = Intent(this, AlarmActionReceiver::class.java).apply {
                this.action = action
                putExtra(AlarmConstants.EXTRA_ITEM_ID, itemId)
                putExtra(AlarmConstants.EXTRA_IS_ALARM, isAlarm)
                putExtra(AlarmConstants.EXTRA_NOTIF_ID, notifId)
                putExtra(AlarmConstants.EXTRA_SNOOZE_MINUTES, snoozeMins)
            }
            return PendingIntent.getBroadcast(this, (notifId * 10 + codeOffset).and(0x7FFFFFFF), actIntent, piFlags)
        }

        val stopLabel = if (isHindi) "अलार्म बंद करें" else "Stop Alarm"
        val snoozeLabel = if (isHindi) "स्नूज़ (${snoozeMins}m)" else "Snooze (${snoozeMins}m)"
        val dismissLabel = if (isHindi) "हटाएं" else "Dismiss"
        val thirdAction = if (isAlarm) {
            NotificationCompat.Action(0, dismissLabel, actionPi(AlarmConstants.ACTION_DISMISS, 3))
        } else {
            val completeLabel = if (isHindi) "पूर्ण चिह्नित करें" else "Mark Completed"
            NotificationCompat.Action(0, completeLabel, actionPi(AlarmConstants.ACTION_MARK_COMPLETED, 4))
        }

        val builder = NotificationCompat.Builder(
            this,
            if (isAlarm) AlarmConstants.CHANNEL_ALARMS else AlarmConstants.CHANNEL_REMINDERS
        )
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(if (isAlarm) "⏰ $title" else "🔔 $title")
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(if (isAlarm) NotificationCompat.CATEGORY_ALARM else NotificationCompat.CATEGORY_REMINDER)
            .setOngoing(isAlarm)
            .setAutoCancel(false)
            .setFullScreenIntent(openPi, true)
            .setContentIntent(openPi)
            .addAction(0, stopLabel, actionPi(AlarmConstants.ACTION_STOP_ALARM, 1))
            .addAction(0, snoozeLabel, actionPi(AlarmConstants.ACTION_SNOOZE, 2))
            .addAction(thirdAction)

        return builder.build()
    }

    private fun acquireWakeLock() {
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (wakeLock == null) {
                wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "SmartDesk::AlarmWakeLock")
            }
            if (wakeLock?.isHeld == false) {
                wakeLock?.acquire(130_000L)
            }
        } catch (_: Exception) {}
    }

    private fun startRinging(ringtoneUriStr: String, volume: Float, loop: Boolean) {
        stopRinging()
        val uri: Uri = (when {
            ringtoneUriStr.startsWith("content://") || ringtoneUriStr.startsWith("file://") ->
                Uri.parse(ringtoneUriStr)
            else -> RingtoneManager.getDefaultUri(
                if (loop) RingtoneManager.TYPE_ALARM else RingtoneManager.TYPE_NOTIFICATION
            ) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        }) ?: return

        try {
            audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val attrs = AudioAttributes.Builder()
                .setUsage(if (loop) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .build()
                focusRequest?.let { audioManager?.requestAudioFocus(it) }
            }

            val player = MediaPlayer().apply {
                setAudioAttributes(attrs)
                setDataSource(applicationContext, uri)
                isLooping = loop
                prepare()
                setVolume(volume, volume)
                setOnCompletionListener {
                    if (!loop) stopAlarmPlaybackAndService()
                }
                start()
            }
            mediaPlayer = player
        } catch (_: Exception) {
            stopRinging()
        }
    }

    private fun startVibrating() {
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            val pattern = longArrayOf(0, 500, 400, 500, 600)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(pattern, 0)
            }
        } catch (_: Exception) {}
    }

    private fun stopRinging() {
        try {
            mediaPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Exception) {
        } finally {
            mediaPlayer = null
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try { focusRequest?.let { audioManager?.abandonAudioFocusRequest(it) } } catch (_: Exception) {}
        }
        try { vibrator?.cancel() } catch (_: Exception) {}
    }

    private fun stopAlarmPlaybackAndService() {
        autoStopHandler.removeCallbacks(autoStopRunnable)
        stopRinging()
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Exception) {}
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        autoStopHandler.removeCallbacks(autoStopRunnable)
        stopRinging()
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
