package com.caloriq.app.core.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.caloriq.app.R
import com.caloriq.app.core.model.Meal
import com.caloriq.app.core.model.MealCategory

@Composable
fun categoryLabel(category: MealCategory): String = stringResource(
    when (category) {
        MealCategory.BREAKFAST -> R.string.meal_breakfast
        MealCategory.LUNCH -> R.string.meal_lunch
        MealCategory.DINNER -> R.string.meal_dinner
        MealCategory.SNACK -> R.string.meal_snack
        MealCategory.OTHER -> R.string.meal_other
    },
)

/** The custom name if the user set one, otherwise the category label. */
@Composable
fun mealLabel(meal: Meal): String = meal.customName ?: categoryLabel(meal.category)
