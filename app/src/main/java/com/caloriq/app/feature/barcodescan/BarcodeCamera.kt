package com.caloriq.app.feature.barcodescan

import android.util.Size
import androidx.annotation.OptIn
import androidx.camera.core.CameraSelector
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageProxy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.view.CameraController
import androidx.camera.view.LifecycleCameraController
import androidx.camera.view.PreviewView
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.mlkit.vision.barcode.BarcodeScanner
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import java.util.concurrent.Executors

/**
 * Back camera preview that reads product barcodes on the device. Frames are
 * only analysed in memory. Requires the camera permission.
 */
@Composable
fun BarcodeCamera(
    torchOn: Boolean,
    onTorchAvailable: (Boolean) -> Unit,
    onBarcode: (value: String, isUpcE: Boolean) -> Unit,
    onUnavailable: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val currentOnBarcode by rememberUpdatedState(onBarcode)
    val controller = remember { LifecycleCameraController(context) }

    DisposableEffect(controller, lifecycleOwner) {
        val analysisExecutor = Executors.newSingleThreadExecutor()
        val scanner = BarcodeScanning.getClient(
            BarcodeScannerOptions.Builder()
                .setBarcodeFormats(
                    Barcode.FORMAT_EAN_13,
                    Barcode.FORMAT_EAN_8,
                    Barcode.FORMAT_UPC_A,
                    Barcode.FORMAT_UPC_E,
                )
                .build(),
        )
        var disposed = false
        controller.setEnabledUseCases(CameraController.IMAGE_ANALYSIS)
        // The default analysis size is too small for thin bars held at a distance.
        controller.imageAnalysisResolutionSelector = ResolutionSelector.Builder()
            .setResolutionStrategy(
                ResolutionStrategy(Size(1280, 720), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER),
            )
            .build()
        controller.setImageAnalysisAnalyzer(analysisExecutor) { frame ->
            scanner.scan(frame) { value, isUpcE -> currentOnBarcode(value, isUpcE) }
        }
        controller.initializationFuture.addListener({
            if (disposed) return@addListener
            try {
                controller.initializationFuture.get()
                controller.cameraSelector = if (controller.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) {
                    CameraSelector.DEFAULT_BACK_CAMERA
                } else {
                    CameraSelector.DEFAULT_FRONT_CAMERA.also { check(controller.hasCamera(it)) }
                }
                controller.bindToLifecycle(lifecycleOwner)
                onTorchAvailable(controller.cameraInfo?.hasFlashUnit() == true)
            } catch (e: Exception) {
                // No camera, or it cannot be opened.
                onUnavailable()
            }
        }, ContextCompat.getMainExecutor(context))

        onDispose {
            disposed = true
            controller.clearImageAnalysisAnalyzer()
            controller.unbind()
            analysisExecutor.shutdown()
            scanner.close()
        }
    }

    LaunchedEffect(controller, torchOn) { controller.enableTorch(torchOn) }

    AndroidView(
        factory = { PreviewView(it).apply { this.controller = controller } },
        modifier = modifier,
    )
}

/** Results arrive on the main thread; the frame is released once ML Kit is done with it. */
@OptIn(ExperimentalGetImage::class)
private fun BarcodeScanner.scan(frame: ImageProxy, onBarcode: (String, Boolean) -> Unit) {
    val image = frame.image
    if (image == null) {
        frame.close()
        return
    }
    process(InputImage.fromMediaImage(image, frame.imageInfo.rotationDegrees))
        .addOnSuccessListener { codes ->
            val code = codes.firstOrNull { it.rawValue != null } ?: return@addOnSuccessListener
            onBarcode(code.rawValue!!, code.format == Barcode.FORMAT_UPC_E)
        }
        // A frame that cannot be read is skipped; the next one is tried.
        .addOnCompleteListener { frame.close() }
}
