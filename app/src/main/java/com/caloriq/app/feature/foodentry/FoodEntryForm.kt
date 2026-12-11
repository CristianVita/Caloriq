package com.caloriq.app.feature.foodentry

import com.caloriq.app.core.model.NutritionFacts

/** Raw text of the entry form, as typed by the user. */
data class FoodEntryForm(
    val name: String = "",
    val energyKcal: String = "",
    val protein: String = "",
    val carbs: String = "",
    val fat: String = "",
    val fiber: String = "",
    val saturatedFat: String = "",
    val sugars: String = "",
    val salt: String = "",
    val grams: String = "",
)

enum class FormField { NAME, ENERGY, PROTEIN, CARBS, FAT, FIBER, SATURATED_FAT, SUGARS, SALT, GRAMS, MACROS }

enum class FieldError { REQUIRED, INVALID_NUMBER, OUT_OF_RANGE, MACROS_EXCEED_100 }

data class ValidFoodEntry(val name: String, val per100g: NutritionFacts, val grams: Double)

sealed interface FormValidation {
    data class Valid(val entry: ValidFoodEntry) : FormValidation
    data class Invalid(val errors: Map<FormField, FieldError>) : FormValidation
}

internal const val MAX_KCAL_PER_100G = 900.0
internal const val MAX_GRAMS_PER_100G = 100.0
internal const val MAX_PORTION_GRAMS = 10_000.0

/** Accepts both "12.5" and "12,5". Returns null for blank or invalid text. */
fun parseDecimal(text: String): Double? =
    text.trim().replace(',', '.').toDoubleOrNull()?.takeIf { it.isFinite() }

/**
 * @param requireCore calories, protein, carbs and fat must be filled. True for
 * foods typed by hand; false for imported products, whose missing values stay
 * unknown (`null`) until the user corrects them.
 */
fun FoodEntryForm.validate(requireCore: Boolean = true): FormValidation {
    val errors = mutableMapOf<FormField, FieldError>()

    fun number(field: FormField, text: String, max: Double, required: Boolean, allowZero: Boolean = true): Double? {
        if (text.isBlank()) {
            if (required) errors[field] = FieldError.REQUIRED
            return null
        }
        val value = parseDecimal(text)
        when {
            value == null -> errors[field] = FieldError.INVALID_NUMBER
            value < 0 || value > max || (!allowZero && value == 0.0) -> errors[field] = FieldError.OUT_OF_RANGE
        }
        return value
    }

    if (name.isBlank()) errors[FormField.NAME] = FieldError.REQUIRED
    val energy = number(FormField.ENERGY, energyKcal, MAX_KCAL_PER_100G, required = requireCore)
    val proteinValue = number(FormField.PROTEIN, protein, MAX_GRAMS_PER_100G, required = requireCore)
    val carbsValue = number(FormField.CARBS, carbs, MAX_GRAMS_PER_100G, required = requireCore)
    val fatValue = number(FormField.FAT, fat, MAX_GRAMS_PER_100G, required = requireCore)
    val fiberValue = number(FormField.FIBER, fiber, MAX_GRAMS_PER_100G, required = false)
    val saturatedValue = number(FormField.SATURATED_FAT, saturatedFat, MAX_GRAMS_PER_100G, required = false)
    val sugarsValue = number(FormField.SUGARS, sugars, MAX_GRAMS_PER_100G, required = false)
    val saltValue = number(FormField.SALT, salt, MAX_GRAMS_PER_100G, required = false)
    val gramsValue = number(FormField.GRAMS, grams, MAX_PORTION_GRAMS, required = true, allowZero = false)

    if (proteinValue != null && carbsValue != null && fatValue != null &&
        proteinValue + carbsValue + fatValue > MAX_GRAMS_PER_100G
    ) {
        errors[FormField.MACROS] = FieldError.MACROS_EXCEED_100
    }

    if (errors.isNotEmpty()) return FormValidation.Invalid(errors)
    return FormValidation.Valid(
        ValidFoodEntry(
            name = name.trim(),
            per100g = NutritionFacts(
                energy, proteinValue, carbsValue, fatValue, fiberValue,
                saturatedFat = saturatedValue, sugars = sugarsValue, salt = saltValue,
            ),
            grams = gramsValue!!,
        ),
    )
}

/** Live totals for the typed weight; fields that are blank or invalid stay unknown. */
fun FoodEntryForm.preview(): NutritionFacts? {
    val portion = parseDecimal(grams)?.takeIf { it > 0 } ?: return null
    return NutritionFacts(
        energyKcal = parseDecimal(energyKcal),
        protein = parseDecimal(protein),
        carbs = parseDecimal(carbs),
        fat = parseDecimal(fat),
        fiber = parseDecimal(fiber),
        saturatedFat = parseDecimal(saturatedFat),
        sugars = parseDecimal(sugars),
        salt = parseDecimal(salt),
    ).scaledTo(portion)
}

/** Text for an existing value, without a trailing ".0". */
internal fun Double?.toInputText(): String = this?.toBigDecimal()?.stripTrailingZeros()?.toPlainString() ?: ""
