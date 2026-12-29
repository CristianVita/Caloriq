package com.caloriq.app.feature.photomeal

import android.Manifest
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.ui.formatKcal
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * A photo of a meal, or with [fromText] its written description, analysed in the user's
 * own Claude app; the answer is pasted back and reviewed here.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PhotoMealScreen(
    mealId: Long,
    fromText: Boolean,
    onBack: () -> Unit,
    onFinished: () -> Unit,
    viewModel: PhotoMealViewModel = viewModel(factory = PhotoMealViewModel.factory(mealId)),
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    // Survives the trip to the camera and to the Claude app.
    var photoVersion by rememberSaveable { mutableIntStateOf(0) }
    var message by rememberSaveable { mutableStateOf<Int?>(null) }
    var description by rememberSaveable { mutableStateOf("") }

    fun use(source: android.net.Uri?) {
        scope.launch {
            val ready = withContext(Dispatchers.IO) { MealPhoto.prepare(context, source) }
            if (ready) photoVersion++
            message = if (ready) null else R.string.photo_failed
        }
    }
    val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { taken ->
        if (taken) use(null)
    }
    val takePhoto = { camera.launch(MealPhoto.captureUri(context)) }
    // The manifest declares CAMERA (barcode scanner), so the camera app needs it granted too.
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) takePhoto() else message = R.string.photo_camera_denied
    }
    val gallery = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        uri?.let(::use)
    }
    val photo by produceState<ImageBitmap?>(null, photoVersion) {
        value = if (photoVersion == 0) {
            null
        } else {
            withContext(Dispatchers.IO) {
                BitmapFactory.decodeFile(MealPhoto.file(context).path)?.asImageBitmap()
            }
        }
    }

    LaunchedEffect(state.isFinished) {
        if (state.isFinished) {
            MealPhoto.delete(context)
            onFinished()
        }
    }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        topBar = {
            TopAppBar(
                title = { Text(stringResource(if (fromText) R.string.describe_title else R.string.photo_title)) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.entry_back))
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .imePadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = Spacing.screenHorizontal, vertical = Spacing.md),
            verticalArrangement = Arrangement.spacedBy(Spacing.sm),
        ) {
            if (fromText) {
                Text(stringResource(R.string.describe_intro), style = MaterialTheme.typography.bodyMedium)
                OutlinedTextField(
                    value = description,
                    onValueChange = { description = it },
                    label = { Text(stringResource(R.string.describe_label)) },
                    placeholder = { Text(stringResource(R.string.describe_example)) },
                    minLines = 3,
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
                    modifier = Modifier.fillMaxWidth(),
                )
                val prompt = stringResource(R.string.describe_prompt, description.trim())
                Button(
                    onClick = {
                        message = if (MealPhoto.askClaude(context, prompt)) null else R.string.photo_no_claude
                    },
                    enabled = description.isNotBlank(),
                    modifier = Modifier.fillMaxWidth(),
                ) { Text(stringResource(R.string.photo_send)) }
            } else {
                Text(stringResource(R.string.photo_intro), style = MaterialTheme.typography.bodyMedium)
                photo?.let {
                    Image(it, contentDescription = null, contentScale = ContentScale.Fit, modifier = Modifier.fillMaxWidth().height(220.dp))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                    OutlinedButton(onClick = {
                        val granted = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                            PackageManager.PERMISSION_GRANTED
                        if (granted) takePhoto() else permission.launch(Manifest.permission.CAMERA)
                    }) { Text(stringResource(R.string.photo_take)) }
                    OutlinedButton(onClick = {
                        gallery.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                    }) { Text(stringResource(R.string.photo_pick)) }
                }
                val prompt = stringResource(R.string.photo_prompt)
                Button(
                    onClick = {
                        message = if (MealPhoto.shareWithClaude(context, prompt)) null else R.string.photo_no_claude
                    },
                    enabled = photo != null,
                    modifier = Modifier.fillMaxWidth(),
                ) { Text(stringResource(R.string.photo_send)) }
            }
            OutlinedButton(
                onClick = { viewModel.readAnswer(MealPhoto.clipboardText(context)) },
                modifier = Modifier.fillMaxWidth(),
            ) { Text(stringResource(R.string.photo_paste)) }

            val error = if (state.unreadableAnswer) R.string.photo_unreadable else message
            error?.let {
                Text(stringResource(it), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium)
            }

            state.foods.forEachIndexed { index, food ->
                ProposedCard(food, onChange = { viewModel.change(index, it) }, onRemove = { viewModel.remove(index) })
            }
            if (state.foods.isNotEmpty()) {
                val total = state.foods.sumOf { (it.per100.energyKcal ?: 0.0) * (it.validGrams ?: 0.0) / 100 }
                Text(
                    stringResource(R.string.photo_total, formatKcal(total)),
                    style = MaterialTheme.typography.titleMedium,
                )
                Button(
                    onClick = viewModel::save,
                    enabled = !state.isSaving && state.foods.all { it.isValid },
                    modifier = Modifier.fillMaxWidth(),
                ) { Text(stringResource(R.string.entry_save)) }
            }
        }
    }
}

@Composable
private fun ProposedCard(food: ProposedFood, onChange: (ProposedFood) -> Unit, onRemove: () -> Unit) {
    Card(Modifier.fillMaxWidth()) {
        Column(Modifier.padding(Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(
                    value = food.name,
                    onValueChange = { onChange(food.copy(name = it)) },
                    label = { Text(stringResource(R.string.entry_food_name)) },
                    modifier = Modifier.weight(1f),
                )
                IconButton(onClick = onRemove) {
                    Icon(Icons.Default.Clear, stringResource(R.string.photo_remove))
                }
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedTextField(
                    value = food.grams,
                    onValueChange = { onChange(food.copy(grams = it)) },
                    suffix = { Text("g") },
                    singleLine = true,
                    isError = food.validGrams == null,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    modifier = Modifier.width(140.dp),
                )
                Text(
                    stringResource(R.string.search_kcal_per_100g, formatKcal(food.per100.energyKcal)),
                    style = MaterialTheme.typography.bodySmall,
                    modifier = Modifier.padding(start = Spacing.sm),
                )
            }
        }
    }
}
