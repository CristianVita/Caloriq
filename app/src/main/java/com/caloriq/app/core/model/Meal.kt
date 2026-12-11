package com.caloriq.app.core.model

/** A meal slot (Breakfast, Snack, …). The number of meals is not limited. */
data class Meal(
    val id: Long,
    val name: String,
    val sortOrder: Int,
)
