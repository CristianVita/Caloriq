package com.caloriq.app.core.designsystem.theme

import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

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
)

internal val LightExtendedColors = CaloriqExtendedColors(
    protein = Color(0xFF2563EB),
    carbs = Color(0xFFD97706),
    fat = Color(0xFFDB2777),
    fiber = Color(0xFF7C3AED),
    caloriesUnder = Emerald.E600,
    caloriesOver = Color(0xFFDC2626),
    heroGradientStart = Emerald.E600,
    heroGradientEnd = Emerald.E800,
    onHero = Color.White,
)

internal val DarkExtendedColors = CaloriqExtendedColors(
    protein = Color(0xFF60A5FA),
    carbs = Color(0xFFFBBF24),
    fat = Color(0xFFF472B6),
    fiber = Color(0xFFA78BFA),
    caloriesUnder = Emerald.E400,
    caloriesOver = Color(0xFFF87171),
    heroGradientStart = Emerald.E700,
    heroGradientEnd = Emerald.E900,
    onHero = Emerald.E50,
)

internal val LocalCaloriqColors = staticCompositionLocalOf { LightExtendedColors }
