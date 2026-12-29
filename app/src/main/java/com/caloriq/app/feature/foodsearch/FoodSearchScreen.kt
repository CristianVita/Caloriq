package com.caloriq.app.feature.foodsearch

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material.icons.filled.QrCodeScanner
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.RemoteImage
import com.caloriq.app.core.designsystem.component.SectionHeader
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.ui.formatKcal
import com.caloriq.app.core.ui.message

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FoodSearchScreen(
    onBack: () -> Unit,
    onOpenFood: (foodId: Long) -> Unit,
    onOpenProduct: (barcode: String) -> Unit,
    onOpenGeneric: (genericId: String) -> Unit,
    onCreateManual: () -> Unit,
    onScanBarcode: () -> Unit,
    onPhotoMeal: () -> Unit,
    onDescribeMeal: () -> Unit,
    viewModel: FoodSearchViewModel = viewModel(factory = FoodSearchViewModel.factory()),
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.search_title)) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.entry_back))
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background),
            )
        },
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .imePadding(),
            contentPadding = PaddingValues(horizontal = Spacing.screenHorizontal, vertical = Spacing.sm),
            verticalArrangement = Arrangement.spacedBy(Spacing.xs),
        ) {
            item {
                OutlinedTextField(
                    value = state.query,
                    onValueChange = viewModel::onQueryChange,
                    label = { Text(stringResource(R.string.search_hint)) },
                    leadingIcon = { Icon(Icons.Default.Search, contentDescription = null) },
                    trailingIcon = {
                        if (state.query.isNotEmpty()) {
                            IconButton(onClick = { viewModel.onQueryChange("") }) {
                                Icon(Icons.Default.Clear, stringResource(R.string.search_clear))
                            }
                        }
                    },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                    modifier = Modifier.fillMaxWidth(),
                )
            }
            item {
                Button(onClick = onScanBarcode, modifier = Modifier.fillMaxWidth()) {
                    Icon(Icons.Default.QrCodeScanner, contentDescription = null)
                    Spacer(Modifier.width(Spacing.xs))
                    Text(stringResource(R.string.search_scan_barcode))
                }
            }
            item {
                OutlinedButton(onClick = onDescribeMeal, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.search_describe_meal))
                }
            }
            item {
                OutlinedButton(onClick = onPhotoMeal, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.search_photo_meal))
                }
            }
            item {
                OutlinedButton(onClick = onCreateManual, modifier = Modifier.fillMaxWidth()) {
                    Text(stringResource(R.string.search_create_manual))
                }
            }

            if (state.saved.isNotEmpty()) {
                item {
                    SectionHeader(
                        stringResource(if (state.query.isBlank()) R.string.search_recent else R.string.search_saved),
                    )
                }
                items(state.saved, key = { "saved-${it.foodId}" }) { result ->
                    ResultRow(result) { result.foodId?.let(onOpenFood) }
                }
            }

            if (state.basic.isNotEmpty()) {
                item { SectionHeader(stringResource(R.string.search_basic)) }
                items(state.basic, key = { "basic-${it.genericId}" }) { result ->
                    ResultRow(result) { result.genericId?.let(onOpenGeneric) }
                }
            }

            item { SectionHeader(stringResource(R.string.search_online)) }
            item { OnlineStatus(state, onRetry = viewModel::retry) }
            items(state.online, key = { "online-${it.barcode}" }) { result ->
                ResultRow(result) { result.barcode?.let(onOpenProduct) }
            }

            item {
                Text(
                    stringResource(R.string.search_attribution),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(vertical = Spacing.md),
                )
            }
        }
    }
}

@Composable
private fun OnlineStatus(state: FoodSearchUiState, onRetry: () -> Unit) {
    when {
        state.phase == SearchPhase.LOADING -> Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Spacing.sm),
            modifier = Modifier.padding(vertical = Spacing.sm),
        ) {
            CircularProgressIndicator(modifier = Modifier.padding(Spacing.xs), strokeWidth = Spacing.xxs)
            Text(stringResource(R.string.search_loading), style = MaterialTheme.typography.bodyMedium)
        }
        state.phase == SearchPhase.FAILED -> Column {
            Text(
                state.failure?.message().orEmpty(),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.error,
            )
            TextButton(onClick = onRetry) { Text(stringResource(R.string.search_retry)) }
        }
        state.tooShort -> StatusText(R.string.search_too_short)
        state.phase == SearchPhase.IDLE -> StatusText(R.string.search_idle)
        state.online.isEmpty() -> StatusText(R.string.search_no_online_results)
    }
}

@Composable
private fun StatusText(resId: Int) {
    Text(
        stringResource(resId),
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
}

@Composable
private fun ResultRow(result: FoodResult, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(vertical = Spacing.xs),
        horizontalArrangement = Arrangement.spacedBy(Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        RemoteImage(result.imageUrl)
        Column(Modifier.weight(1f)) {
            Text(result.name, style = MaterialTheme.typography.titleSmall, maxLines = 2, overflow = TextOverflow.Ellipsis)
            result.brand?.let {
                Text(
                    it,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Text(
                stringResource(
                    when (result.nutritionUnit) {
                        MeasureUnit.GRAM -> R.string.search_kcal_per_100g
                        MeasureUnit.MILLILITER -> R.string.search_kcal_per_100ml
                        null -> R.string.search_kcal_per_100_unknown
                    },
                    formatKcal(result.per100.energyKcal),
                ),
                style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.primary,
            )
        }
    }
}
