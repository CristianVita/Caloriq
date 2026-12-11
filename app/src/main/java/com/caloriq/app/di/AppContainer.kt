package com.caloriq.app.di

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore
import com.caloriq.app.core.data.preferences.UserPreferencesRepository

private val Context.userPreferencesDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "user_preferences",
)

/**
 * Manual dependency container, created once by [com.caloriq.app.CaloriqApplication].
 *
 * Holds app-wide singletons (repositories, and later the Room database).
 * It is deliberately small; if the graph grows enough to need scoping it can
 * be swapped for Hilt without touching screens, because ViewModels only see
 * repository interfaces through their factories.
 */
interface AppContainer {
    val userPreferencesRepository: UserPreferencesRepository
}

class DefaultAppContainer(context: Context) : AppContainer {
    private val appContext = context.applicationContext

    override val userPreferencesRepository: UserPreferencesRepository by lazy {
        UserPreferencesRepository(appContext.userPreferencesDataStore)
    }
}
