package com.caloriq.app.feature.progress

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.MonitorWeight
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.EmptyState

@Composable
fun ProgressScreen(modifier: Modifier = Modifier) {
    CaloriqScreen(title = stringResource(R.string.progress_title), modifier = modifier) {
        item {
            EmptyState(
                icon = Icons.Outlined.MonitorWeight,
                title = stringResource(R.string.progress_empty_title),
                body = stringResource(R.string.progress_empty_body),
                badge = stringResource(R.string.coming_soon),
            )
        }
    }
}
