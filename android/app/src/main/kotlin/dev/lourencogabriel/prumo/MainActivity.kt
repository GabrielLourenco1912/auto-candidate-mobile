package dev.lourencogabriel.prumo

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import android.os.PersistableBundle
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.UUID

class MainActivity : FlutterActivity() {
    private data class SaveRequest(val bytes: ByteArray, val reply: MethodChannel.Result)

    private var pendingSave: SaveRequest? = null
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "prumo/android").setMethodCallHandler { call, reply ->
            if (call.method == "pickPdf") {
                choosePdf(reply)
                return@setMethodCallHandler
            }
            if (call.method == "copySecret") {
                val secret = call.arguments as? String
                if (secret == null) {
                    reply.error("invalid_secret", null, null)
                } else {
                    val clip = ClipData.newPlainText("API Key", secret)
                    clip.description.extras = PersistableBundle().apply {
                        putBoolean("android.content.extra.IS_SENSITIVE", true)
                    }
                    getSystemService(ClipboardManager::class.java).setPrimaryClip(clip)
                    reply.success(null)
                }
                return@setMethodCallHandler
            }
            if (call.method !in setOf("savePdf", "sharePdf", "openPdf")) {
                reply.notImplemented()
                return@setMethodCallHandler
            }
            val bytes = call.argument<ByteArray>("bytes")
            val name = call.argument<String>("name")
            if (bytes == null || name.isNullOrBlank() || name != File(name).name) {
                reply.error("invalid_pdf", null, null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "savePdf" -> chooseDestination(bytes, name, reply)
                "sharePdf" -> deliverPdf(bytes, name, share = true, reply)
                "openPdf" -> deliverPdf(bytes, name, share = false, reply)
                else -> reply.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun chooseDestination(bytes: ByteArray, name: String, reply: MethodChannel.Result) {
        if (pendingSave != null) {
            reply.error("save_in_progress", null, null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/pdf"
            putExtra(Intent.EXTRA_TITLE, name)
        }
        try {
            pendingSave = SaveRequest(bytes, reply)
            startActivityForResult(intent, SAVE_PDF)
        } catch (_: ActivityNotFoundException) {
            pendingSave = null
            reply.error("document_picker_unavailable", null, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun choosePdf(reply: MethodChannel.Result) {
        if (pendingPick != null) {
            reply.error("pick_in_progress", null, null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/pdf"
        }
        try {
            pendingPick = reply
            startActivityForResult(intent, PICK_PDF)
        } catch (_: ActivityNotFoundException) {
            pendingPick = null
            reply.error("document_picker_unavailable", null, null)
        }
    }

    @Deprecated("FlutterActivity delivers Android activity results through this callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == PICK_PDF) {
            val reply = pendingPick ?: return
            pendingPick = null
            val uri = data?.data
            if (resultCode == RESULT_OK && uri != null) {
                readPdf(uri, reply)
            } else {
                reply.success(null)
            }
            return
        }
        if (requestCode != SAVE_PDF) return
        val request = pendingSave ?: return
        pendingSave = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            request.reply.success(false)
            return
        }
        Thread {
            try {
                val output = contentResolver.openOutputStream(uri) ?: throw IOException("No output stream")
                output.use { it.write(request.bytes) }
                runOnUiThread { request.reply.success(true) }
            } catch (_: IOException) {
                runOnUiThread { request.reply.error("save_failed", null, null) }
            } catch (_: SecurityException) {
                runOnUiThread { request.reply.error("save_failed", null, null) }
            }
        }.start()
    }

    private fun readPdf(uri: Uri, reply: MethodChannel.Result) {
        Thread {
            try {
                val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                    ?.use { rows -> if (rows.moveToFirst()) rows.getString(0) else null }
                    ?: "curriculo.pdf"
                val output = ByteArrayOutputStream()
                val input = contentResolver.openInputStream(uri) ?: throw IOException("No input stream")
                input.use { file ->
                    val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                    while (true) {
                        val count = file.read(buffer)
                        if (count == -1) break
                        if (output.size() + count > MAX_PDF_BYTES) {
                            runOnUiThread { reply.error("pdf_too_large", null, null) }
                            return@Thread
                        }
                        output.write(buffer, 0, count)
                    }
                }
                val bytes = output.toByteArray()
                runOnUiThread { reply.success(mapOf("name" to name, "bytes" to bytes)) }
            } catch (_: IOException) {
                runOnUiThread { reply.error("pdf_read_failed", null, null) }
            } catch (_: SecurityException) {
                runOnUiThread { reply.error("pdf_read_failed", null, null) }
            }
        }.start()
    }

    private fun deliverPdf(bytes: ByteArray, name: String, share: Boolean, reply: MethodChannel.Result) {
        Thread {
            try {
                val directory = File(cacheDir, "shared-resumes").apply { mkdirs() }
                val yesterday = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
                directory.listFiles()?.filter { it.lastModified() < yesterday }?.forEach { it.deleteRecursively() }
                val delivery = File(directory, UUID.randomUUID().toString())
                if (!delivery.mkdir()) throw IOException("Unable to create temporary PDF directory")
                val target = File(delivery, name)
                target.writeBytes(bytes)
                val uri = FileProvider.getUriForFile(this, "$packageName.pdf", target)
                val intent = Intent(if (share) Intent.ACTION_SEND else Intent.ACTION_VIEW).apply {
                    if (share) {
                        type = "application/pdf"
                        putExtra(Intent.EXTRA_STREAM, uri)
                    } else {
                        setDataAndType(uri, "application/pdf")
                    }
                    clipData = ClipData.newRawUri(name, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                runOnUiThread {
                    try {
                        startActivity(if (share) Intent.createChooser(intent, "Compartilhar currículo") else intent)
                        reply.success(true)
                    } catch (_: ActivityNotFoundException) {
                        reply.error("pdf_handler_unavailable", null, null)
                    }
                }
            } catch (_: IOException) {
                runOnUiThread { reply.error("pdf_export_failed", null, null) }
            }
        }.start()
    }

    private companion object {
        const val SAVE_PDF = 4237
        const val PICK_PDF = 4238
        const val MAX_PDF_BYTES = 5 * 1024 * 1024
    }
}
