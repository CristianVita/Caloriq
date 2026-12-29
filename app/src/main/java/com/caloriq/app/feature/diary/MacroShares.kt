package com.caloriq.app.feature.diary

import com.caloriq.app.core.model.NutritionTotals

/** Share of the energy coming from each macro, in whole percent adding up to 100. */
data class MacroShares(val protein: Int, val carbs: Int, val fat: Int)

/**
 * Uses 4 kcal per gram of protein and carbs and 9 per gram of fat. Returns null when a macro is
 * unknown for any food, or all are zero, because the split would be misleading.
 */
internal fun macroShares(totals: NutritionTotals): MacroShares? {
    val macros = listOf(totals.protein to 4, totals.carbs to 4, totals.fat to 9)
    if (macros.any { (total, _) -> total.value == null || !total.isComplete }) return null
    val energies = macros.map { (total, kcalPerGram) -> total.value!! * kcalPerGram }
    val sum = energies.sum()
    if (sum <= 0.0) return null
    val exact = energies.map { it / sum * 100 }
    val percent = exact.map { it.toInt() }.toMutableList()
    // Largest remainders get the points lost to rounding down.
    exact.indices.sortedByDescending { exact[it] - percent[it] }.take(100 - percent.sum()).forEach { percent[it]++ }
    return MacroShares(percent[0], percent[1], percent[2])
}
