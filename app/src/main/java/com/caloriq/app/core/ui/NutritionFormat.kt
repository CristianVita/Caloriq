package com.caloriq.app.core.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.caloriq.app.R
import com.caloriq.app.core.model.MeasureUnit
import com.caloriq.app.core.model.NutrientTotal
import java.text.DecimalFormat
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import kotlin.math.roundToInt

/** Display formatting for nutrition values. Unknown values are shown as "—", never as 0. */
object NutritionFormat {
    fun kcal(value: Double): String = value.roundToInt().toString()

    /** Grams with at most one decimal, in the device locale. */
    fun grams(value: Double): String = DecimalFormat("0.#").format(value)

    fun time(value: LocalTime): String =
        value.format(DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT))
}

@Composable
fun formatKcal(value: Double?): String =
    if (value == null) stringResource(R.string.value_unknown)
    else stringResource(R.string.value_kcal, NutritionFormat.kcal(value))

@Composable
fun formatGrams(value: Double?): String =
    if (value == null) stringResource(R.string.value_unknown)
    else stringResource(R.string.value_g, NutritionFormat.grams(value))

/** A total; prefixed with "≥" when some items had an unknown value. */
@Composable
fun formatTotal(total: NutrientTotal, format: @Composable (Double?) -> String): String {
    val text = format(total.value)
    return if (total.value != null && !total.isComplete) stringResource(R.string.value_at_least, text) else text
}

/** An amount with its unit ("200 g", "250 ml"). */
@Composable
fun formatAmount(value: Double, unit: MeasureUnit): String = stringResource(
    if (unit == MeasureUnit.GRAM) R.string.value_g else R.string.value_ml,
    NutritionFormat.grams(value),
)

@Composable
fun unitSymbol(unit: MeasureUnit): String =
    stringResource(if (unit == MeasureUnit.GRAM) R.string.unit_g else R.string.unit_ml)
