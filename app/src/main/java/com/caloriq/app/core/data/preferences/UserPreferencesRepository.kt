package com.caloriq.app.core.data.preferences

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import com.caloriq.app.core.model.DailyGoals
import com.caloriq.app.core.model.ThemeMode
import com.caloriq.app.core.model.UserPreferences
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.map
import java.io.IOException

/**
 * Small, non-relational app settings (theme, units later). Stored in
 * Preferences DataStore on the device; relational nutrition data will live
 * in Room.
 */
class UserPreferencesRepository(
    private val dataStore: DataStore<Preferences>,
) {
    val userPreferences: Flow<UserPreferences> = dataStore.data
        .catch { e -> if (e is IOException) emit(emptyPreferences()) else throw e }
        .map { prefs ->
            UserPreferences(
                themeMode = prefs[Keys.THEME_MODE]
                    ?.let { stored -> ThemeMode.entries.firstOrNull { it.name == stored } }
                    ?: ThemeMode.SYSTEM,
                useDynamicColor = prefs[Keys.DYNAMIC_COLOR] ?: false,
                goals = prefs[Keys.GOAL_KCAL]?.let {
                    DailyGoals(it, prefs[Keys.GOAL_PROTEIN], prefs[Keys.GOAL_CARBS], prefs[Keys.GOAL_FAT])
                },
            )
        }

    suspend fun setThemeMode(mode: ThemeMode) {
        dataStore.edit { it[Keys.THEME_MODE] = mode.name }
    }

    suspend fun setUseDynamicColor(enabled: Boolean) {
        dataStore.edit { it[Keys.DYNAMIC_COLOR] = enabled }
    }

    /** Stores the targets; null removes them. */
    suspend fun setGoals(goals: DailyGoals?) {
        dataStore.edit { prefs ->
            val values = listOf(
                Keys.GOAL_KCAL to goals?.energyKcal,
                Keys.GOAL_PROTEIN to goals?.protein,
                Keys.GOAL_CARBS to goals?.carbs,
                Keys.GOAL_FAT to goals?.fat,
            )
            values.forEach { (key, value) -> if (value == null) prefs.remove(key) else prefs[key] = value }
        }
    }

    private object Keys {
        val GOAL_KCAL = intPreferencesKey("goal_kcal")
        val GOAL_PROTEIN = intPreferencesKey("goal_protein_g")
        val GOAL_CARBS = intPreferencesKey("goal_carbs_g")
        val GOAL_FAT = intPreferencesKey("goal_fat_g")
        val THEME_MODE = stringPreferencesKey("theme_mode")
        val DYNAMIC_COLOR = booleanPreferencesKey("dynamic_color")
    }
}
