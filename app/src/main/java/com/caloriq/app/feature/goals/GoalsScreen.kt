package com.caloriq.app.feature.goals

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.SectionHeader
import com.caloriq.app.core.designsystem.theme.Spacing
import com.caloriq.app.core.model.ActivityLevel
import com.caloriq.app.core.model.Sex
import com.caloriq.app.core.model.WeightGoal

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GoalsScreen(
    onBack: () -> Unit,
    onFinished: () -> Unit,
    viewModel: GoalsViewModel = viewModel(factory = GoalsViewModel.Factory),
) {
    val state by viewModel.uiState.collectAsStateWithLifecycle()
    LaunchedEffect(state.isFinished) { if (state.isFinished) onFinished() }

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        contentWindowInsets = WindowInsets(0, 0, 0, 0),
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.goals_title)) },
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
            SectionHeader(stringResource(R.string.goals_section_targets))
            Number(R.string.goals_energy, state.energy) { text -> viewModel.change { it.copy(energy = text) } }
            Number(R.string.goals_protein, state.protein) { text -> viewModel.change { it.copy(protein = text) } }
            Number(R.string.goals_carbs, state.carbs) { text -> viewModel.change { it.copy(carbs = text) } }
            Number(R.string.goals_fat, state.fat) { text -> viewModel.change { it.copy(fat = text) } }
            if (state.invalidGoals) Error(R.string.goals_invalid)
            Button(onClick = viewModel::save, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(R.string.entry_save))
            }
            if (state.hasSavedGoals) {
                TextButton(onClick = viewModel::remove) { Text(stringResource(R.string.goals_remove)) }
            }

            SectionHeader(stringResource(R.string.goals_section_calculate))
            Text(stringResource(R.string.goals_calculate_hint), style = MaterialTheme.typography.bodySmall)
            Chips(
                listOf(Sex.MALE to R.string.goals_male, Sex.FEMALE to R.string.goals_female),
                state.sex,
            ) { value -> viewModel.change { it.copy(sex = value) } }
            Number(R.string.goals_age, state.age) { text -> viewModel.change { it.copy(age = text) } }
            Number(R.string.goals_height, state.height, decimal = true) { text -> viewModel.change { it.copy(height = text) } }
            Number(R.string.goals_weight, state.weight, decimal = true) { text -> viewModel.change { it.copy(weight = text) } }
            Text(stringResource(R.string.goals_activity), style = MaterialTheme.typography.titleSmall)
            Chips(
                listOf(
                    ActivityLevel.SEDENTARY to R.string.goals_activity_sedentary,
                    ActivityLevel.LIGHT to R.string.goals_activity_light,
                    ActivityLevel.MODERATE to R.string.goals_activity_moderate,
                    ActivityLevel.ACTIVE to R.string.goals_activity_active,
                ),
                state.activity,
            ) { value -> viewModel.change { it.copy(activity = value) } }
            Text(stringResource(R.string.goals_weight_goal), style = MaterialTheme.typography.titleSmall)
            Chips(
                listOf(
                    WeightGoal.LOSE to R.string.goals_lose,
                    WeightGoal.MAINTAIN to R.string.goals_maintain,
                    WeightGoal.GAIN to R.string.goals_gain,
                ),
                state.goal,
            ) { value -> viewModel.change { it.copy(goal = value) } }
            if (state.invalidProfile) Error(R.string.goals_invalid_profile)
            OutlinedButton(onClick = viewModel::calculate, modifier = Modifier.fillMaxWidth()) {
                Text(stringResource(R.string.goals_calculate))
            }
        }
    }
}

@Composable
private fun Number(label: Int, value: String, decimal: Boolean = false, onChange: (String) -> Unit) {
    OutlinedTextField(
        value = value,
        onValueChange = { text -> if (text.all { it.isDigit() || (decimal && (it == '.' || it == ',')) }) onChange(text) },
        label = { Text(stringResource(label)) },
        singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = if (decimal) KeyboardType.Decimal else KeyboardType.Number),
        modifier = Modifier.fillMaxWidth(),
    )
}

@Composable
private fun <T> Chips(options: List<Pair<T, Int>>, selected: T, onSelect: (T) -> Unit) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(Spacing.xs)) {
        options.forEach { (value, label) ->
            FilterChip(selected = value == selected, onClick = { onSelect(value) }, label = { Text(stringResource(label)) })
        }
    }
}

@Composable
private fun Error(message: Int) {
    Text(stringResource(message), color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium)
}
