package com.caloriq.app.ui

import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.NavigationRailItemDefaults
import androidx.compose.material3.adaptive.navigationsuite.NavigationSuiteDefaults
import androidx.compose.material3.adaptive.navigationsuite.NavigationSuiteScaffold
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.findRootCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.res.stringResource
import com.caloriq.app.navigation.CaloriqNavDisplay
import com.caloriq.app.navigation.TopLevelDestination
import com.caloriq.app.navigation.rememberCaloriqNavigator
import kotlin.math.roundToInt

/**
 * App shell. NavigationSuiteScaffold shows a bottom navigation bar on phones
 * and switches to a navigation rail on tablets / unfolded foldables.
 */
@Composable
fun CaloriqApp() {
    val navigator = rememberCaloriqNavigator()
    val indicator = MaterialTheme.colorScheme.primaryContainer
    val onIndicator = MaterialTheme.colorScheme.onPrimaryContainer
    val itemColors = NavigationSuiteDefaults.itemColors(
        navigationBarItemColors = NavigationBarItemDefaults.colors(
            indicatorColor = indicator,
            selectedIconColor = onIndicator,
            selectedTextColor = MaterialTheme.colorScheme.primary,
        ),
        navigationRailItemColors = NavigationRailItemDefaults.colors(
            indicatorColor = indicator,
            selectedIconColor = onIndicator,
            selectedTextColor = MaterialTheme.colorScheme.primary,
        ),
    )

    NavigationSuiteScaffold(
        containerColor = MaterialTheme.colorScheme.background,
        navigationSuiteItems = {
            TopLevelDestination.entries.forEach { destination ->
                val selected = destination == navigator.currentTopLevelDestination
                item(
                    selected = selected,
                    onClick = { navigator.navigateToTopLevel(destination) },
                    icon = {
                        Icon(
                            imageVector = if (selected) destination.selectedIcon else destination.unselectedIcon,
                            contentDescription = null,
                        )
                    },
                    label = { Text(stringResource(destination.label)) },
                    colors = itemColors,
                )
            }
        },
    ) {
        // The bar below the content is already space the keyboard cannot take away
        // twice: mark it as consumed so that screens using imePadding() only add the
        // part of the keyboard that rises above the bar. Zero with a navigation rail.
        var spaceBelow by remember { mutableIntStateOf(0) }
        CaloriqNavDisplay(
            navigator = navigator,
            modifier = Modifier
                .onGloballyPositioned {
                    val bottom = it.positionInRoot().y.roundToInt() + it.size.height
                    spaceBelow = (it.findRootCoordinates().size.height - bottom).coerceAtLeast(0)
                }
                .consumeWindowInsets(WindowInsets(bottom = spaceBelow)),
        )
    }
}
