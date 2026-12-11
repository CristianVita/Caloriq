package com.caloriq.app.core.designsystem.component

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Restaurant
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runInterruptible
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/**
 * A small product photo. Downloaded once (https only), then served from a
 * memory cache and a disk cache, so photos already seen also show offline.
 * Shows a neutral placeholder while loading, offline or when there is no photo.
 */
@Composable
fun RemoteImage(url: String?, modifier: Modifier = Modifier, size: Dp = 56.dp) {
    val context = LocalContext.current.applicationContext
    val bitmap by produceState<ImageBitmap?>(initialValue = ImageCache.memory(url), url) {
        value = if (url == null) null else ImageCache.load(context, url)
    }
    Box(
        modifier = modifier
            .size(size)
            .clip(MaterialTheme.shapes.small)
            .background(MaterialTheme.colorScheme.surfaceVariant),
        contentAlignment = Alignment.Center,
    ) {
        val image = bitmap
        if (image != null) {
            Image(image, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.size(size))
        } else {
            Icon(Icons.Outlined.Restaurant, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

private object ImageCache {
    private const val MAX_BYTES = 1_000_000
    private val memory = object : LruCache<String, Bitmap>(8 * 1024 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.byteCount
    }

    fun memory(url: String?): ImageBitmap? = url?.let { memory.get(it) }?.asImageBitmap()

    suspend fun load(context: Context, url: String): ImageBitmap? {
        memory.get(url)?.let { return it.asImageBitmap() }
        if (!url.startsWith("https://")) return null
        val bitmap = runCatching {
            runInterruptible(Dispatchers.IO) {
                val file = File(File(context.cacheDir, "product_images").apply { mkdirs() }, fileName(url))
                if (!file.exists()) download(url, file)
                BitmapFactory.decodeFile(file.path)
            }
        }.onFailure { android.util.Log.w("RemoteImage", "Failed $url", it) }.getOrNull() ?: return null
        memory.put(url, bitmap)
        return bitmap.asImageBitmap()
    }

    private fun download(url: String, target: File) {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 10_000
            connection.readTimeout = 10_000
            connection.setRequestProperty("User-Agent", "Caloriq/0.1 (Android food diary)")
            if (connection.responseCode != HttpURLConnection.HTTP_OK || connection.contentLength > MAX_BYTES) error("Unusable image")
            val bytes = connection.inputStream.use { it.readBytes() }
            check(bytes.size <= MAX_BYTES) { "Image too large" }
            val temp = File(target.path + ".tmp")
            temp.writeBytes(bytes)
            temp.renameTo(target)
        } finally {
            connection.disconnect()
        }
    }

    private fun fileName(url: String) =
        MessageDigest.getInstance("SHA-256").digest(url.toByteArray()).joinToString("") { "%02x".format(it) }
}
