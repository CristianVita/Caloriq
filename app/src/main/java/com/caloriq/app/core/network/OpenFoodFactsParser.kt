package com.caloriq.app.core.network

import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.RemoteProduct
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject

/** Converts Open Food Facts JSON (Search-a-licious and product API) into [RemoteProduct]s. */
object OpenFoodFactsParser {
    private const val KJ_PER_KCAL = 4.184
    private const val SODIUM_TO_SALT = 2.5
    private const val ROMANIA_TAG = "en:romania"

    /** `{"hits": [...]}` from the search endpoint. Products without a name or barcode are skipped. */
    fun parseSearch(body: String): List<RemoteProduct> {
        val hits = Json.parseToJsonElement(body).jsonObject["hits"] as? JsonArray ?: return emptyList()
        return hits.mapNotNull { (it as? JsonObject)?.let(::parseProduct) }
    }

    /** `{"status": 1, "product": {...}}` from the product endpoint; null when not found. */
    fun parseProductResponse(body: String): RemoteProduct? {
        val root = Json.parseToJsonElement(body).jsonObject
        val status = (root["status"] as? JsonPrimitive)?.contentOrNull
        if (status != "1") return null
        return (root["product"] as? JsonObject)?.let(::parseProduct)
    }

    internal fun parseProduct(product: JsonObject): RemoteProduct? {
        val barcode = product.text("code")?.takeIf { it.isNotBlank() } ?: return null
        val name = (product.text("product_name") ?: product.text("generic_name"))?.trim()?.takeIf { it.isNotEmpty() }
            ?: return null
        val countries = product["countries"] ?: product["countries_tags"]
        return RemoteProduct(
            barcode = barcode,
            name = name,
            brand = firstBrand(product["brands"]),
            imageUrl = (product.text("image_small_url") ?: product.text("image_front_small_url"))
                ?.takeIf { it.startsWith("https://") },
            per100g = nutrition(product["nutriments"] as? JsonObject),
            sellsInRomania = (countries as? JsonArray)?.any { it.text() == ROMANIA_TAG }
                ?: (countries.text()?.split(',')?.any { it.trim() == ROMANIA_TAG } ?: false),
        )
    }

    private fun nutrition(n: JsonObject?): NutritionFacts {
        if (n == null) return NutritionFacts(null, null, null, null, null)
        val kcal = (n.number("energy-kcal_100g") ?: n.number("energy-kj_100g")?.div(KJ_PER_KCAL))
            ?.takeIf { it <= MAX_KCAL }
        return NutritionFacts(
            energyKcal = kcal,
            protein = n.grams("proteins_100g"),
            carbs = n.grams("carbohydrates_100g"),
            fat = n.grams("fat_100g"),
            fiber = n.grams("fiber_100g"),
            saturatedFat = n.grams("saturated-fat_100g"),
            sugars = n.grams("sugars_100g"),
            salt = n.grams("salt_100g") ?: n.grams("sodium_100g")?.times(SODIUM_TO_SALT),
        )
    }

    private const val MAX_KCAL = 900.0
    private const val MAX_GRAMS = 100.0

    /** Open Food Facts contains typing errors; implausible values are treated as unknown. */
    private fun JsonObject.grams(key: String): Double? = number(key)?.takeIf { it <= MAX_GRAMS }

    private fun JsonObject.number(key: String): Double? =
        text(key)?.toDoubleOrNull()?.takeIf { it.isFinite() && it >= 0 }

    private fun JsonObject.text(key: String): String? = this[key].text()

    private fun JsonElement?.text(): String? = (this as? JsonPrimitive)?.contentOrNull

    /** Brands come as "A, B" (product API) or ["xx:A", "B"] (search); the first one is shown. */
    private fun firstBrand(element: JsonElement?): String? {
        val raw = when (element) {
            is JsonArray -> element.firstNotNullOfOrNull { it.text() }
            else -> element.text()?.split(',')?.firstOrNull()
        }
        return raw?.trim()?.replace(Regex("^[a-z]{2}:"), "")?.takeIf { it.isNotEmpty() }
    }
}
