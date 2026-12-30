package com.eqourse.work

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// local_auth's Android side needs a FragmentActivity to host
// androidx.biometric.BiometricPrompt -- plain FlutterActivity isn't one and
// crashes with a ClassCastException the first time authenticate() is called.
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val FILES_CHANNEL = "com.eqourse.work/files"
        private const val NOTIF_CHANNEL = "com.eqourse.work/notifications"
        private const val ANDROID_NOTIF_CHANNEL_ID = "eqourse_work_alerts"
        private const val REQ_PICK_ATTACHMENT = 4101
        private const val REQ_CAPTURE_PHOTO = 4102
        private const val REQ_POST_NOTIFICATIONS = 4103
    }

    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingCameraFile: File? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannel()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "savePdf" -> {
                        val filePath = call.argument<String>("filePath")
                        val fileName = call.argument<String>("fileName")
                        if (filePath.isNullOrBlank() || fileName.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing filePath or fileName.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val savedLocation = savePdfToDownloads(File(filePath), fileName)
                            result.success(savedLocation)
                        } catch (e: Exception) {
                            result.error("SAVE_FAILED", e.message, null)
                        }
                    }

                    "openPdf" -> {
                        val filePath = call.argument<String>("filePath")
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing filePath.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val opened = openPdfFile(File(filePath))
                            result.success(opened)
                        } catch (e: Exception) {
                            result.error("OPEN_FAILED", e.message, null)
                        }
                    }

                    "sharePdf" -> {
                        val filePath = call.argument<String>("filePath")
                        val subject = call.argument<String>("subject") ?: "Payslip"
                        if (filePath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing filePath.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            sharePdfFile(File(filePath), subject)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }

                    "pickAttachment" -> {
                        if (pendingFileResult != null) {
                            result.error("BUSY", "Another file picker is already open.", null)
                            return@setMethodCallHandler
                        }
                        val allowPdf = call.argument<Boolean>("allowPdf") ?: true
                        pendingFileResult = result
                        launchAttachmentPicker(allowPdf)
                    }

                    "capturePhoto" -> {
                        if (pendingFileResult != null) {
                            result.error("BUSY", "Another capture is already open.", null)
                            return@setMethodCallHandler
                        }
                        pendingFileResult = result
                        launchCameraCapture()
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ensurePermission" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                            ensureNotificationChannel()
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS,
                        ) == PackageManager.PERMISSION_GRANTED
                        if (granted) {
                            ensureNotificationChannel()
                            result.success(true)
                        } else if (pendingPermissionResult != null) {
                            result.success(false)
                        } else {
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIFICATIONS,
                            )
                        }
                    }

                    "showNotification" -> {
                        val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 100000).toInt()
                        val title = call.argument<String>("title") ?: "eQOURSE Work"
                        val body = call.argument<String>("body") ?: ""
                        if (body.isBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        try {
                            postHeadsUpNotification(id, title, body)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("NOTIFY_FAILED", e.message, null)
                        }
                    }

                    "playSound" -> {
                        try {
                            playDefaultNotificationSound()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SOUND_FAILED", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(ANDROID_NOTIF_CHANNEL_ID) != null) return
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val channel = NotificationChannel(
                ANDROID_NOTIF_CHANNEL_ID,
                "Work notifications",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Leave, attendance, approvals, and announcement alerts"
                enableVibration(true)
                setSound(soundUri, attrs)
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun postHeadsUpNotification(id: Int, title: String, body: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            // Even if system notification permission was declined, play the in-app chime.
            playDefaultNotificationSound()
            return
        }

        ensureNotificationChannel()
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(this, id, it, pendingFlags)
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, ANDROID_NOTIF_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setPriority(Notification.PRIORITY_HIGH)
                .setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
        }

        val iconRes = applicationInfo.icon.takeIf { it != 0 } ?: android.R.drawable.ic_dialog_info
        val notification = builder
            .setSmallIcon(iconRes)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .apply {
                if (contentIntent != null) setContentIntent(contentIntent)
            }
            .build()

        manager.notify(id, notification)
    }

    private fun playDefaultNotificationSound() {
        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION) ?: return
        RingtoneManager.getRingtone(applicationContext, uri)?.play()
    }

    private fun launchAttachmentPicker(allowPdf: Boolean) {
        val mimeTypes = if (allowPdf) {
            arrayOf("image/*", "application/pdf")
        } else {
            arrayOf("image/*")
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes)
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_PICK_ATTACHMENT)
        } catch (e: Exception) {
            pendingFileResult?.error("PICK_FAILED", e.message, null)
            pendingFileResult = null
        }
    }

    private fun launchCameraCapture() {
        try {
            val dir = File(cacheDir, "attachments").apply { mkdirs() }
            val photoFile = File(dir, "receipt_${System.currentTimeMillis()}.jpg")
            pendingCameraFile = photoFile
            val uri = contentUriFor(photoFile)
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_CAPTURE_PHOTO)
        } catch (e: Exception) {
            pendingCameraFile = null
            pendingFileResult?.error("CAMERA_FAILED", e.message, null)
            pendingFileResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_PICK_ATTACHMENT -> {
                val callback = pendingFileResult
                pendingFileResult = null
                if (callback == null) return
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    callback.success(null)
                    return
                }
                try {
                    callback.success(copyContentUriToCache(uri))
                } catch (e: Exception) {
                    callback.error("READ_FAILED", e.message, null)
                }
            }

            REQ_CAPTURE_PHOTO -> {
                val callback = pendingFileResult
                val file = pendingCameraFile
                pendingFileResult = null
                pendingCameraFile = null
                if (callback == null) return
                if (resultCode != Activity.RESULT_OK || file == null || !file.exists() || file.length() <= 0L) {
                    file?.delete()
                    callback.success(null)
                    return
                }
                callback.success(
                    mapOf(
                        "path" to file.absolutePath,
                        "name" to file.name,
                        "size" to file.length().toInt(),
                        "mimeType" to "image/jpeg",
                    ),
                )
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val callback = pendingPermissionResult
            pendingPermissionResult = null
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (granted) ensureNotificationChannel()
            callback?.success(granted)
        }
    }

    private fun copyContentUriToCache(uri: Uri): Map<String, Any> {
        val resolver = applicationContext.contentResolver
        var displayName = "attachment_${System.currentTimeMillis()}"
        resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) {
                    val candidate = cursor.getString(idx)
                    if (!candidate.isNullOrBlank()) displayName = candidate
                }
            }
        }
        val safeName = displayName.replace(RegExpSafeNameRegex, "_")
        val dir = File(cacheDir, "attachments").apply { mkdirs() }
        val dest = File(dir, "${System.currentTimeMillis()}_$safeName")
        resolver.openInputStream(uri)?.use { input ->
            dest.outputStream().use { out -> input.copyTo(out) }
        } ?: throw IllegalStateException("Could not read selected file.")
        val mime = resolver.getType(uri) ?: "application/octet-stream"
        return mapOf(
            "path" to dest.absolutePath,
            "name" to displayName,
            "size" to dest.length().toInt(),
            "mimeType" to mime,
        )
    }

    private val RegExpSafeNameRegex = Regex("[^A-Za-z0-9._-]+")

    private fun contentUriFor(file: File) = FileProvider.getUriForFile(
        this,
        "$packageName.fileprovider",
        file,
    )

    private fun mimeTypeFor(fileName: String): String {
        val lower = fileName.lowercase()
        return when {
            lower.endsWith(".xlsx") -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            lower.endsWith(".pdf") -> "application/pdf"
            else -> "*/*"
        }
    }

    private fun savePdfToDownloads(source: File, fileName: String): String {
        if (!source.exists()) {
            throw IllegalStateException("Source file does not exist.")
        }
        val mime = mimeTypeFor(fileName)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, mime)
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = applicationContext.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Could not create Downloads entry.")

            try {
                resolver.openOutputStream(uri)?.use { out ->
                    source.inputStream().use { input -> input.copyTo(out) }
                } ?: throw IllegalStateException("Could not open Downloads stream.")

                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                return "Downloads/$fileName"
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        }

        val dir = getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS) ?: filesDir
        if (!dir.exists()) dir.mkdirs()
        val dest = File(dir, fileName)
        source.copyTo(dest, overwrite = true)
        return dest.absolutePath
    }

    private fun openPdfFile(file: File): Boolean {
        if (!file.exists()) return false
        val uri = contentUriFor(file)
        val mime = mimeTypeFor(file.name)
        val viewIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mime)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            clipData = ClipData.newRawUri("Document", uri)
        }
        val chooser = Intent.createChooser(viewIntent, "Open document")
        return if (viewIntent.resolveActivity(packageManager) != null) {
            startActivity(chooser)
            true
        } else {
            false
        }
    }

    private fun sharePdfFile(file: File, subject: String) {
        if (!file.exists()) {
            throw IllegalStateException("Source file does not exist.")
        }
        val uri = contentUriFor(file)
        val mime = mimeTypeFor(file.name)
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, subject)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            clipData = ClipData.newRawUri(subject, uri)
        }
        startActivity(Intent.createChooser(shareIntent, subject))
    }
}
