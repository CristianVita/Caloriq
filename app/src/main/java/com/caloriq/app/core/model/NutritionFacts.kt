package com.caloriq.app.core.model

/**
 * Nutrient amounts. `null` means unknown, never zero: an unknown value must
 * not silently lower a total.
 */
data class NutritionFacts(
    val energyKcal: Double?,
    val protein: Double?,
    val carbs: Double?,
    val fat: Double?,
    val fiber: Double?,
    val saturatedFat: Double? = null,
    val sugars: Double? = null,
    val salt: Double? = null,
) {
    /** Values for [amount] of a food whose facts are given per 100 of the same unit (g or ml). */
    fun scaledTo(amount: Double): NutritionFacts {
        val factor = amount / 100.0
        return NutritionFacts(
            energyKcal = energyKcal?.times(factor),
            protein = protein?.times(factor),
            carbs = carbs?.times(factor),
            fat = fat?.times(factor),
            fiber = fiber?.times(factor),
            saturatedFat = saturatedFat?.times(factor),
            sugars = sugars?.times(factor),
            salt = salt?.times(factor),
        )
    }
}

/**
 * Sum of one nutrient over several items.
 *
 * @property value sum of the known values; `null` if no item's value is known.
 * @property isComplete false when at least one item's value is unknown, so
 *   [value] is only a lower bound.
 */
data class NutrientTotal(val value: Double?, val isComplete: Boolean)

data class NutritionTotals(
    val energyKcal: NutrientTotal,
    val protein: NutrientTotal,
    val carbs: NutrientTotal,
    val fat: NutrientTotal,
    val fiber: NutrientTotal,
) {
    companion object {
        fun of(items: List<NutritionFacts>) = NutritionTotals(
            energyKcal = sum(items) { it.energyKcal },
            protein = sum(items) { it.protein },
            carbs = sum(items) { it.carbs },
            fat = sum(items) { it.fat },
            fiber = sum(items) { it.fiber },
        )

        private inline fun sum(items: List<NutritionFacts>, selector: (NutritionFacts) -> Double?): NutrientTotal {
            if (items.isEmpty()) return NutrientTotal(0.0, isComplete = true)
            val known = items.mapNotNull(selector)
            return NutrientTotal(
                value = if (known.isEmpty()) null else known.sum(),
                isComplete = known.size == items.size,
            )
        }
    }
}
