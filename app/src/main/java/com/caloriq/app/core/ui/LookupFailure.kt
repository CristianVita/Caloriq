package com.caloriq.app.core.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.caloriq.app.R
import com.caloriq.app.core.model.FoodLookupException

/** User-facing reason an online lookup did not produce a result. */
enum class LookupFailure { OFFLINE, RATE_LIMITED, SERVICE, NOT_FOUND }

fun FoodLookupException.toFailure(): LookupFailure = when (this) {
    is FoodLookupException.NoConnection -> LookupFailure.OFFLINE
    is FoodLookupException.RateLimited -> LookupFailure.RATE_LIMITED
    is FoodLookupException.Server, is FoodLookupException.BadResponse -> LookupFailure.SERVICE
}

@Composable
fun LookupFailure.message(): String = stringResource(
    when (this) {
        LookupFailure.OFFLINE -> R.string.lookup_offline
        LookupFailure.RATE_LIMITED -> R.string.lookup_rate_limited
        LookupFailure.SERVICE -> R.string.lookup_service_error
        LookupFailure.NOT_FOUND -> R.string.lookup_not_found
    },
)
