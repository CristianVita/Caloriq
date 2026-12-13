package com.caloriq.app.core.model

/**
 * Mass or volume. The two are never interchangeable: going from one to the
 * other needs the product's density.
 *
 * As a food's *reference unit* it says whether nutrients are given per 100 g
 * or per 100 ml.
 */
enum class MeasureUnit { GRAM, MILLILITER }

/**
 * [quantity] (in [unit]) expressed in the reference unit [basis] of a
 * nutrition declaration. Null when a conversion is needed and no positive
 * [densityGPerMl] is known.
 */
fun amountInBasis(quantity: Double, unit: MeasureUnit, basis: MeasureUnit, densityGPerMl: Double?): Double? {
    if (unit == basis) return quantity
    val density = densityGPerMl?.takeIf { it > 0 } ?: return null
    return if (basis == MeasureUnit.MILLILITER) quantity / density else quantity * density
}
