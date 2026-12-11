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
 * Add a new entry ([entryId] null, optionally on [epochDay]) or edit an
 * existing one.
 */
@Serializable
data class FoodEntryRoute(
    val entryId: Long? = null,
    val epochDay: Long? = null,
) : NavKey
