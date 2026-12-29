package com.caloriq.app.navigation

import androidx.navigation3.runtime.NavKey
import kotlinx.serialization.Serializable

// Every destination is a serializable key so Navigation 3 can save and
// restore the back stack across process death. Destinations that need
// arguments (e.g. a meal id) will be data classes.

@Serializable
data object TodayRoute : NavKey

@Serializable
data object DiaryRoute : NavKey

@Serializable
data object ProgressRoute : NavKey

@Serializable
data object SettingsRoute : NavKey

/**
 * Add a food to meal [mealId] ([entryId] null) or edit an existing entry.
 * A new entry starts from a saved food ([foodId]), an online product that is
 * not saved yet ([barcode]), or from nothing (manual food).
 */
@Serializable
data class FoodEntryRoute(
    val entryId: Long? = null,
    val mealId: Long? = null,
    val foodId: Long? = null,
    val barcode: String? = null,
    /** Barcode of a scanned product nobody knows, for a new manual food. */
    val newBarcode: String? = null,
    /** A bundled basic food that may not be saved yet. */
    val genericId: String? = null,
) : NavKey

/** Scan the barcode of a food to add to meal [mealId]. */
@Serializable
data class BarcodeScanRoute(val mealId: Long) : NavKey

/** Find a food (saved or online) to add to meal [mealId]. */
@Serializable
data class FoodSearchRoute(val mealId: Long) : NavKey

/** Estimate the foods of a meal from a photo, or from a written description ([fromText]). */
@Serializable
data class PhotoMealRoute(val mealId: Long, val fromText: Boolean = false) : NavKey

/** Daily calorie and macro targets. */
@Serializable
data object GoalsRoute : NavKey
