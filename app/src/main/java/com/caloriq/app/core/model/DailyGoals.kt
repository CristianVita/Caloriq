package com.caloriq.app.core.model

/** What the user wants to eat in a day. Macro targets are optional, in grams. */
data class DailyGoals(val energyKcal: Int, val protein: Int?, val carbs: Int?, val fat: Int?)
