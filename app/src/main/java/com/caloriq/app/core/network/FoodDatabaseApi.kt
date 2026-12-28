package com.caloriq.app.core.network

import com.caloriq.app.core.model.FoodLookupException
import com.caloriq.app.core.model.RemoteProduct
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runInterruptible
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/** Online food database. Implementations throw [FoodLookupException]. */
interface FoodDatabaseApi {
    /** Full-text search; [romaniaOnly] restricts results to products sold in Romania. */
    suspend fun search(text: String, romaniaOnly: Boolean, limit: Int): List<RemoteProduct>

    suspend fun findByBarcode(barcode: String): RemoteProduct?
}

/**
 * Open Food Facts (https://openfoodfacts.org, data under ODbL, photos CC BY-SA).
 * Text search uses Search-a-licious, which is meant for search-as-you-type;
 * the legacy `cgi/search.pl` is not used. Limits: 10 search and 100 product
 * requests per minute, so callers debounce and cache. No account or key.
 */
class OpenFoodFactsApi : FoodDatabaseApi {

    override suspend fun search(text: String, romaniaOnly: Boolean, limit: Int): List<RemoteProduct> {
        val tokens = SearchText.tokens(text)
        if (tokens.isEmpty()) return emptyList()
        val query = tokens.joinToString(" AND ") + if (romaniaOnly) " AND countries:\"en:romania\"" else ""
        val url = "$SEARCH_URL?q=${encode(query)}&page_size=$limit&langs=ro,en&fields=$SEARCH_FIELDS"
        return OpenFoodFactsParser.parseSearch(get(url))
    }

    override suspend fun findByBarcode(barcode: String): RemoteProduct? {
        if (!SearchText.isBarcode(barcode)) return null
        val body = try {
            get("$PRODUCT_URL/$barcode.json?fields=$PRODUCT_FIELDS")
        } catch (e: FoodLookupException.Server) {
            // The product endpoint answers 404 for a barcode it does not know.
            if (e.code == HttpURLConnection.HTTP_NOT_FOUND) return null
            throw e
        }
        return OpenFoodFactsParser.parseProductResponse(body)
    }

    private suspend fun get(url: String): String = try {
        runInterruptible(Dispatchers.IO) { download(url) }
    } catch (e: FoodLookupException) {
        throw e
    } catch (e: IOException) {
        throw FoodLookupException.NoConnection(e)
    } catch (e: RuntimeException) {
        // Malformed JSON and unexpected structure.
        throw FoodLookupException.BadResponse(e)
    }

    private fun download(url: String): String {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = TIMEOUT_MS
            connection.readTimeout = TIMEOUT_MS
            connection.setRequestProperty("User-Agent", USER_AGENT)
            connection.setRequestProperty("Accept", "application/json")
            when (val code = connection.responseCode) {
                HttpURLConnection.HTTP_OK -> return connection.inputStream.bufferedReader().use { it.readText() }
                429 -> throw FoodLookupException.RateLimited()
                else -> throw FoodLookupException.Server(code)
            }
        } finally {
            connection.disconnect()
        }
    }

    private fun encode(value: String) = URLEncoder.encode(value, "UTF-8")

    private companion object {
        const val SEARCH_URL = "https://search.openfoodfacts.org/search"
        const val PRODUCT_URL = "https://world.openfoodfacts.org/api/v2/product"
        const val UNIT_FIELDS = "nutrition_data_per,product_quantity_unit"
        const val SEARCH_FIELDS = "code,product_name,generic_name,brands,countries,image_small_url,nutriments,$UNIT_FIELDS"
        const val PRODUCT_FIELDS = "code,product_name,generic_name,brands,countries_tags,image_front_small_url,nutriments,$UNIT_FIELDS"
        const val TIMEOUT_MS = 10_000


        // Open Food Facts asks apps to identify themselves; no personal data is included.
        const val USER_AGENT = "Caloriq/0.1 (Android food diary)"
    }
}
