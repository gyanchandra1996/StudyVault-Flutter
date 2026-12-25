package com.studyvault.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.PictureInPictureParams
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Rational
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.Locale
import java.util.zip.Deflater
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipOutputStream
import java.util.concurrent.Executors

class MainActivity: FlutterFragmentActivity() {
    private val SHARE_CHANNEL = "com.studyvault.app/share"
    private val PIP_CHANNEL = "com.studyvault.app/pip"
    private val ALARM_CHANNEL = "com.studyvault.app/alarm"
    private val LOCATION_CHANNEL = "com.studyvault.app/location"
    private val FILE_INTENT_CHANNEL = "com.studyvault.app/file_intent"
    private val AUDIO_CHANNEL = "com.studyvault.app/audio"
    private val LOCATION_PERM_REQ = 4102
    private val AUDIO_PERM_REQ = 4103
    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingAudioPermResult: MethodChannel.Result? = null
    private var pendingAudioRecordArgs: Pair<String, Int>? = null
    private var alarmPlayer: MediaPlayer? = null
    private var audioPlayer: MediaPlayer? = null
    private var currentPlaybackPath: String? = null
    private var lastPlaybackDurationMs: Int = 0
    private var playbackCompleted: Boolean = false
    private var playbackSpeed: Float = 1.0f
    private var alarmChannel: MethodChannel? = null
    private var audioChannel: MethodChannel? = null
    private var shareChannel: MethodChannel? = null
    private var alarmStateReceiver: BroadcastReceiver? = null
    private var fileIntentChannel: MethodChannel? = null
    private var pendingIncomingFilePath: String? = null
    private var pendingOpenBackup: Boolean = false
    private val geoExecutor = Executors.newSingleThreadExecutor()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent, notifyFlutter = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, notifyFlutter = true)
    }

    private fun handleIncomingIntent(intent: Intent?, notifyFlutter: Boolean) {
        if (intent == null) return
        if (intent.action == "com.studyvault.app.ACTION_OPEN_BACKUP") {
            pendingOpenBackup = true
            if (notifyFlutter) {
                runOnUiThread {
                    fileIntentChannel?.invokeMethod("onOpenBackup", true)
                }
            }
            return
        }
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM)
                }
            }
            else -> null
        }
        if (uri == null) return

        geoExecutor.execute {
            val resolvedPath = resolveUriToCacheFile(uri)
            if (resolvedPath != null) {
                runOnUiThread {
                    pendingIncomingFilePath = resolvedPath
                    if (notifyFlutter) {
                        fileIntentChannel?.invokeMethod("onIncomingFile", resolvedPath)
                    }
                }
            }
        }
    }

    private fun resolveUriToCacheFile(uri: Uri): String? {
        return try {
            if ("file".equals(uri.scheme, ignoreCase = true)) {
                val directPath = uri.path
                if (!directPath.isNullOrEmpty() && File(directPath).exists()) {
                    return directPath
                }
            }
            var fileName = "shared_document_${System.currentTimeMillis()}"
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) {
                        val name = cursor.getString(idx)
                        if (!name.isNullOrBlank()) {
                            fileName = name.replace(Regex("[\\\\/:*?\"<>|]"), "_")
                        }
                    }
                }
            }
            if (!fileName.contains(".")) {
                val mime = contentResolver.getType(uri) ?: ""
                val ext = when {
                    mime.contains("presentationml") -> ".pptx"
                    mime.contains("ms-powerpoint") -> ".ppt"
                    mime.contains("pdf") -> ".pdf"
                    mime.contains("wordprocessingml") -> ".docx"
                    mime.contains("msword") -> ".doc"
                    mime.contains("spreadsheetml") -> ".xlsx"
                    mime.contains("ms-excel") -> ".xls"
                    mime.contains("csv") -> ".csv"
                    mime.contains("text/plain") -> ".txt"
                    else -> ""
                }
                fileName += ext
            }
            val dir = File(cacheDir, "incoming_files")
            if (!dir.exists()) dir.mkdirs()
            val outFile = File(dir, fileName)
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                    output.flush()
                }
            } ?: return null
            outFile.absolutePath
        } catch (_: Exception) {
            null
        }
    }

    private fun stopNativeAlarm() {
        try {
            stopService(Intent(this, AlarmForegroundService::class.java))
        } catch (_: Exception) {}
        try {
            alarmPlayer?.let { player ->
                if (player.isPlaying) {
                    player.stop()
                }
                player.release()
            }
        } catch (_: Exception) {
        } finally {
            alarmPlayer = null
        }
    }

    private fun startNativeAlarm(
        isAlarmLoop: Boolean,
        ringtoneUriStr: String = "default",
        volume: Float = 0.85f
    ): Boolean {
        stopNativeAlarm()
        val uri = (when {
            ringtoneUriStr.startsWith("content://") || ringtoneUriStr.startsWith("file://") ->
                Uri.parse(ringtoneUriStr)
            else -> RingtoneManager.getDefaultUri(
                if (isAlarmLoop) RingtoneManager.TYPE_ALARM else RingtoneManager.TYPE_NOTIFICATION
            ) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        }) ?: return false

        val clampedVol = volume.coerceIn(0.1f, 1.0f)
        return try {
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(if (isAlarmLoop) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            player.setDataSource(applicationContext, uri)
            player.isLooping = isAlarmLoop
            player.prepare()
            player.setVolume(clampedVol, clampedVol)
            player.setOnCompletionListener {
                if (!isAlarmLoop) {
                    stopNativeAlarm()
                }
            }
            player.start()
            alarmPlayer = player
            true
        } catch (_: Exception) {
            stopNativeAlarm()
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Share Channel
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL)
        shareChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "shareFile" -> {
                    val path = call.argument<String>("path")
                    val title = call.argument<String>("title") ?: "StudyVault Document"
                    val explicitMime = call.argument<String>("mimeType")
                    if (path != null) {
                        try {
                            val file = File(path)
                            if (!file.exists()) {
                                result.error("FILE_NOT_FOUND", "File does not exist: $path", null)
                                return@setMethodCallHandler
                            }
                            val lower = path.lowercase()
                            val detectedMime = explicitMime ?: when {
                                lower.endsWith(".pdf") -> "application/pdf"
                                lower.endsWith(".pptx") -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
                                lower.endsWith(".ppt") -> "application/vnd.ms-powerpoint"
                                lower.endsWith(".docx") -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                                lower.endsWith(".doc") -> "application/msword"
                                lower.endsWith(".xlsx") -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                lower.endsWith(".xls") -> "application/vnd.ms-excel"
                                lower.endsWith(".csv") -> "text/csv"
                                lower.endsWith(".md") || lower.endsWith(".markdown") -> "text/markdown"
                                lower.endsWith(".txt") -> "text/plain"
                                lower.endsWith(".json") -> "application/json"
                                lower.endsWith(".sbak") || lower.endsWith(".zip") -> "application/zip"
                                lower.endsWith(".m4a") || lower.endsWith(".aac") -> "audio/mp4"
                                lower.endsWith(".mp3") -> "audio/mpeg"
                                lower.endsWith(".wav") -> "audio/wav"
                                lower.endsWith(".png") -> "image/png"
                                lower.endsWith(".jpg") || lower.endsWith(".jpeg") || lower.endsWith(".webp") -> "image/*"
                                else -> "*/*"
                            }
                            val uri = FileProvider.getUriForFile(this, "${applicationContext.packageName}.fileprovider", file)
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = detectedMime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                clipData = ClipData.newRawUri(title, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(intent, "Share $title"))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("ERROR", e.message, null)
                        }
                    } else {
                        result.error("PATH_NULL", "Path is null", null)
                    }
                }
                "shareText" -> {
                    val text = call.argument<String>("text")
                    val title = call.argument<String>("title") ?: "Share"
                    if (!text.isNullOrEmpty()) {
                        try {
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(intent, title))
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("ERROR", e.message, null)
                        }
                    } else {
                        result.error("TEXT_NULL", "Text is empty", null)
                    }
                }
                "saveImageToDownloads" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "gyansetu_qr_${System.currentTimeMillis()}.png"
                    if (bytes != null) {
                        try {
                            val savedLocation = savePngToDownloads(bytes, fileName)
                            result.success(savedLocation)
                        } catch (e: Exception) {
                            result.error("SAVE_ERROR", e.message, null)
                        }
                    } else {
                        result.error("BYTES_NULL", "Image bytes are null", null)
                    }
                }
                "createBackupZip" -> {
                    val zipPath = call.argument<String>("zipPath")
                    val rawEntries = call.argument<List<Map<String, Any?>>>("entries")
                    if (!zipPath.isNullOrEmpty() && rawEntries != null) {
                        Thread {
                            try {
                                val outPath = createBackupZipStreaming(zipPath, rawEntries)
                                runOnUiThread { result.success(outPath) }
                            } catch (e: Throwable) {
                                runOnUiThread {
                                    result.error("BACKUP_ZIP_ERROR", e.message ?: e.javaClass.simpleName, null)
                                }
                            }
                        }.start()
                    } else {
                        result.error("ARGS_INVALID", "zipPath or entries missing", null)
                    }
                }
                "inspectBackupZip" -> {
                    val zipPath = call.argument<String>("zipPath")
                    val jsonOutPath = call.argument<String>("jsonOutPath")
                    if (!zipPath.isNullOrEmpty() && !jsonOutPath.isNullOrEmpty()) {
                        Thread {
                            try {
                                val info = inspectBackupZipStreaming(zipPath, jsonOutPath)
                                runOnUiThread { result.success(info) }
                            } catch (e: Throwable) {
                                runOnUiThread {
                                    result.error("BACKUP_INSPECT_ERROR", e.message ?: e.javaClass.simpleName, null)
                                }
                            }
                        }.start()
                    } else {
                        result.error("ARGS_INVALID", "zipPath or jsonOutPath missing", null)
                    }
                }
                "extractBackupZipMedia" -> {
                    val zipPath = call.argument<String>("zipPath")
                    val pdfDestDir = call.argument<String>("pdfDestDir")
                    val audioDestDir = call.argument<String>("audioDestDir")
                    val appDestDir = call.argument<String>("appDestDir")
                    if (!zipPath.isNullOrEmpty()) {
                        Thread {
                            try {
                                val info = extractBackupZipMediaStreaming(zipPath, pdfDestDir, audioDestDir, appDestDir)
                                runOnUiThread { result.success(info) }
                            } catch (e: Throwable) {
                                runOnUiThread {
                                    result.error("BACKUP_EXTRACT_ERROR", e.message ?: e.javaClass.simpleName, null)
                                }
                            }
                        }.start()
                    } else {
                        result.error("ARGS_INVALID", "zipPath missing", null)
                    }
                }
                "saveBackupFileToPublicDocuments" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val fileName = call.argument<String>("fileName") ?: "SmartDesk_AutoBackup.zip"
                    if (!sourcePath.isNullOrEmpty()) {
                        Thread {
                            try {
                                val savedLocation = saveBackupFileToDocumentsSmartDesk(sourcePath, fileName)
                                runOnUiThread { result.success(savedLocation) }
                            } catch (e: Throwable) {
                                runOnUiThread { result.error("BACKUP_SAVE_ERROR", e.message ?: e.javaClass.simpleName, null) }
                            }
                        }.start()
                    } else {
                        result.error("PATH_NULL", "Backup source path is empty", null)
                    }
                }
                "copyBackupFromPublicDocumentsToFile" -> {
                    val fileName = call.argument<String>("fileName") ?: "SmartDesk_AutoBackup.zip"
                    val destPath = call.argument<String>("destPath")
                    if (!destPath.isNullOrEmpty()) {
                        Thread {
                            try {
                                val meta = copyBackupFromDocumentsSmartDeskToFile(fileName, destPath)
                                runOnUiThread { result.success(meta) }
                            } catch (e: Throwable) {
                                runOnUiThread { result.success(null) }
                            }
                        }.start()
                    } else {
                        result.success(null)
                    }
                }
                "saveBackupToPublicDocuments" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "SmartDesk_AutoBackup.zip"
                    if (bytes != null) {
                        Thread {
                            try {
                                val savedLocation = saveBackupToDocumentsSmartDesk(bytes, fileName)
                                runOnUiThread { result.success(savedLocation) }
                            } catch (e: Throwable) {
                                runOnUiThread { result.error("BACKUP_SAVE_ERROR", e.message, null) }
                            }
                        }.start()
                    } else {
                        result.error("BYTES_NULL", "Backup bytes are null", null)
                    }
                }
                "readBackupFromPublicDocuments" -> {
                    val fileName = call.argument<String>("fileName") ?: "SmartDesk_AutoBackup.zip"
                    Thread {
                        try {
                            val data = readBackupFromDocumentsSmartDesk(fileName)
                            runOnUiThread { result.success(data) }
                        } catch (e: Exception) {
                            runOnUiThread { result.success(null) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }

        // Picture-in-Picture Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "enterPip" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            val aspectRatio = Rational(16, 9)
                            val pipParams = PictureInPictureParams.Builder()
                                .setAspectRatio(aspectRatio)
                                .build()
                            val entered = enterPictureInPictureMode(pipParams)
                            result.success(entered)
                        } catch (e: Exception) {
                            result.error("PIP_ERROR", e.message, null)
                        }
                    } else {
                        result.error("UNSUPPORTED", "PiP requires Android 8.0+", null)
                    }
                }
                "isPipSupported" -> {
                    val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
                    result.success(supported)
                }
                else -> result.notImplemented()
            }
        }

        // Native Alarm & Reminder Sound + Scheduler Channel
        alarmChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "playAlarm" -> {
                        val uri = call.argument<String>("ringtoneUri") ?: "default"
                        val vol = (call.argument<Double>("volume") ?: 0.85).toFloat()
                        result.success(startNativeAlarm(isAlarmLoop = true, ringtoneUriStr = uri, volume = vol))
                    }
                    "playNotification" -> {
                        val uri = call.argument<String>("ringtoneUri") ?: "default"
                        val vol = (call.argument<Double>("volume") ?: 0.85).toFloat()
                        result.success(startNativeAlarm(isAlarmLoop = false, ringtoneUriStr = uri, volume = vol))
                    }
                    "previewRingtone" -> {
                        val uri = call.argument<String>("ringtoneUri") ?: "default"
                        val vol = (call.argument<Double>("volume") ?: 0.85).toFloat()
                        result.success(startNativeAlarm(isAlarmLoop = false, ringtoneUriStr = uri, volume = vol))
                    }
                    "stopAlarm" -> {
                        stopNativeAlarm()
                        result.success(true)
                    }
                    "scheduleNativeTrigger" -> {
                        val triggerAtMs = call.argument<Number>("triggerAtMs")?.toLong() ?: 0L
                        val itemId = call.argument<String>("itemId") ?: ""
                        val isAlarm = call.argument<Boolean>("isAlarm") ?: true
                        val notifId = call.argument<Number>("notifId")?.toInt() ?: 300001
                        val title = call.argument<String>("title") ?: "SmartDesk Alert"
                        val body = call.argument<String>("body") ?: ""
                        val ringtoneUri = call.argument<String>("ringtoneUri") ?: "default"
                        val volume = (call.argument<Number>("volume")?.toDouble() ?: 0.85).toFloat()
                        val vibrate = call.argument<Boolean>("vibrate") ?: true
                        val snoozeMins = call.argument<Number>("snoozeMinutes")?.toInt() ?: 5
                        val category = call.argument<String>("category") ?: "Study"
                        val ok = AlarmSchedulerHelper.scheduleNativeTrigger(
                            this, triggerAtMs, itemId, isAlarm, notifId, title, body, ringtoneUri, volume, vibrate, snoozeMins, category
                        )
                        result.success(ok)
                    }
                    "cancelNativeTrigger" -> {
                        val itemId = call.argument<String>("itemId") ?: ""
                        val isAlarm = call.argument<Boolean>("isAlarm") ?: true
                        val notifId = call.argument<Number>("notifId")?.toInt() ?: 300001
                        AlarmSchedulerHelper.cancelScheduled(this, itemId, isAlarm, notifId)
                        result.success(true)
                    }
                    "rescheduleAllFromDb" -> {
                        AlarmSchedulerHelper.rescheduleAllFromDb(this)
                        result.success(true)
                    }
                    "canScheduleExactAlarms" -> {
                        result.success(AlarmSchedulerHelper.canScheduleExactAlarms(this))
                    }
                    "openExactAlarmSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    "getAlarmRingtones" -> {
                        fetchDeviceRingtones(result)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        // Native Current Location Channel (for accurate local Weather & AQI)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCurrentLocation" -> {
                    val requestPermission = call.argument<Boolean>("requestPermission") ?: true
                    handleGetCurrentLocation(requestPermission, result)
                }
                else -> result.notImplemented()
            }
        }

        // Open-With File Intent Channel
        fileIntentChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILE_INTENT_CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialFile" -> {
                        val path = pendingIncomingFilePath
                        pendingIncomingFilePath = null
                        result.success(path)
                    }
                    "getPendingOpenBackup" -> {
                        val flag = pendingOpenBackup
                        pendingOpenBackup = false
                        result.success(flag)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        // Native Audio Recorder & Player Channel
        audioChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasAudioPermission())
                    "startRecording" -> {
                        val path = call.argument<String>("path") ?: ""
                        val bitRate = call.argument<Int>("bitRate") ?: 128000
                        if (path.isEmpty()) {
                            result.error("PATH_EMPTY", "Recording path is empty", null)
                        } else if (!hasAudioPermission()) {
                            pendingAudioPermResult = result
                            pendingAudioRecordArgs = Pair(path, bitRate)
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                AUDIO_PERM_REQ
                            )
                        } else {
                            result.success(RecordingForegroundService.startRecordingSync(this, path, bitRate))
                        }
                    }
                    "pauseRecording" -> result.success(RecordingForegroundService.pauseRecordingSync(this))
                    "resumeRecording" -> result.success(RecordingForegroundService.resumeRecordingSync(this))
                    "stopRecording" -> result.success(RecordingForegroundService.stopRecordingSync(this, deleteFile = false))
                    "cancelRecording" -> {
                        RecordingForegroundService.stopRecordingSync(this, deleteFile = true)
                        result.success(true)
                    }
                    "getMaxAmplitude" -> result.success(RecordingForegroundService.maxAmplitude())
                    "getRecordingState" -> result.success(RecordingForegroundService.getStateMap())
                    "getMediaDuration" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(readAudioDurationMs(path))
                    }
                    "startPlayback" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(startAudioPlayback(path))
                    }
                    "pausePlayback" -> {
                        try {
                            if (audioPlayer?.isPlaying == true) audioPlayer?.pause()
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "resumePlayback" -> {
                        try {
                            val p = audioPlayer
                            if (p != null) {
                                playbackCompleted = false
                                p.start()
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "seekPlayback" -> {
                        val posMs = call.argument<Int>("positionMs") ?: 0
                        try {
                            audioPlayer?.seekTo(posMs)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "setPlaybackSpeed" -> {
                        val spd = (call.argument<Number>("speed")?.toFloat() ?: 1.0f).coerceIn(0.5f, 2.5f)
                        playbackSpeed = spd
                        try {
                            val p = audioPlayer
                            if (p != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                p.playbackParams = p.playbackParams.setSpeed(spd)
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "stopPlayback" -> {
                        stopAudioPlayback(resetCompletion = true)
                        result.success(true)
                    }
                    "getPlaybackState" -> {
                        val p = audioPlayer
                        if (p == null) {
                            result.success(
                                mapOf(
                                    "isPlaying" to false,
                                    "positionMs" to if (playbackCompleted) lastPlaybackDurationMs else 0,
                                    "durationMs" to lastPlaybackDurationMs,
                                    "completed" to playbackCompleted,
                                    "path" to currentPlaybackPath,
                                    "speed" to playbackSpeed.toDouble()
                                )
                            )
                        } else {
                            result.success(
                                mapOf(
                                    "isPlaying" to (try { p.isPlaying } catch (_: Exception) { false }),
                                    "positionMs" to (try { p.currentPosition } catch (_: Exception) { 0 }),
                                    "durationMs" to (try { p.duration } catch (_: Exception) { lastPlaybackDurationMs }),
                                    "completed" to playbackCompleted,
                                    "path" to currentPlaybackPath,
                                    "speed" to playbackSpeed.toDouble()
                                )
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }

        registerAlarmStateReceiver()
    }

    private fun registerAlarmStateReceiver() {
        if (alarmStateReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent == null) return
                val event = intent.getStringExtra("event") ?: return
                if (event == "recording_stopped") {
                    audioChannel?.invokeMethod(
                        "onRecordingStoppedFromNotification",
                        mapOf(
                            "path" to intent.getStringExtra("path"),
                            "elapsedMs" to intent.getLongExtra("elapsedMs", 0L)
                        )
                    )
                } else {
                    alarmChannel?.invokeMethod(
                        "onAlarmStateChanged",
                        mapOf(
                            "itemId" to (intent.getStringExtra(AlarmConstants.EXTRA_ITEM_ID) ?: ""),
                            "isAlarm" to intent.getBooleanExtra(AlarmConstants.EXTRA_IS_ALARM, true),
                            "event" to event
                        )
                    )
                }
            }
        }
        val filter = IntentFilter(AlarmConstants.BROADCAST_STATE_CHANGED)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(receiver, filter)
        }
        alarmStateReceiver = receiver
    }

    private fun fetchDeviceRingtones(result: MethodChannel.Result) {
        geoExecutor.execute {
            val items = mutableListOf<Map<String, String>>(
                mapOf("title" to "Default System Alarm", "uri" to "default", "type" to "alarm")
            )
            val seen = HashSet<String>()
            fun collect(type: Int, typeLabel: String) {
                try {
                    val rm = RingtoneManager(this)
                    rm.setType(type)
                    rm.cursor?.use { c ->
                        var count = 0
                        while (c.moveToNext() && count < 30) {
                            val title = c.getString(RingtoneManager.TITLE_COLUMN_INDEX) ?: continue
                            val uri = rm.getRingtoneUri(c.position)?.toString() ?: continue
                            if (seen.add(uri)) {
                                items.add(mapOf("title" to title, "uri" to uri, "type" to typeLabel))
                                count++
                            }
                        }
                    }
                } catch (_: Exception) {}
            }
            collect(RingtoneManager.TYPE_ALARM, "alarm")
            collect(RingtoneManager.TYPE_RINGTONE, "ringtone")
            collect(RingtoneManager.TYPE_NOTIFICATION, "notification")
            runOnUiThread { result.success(items) }
        }
    }

    private fun readAudioDurationMs(path: String): Int {
        if (path.isEmpty() || !File(path).exists()) return 0
        val mmr = MediaMetadataRetriever()
        return try {
            mmr.setDataSource(path)
            val durStr = mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
            durStr?.toIntOrNull() ?: 0
        } catch (_: Exception) {
            0
        } finally {
            try { mmr.release() } catch (_: Exception) {}
        }
    }

    private fun hasAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }

    private fun startAudioPlayback(path: String): Boolean {
        stopAudioPlayback(resetCompletion = true)
        if (path.isEmpty() || !File(path).exists()) return false
        return try {
            val player = MediaPlayer()
            player.setDataSource(path)
            player.prepare()
            lastPlaybackDurationMs = try { player.duration } catch (_: Exception) { 0 }
            currentPlaybackPath = path
            playbackCompleted = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && playbackSpeed != 1.0f) {
                try {
                    player.playbackParams = player.playbackParams.setSpeed(playbackSpeed)
                } catch (_: Exception) {}
            }
            player.setOnCompletionListener {
                playbackCompleted = true
                stopAudioPlayback(resetCompletion = false)
            }
            player.start()
            audioPlayer = player
            true
        } catch (_: Exception) {
            stopAudioPlayback(resetCompletion = true)
            false
        }
    }

    private fun stopAudioPlayback(resetCompletion: Boolean = true) {
        try {
            audioPlayer?.let { p ->
                if (p.isPlaying) p.stop()
                p.release()
            }
        } catch (_: Exception) {
        } finally {
            audioPlayer = null
            if (resetCompletion) {
                playbackCompleted = false
                lastPlaybackDurationMs = 0
                currentPlaybackPath = null
            }
        }
    }

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun handleGetCurrentLocation(requestPermission: Boolean, result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            if (requestPermission && pendingLocationResult == null) {
                pendingLocationResult = result
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                    LOCATION_PERM_REQ
                )
            } else {
                result.success(null)
            }
            return
        }
        fetchCurrentLocation(result)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == LOCATION_PERM_REQ) {
            val pending = pendingLocationResult
            pendingLocationResult = null
            if (pending != null) {
                if (hasLocationPermission()) {
                    fetchCurrentLocation(pending)
                } else {
                    pending.success(null)
                }
            }
        } else if (requestCode == AUDIO_PERM_REQ) {
            val pending = pendingAudioPermResult
            val args = pendingAudioRecordArgs
            pendingAudioPermResult = null
            pendingAudioRecordArgs = null
            if (pending != null) {
                if (hasAudioPermission() && args != null) {
                    pending.success(RecordingForegroundService.startRecordingSync(this, args.first, args.second))
                } else {
                    pending.success(false)
                }
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun fetchCurrentLocation(result: MethodChannel.Result) {
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val providers = listOfNotNull(
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && lm.allProviders.contains(LocationManager.FUSED_PROVIDER)) LocationManager.FUSED_PROVIDER else null,
                LocationManager.GPS_PROVIDER,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.PASSIVE_PROVIDER
            )

            var bestLast: Location? = null
            for (provider in providers) {
                try {
                    val loc = lm.getLastKnownLocation(provider) ?: continue
                    if (bestLast == null || loc.time > bestLast.time) {
                        bestLast = loc
                    }
                } catch (_: Exception) {}
            }

            val isFresh = bestLast != null && (System.currentTimeMillis() - bestLast.time) < 10 * 60 * 1000L
            if (isFresh && bestLast != null) {
                resolveLocationWithCity(bestLast, result)
                return
            }

            val activeProvider = providers.firstOrNull { p ->
                p != LocationManager.PASSIVE_PROVIDER && try { lm.isProviderEnabled(p) } catch (_: Exception) { false }
            }

            if (activeProvider == null) {
                if (bestLast != null) {
                    resolveLocationWithCity(bestLast, result)
                } else {
                    result.success(null)
                }
                return
            }

            var completed = false
            val mainHandler = Handler(Looper.getMainLooper())
            fun finishWith(loc: Location?) {
                if (completed) return
                completed = true
                if (loc != null) {
                    resolveLocationWithCity(loc, result)
                } else if (bestLast != null) {
                    resolveLocationWithCity(bestLast, result)
                } else {
                    result.success(null)
                }
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val cancelSignal = CancellationSignal()
                mainHandler.postDelayed({
                    if (!completed) {
                        cancelSignal.cancel()
                        finishWith(null)
                    }
                }, 4500L)
                lm.getCurrentLocation(activeProvider, cancelSignal, mainExecutor) { loc ->
                    finishWith(loc)
                }
            } else {
                val listener = object : LocationListener {
                    override fun onLocationChanged(location: Location) {
                        try { lm.removeUpdates(this) } catch (_: Exception) {}
                        finishWith(location)
                    }
                    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                    override fun onProviderEnabled(provider: String) {}
                    override fun onProviderDisabled(provider: String) {}
                }
                mainHandler.postDelayed({
                    if (!completed) {
                        try { lm.removeUpdates(listener) } catch (_: Exception) {}
                        finishWith(null)
                    }
                }, 4500L)
                @Suppress("DEPRECATION")
                lm.requestSingleUpdate(activeProvider, listener, Looper.getMainLooper())
            }
        } catch (_: Exception) {
            result.success(null)
        }
    }

    private fun resolveLocationWithCity(loc: Location, result: MethodChannel.Result) {
        geoExecutor.execute {
            var city = ""
            try {
                if (Geocoder.isPresent()) {
                    val geocoder = Geocoder(this, Locale.getDefault())
                    @Suppress("DEPRECATION")
                    val addresses = geocoder.getFromLocation(loc.latitude, loc.longitude, 1)
                    if (!addresses.isNullOrEmpty()) {
                        val addr = addresses[0]
                        city = (addr.locality ?: addr.subAdminArea ?: addr.adminArea ?: "").trim()
                    }
                }
            } catch (_: Exception) {}

            runOnUiThread {
                result.success(
                    mapOf(
                        "latitude" to loc.latitude,
                        "longitude" to loc.longitude,
                        "city" to city
                    )
                )
            }
        }
    }

    private fun savePngToDownloads(bytes: ByteArray, fileName: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, "image/png")
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/GyanSetu")
            }
            val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Failed to create MediaStore entry")
            contentResolver.openOutputStream(uri)?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: throw IllegalStateException("Failed to open output stream")
            return "Pictures/GyanSetu/$fileName"
        } else {
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES), "GyanSetu")
            if (!dir.exists()) dir.mkdirs()
            val outFile = File(dir, fileName)
            FileOutputStream(outFile).use { out ->
                out.write(bytes)
                out.flush()
            }
            return outFile.absolutePath
        }
    }

    private fun emitBackupProgress(
        stage: String,
        bytesDone: Long,
        bytesTotal: Long,
        currentIndex: Int = 0,
        totalItems: Int = 0
    ) {
        val ratio = if (bytesTotal > 0L) (bytesDone.toDouble() / bytesTotal.toDouble()).coerceIn(0.0, 1.0) else 0.0
        runOnUiThread {
            try {
                shareChannel?.invokeMethod(
                    "onBackupProgress",
                    mapOf(
                        "stage" to stage,
                        "progress" to ratio,
                        "bytesDone" to bytesDone,
                        "bytesTotal" to bytesTotal,
                        "currentIndex" to currentIndex,
                        "totalItems" to totalItems
                    )
                )
            } catch (_: Exception) {}
        }
    }

    private fun createBackupZipStreaming(zipPath: String, entries: List<Map<String, Any?>>): String {
        val outFile = File(zipPath)
        outFile.parentFile?.let { if (!it.exists()) it.mkdirs() }
        val buffer = ByteArray(64 * 1024)
        val validEntries = ArrayList<Pair<String, File>>()
        val addedNames = HashSet<String>()
        var totalBytes = 0L
        for (item in entries) {
            val entryName = (item["name"] as? String)?.trim() ?: continue
            val filePath = (item["path"] as? String)?.trim() ?: continue
            if (entryName.isEmpty() || !addedNames.add(entryName)) continue
            val src = File(filePath)
            if (!src.exists() || !src.isFile || !src.canRead()) continue
            validEntries.add(entryName to src)
            totalBytes += src.length()
        }
        var bytesDone = 0L
        var lastEmitMs = 0L
        val totalItems = validEntries.size
        try {
            ZipOutputStream(BufferedOutputStream(FileOutputStream(outFile), 64 * 1024)).use { zos ->
                zos.setLevel(Deflater.BEST_SPEED)
                for ((idx, pair) in validEntries.withIndex()) {
                    val (entryName, src) = pair
                    val entry = ZipEntry(entryName)
                    entry.time = src.lastModified()
                    zos.putNextEntry(entry)
                    FileInputStream(src).use { input ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            zos.write(buffer, 0, read)
                            bytesDone += read
                            val now = System.currentTimeMillis()
                            if (now - lastEmitMs >= 120L) {
                                lastEmitMs = now
                                emitBackupProgress("zip", bytesDone, totalBytes, idx + 1, totalItems)
                            }
                        }
                    }
                    zos.closeEntry()
                }
                zos.flush()
            }
            emitBackupProgress("zip", totalBytes, totalBytes, totalItems, totalItems)
            return outFile.absolutePath
        } catch (e: Throwable) {
            try {
                if (outFile.exists()) outFile.delete()
            } catch (_: Exception) {}
            throw e
        }
    }

    private fun inspectBackupZipStreaming(zipPath: String, jsonOutPath: String): Map<String, Any> {
        val zipFileObj = File(zipPath)
        if (!zipFileObj.exists() || !zipFileObj.canRead()) {
            throw IllegalStateException("Backup ZIP not found or unreadable: $zipPath")
        }
        val jsonOutFile = File(jsonOutPath)
        jsonOutFile.parentFile?.let { if (!it.exists()) it.mkdirs() }
        var hasJson = false
        var audioCount = 0
        var pdfCount = 0
        var fileCount = 0
        val buffer = ByteArray(64 * 1024)

        ZipFile(zipFileObj).use { zf ->
            val enumEntries = zf.entries()
            while (enumEntries.hasMoreElements()) {
                val entry = enumEntries.nextElement()
                if (entry.isDirectory) continue
                val norm = entry.name.replace('\\', '/')
                val lower = norm.lowercase(Locale.US)
                if (!hasJson && (lower == "backup.json" || lower.endsWith("/backup.json"))) {
                    zf.getInputStream(entry).use { input ->
                        FileOutputStream(jsonOutFile).use { out ->
                            while (true) {
                                val read = input.read(buffer)
                                if (read <= 0) break
                                out.write(buffer, 0, read)
                            }
                            out.flush()
                        }
                    }
                    hasJson = true
                } else if (lower.startsWith("audio/")) {
                    val base = norm.substringAfterLast('/')
                    if (base.isNotEmpty() && base != "." && base != "..") {
                        audioCount++
                    }
                } else if (lower.startsWith("pdfs/")) {
                    val base = norm.substringAfterLast('/')
                    if (base.isNotEmpty() && base != "." && base != "..") {
                        pdfCount++
                    }
                } else if (lower.startsWith("files/") || lower.startsWith("ext/")) {
                    val base = norm.substringAfterLast('/')
                    if (base.isNotEmpty() && base != "." && base != "..") {
                        fileCount++
                        if (lower.startsWith("files/pdfs/") || lower.contains("/ebooks/pdfs/")) {
                            pdfCount++
                        } else if (lower.startsWith("files/voice_memos/")) {
                            audioCount++
                        }
                    }
                }
            }
        }

        return mapOf(
            "hasJson" to hasJson,
            "jsonPath" to if (hasJson) jsonOutFile.absolutePath else "",
            "audioCount" to audioCount,
            "pdfCount" to pdfCount,
            "fileCount" to fileCount
        )
    }

    private fun safeRelativePath(raw: String): String? {
        val cleaned = raw.replace('\\', '/').trimStart('/')
        if (cleaned.isEmpty()) return null
        val parts = cleaned.split('/').filter { it.isNotEmpty() && it != "." }
        if (parts.isEmpty() || parts.any { it == ".." }) return null
        return parts.joinToString("/")
    }

    private fun extractBackupZipMediaStreaming(
        zipPath: String,
        pdfDestDir: String?,
        audioDestDir: String?,
        appDestDir: String?
    ): Map<String, Any> {
        val zipFileObj = File(zipPath)
        if (!zipFileObj.exists() || !zipFileObj.canRead()) {
            throw IllegalStateException("Backup ZIP not found or unreadable: $zipPath")
        }
        val pdfDir = pdfDestDir?.takeIf { it.isNotEmpty() }?.let { File(it).also { d -> if (!d.exists()) d.mkdirs() } }
        val audioDir = audioDestDir?.takeIf { it.isNotEmpty() }?.let { File(it).also { d -> if (!d.exists()) d.mkdirs() } }
        val appDir = appDestDir?.takeIf { it.isNotEmpty() }?.let { File(it).also { d -> if (!d.exists()) d.mkdirs() } }
        val extDir = appDir?.let { File(it, "restored_ext").also { d -> if (!d.exists()) d.mkdirs() } }
        val pdfPaths = HashMap<String, String>()
        val filePaths = HashMap<String, String>()
        val byBaseName = HashMap<String, String>()
        var audioCount = 0
        var fileCount = 0
        val buffer = ByteArray(64 * 1024)

        ZipFile(zipFileObj).use { zf ->
            val mediaEntries = ArrayList<ZipEntry>()
            val scanEnum = zf.entries()
            while (scanEnum.hasMoreElements()) {
                val entry = scanEnum.nextElement()
                if (entry.isDirectory) continue
                val norm = entry.name.replace('\\', '/')
                val lower = norm.lowercase(Locale.US)
                val baseName = norm.substringAfterLast('/')
                if (baseName.isEmpty() || baseName == "." || baseName == "..") continue
                if ((pdfDir != null && lower.startsWith("pdfs/")) ||
                    (audioDir != null && lower.startsWith("audio/")) ||
                    (appDir != null && lower.startsWith("files/")) ||
                    (extDir != null && lower.startsWith("ext/"))
                ) {
                    mediaEntries.add(entry)
                }
            }
            val totalItems = mediaEntries.size
            var doneItems = 0
            var lastEmitMs = 0L
            for (entry in mediaEntries) {
                val norm = entry.name.replace('\\', '/')
                val lower = norm.lowercase(Locale.US)
                val baseName = norm.substringAfterLast('/')
                var outFile: File? = null
                if (pdfDir != null && lower.startsWith("pdfs/")) {
                    outFile = File(pdfDir, baseName)
                } else if (audioDir != null && lower.startsWith("audio/")) {
                    outFile = File(audioDir, baseName)
                    audioCount++
                } else if (appDir != null && lower.startsWith("files/")) {
                    val rel = safeRelativePath(norm.substring(6))
                    if (rel != null) {
                        val candidate = File(appDir, rel)
                        if (candidate.canonicalPath.startsWith(appDir.canonicalPath)) {
                            candidate.parentFile?.let { if (!it.exists()) it.mkdirs() }
                            outFile = candidate
                        }
                    }
                } else if (extDir != null && lower.startsWith("ext/")) {
                    outFile = File(extDir, baseName)
                }
                if (outFile != null) {
                    zf.getInputStream(entry).use { input ->
                        FileOutputStream(outFile).use { out ->
                            while (true) {
                                val read = input.read(buffer)
                                if (read <= 0) break
                                out.write(buffer, 0, read)
                            }
                            out.flush()
                        }
                    }
                    fileCount++
                    val absPath = outFile.absolutePath
                    if (lower.startsWith("pdfs/")) {
                        pdfPaths[baseName] = absPath
                    }
                    filePaths[norm] = absPath
                    byBaseName.putIfAbsent(baseName, absPath)
                }
                doneItems++
                val now = System.currentTimeMillis()
                if (now - lastEmitMs >= 120L || doneItems == totalItems) {
                    lastEmitMs = now
                    emitBackupProgress("extract", doneItems.toLong(), totalItems.toLong(), doneItems, totalItems)
                }
            }
        }

        return mapOf(
            "pdfPaths" to pdfPaths,
            "filePaths" to filePaths,
            "byBaseName" to byBaseName,
            "audioCount" to audioCount,
            "fileCount" to fileCount
        )
    }

    private fun backupMimeTypeFor(fileName: String): String {
        val lower = fileName.lowercase(Locale.US)
        return when {
            lower.endsWith(".json") -> "application/json"
            lower.endsWith(".sbak") -> "application/octet-stream"
            else -> "application/zip"
        }
    }

    private fun saveBackupFileToDocumentsSmartDesk(sourcePath: String, fileName: String): String {
        val sourceFile = File(sourcePath)
        if (!sourceFile.exists() || !sourceFile.canRead()) {
            throw IllegalStateException("Source backup file not found or unreadable: $sourcePath")
        }
        val relativePath = Environment.DIRECTORY_DOCUMENTS + "/SmartDesk/"
        val buffer = ByteArray(64 * 1024)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val collection = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            // Remove existing entry with the same name so we keep a clean copy
            val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
            val args = arrayOf(fileName, relativePath)
            try {
                contentResolver.query(
                    collection,
                    arrayOf(MediaStore.MediaColumns._ID),
                    selection,
                    args,
                    null
                )?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(0)
                        val existingUri = Uri.withAppendedPath(collection, id.toString())
                        contentResolver.delete(existingUri, null, null)
                    }
                }
            } catch (_: Exception) {}

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, backupMimeTypeFor(fileName))
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(collection, values)
                ?: throw IllegalStateException("Failed to create MediaStore backup entry")

            try {
                val totalBytes = sourceFile.length()
                var bytesDone = 0L
                var lastEmitMs = 0L
                FileInputStream(sourceFile).use { input ->
                    val output = contentResolver.openOutputStream(uri, "w")
                        ?: throw IllegalStateException("Failed to open backup output stream")
                    output.use { out ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            out.write(buffer, 0, read)
                            bytesDone += read
                            val now = System.currentTimeMillis()
                            if (now - lastEmitMs >= 120L) {
                                lastEmitMs = now
                                emitBackupProgress("save", bytesDone, totalBytes)
                            }
                        }
                        out.flush()
                    }
                }
                emitBackupProgress("save", totalBytes, totalBytes)
                val doneValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                contentResolver.update(uri, doneValues, null, null)
                return "Documents/SmartDesk/$fileName"
            } catch (e: Throwable) {
                try {
                    contentResolver.delete(uri, null, null)
                } catch (_: Exception) {}
                throw e
            }
        } else {
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), "SmartDesk")
            if (!dir.exists()) dir.mkdirs()
            val outFile = File(dir, fileName)
            try {
                val totalBytes = sourceFile.length()
                var bytesDone = 0L
                var lastEmitMs = 0L
                FileInputStream(sourceFile).use { input ->
                    FileOutputStream(outFile).use { out ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            out.write(buffer, 0, read)
                            bytesDone += read
                            val now = System.currentTimeMillis()
                            if (now - lastEmitMs >= 120L) {
                                lastEmitMs = now
                                emitBackupProgress("save", bytesDone, totalBytes)
                            }
                        }
                        out.flush()
                    }
                }
                emitBackupProgress("save", totalBytes, totalBytes)
                return outFile.absolutePath
            } catch (e: Throwable) {
                try {
                    if (outFile.exists()) outFile.delete()
                } catch (_: Exception) {}
                throw e
            }
        }
    }

    private fun copyBackupFromDocumentsSmartDeskToFile(fileName: String, destPath: String): Map<String, Any>? {
        val destFile = File(destPath)
        destFile.parentFile?.let { if (!it.exists()) it.mkdirs() }
        val buffer = ByteArray(64 * 1024)
        val relativePath = Environment.DIRECTORY_DOCUMENTS + "/SmartDesk/"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val collection = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
                val args = arrayOf(fileName, relativePath)
                contentResolver.query(
                    collection,
                    arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DATE_MODIFIED),
                    selection,
                    args,
                    "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val id = cursor.getLong(0)
                        val modifiedSec = cursor.getLong(1)
                        val uri = Uri.withAppendedPath(collection, id.toString())
                        contentResolver.openInputStream(uri)?.use { input ->
                            FileOutputStream(destFile).use { out ->
                                while (true) {
                                    val read = input.read(buffer)
                                    if (read <= 0) break
                                    out.write(buffer, 0, read)
                                }
                                out.flush()
                            }
                        }
                        if (destFile.exists() && destFile.length() > 0L) {
                            return mapOf(
                                "path" to destFile.absolutePath,
                                "modifiedAtMs" to (modifiedSec * 1000L),
                                "location" to "Documents/SmartDesk/$fileName"
                            )
                        }
                    }
                }
            } catch (_: Throwable) {
                try {
                    if (destFile.exists()) destFile.delete()
                } catch (_: Exception) {}
            }
        }

        // Fallback direct file path (Android 9- or legacy access)
        return try {
            val file = File(File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), "SmartDesk"), fileName)
            if (file.exists() && file.canRead() && file.length() > 0L) {
                FileInputStream(file).use { input ->
                    FileOutputStream(destFile).use { out ->
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            out.write(buffer, 0, read)
                        }
                        out.flush()
                    }
                }
                mapOf(
                    "path" to destFile.absolutePath,
                    "modifiedAtMs" to file.lastModified(),
                    "location" to file.absolutePath
                )
            } else {
                null
            }
        } catch (_: Throwable) {
            try {
                if (destFile.exists()) destFile.delete()
            } catch (_: Exception) {}
            null
        }
    }

    private fun saveBackupToDocumentsSmartDesk(bytes: ByteArray, fileName: String): String {
        val relativePath = Environment.DIRECTORY_DOCUMENTS + "/SmartDesk/"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val collection = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            // Remove existing file with same display name so we keep a clean single rolling file
            val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
            val args = arrayOf(fileName, relativePath)
            try {
                contentResolver.query(
                    collection,
                    arrayOf(MediaStore.MediaColumns._ID),
                    selection,
                    args,
                    null
                )?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val id = cursor.getLong(0)
                        val existingUri = Uri.withAppendedPath(collection, id.toString())
                        contentResolver.delete(existingUri, null, null)
                    }
                }
            } catch (_: Exception) {}

            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, "application/zip")
                put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
            }
            val uri = contentResolver.insert(collection, values)
                ?: throw IllegalStateException("Failed to create MediaStore backup entry")
            contentResolver.openOutputStream(uri, "wt")?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: throw IllegalStateException("Failed to open backup output stream")
            return "Documents/SmartDesk/$fileName"
        } else {
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), "SmartDesk")
            if (!dir.exists()) dir.mkdirs()
            val outFile = File(dir, fileName)
            FileOutputStream(outFile).use { out ->
                out.write(bytes)
                out.flush()
            }
            return outFile.absolutePath
        }
    }

    private fun readBackupFromDocumentsSmartDesk(fileName: String): Map<String, Any>? {
        val relativePath = Environment.DIRECTORY_DOCUMENTS + "/SmartDesk/"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val collection = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                val selection = "${MediaStore.MediaColumns.DISPLAY_NAME} = ? AND ${MediaStore.MediaColumns.RELATIVE_PATH} = ?"
                val args = arrayOf(fileName, relativePath)
                contentResolver.query(
                    collection,
                    arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DATE_MODIFIED),
                    selection,
                    args,
                    "${MediaStore.MediaColumns.DATE_MODIFIED} DESC"
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val id = cursor.getLong(0)
                        val modifiedSec = cursor.getLong(1)
                        val uri = Uri.withAppendedPath(collection, id.toString())
                        val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                        if (bytes != null && bytes.isNotEmpty()) {
                            return mapOf(
                                "bytes" to bytes,
                                "modifiedAtMs" to (modifiedSec * 1000L),
                                "location" to "Documents/SmartDesk/$fileName"
                            )
                        }
                    }
                }
            } catch (_: Exception) {}
        }

        // Fallback direct file path (Android 9- or legacy access)
        return try {
            val file = File(File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOCUMENTS), "SmartDesk"), fileName)
            if (file.exists() && file.canRead() && file.length() > 0L) {
                mapOf(
                    "bytes" to file.readBytes(),
                    "modifiedAtMs" to file.lastModified(),
                    "location" to file.absolutePath
                )
            } else {
                null
            }
        } catch (_: Exception) {
            null
        }
    }

    override fun onDestroy() {
        try {
            alarmStateReceiver?.let { unregisterReceiver(it) }
        } catch (_: Exception) {}
        alarmStateReceiver = null
        stopAudioPlayback(resetCompletion = true)
        pendingLocationResult = null
        pendingAudioPermResult = null
        pendingAudioRecordArgs = null
        geoExecutor.shutdownNow()
        super.onDestroy()
    }
}
