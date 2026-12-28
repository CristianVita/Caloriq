package com.caloriq.app.core.data

import com.caloriq.app.core.model.GenericFood
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.network.SearchText
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * Basic foods (meat, vegetables, dairy and so on) bundled with the app: a
 * hand-picked part of USDA FoodData Central "SR Legacy" (public domain), with
 * Romanian and English names. Read once, on first use.
 */
class GenericFoodCatalog(private val read: () -> String) {
    private val lock = Mutex()
    private var cache: List<GenericFood>? = null

    private suspend fun all(): List<GenericFood> = lock.withLock {
        cache ?: withContext(Dispatchers.IO) { parse(read()) }.also { cache = it }
    }

    suspend fun get(id: String): GenericFood? = all().firstOrNull { it.id == id }

    /** Foods having a word that starts with each query word, Romanian or English, ignoring diacritics. */
    suspend fun search(query: String, limit: Int = 20): List<GenericFood> {
        val tokens = SearchText.tokens(query)
        if (tokens.isEmpty() || tokens.all { it.length < 2 }) return emptyList()
        return all()
            .filter { food ->
                val words = SearchText.tokens("${food.nameRo} ${food.nameEn}")
                tokens.all { token -> words.any { it.startsWith(token) } }
            }
            // Names that begin with what was typed come first; the sort is stable.
            .sortedByDescending { SearchText.normalize(it.nameRo).startsWith(tokens.first()) }
            .take(limit)
    }

    companion object {
        const val ASSET = "generic_foods.tsv"

        /**
         * One food per line, tab-separated: USDA id, Romanian name, English name,
         * then per 100 g kcal, protein, carbs, fat, fibre, saturated fat, sugars
         * and salt (blank = unknown), and the USDA description.
         */
        fun parse(text: String): List<GenericFood> = text.lineSequence()
            .filter { it.isNotBlank() }
            .map { line ->
                val columns = line.trimEnd('\r').split('\t')
                fun value(index: Int) = columns[index].toDoubleOrNull()
                GenericFood(
                    id = "usda:${columns[0]}",
                    nameRo = columns[1],
                    nameEn = columns[2],
                    per100 = NutritionFacts(
                        value(3), value(4), value(5), value(6), value(7),
                        saturatedFat = value(8), sugars = value(9), salt = value(10),
                    ),
                )
            }
            .toList()
    }
}
