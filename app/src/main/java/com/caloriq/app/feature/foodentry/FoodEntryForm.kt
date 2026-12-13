package com.caloriq.app.feature.foodentry

import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.amountInBasis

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
    val quantity: String = "",
    /** Whether the nutrients are per 100 g or per 100 ml; null until the user says. */
    val nutritionUnit: MeasureUnit? = MeasureUnit.GRAM,
    /** Unit of [quantity]; null means the same as [nutritionUnit]. */
    val quantityUnit: MeasureUnit? = null,
    /** Grams per millilitre; only needed when [quantityUnit] differs from [nutritionUnit]. */
    val density: String = "",
)

enum class FormField {
    NAME, ENERGY, PROTEIN, CARBS, FAT, FIBER, SATURATED_FAT, SUGARS, SALT, QUANTITY, UNIT, DENSITY, MACROS
}

enum class FieldError { REQUIRED, INVALID_NUMBER, OUT_OF_RANGE, DENSITY_NEEDED, MACROS_EXCEED_100 }

data class ValidFoodEntry(
    val name: String,
    val per100: NutritionFacts,
    val quantity: Double,
    val quantityUnit: MeasureUnit,
    val nutritionUnit: MeasureUnit,
    val densityGPerMl: Double?,
)

sealed interface FormValidation {
    data class Valid(val entry: ValidFoodEntry) : FormValidation
    data class Invalid(val errors: Map<FormField, FieldError>) : FormValidation
}

internal const val MAX_KCAL_PER_100 = 900.0
internal const val MAX_GRAMS_PER_100G = 100.0

/** 100 ml of a dense liquid (syrup, honey) weighs well over 100 g. */
internal const val MAX_GRAMS_PER_100ML = 200.0
internal const val MAX_PORTION = 10_000.0
internal const val MIN_DENSITY = 0.1
internal const val MAX_DENSITY = 3.0

/** Accepts both "12.5" and "12,5". Returns null for blank or invalid text. */
fun parseDecimal(text: String): Double? =
    text.trim().replace(',', '.').toDoubleOrNull()?.takeIf { it.isFinite() }

/** A density in the accepted range, or null. */
fun FoodEntryForm.validDensity(): Double? = parseDecimal(density)?.takeIf { it in MIN_DENSITY..MAX_DENSITY }

/**
 * @param requireCore calories, protein, carbs and fat must be filled. True for
 * foods typed by hand; false for imported products, whose missing values stay
 * unknown (`null`) until the user corrects them.
 */
fun FoodEntryForm.validate(requireCore: Boolean = true): FormValidation {
    val errors = mutableMapOf<FormField, FieldError>()

    fun number(field: FormField, text: String, max: Double, required: Boolean, min: Double = 0.0): Double? {
        if (text.isBlank()) {
            if (required) errors[field] = FieldError.REQUIRED
            return null
        }
        val value = parseDecimal(text)
        when {
            value == null -> errors[field] = FieldError.INVALID_NUMBER
            value < min || value > max -> errors[field] = FieldError.OUT_OF_RANGE
        }
        return value
    }

    val maxGrams = if (nutritionUnit == MeasureUnit.MILLILITER) MAX_GRAMS_PER_100ML else MAX_GRAMS_PER_100G
    fun grams(field: FormField, text: String, required: Boolean) = number(field, text, maxGrams, required)

    if (name.isBlank()) errors[FormField.NAME] = FieldError.REQUIRED
    if (nutritionUnit == null) errors[FormField.UNIT] = FieldError.REQUIRED
    val energy = number(FormField.ENERGY, energyKcal, MAX_KCAL_PER_100, required = requireCore)
    val proteinValue = grams(FormField.PROTEIN, protein, requireCore)
    val carbsValue = grams(FormField.CARBS, carbs, requireCore)
    val fatValue = grams(FormField.FAT, fat, requireCore)
    val fiberValue = grams(FormField.FIBER, fiber, required = false)
    val saturatedValue = grams(FormField.SATURATED_FAT, saturatedFat, required = false)
    val sugarsValue = grams(FormField.SUGARS, sugars, required = false)
    val saltValue = grams(FormField.SALT, salt, required = false)
    val densityValue = number(FormField.DENSITY, density, MAX_DENSITY, required = false, min = MIN_DENSITY)
    val quantityValue = number(FormField.QUANTITY, quantity, MAX_PORTION, required = true)
    if (quantityValue == 0.0) errors[FormField.QUANTITY] = FieldError.OUT_OF_RANGE

    val consumedUnit = quantityUnit ?: nutritionUnit
    if (consumedUnit != nutritionUnit && density.isBlank()) errors[FormField.DENSITY] = FieldError.DENSITY_NEEDED

    if (proteinValue != null && carbsValue != null && fatValue != null &&
        proteinValue + carbsValue + fatValue > maxGrams
    ) {
        errors[FormField.MACROS] = FieldError.MACROS_EXCEED_100
    }

    if (errors.isNotEmpty()) return FormValidation.Invalid(errors)
    return FormValidation.Valid(
        ValidFoodEntry(
            name = name.trim(),
            per100 = NutritionFacts(
                energy, proteinValue, carbsValue, fatValue, fiberValue,
                saturatedFat = saturatedValue, sugars = sugarsValue, salt = saltValue,
            ),
            quantity = quantityValue!!,
            quantityUnit = consumedUnit!!,
            nutritionUnit = nutritionUnit!!,
            densityGPerMl = densityValue,
        ),
    )
}

/**
 * Live totals for the typed amount; fields that are blank or invalid stay
 * unknown. Null while the amount cannot be related to the nutrition values
 * (no amount, no reference unit, or a conversion without a density).
 */
fun FoodEntryForm.preview(): NutritionFacts? {
    val portion = parseDecimal(quantity)?.takeIf { it > 0 } ?: return null
    val basis = nutritionUnit ?: return null
    val amount = amountInBasis(portion, quantityUnit ?: basis, basis, validDensity()) ?: return null
    return NutritionFacts(
        energyKcal = parseDecimal(energyKcal),
        protein = parseDecimal(protein),
        carbs = parseDecimal(carbs),
        fat = parseDecimal(fat),
        fiber = parseDecimal(fiber),
        saturatedFat = parseDecimal(saturatedFat),
        sugars = parseDecimal(sugars),
        salt = parseDecimal(salt),
    ).scaledTo(amount)
}

/** Text for an existing value, without a trailing ".0". */
internal fun Double?.toInputText(): String = this?.toBigDecimal()?.stripTrailingZeros()?.toPlainString() ?: ""
