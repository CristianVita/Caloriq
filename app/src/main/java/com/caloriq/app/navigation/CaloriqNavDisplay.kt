package com.caloriq.app.navigation

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.navigation3.rememberViewModelStoreNavEntryDecorator
import androidx.navigation3.runtime.entryProvider
import androidx.navigation3.runtime.rememberSaveableStateHolderNavEntryDecorator
import androidx.navigation3.ui.NavDisplay
import com.caloriq.app.feature.barcodescan.BarcodeScanScreen
import com.caloriq.app.feature.diary.DiaryScreen
import com.caloriq.app.feature.foodentry.FoodEntryScreen
import com.caloriq.app.feature.foodsearch.FoodSearchScreen
import com.caloriq.app.feature.goals.GoalsScreen
import com.caloriq.app.feature.photomeal.PhotoMealScreen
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
            entry<TodayRoute> { TodayScreen(onEditGoals = { navigator.navigate(GoalsRoute) }) }
            entry<GoalsRoute> { route ->
                val close = { if (navigator.backStack.lastOrNull() == route) navigator.goBack() }
                GoalsScreen(onBack = close, onFinished = close)
            }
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
                    onOpenGeneric = { id -> navigator.navigate(FoodEntryRoute(mealId = route.mealId, genericId = id)) },
                    onCreateManual = { navigator.navigate(FoodEntryRoute(mealId = route.mealId)) },
                    onScanBarcode = { navigator.navigate(BarcodeScanRoute(route.mealId)) },
                    onPhotoMeal = { navigator.navigate(PhotoMealRoute(route.mealId)) },
                    onDescribeMeal = { navigator.navigate(PhotoMealRoute(route.mealId, fromText = true)) },
                )
            }
            entry<BarcodeScanRoute> { route ->
                // The scanner is replaced by the entry form, so Back returns to the search.
                val open = { next: FoodEntryRoute ->
                    if (navigator.backStack.lastOrNull() == route) navigator.replace(next)
                }
                BarcodeScanScreen(
                    onBack = { if (navigator.backStack.lastOrNull() == route) navigator.goBack() },
                    onFoodFound = { foodId, barcode ->
                        open(FoodEntryRoute(mealId = route.mealId, foodId = foodId, barcode = barcode))
                    },
                    onCreateManual = { barcode -> open(FoodEntryRoute(mealId = route.mealId, newBarcode = barcode)) },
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
            entry<PhotoMealRoute> { route ->
                PhotoMealScreen(
                    mealId = route.mealId,
                    fromText = route.fromText,
                    onBack = { if (navigator.backStack.lastOrNull() == route) navigator.goBack() },
                    onFinished = {
                        if (navigator.backStack.lastOrNull() == route) {
                            navigator.navigateToTopLevel(navigator.currentTopLevelDestination)
                        }
                    },
                )
            }
            entry<ProgressRoute> { ProgressScreen() }
            entry<SettingsRoute> { SettingsScreen(onEditGoals = { navigator.navigate(GoalsRoute) }) }
        },
    )
}
