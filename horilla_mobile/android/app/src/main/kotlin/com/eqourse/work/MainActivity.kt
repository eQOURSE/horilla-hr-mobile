package com.eqourse.work

import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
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
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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

                    else -> result.notImplemented()
                }
            }
    }

    private fun contentUriFor(file: File) = FileProvider.getUriForFile(
        this,
        "$packageName.fileprovider",
        file,
    )

    private fun savePdfToDownloads(source: File, fileName: String): String {
        if (!source.exists()) {
            throw IllegalStateException("Source PDF file does not exist.")
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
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

        // Pre-Android 10 fallback without storage permission: keep inside app external files
        // and offer share/viewer from there.
        val dir = getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS) ?: filesDir
        if (!dir.exists()) dir.mkdirs()
        val dest = File(dir, fileName)
        source.copyTo(dest, overwrite = true)
        return dest.absolutePath
    }

    private fun openPdfFile(file: File): Boolean {
        if (!file.exists()) return false
        val uri = contentUriFor(file)
        val viewIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/pdf")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            clipData = ClipData.newRawUri("Payslip PDF", uri)
        }
        val chooser = Intent.createChooser(viewIntent, "Open payslip PDF")
        return if (viewIntent.resolveActivity(packageManager) != null) {
            startActivity(chooser)
            true
        } else {
            false
        }
    }

    private fun sharePdfFile(file: File, subject: String) {
        if (!file.exists()) {
            throw IllegalStateException("Source PDF file does not exist.")
        }
        val uri = contentUriFor(file)
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, subject)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            clipData = ClipData.newRawUri(subject, uri)
        }
        startActivity(Intent.createChooser(shareIntent, subject))
    }
}
