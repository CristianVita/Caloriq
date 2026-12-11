package com.caloriq.app.core.model

/** A product found in the online food database, before it is saved locally. */
data class RemoteProduct(
    val barcode: String,
    val name: String,
    val brand: String?,
    val imageUrl: String?,
    /** Per 100 g (100 ml for liquids); `null` nutrients are not provided by the database. */
    val per100g: NutritionFacts,
    val sellsInRomania: Boolean,
)

/** Why an online lookup failed; local data keeps working in every case. */
sealed class FoodLookupException(message: String? = null, cause: Throwable? = null) : Exception(message, cause) {
    class NoConnection(cause: Throwable) : FoodLookupException(cause = cause)
    class RateLimited : FoodLookupException()
    class Server(val code: Int) : FoodLookupException("HTTP $code")
    class BadResponse(cause: Throwable) : FoodLookupException(cause = cause)
}
