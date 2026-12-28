package com.caloriq.app.di

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.preferencesDataStore
import com.caloriq.app.core.data.GenericFoodCatalog
import com.caloriq.app.core.data.preferences.UserPreferencesRepository
import com.caloriq.app.core.data.repository.FoodCatalogRepository
import com.caloriq.app.core.data.repository.FoodLogRepository
import com.caloriq.app.core.network.OpenFoodFactsApi
import com.caloriq.app.core.database.CaloriqDatabase

private val Context.userPreferencesDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "user_preferences",
)

/**
 * Manual dependency container, created once by [com.caloriq.app.CaloriqApplication].
 *
 * Holds app-wide singletons (repositories and the Room database).
 * It is deliberately small; if the graph grows enough to need scoping it can
 * be swapped for Hilt without touching screens, because ViewModels only see
 * repository interfaces through their factories.
 */
interface AppContainer {
    val userPreferencesRepository: UserPreferencesRepository
    val foodLogRepository: FoodLogRepository
    val foodCatalogRepository: FoodCatalogRepository
}

class DefaultAppContainer(context: Context) : AppContainer {
    private val appContext = context.applicationContext

    override val userPreferencesRepository: UserPreferencesRepository by lazy {
        UserPreferencesRepository(appContext.userPreferencesDataStore)
    }

    private val database: CaloriqDatabase by lazy { CaloriqDatabase.create(appContext) }

    override val foodLogRepository: FoodLogRepository by lazy { FoodLogRepository(database) }

    override val foodCatalogRepository: FoodCatalogRepository by lazy {
        val generic = GenericFoodCatalog {
            appContext.assets.open(GenericFoodCatalog.ASSET).bufferedReader().use { it.readText() }
        }
        FoodCatalogRepository(database, OpenFoodFactsApi(), generic)
    }
}
