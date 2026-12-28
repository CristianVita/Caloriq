package com.caloriq.app.feature.barcodescan

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.FlashOff
import androidx.compose.material.icons.filled.FlashOn
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.ui.LookupFailure
import com.caloriq.app.core.ui.message

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BarcodeScanScreen(
    onBack: () -> Unit,
    onFoodFound: (foodId: Long?, barcode: String?) -> Unit,
    onCreateManual: (barcode: String) -> Unit,
    viewModel: BarcodeScanViewModel = viewModel(factory = BarcodeScanViewModel.factory()),
) {
    val state by viewModel.state.collectAsStateWithLifecycle()
    val context = LocalContext.current
    var granted by remember { mutableStateOf(context.hasCameraPermission()) }
    var asked by rememberSaveable { mutableStateOf(false) }
    var torchAvailable by remember { mutableStateOf(false) }
    var torchOn by rememberSaveable { mutableStateOf(false) }
    var cameraFailed by remember { mutableStateOf(false) }
    val permissionRequest = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        granted = it
    }

    LaunchedEffect(Unit) {
        if (!granted && !asked) {
            asked = true
            permissionRequest.launch(Manifest.permission.CAMERA)
        }
    }
    // The user may grant or revoke the permission in the system settings.
    LifecycleResumeEffect(Unit) {
        granted = context.hasCameraPermission()
        onPauseOrDispose {}
    }
    LaunchedEffect(state) { (state as? ScanState.Found)?.let { onFoodFound(it.foodId, it.barcode) } }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.scan_title)) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.entry_back))
                    }
                },
                actions = {
                    if (granted && torchAvailable) {
                        IconButton(onClick = { torchOn = !torchOn }) {
                            Icon(
                                if (torchOn) Icons.Default.FlashOn else Icons.Default.FlashOff,
                                stringResource(if (torchOn) R.string.scan_torch_off else R.string.scan_torch_on),
                            )
                        }
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { innerPadding ->
        val content = Modifier
            .fillMaxSize()
            .padding(innerPadding)
        when {
            !granted -> Message(stringResource(R.string.scan_permission), content) {
                Button(onClick = { permissionRequest.launch(Manifest.permission.CAMERA) }) {
                    Text(stringResource(R.string.scan_permission_allow))
                }
                // After two refusals Android no longer shows the request dialog.
                TextButton(onClick = { context.openAppSettings() }) {
                    Text(stringResource(R.string.scan_permission_settings))
                }
            }
            cameraFailed -> Message(stringResource(R.string.scan_camera_unavailable), content) {}
            else -> Box(content) {
                BarcodeCamera(
                    torchOn = torchOn,
                    onTorchAvailable = { torchAvailable = it },
                    onBarcode = viewModel::onDetected,
                    onUnavailable = { cameraFailed = true },
                    modifier = Modifier.fillMaxSize(),
                )
                // Aiming aid only: the whole picture is analysed.
                Box(
                    Modifier
                        .align(Alignment.Center)
                        .fillMaxWidth(0.75f)
                        .aspectRatio(1.8f)
                        .border(Spacing.xxs, MaterialTheme.colorScheme.primary, MaterialTheme.shapes.medium),
                )
                ScanPanel(
                    state = state,
                    onRetry = viewModel::retry,
                    onScanAgain = viewModel::scanAgain,
                    onCreateManual = onCreateManual,
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(Spacing.md),
                )
            }
        }
    }
}

/** Status of the current lookup, over the camera picture. */
@Composable
private fun ScanPanel(
    state: ScanState,
    onRetry: () -> Unit,
    onScanAgain: () -> Unit,
    onCreateManual: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    Surface(modifier.fillMaxWidth(), shape = MaterialTheme.shapes.medium, tonalElevation = Spacing.xxs) {
        Column(
            Modifier
                .verticalScroll(rememberScrollState())
                .padding(Spacing.md),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(Spacing.xs),
        ) {
            when (state) {
                ScanState.Scanning -> PanelText(stringResource(R.string.scan_hint))
                is ScanState.LookingUp -> {
                    CircularProgressIndicator()
                    PanelText(stringResource(R.string.scan_looking_up, state.barcode))
                }
                is ScanState.Found -> CircularProgressIndicator()
                is ScanState.Unresolved -> {
                    val notFound = state.failure == LookupFailure.NOT_FOUND
                    PanelText(
                        if (notFound) {
                            stringResource(R.string.scan_not_found, state.barcode)
                        } else {
                            "${state.barcode}: ${state.failure.message()}"
                        },
                    )
                    if (!notFound) {
                        Button(onClick = onRetry, modifier = Modifier.fillMaxWidth()) {
                            Text(stringResource(R.string.search_retry))
                        }
                    }
                    OutlinedButton(onClick = { onCreateManual(state.barcode) }, modifier = Modifier.fillMaxWidth()) {
                        Text(stringResource(R.string.scan_create))
                    }
                    TextButton(onClick = onScanAgain) { Text(stringResource(R.string.scan_again)) }
                }
            }
        }
    }
}

@Composable
private fun PanelText(text: String) {
    Text(text, style = MaterialTheme.typography.bodyMedium, textAlign = TextAlign.Center)
}

/** Full-screen explanation when there is no camera picture. */
@Composable
private fun Message(text: String, modifier: Modifier, actions: @Composable () -> Unit) {
    Column(
        modifier
            .verticalScroll(rememberScrollState())
            .padding(Spacing.screenHorizontal),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Spacing.md, Alignment.CenterVertically),
    ) {
        Text(text, style = MaterialTheme.typography.bodyLarge, textAlign = TextAlign.Center)
        actions()
    }
}

private fun Context.hasCameraPermission() =
    ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

private fun Context.openAppSettings() {
    startActivity(
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
    )
}
