package com.caloriq.app.navigation

import androidx.annotation.StringRes
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Insights
import androidx.compose.material.icons.filled.Restaurant
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.outlined.CalendarMonth
import androidx.compose.material.icons.outlined.Insights
import androidx.compose.material.icons.outlined.Restaurant
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.navigation3.runtime.NavKey
import com.caloriq.app.R

/** The tabs of the main navigation bar / rail, in display order. */
enum class TopLevelDestination(
    val route: NavKey,
    @param:StringRes val label: Int,
    val selectedIcon: ImageVector,
    val unselectedIcon: ImageVector,
) {
    TODAY(TodayRoute, R.string.nav_today, Icons.Filled.Restaurant, Icons.Outlined.Restaurant),
    DIARY(DiaryRoute, R.string.nav_diary, Icons.Filled.CalendarMonth, Icons.Outlined.CalendarMonth),
    PROGRESS(ProgressRoute, R.string.nav_progress, Icons.Filled.Insights, Icons.Outlined.Insights),
    SETTINGS(SettingsRoute, R.string.nav_settings, Icons.Filled.Settings, Icons.Outlined.Settings),
    ;

    companion object {
        val START = TODAY
    }
}
