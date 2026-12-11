package com.caloriq.app.feature.diary

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.EventNote
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import com.caloriq.app.R
import com.caloriq.app.core.designsystem.component.CaloriqScreen
import com.caloriq.app.core.designsystem.component.EmptyState

@Composable
fun DiaryScreen(modifier: Modifier = Modifier) {
    CaloriqScreen(title = stringResource(R.string.diary_title), modifier = modifier) {
        item {
            EmptyState(
                icon = Icons.AutoMirrored.Outlined.EventNote,
                title = stringResource(R.string.diary_empty_title),
                body = stringResource(R.string.diary_empty_body),
                badge = stringResource(R.string.coming_soon),
            )
        }
    }
}
