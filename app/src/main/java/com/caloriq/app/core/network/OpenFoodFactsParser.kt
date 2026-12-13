package com.caloriq.app.core.network

import com.caloriq.app.core.model.MeasureUnit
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
        val unit = referenceUnit(product.text("nutrition_data_per"), product.text("product_quantity_unit"))
        return RemoteProduct(
            barcode = barcode,
            name = name,
            brand = firstBrand(product["brands"]),
            imageUrl = (product.text("image_small_url") ?: product.text("image_front_small_url"))
                ?.takeIf { it.startsWith("https://") },
            per100 = nutrition(product["nutriments"] as? JsonObject, unit),
            nutritionUnit = unit,
            sellsInRomania = (countries as? JsonArray)?.any { it.text() == ROMANIA_TAG }
                ?: (countries.text()?.split(',')?.any { it.trim() == ROMANIA_TAG } ?: false),
        )
    }

    /**
     * Whether the `_100g` values are per 100 g or per 100 ml. The database has no
     * single reliable field ("100g" is also its default for drinks), so the
     * declared basis and the package unit must not contradict each other;
     * otherwise the unit is unknown and the user decides.
     */
    private fun referenceUnit(dataPer: String?, packageUnit: String?): MeasureUnit? {
        val declared = dataPer?.lowercase()
        return when (packageUnit?.lowercase()) {
            "ml" -> MeasureUnit.MILLILITER.takeIf { declared != "100g" }
            "g" -> MeasureUnit.GRAM.takeIf { declared != "100ml" }
            else -> MeasureUnit.MILLILITER.takeIf { declared == "100ml" }
        }
    }

    private fun nutrition(n: JsonObject?, unit: MeasureUnit?): NutritionFacts {
        // 100 ml of a dense liquid (syrup, honey) can weigh well over 100 g.
        val maxGrams = if (unit == MeasureUnit.GRAM) MAX_GRAMS else MAX_GRAMS_PER_100ML
        if (n == null) return NutritionFacts(null, null, null, null, null)
        val kcal = (n.number("energy-kcal_100g") ?: n.number("energy-kj_100g")?.div(KJ_PER_KCAL))
            ?.takeIf { it <= MAX_KCAL }
        return NutritionFacts(
            energyKcal = kcal,
            protein = n.grams("proteins_100g", maxGrams),
            carbs = n.grams("carbohydrates_100g", maxGrams),
            fat = n.grams("fat_100g", maxGrams),
            fiber = n.grams("fiber_100g", maxGrams),
            saturatedFat = n.grams("saturated-fat_100g", maxGrams),
            sugars = n.grams("sugars_100g", maxGrams),
            salt = n.grams("salt_100g", maxGrams) ?: n.grams("sodium_100g", maxGrams)?.times(SODIUM_TO_SALT),
        )
    }

    private const val MAX_KCAL = 900.0
    private const val MAX_GRAMS = 100.0
    private const val MAX_GRAMS_PER_100ML = 200.0

    /** Open Food Facts contains typing errors; implausible values are treated as unknown. */
    private fun JsonObject.grams(key: String, max: Double): Double? = number(key)?.takeIf { it <= max }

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
