package com.caloriq.caloriq

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

private const val CLAUDE_PACKAGE = "com.anthropic.claude"
private const val SAVE_FILE_REQUEST = 1001

class MainActivity : FlutterActivity() {
    private val photo get() = File(cacheDir, "photos/meal.jpg")
    private var fileToSave: Pair<ByteArray, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "caloriq/platform").setMethodCallHandler { call, result ->
            when (call.method) {
                "sendToClaude" -> result.success(sendToClaude(call.argument("text")!!, call.argument("photo")))
                "deletePhoto" -> {
                    photo.delete()
                    result.success(null)
                }
                "saveFile" -> saveFile(call.argument("name")!!, call.argument("bytes")!!, result)
                "openSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Asks where to save the file; answers false when the user cancels. */
    private fun saveFile(name: String, bytes: ByteArray, result: MethodChannel.Result) {
        if (fileToSave != null) {
            result.success(false)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/octet-stream")
            .putExtra(Intent.EXTRA_TITLE, name)
        fileToSave = bytes to result
        runCatching { startActivityForResult(intent, SAVE_FILE_REQUEST) }.onFailure {
            fileToSave = null
            result.error("save_failed", it.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE_FILE_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (bytes, result) = fileToSave ?: return
        fileToSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(false)
            return
        }
        runCatching { contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) } }
            .onSuccess { result.success(true) }
            .onFailure { result.error("save_failed", it.message, null) }
    }

    /** Opens the Claude app with the question and possibly a photo. False when the app is not installed. */
    private fun sendToClaude(text: String, jpeg: ByteArray?): Boolean {
        val intent = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .setPackage(CLAUDE_PACKAGE)
            .putExtra(Intent.EXTRA_TEXT, text)
        return runCatching {
            if (jpeg != null) {
                photo.parentFile?.mkdirs()
                photo.writeBytes(jpeg)
                val uri = FileProvider.getUriForFile(this, "$packageName.files", photo)
                intent.setType("image/jpeg")
                    .putExtra(Intent.EXTRA_STREAM, uri)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                intent.clipData = ClipData.newRawUri(null, uri)
            }
            startActivity(intent)
        }.isSuccess
    }
}
