package com.caloriq.app.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.navigation3.rememberViewModelStoreNavEntryDecorator
import androidx.navigation3.runtime.entryProvider
import androidx.navigation3.runtime.rememberSaveableStateHolderNavEntryDecorator
import androidx.navigation3.ui.NavDisplay
import com.caloriq.app.feature.diary.DiaryScreen
import com.caloriq.app.feature.foodentry.FoodEntryScreen
import com.caloriq.app.feature.foodsearch.FoodSearchScreen
import com.caloriq.app.feature.progress.ProgressScreen
import com.caloriq.app.feature.settings.SettingsScreen
import com.caloriq.app.feature.today.TodayScreen

/** Maps every route to its screen. New features register their entries here. */
@Composable
fun CaloriqNavDisplay(
    navigator: CaloriqNavigator,
    modifier: Modifier = Modifier,
) {
    NavDisplay(
        backStack = navigator.backStack,
        onBack = { navigator.goBack() },
        modifier = modifier,
        entryDecorators = listOf(
            rememberSaveableStateHolderNavEntryDecorator(),
            rememberViewModelStoreNavEntryDecorator(),
        ),
        entryProvider = entryProvider {
            entry<TodayRoute> { TodayScreen() }
            entry<DiaryRoute> {
                DiaryScreen(
                    onAddFood = { mealId -> navigator.navigate(FoodSearchRoute(mealId)) },
                    onEditEntry = { id -> navigator.navigate(FoodEntryRoute(entryId = id)) },
                )
            }
            entry<FoodSearchRoute> { route ->
                FoodSearchScreen(
                    onBack = { if (navigator.backStack.lastOrNull() == route) navigator.goBack() },
                    onOpenFood = { foodId -> navigator.navigate(FoodEntryRoute(mealId = route.mealId, foodId = foodId)) },
                    onOpenProduct = { barcode -> navigator.navigate(FoodEntryRoute(mealId = route.mealId, barcode = barcode)) },
                    onCreateManual = { navigator.navigate(FoodEntryRoute(mealId = route.mealId)) },
                )
            }
            entry<FoodEntryRoute> { route ->
                // Act only if this screen is still on top (guards against a double close).
                FoodEntryScreen(
                    route = route,
                    onBack = { if (navigator.backStack.lastOrNull() == route) navigator.goBack() },
                    // After saving or deleting, return to the diary instead of the search screen.
                    onFinished = {
                        if (navigator.backStack.lastOrNull() == route) {
                            navigator.navigateToTopLevel(navigator.currentTopLevelDestination)
                        }
                    },
                )
            }
            entry<ProgressRoute> { ProgressScreen() }
            entry<SettingsRoute> { SettingsScreen() }
        },
    )
}
