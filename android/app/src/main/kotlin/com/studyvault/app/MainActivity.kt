package com.studyvault.app

import android.app.PictureInPictureParams
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Rational
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity: FlutterFragmentActivity() {
    private val SHARE_CHANNEL = "com.studyvault.app/share"
    private val PIP_CHANNEL = "com.studyvault.app/pip"
    private val ALARM_CHANNEL = "com.studyvault.app/alarm"
    private var alarmPlayer: MediaPlayer? = null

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
                                lower.endsWith(".xlsx") -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                                lower.endsWith(".csv") -> "text/csv"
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
        super.onDestroy()
    }
}
