package com.caloriq.app.core.model

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

/** One food recognised in a meal photo; [per100] is per 100 g. */
data class EstimatedFood(val name: String, val grams: Double, val per100: NutritionFacts)

/** Reads the answer pasted back from the assistant: a JSON list, possibly surrounded by prose. */
object PhotoEstimate {
    /** The first bracketed list that holds a usable food; other brackets in the prose are skipped. */
    fun parse(answer: String): List<EstimatedFood> =
        answer.indices.asSequence()
            .filter { answer[it] == '[' }
            .map { foods(answer, it) }
            .firstOrNull { it.isNotEmpty() }
            .orEmpty()

    private fun foods(answer: String, start: Int): List<EstimatedFood> {
        val end = closing(answer, start) ?: return emptyList()
        val list = runCatching { Json.parseToJsonElement(answer.substring(start, end + 1)) }.getOrNull()
        return (list as? JsonArray).orEmpty().mapNotNull { food(it as? JsonObject ?: return@mapNotNull null) }
    }

    /** Index of the bracket closing the one at [start], ignoring brackets inside strings. */
    private fun closing(text: String, start: Int): Int? {
        var depth = 0
        var quoted = false
        var escaped = false
        for (i in start until text.length) {
            val c = text[i]
            when {
                escaped -> escaped = false
                quoted -> if (c == '\\') escaped = true else if (c == '"') quoted = false
                c == '"' -> quoted = true
                c == '[' -> depth++
                c == ']' -> if (--depth == 0) return i
            }
        }
        return null
    }

    private fun food(item: JsonObject): EstimatedFood? {
        fun number(key: String, max: Double) =
            (item[key] as? JsonPrimitive)?.doubleOrNull?.takeIf { it in 0.0..max }
        val name = (item["name"] as? JsonPrimitive)?.takeIf { it.isString }?.content?.trim()
        if (name.isNullOrEmpty()) return null
        val grams = number("grams", 10_000.0)?.takeIf { it > 0 } ?: return null
        val protein = number("protein_100g", 100.0)
        val carbs = number("carbs_100g", 100.0)
        val fat = number("fat_100g", 100.0)
        // More than 100 g of macros in 100 g of food cannot be right.
        if ((protein ?: 0.0) + (carbs ?: 0.0) + (fat ?: 0.0) > 100.5) return null
        return EstimatedFood(name, grams, NutritionFacts(number("kcal_100g", 900.0), protein, carbs, fat, null))
    }
}
