package com.caloriq.app.core.data.repository

import androidx.room.withTransaction
import com.caloriq.app.core.data.GenericFoodCatalog
import com.caloriq.app.core.database.CaloriqDatabase
import com.caloriq.app.core.database.entity.FoodEntity
import com.caloriq.app.core.model.Barcodes
import com.caloriq.app.core.model.Food
import com.caloriq.app.core.model.FoodLookupException
import com.caloriq.app.core.model.FoodSource
import com.caloriq.app.core.model.GenericFood
import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.model.NutritionFacts
import com.caloriq.app.core.model.RemoteProduct
import com.caloriq.app.core.network.FoodDatabaseApi
import com.caloriq.app.core.network.SearchText
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import java.time.Clock
import java.time.Instant

/**
 * Food library: foods saved locally in Room (usable offline) plus lookups in
 * the online database. Online answers are cached in memory so repeated
 * queries and the product screen do not hit the network again.
 */
class FoodCatalogRepository(
    private val database: CaloriqDatabase,
    private val api: FoodDatabaseApi,
    private val generic: GenericFoodCatalog,
    private val clock: Clock = Clock.systemUTC(),
) {
    private val foodDao = database.foodDao()
    private val lock = Any()
    private val searchCache = lruMap<String, Cached<List<RemoteProduct>>>(MAX_CACHED_QUERIES)
    private val productCache = lruMap<String, Cached<RemoteProduct?>>(MAX_CACHED_PRODUCTS)
    private var blockedUntil: Instant = Instant.EPOCH

    /** Saved foods matching [query] (name, brand or barcode); all recent foods when blank. */
    suspend fun searchLocal(query: String, limit: Int = 30): List<Food> {
        val tokens = SearchText.tokens(query)
        val barcode = query.trim().takeIf { SearchText.isBarcode(it) }
        return foodDao.getAll()
            .filter { food ->
                if (tokens.isEmpty()) return@filter true
                if (barcode != null && food.barcode == barcode) return@filter true
                val haystack = SearchText.normalize("${food.name} ${food.brand.orEmpty()}")
                tokens.all { it in haystack }
            }
            .take(limit)
            .map { it.toModel() }
    }

    suspend fun getFood(id: Long): Food? = foodDao.getById(id)?.toModel()

    /** Bundled basic foods; works offline. */
    suspend fun searchGeneric(query: String): List<GenericFood> = generic.search(query)

    suspend fun getGeneric(id: String): GenericFood? = generic.get(id)

    suspend fun getFoodByExternalId(externalId: String): Food? = foodDao.getByExternalId(externalId)?.toModel()

    suspend fun getFoodByBarcode(barcode: String): Food? = findSaved(barcode)?.toModel()

    /** UPC-A codes may be stored with or without the leading zero of their EAN-13 form. */
    private suspend fun findSaved(barcode: String): FoodEntity? =
        Barcodes.variants(barcode).firstNotNullOfOrNull { foodDao.getByBarcode(it) }

    /**
     * Online search. Products sold in Romania come first, then international
     * ones. A barcode-like query looks the product up directly.
     *
     * @throws FoodLookupException when offline, rate limited or the service fails.
     */
    suspend fun searchOnline(query: String): List<RemoteProduct> {
        val trimmed = query.trim()
        if (SearchText.isBarcode(trimmed)) return listOfNotNull(findOnline(trimmed))
        val key = SearchText.normalize(trimmed)
        if (key.length < MIN_QUERY_LENGTH) return emptyList()
        cached(searchCache, key)?.let { return it.value }
        checkNotBlocked()

        val results = guarded {
            coroutineScope {
                val romanian = async { runCatching { api.search(key, romaniaOnly = true, limit = PAGE_SIZE) } }
                val world = async { runCatching { api.search(key, romaniaOnly = false, limit = PAGE_SIZE) } }
                val (ro, intl) = romanian.await() to world.await()
                // Fail only when both requests failed; one answer is still useful.
                if (ro.isFailure && intl.isFailure) throw ro.exceptionOrNull()!!
                (ro.getOrDefault(emptyList()) + intl.getOrDefault(emptyList()))
                    .distinctBy { it.barcode }
                    .sortedByDescending { it.sellsInRomania } // stable: keeps the relevance order inside each group
            }
        }
        synchronized(lock) {
            searchCache[key] = Cached(results, clock.instant())
            results.forEach { productCache[it.barcode] = Cached(it, clock.instant()) }
        }
        return results
    }

    /** One product by barcode: memory cache first, then the network. */
    suspend fun findOnline(barcode: String): RemoteProduct? {
        cached(productCache, barcode)?.let { return it.value }
        checkNotBlocked()
        val product = guarded { api.findByBarcode(barcode) }
        synchronized(lock) { productCache[barcode] = Cached(product, clock.instant()) }
        return product
    }

    /**
     * Saves the food the user is about to log and returns its id (the food's
     * "last used" time is refreshed). A food is identified by [foodId], by
     * the barcode of [product] or by the id of [basic], so it is never saved twice. If the
     * name or values differ from the stored ones, the stored food is
     * corrected (and flagged), so the correction is reused next time; logged
     * history keeps its own snapshot.
     */
    suspend fun saveFood(
        foodId: Long?,
        product: RemoteProduct?,
        name: String,
        brand: String?,
        per100: NutritionFacts,
        unit: MeasureUnit,
        density: Double?,
        basic: GenericFood? = null,
    ): Long = database.withTransaction {
        val now = clock.instant()
        val existing = foodId?.let { foodDao.getById(it) }
            ?: product?.let { findSaved(it.barcode) }
            ?: basic?.let { foodDao.getByExternalId(it.id) }
        if (existing != null) {
            // Filling in a previously unknown unit or density is not a correction.
            val changed = existing.name != name || existing.toModel().per100 != per100 ||
                (existing.nutritionUnit != null && existing.nutritionUnit != unit) ||
                (existing.densityGPerMl != null && existing.densityGPerMl != density)
            foodDao.update(
                existing.withFacts(per100).copy(
                    nutritionUnit = unit,
                    densityGPerMl = density,
                    name = name,
                    isCorrected = existing.isCorrected || (changed && existing.source != FoodSource.MANUAL),
                    lastUsedAt = now,
                    updatedAt = if (changed || existing.nutritionUnit != unit || existing.densityGPerMl != density) now else existing.updatedAt,
                ),
            )
            return@withTransaction existing.id
        }
        if (basic != null) {
            return@withTransaction foodDao.insert(
                FoodEntity(
                    name = name,
                    energyKcalPer100g = null,
                    proteinPer100g = null,
                    carbsPer100g = null,
                    fatPer100g = null,
                    fiberPer100g = null,
                    nutritionUnit = unit,
                    densityGPerMl = density,
                    source = FoodSource.USDA,
                    externalId = basic.id,
                    isCorrected = per100 != basic.per100,
                    lastUsedAt = now,
                    createdAt = now,
                    updatedAt = now,
                ).withFacts(per100),
            )
        }
        requireNotNull(product) { "A new saved food needs an online product" }
        foodDao.insert(
            FoodEntity(
                name = name,
                brand = brand,
                energyKcalPer100g = null,
                proteinPer100g = null,
                carbsPer100g = null,
                fatPer100g = null,
                fiberPer100g = null,
                nutritionUnit = unit,
                densityGPerMl = density,
                source = FoodSource.OPEN_FOOD_FACTS,
                externalId = product.barcode,
                barcode = product.barcode,
                imageUrl = product.imageUrl,
                isCorrected = name != product.name || per100 != product.per100 ||
                    (product.nutritionUnit != null && product.nutritionUnit != unit),
                lastUsedAt = now,
                createdAt = now,
                updatedAt = now,
            ).withFacts(per100),
        )
    }

    /**
     * Saves a food the user typed by hand for a scanned [barcode] and returns
     * its id, so the next scan finds it. A food already holding the barcode is
     * updated instead.
     */
    suspend fun saveManualFood(
        barcode: String,
        name: String,
        per100: NutritionFacts,
        unit: MeasureUnit,
        density: Double?,
    ): Long = database.withTransaction {
        val existing = findSaved(barcode)
        if (existing != null) return@withTransaction saveFood(existing.id, null, name, existing.brand, per100, unit, density)
        val now = clock.instant()
        foodDao.insert(
            FoodEntity(
                name = name,
                energyKcalPer100g = null,
                proteinPer100g = null,
                carbsPer100g = null,
                fatPer100g = null,
                fiberPer100g = null,
                nutritionUnit = unit,
                densityGPerMl = density,
                source = FoodSource.MANUAL,
                barcode = barcode,
                lastUsedAt = now,
                createdAt = now,
                updatedAt = now,
            ).withFacts(per100),
        )
    }

    private suspend fun <T> guarded(block: suspend () -> T): T = try {
        block()
    } catch (e: FoodLookupException.RateLimited) {
        synchronized(lock) { blockedUntil = clock.instant().plus(RATE_LIMIT_COOLDOWN_SECONDS, java.time.temporal.ChronoUnit.SECONDS) }
        throw e
    }

    /** After a 429 no request is sent for a minute, so the service is not hammered. */
    private fun checkNotBlocked() {
        if (synchronized(lock) { clock.instant().isBefore(blockedUntil) }) throw FoodLookupException.RateLimited()
    }

    private fun <V> cached(map: MutableMap<String, Cached<V>>, key: String): Cached<V>? = synchronized(lock) {
        map[key]?.takeIf { clock.instant().isBefore(it.at.plusSeconds(CACHE_TTL_SECONDS)) }
    }

    private class Cached<V>(val value: V, val at: Instant)

    private companion object {
        const val MIN_QUERY_LENGTH = 3
        const val PAGE_SIZE = 25
        const val MAX_CACHED_QUERIES = 40
        const val MAX_CACHED_PRODUCTS = 300
        const val CACHE_TTL_SECONDS = 15 * 60L
        const val RATE_LIMIT_COOLDOWN_SECONDS = 60L

        fun <K, V> lruMap(max: Int): MutableMap<K, V> = object : LinkedHashMap<K, V>(16, 0.75f, true) {
            override fun removeEldestEntry(eldest: MutableMap.MutableEntry<K, V>) = size > max
        }
    }
}

private fun FoodEntity.withFacts(f: NutritionFacts) = copy(
    energyKcalPer100g = f.energyKcal,
    proteinPer100g = f.protein,
    carbsPer100g = f.carbs,
    fatPer100g = f.fat,
    fiberPer100g = f.fiber,
    saturatedFatPer100g = f.saturatedFat,
    sugarsPer100g = f.sugars,
    saltPer100g = f.salt,
)

internal fun FoodEntity.toModel() = Food(
    id = id,
    name = name,
    brand = brand,
    per100 = NutritionFacts(
        energyKcal = energyKcalPer100g,
        protein = proteinPer100g,
        carbs = carbsPer100g,
        fat = fatPer100g,
        fiber = fiberPer100g,
        saturatedFat = saturatedFatPer100g,
        sugars = sugarsPer100g,
        salt = saltPer100g,
    ),
    source = source,
    barcode = barcode,
    imageUrl = imageUrl,
    isCorrected = isCorrected,
    nutritionUnit = nutritionUnit,
    densityGPerMl = densityGPerMl,
    externalId = externalId,
)
