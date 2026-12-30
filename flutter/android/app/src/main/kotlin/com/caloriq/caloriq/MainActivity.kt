package com.caloriq.caloriq

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

private const val CLAUDE_PACKAGE = "com.anthropic.claude"
private const val SAVE_FILE_REQUEST = 1001
private const val PICK_FOLDER_REQUEST = 1002

class MainActivity : FlutterActivity() {
    private val photo get() = File(cacheDir, "photos/meal.jpg")
    private var fileToSave: Pair<ByteArray, MethodChannel.Result>? = null
    private var folderPick: MethodChannel.Result? = null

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
                "pickFolder" -> pickFolder(result)
                "writeToFolder" -> writeToFolder(
                    Uri.parse(call.argument("uri")!!),
                    call.argument("name")!!,
                    call.argument("bytes")!!,
                    call.argument("prefix")!!,
                    call.argument("keep")!!,
                    result,
                )
                "updateWidget" -> {
                    CaloriqWidget.save(this, call.arguments as Map<*, *>)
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
        if (requestCode == PICK_FOLDER_REQUEST) {
            folderPicked(if (resultCode == Activity.RESULT_OK) data?.data else null)
            return
        }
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

    private fun pickFolder(result: MethodChannel.Result) {
        if (folderPick != null) {
            result.success(null)
            return
        }
        folderPick = result
        runCatching { startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), PICK_FOLDER_REQUEST) }.onFailure {
            folderPick = null
            result.error("pick_failed", it.message, null)
        }
    }

    /** Keeps the access to the folder across restarts; answers null when the user cancelled. */
    private fun folderPicked(tree: Uri?) {
        val result = folderPick ?: return
        folderPick = null
        if (tree == null) {
            result.success(null)
            return
        }
        runCatching {
            contentResolver.takePersistableUriPermission(
                tree,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
            )
            val name = DocumentsContract.getTreeDocumentId(tree).substringAfter(':').ifEmpty { "Phone storage" }
            mapOf("uri" to tree.toString(), "name" to name)
        }.onSuccess { result.success(it) }
            .onFailure { result.error("pick_failed", it.message, null) }
    }

    /** Writes the file into the folder and deletes the oldest files with the same prefix beyond [keep]. */
    private fun writeToFolder(
        tree: Uri,
        name: String,
        bytes: ByteArray,
        prefix: String,
        keep: Int,
        result: MethodChannel.Result,
    ) = thread {
        runCatching {
            val folder = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
            val file = filesIn(tree)[name]
                ?: DocumentsContract.createDocument(contentResolver, folder, "application/octet-stream", name)!!
            contentResolver.openOutputStream(file, "wt")!!.use { it.write(bytes) }
            // The names carry the date, so the newest sort last.
            filesIn(tree).filterKeys { it.startsWith(prefix) }.toSortedMap().values.toList().dropLast(keep)
                .forEach { DocumentsContract.deleteDocument(contentResolver, it) }
        }.onSuccess { runOnUiThread { result.success(null) } }
            .onFailure { runOnUiThread { result.error("write_failed", it.message, null) } }
    }

    private fun filesIn(tree: Uri): Map<String, Uri> {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
        val columns = arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME)
        return contentResolver.query(children, columns, null, null, null)!!.use { cursor ->
            buildMap {
                while (cursor.moveToNext()) {
                    put(cursor.getString(1), DocumentsContract.buildDocumentUriUsingTree(tree, cursor.getString(0)))
                }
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
