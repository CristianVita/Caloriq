package com.caloriq.caloriq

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

class MainActivity : FlutterActivity() {
    private val photo get() = File(cacheDir, "photos/meal.jpg")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "caloriq/platform").setMethodCallHandler { call, result ->
            when (call.method) {
                "sendToClaude" -> result.success(sendToClaude(call.argument("text")!!, call.argument("photo")))
                "deletePhoto" -> {
                    photo.delete()
                    result.success(null)
                }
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
