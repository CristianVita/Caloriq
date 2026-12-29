package com.caloriq.app.core.designsystem.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import com.caloriq.app.core.model.MealCategory

/**
 * Semantic colours Material 3 has no slot for: macronutrients, calorie
 * states and the brand gradient. Read them with `CaloriqTheme.colors`.
 */
@Immutable
data class CaloriqExtendedColors(
    val protein: Color,
    val carbs: Color,
    val fat: Color,
    val fiber: Color,
    val caloriesUnder: Color,
    val caloriesOver: Color,
    val heroGradientStart: Color,
    val heroGradientEnd: Color,
    val onHero: Color,
    /** Hero panel once the calorie target is passed. */
    val overGradientStart: Color = Color(0xFFB91C1C),
    val overGradientEnd: Color = Color(0xFF9D174D),
    /** Macro colours readable on the hero panel. */
    val heroProtein: Color = Color(0xFFBFDBFE),
    val heroCarbs: Color = Color(0xFFFDE68A),
    val heroFat: Color = Color(0xFFFBCFE8),
    /** Cards that must stand out from the background. */
    val card: Color,
) {
    /** Saturated enough for white text in both themes. */
    fun meal(category: MealCategory): Color = when (category) {
        MealCategory.BREAKFAST -> Color(0xFFB45309)
        MealCategory.LUNCH -> Color(0xFF047857)
        MealCategory.DINNER -> Color(0xFF4F46E5)
        MealCategory.SNACK -> Color(0xFFDB2777)
        MealCategory.OTHER -> Color(0xFF0E7490)
    }
}

internal val LightExtendedColors = CaloriqExtendedColors(
    protein = Color(0xFF2563EB),
    carbs = Color(0xFFD97706),
    fat = Color(0xFFDB2777),
    fiber = Color(0xFF7C3AED),
    caloriesUnder = Emerald.E600,
    caloriesOver = Color(0xFFDC2626),
    heroGradientStart = Emerald.E700,
    heroGradientEnd = Color(0xFF0E7490),
    onHero = Color.White,
    card = Color.White,
)

internal val DarkExtendedColors = CaloriqExtendedColors(
    protein = Color(0xFF60A5FA),
    carbs = Color(0xFFFBBF24),
    fat = Color(0xFFF472B6),
    fiber = Color(0xFFA78BFA),
    caloriesUnder = Emerald.E400,
    caloriesOver = Color(0xFFF87171),
    heroGradientStart = Emerald.E700,
    heroGradientEnd = Color(0xFF155E75),
    onHero = Color.White,
    card = Color(0xFF1D2824),
)

internal val LocalCaloriqColors = staticCompositionLocalOf { LightExtendedColors }
