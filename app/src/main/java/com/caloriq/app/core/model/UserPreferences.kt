package com.caloriq.app.core.model

data class UserPreferences(
    val themeMode: ThemeMode = ThemeMode.SYSTEM,
    val useDynamicColor: Boolean = false,
    /** Null until the user sets daily targets. */
    val goals: DailyGoals? = null,
)
