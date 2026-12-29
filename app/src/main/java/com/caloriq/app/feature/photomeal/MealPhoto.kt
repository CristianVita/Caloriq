package com.caloriq.app.feature.photomeal

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File

/**
 * The single meal photo, kept in the app's cache. It is re-encoded before being
 * shared, so it is smaller and carries no location or other camera metadata.
 */
internal object MealPhoto {
    private const val CLAUDE_PACKAGE = "com.anthropic.claude"
    private const val MAX_SIDE = 1600

    private fun dir(context: Context) = File(context.cacheDir, "photos").apply { mkdirs() }
    private fun captured(context: Context) = File(dir(context), "capture.jpg")
    fun file(context: Context) = File(dir(context), "meal.jpg")

    private fun uri(context: Context, file: File): Uri =
        FileProvider.getUriForFile(context, "${context.packageName}.files", file)

    /** Where the camera app writes the picture. */
    fun captureUri(context: Context): Uri = uri(context, captured(context))

    fun delete(context: Context) {
        captured(context).delete()
        file(context).delete()
    }

    /** Turns the camera capture, or a picked [source], into the upright, downscaled meal photo. */
    fun prepare(context: Context, source: Uri?): Boolean = runCatching {
        val from = source ?: captureUri(context)
        fun open() = checkNotNull(context.contentResolver.openInputStream(from))
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open().use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= MAX_SIDE) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val bitmap = checkNotNull(open().use { BitmapFactory.decodeStream(it, null, options) })
        val degrees = when (
            open().use { ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, 0) }
        ) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
        val scale = minOf(1f, MAX_SIDE.toFloat() / maxOf(bitmap.width, bitmap.height))
        val matrix = Matrix().apply {
            postScale(scale, scale)
            postRotate(degrees)
        }
        val upright = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        file(context).outputStream().use { upright.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        captured(context).delete()
        true
    }.getOrDefault(false)

    /**
     * Opens the Claude app with the photo and the question. The question is also
     * copied, in case the app keeps only the picture. Returns false when the
     * Claude app is not installed.
     */
    fun shareWithClaude(context: Context, prompt: String): Boolean {
        context.getSystemService(ClipboardManager::class.java)
            .setPrimaryClip(ClipData.newPlainText("prompt", prompt))
        val photo = uri(context, file(context))
        val intent = Intent(Intent.ACTION_SEND)
            .setType("image/jpeg")
            .setPackage(CLAUDE_PACKAGE)
            .putExtra(Intent.EXTRA_STREAM, photo)
            .putExtra(Intent.EXTRA_TEXT, prompt)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        intent.clipData = ClipData.newRawUri(null, photo)
        return runCatching { context.startActivity(intent) }.isSuccess
    }

    /** Opens the Claude app with a text question, also copied as a fallback. False when the app is missing. */
    fun askClaude(context: Context, prompt: String): Boolean {
        context.getSystemService(ClipboardManager::class.java)
            .setPrimaryClip(ClipData.newPlainText("prompt", prompt))
        val intent = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .setPackage(CLAUDE_PACKAGE)
            .putExtra(Intent.EXTRA_TEXT, prompt)
        return runCatching { context.startActivity(intent) }.isSuccess
    }

    fun clipboardText(context: Context): String =
        context.getSystemService(ClipboardManager::class.java)
            .primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
}
