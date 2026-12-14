package com.studyvault.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.PictureInPictureParams
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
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
import android.util.Rational
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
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
    private var mediaRecorder: MediaRecorder? = null
    private var currentRecordingPath: String? = null
    private var audioPlayer: MediaPlayer? = null
    private var fileIntentChannel: MethodChannel? = null
    private var pendingIncomingFilePath: String? = null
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

    private fun startNativeAlarm(isAlarmLoop: Boolean): Boolean {
        stopNativeAlarm()
        val uri = RingtoneManager.getDefaultUri(
            if (isAlarmLoop) RingtoneManager.TYPE_ALARM else RingtoneManager.TYPE_NOTIFICATION
        ) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            ?: return false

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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareFile" -> {
                    val path = call.argument<String>("path")
                    val title = call.argument<String>("title") ?: "StudyVault Document"
                    val explicitMime = call.argument<String>("mimeType")
                    if (path != null) {
                        try {
                            val file = File(path)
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
                                lower.endsWith(".txt") -> "text/plain"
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

        // Native Alarm & Reminder Sound Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ALARM_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "playAlarm" -> result.success(startNativeAlarm(isAlarmLoop = true))
                "playNotification" -> result.success(startNativeAlarm(isAlarmLoop = false))
                "stopAlarm" -> {
                    stopNativeAlarm()
                    result.success(true)
                }
                else -> result.notImplemented()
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
                    else -> result.notImplemented()
                }
            }
        }

        // Native Audio Recorder & Player Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL).setMethodCallHandler { call, result ->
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
                        result.success(startNativeRecording(path, bitRate))
                    }
                }
                "pauseRecording" -> {
                    try {
                        mediaRecorder?.pause()
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "resumeRecording" -> {
                    try {
                        mediaRecorder?.resume()
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "stopRecording" -> result.success(stopNativeRecording(deleteFile = false))
                "cancelRecording" -> {
                    stopNativeRecording(deleteFile = true)
                    result.success(true)
                }
                "getMaxAmplitude" -> {
                    val amp = try { mediaRecorder?.maxAmplitude ?: 0 } catch (_: Exception) { 0 }
                    result.success(amp)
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
                        audioPlayer?.start()
                        result.success(true)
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
                "stopPlayback" -> {
                    stopAudioPlayback()
                    result.success(true)
                }
                "getPlaybackState" -> {
                    val p = audioPlayer
                    if (p == null) {
                        result.success(mapOf("isPlaying" to false, "positionMs" to 0, "durationMs" to 0))
                    } else {
                        result.success(
                            mapOf(
                                "isPlaying" to (try { p.isPlaying } catch (_: Exception) { false }),
                                "positionMs" to (try { p.currentPosition } catch (_: Exception) { 0 }),
                                "durationMs" to (try { p.duration } catch (_: Exception) { 0 })
                            )
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }

    private fun startNativeRecording(path: String, bitRate: Int): Boolean {
        stopNativeRecording(deleteFile = false)
        return try {
            val outFile = File(path)
            outFile.parentFile?.mkdirs()
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            recorder.setAudioSamplingRate(44100)
            recorder.setAudioEncodingBitRate(bitRate)
            recorder.setOutputFile(path)
            recorder.prepare()
            recorder.start()
            mediaRecorder = recorder
            currentRecordingPath = path
            true
        } catch (_: Exception) {
            stopNativeRecording(deleteFile = true)
            false
        }
    }

    private fun stopNativeRecording(deleteFile: Boolean): String? {
        val path = currentRecordingPath
        try {
            mediaRecorder?.apply {
                try { stop() } catch (_: Exception) {}
                try { reset() } catch (_: Exception) {}
                try { release() } catch (_: Exception) {}
            }
        } catch (_: Exception) {
        } finally {
            mediaRecorder = null
            currentRecordingPath = null
        }
        if (deleteFile && path != null) {
            try { File(path).delete() } catch (_: Exception) {}
            return null
        }
        return path
    }

    private fun startAudioPlayback(path: String): Boolean {
        stopAudioPlayback()
        if (path.isEmpty() || !File(path).exists()) return false
        return try {
            val player = MediaPlayer()
            player.setDataSource(path)
            player.prepare()
            player.start()
            audioPlayer = player
            true
        } catch (_: Exception) {
            stopAudioPlayback()
            false
        }
    }

    private fun stopAudioPlayback() {
        try {
            audioPlayer?.let { p ->
                if (p.isPlaying) p.stop()
                p.release()
            }
        } catch (_: Exception) {
        } finally {
            audioPlayer = null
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
                    pending.success(startNativeRecording(args.first, args.second))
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

    override fun onDestroy() {
        stopNativeAlarm()
        stopNativeRecording(deleteFile = false)
        stopAudioPlayback()
        pendingLocationResult = null
        pendingAudioPermResult = null
        pendingAudioRecordArgs = null
        geoExecutor.shutdownNow()
        super.onDestroy()
    }
}
