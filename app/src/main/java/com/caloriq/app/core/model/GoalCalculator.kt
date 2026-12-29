package com.caloriq.app.core.model

import kotlin.math.roundToInt

enum class Sex { MALE, FEMALE }

/** Daily movement, with the usual multiplier applied to the resting energy. */
enum class ActivityLevel(val factor: Double) { SEDENTARY(1.2), LIGHT(1.375), MODERATE(1.55), ACTIVE(1.725) }

/** Calories added to (or taken from) what keeps the weight stable. */
enum class WeightGoal(val offsetKcal: Int) { LOSE(-500), MAINTAIN(0), GAIN(300) }

data class BodyProfile(
    val sex: Sex,
    val ageYears: Int,
    val heightCm: Double,
    val weightKg: Double,
    val activity: ActivityLevel,
    val goal: WeightGoal,
)

/**
 * Starting targets for an adult, estimated from body data: resting energy by
 * Mifflin-St Jeor, times the activity factor, plus the weight goal. Protein is
 * 1.6 g per kg, fat 30 % of the energy and carbohydrates the rest. An estimate,
 * not medical advice.
 */
object GoalCalculator {
    private const val PROTEIN_G_PER_KG = 1.6
    private const val FAT_SHARE = 0.30

    fun calculate(profile: BodyProfile): DailyGoals = with(profile) {
        val resting = 10 * weightKg + 6.25 * heightCm - 5 * ageYears + if (sex == Sex.MALE) 5 else -161
        // A deficit never goes below what the body uses at rest.
        val energy = maxOf(resting * activity.factor + goal.offsetKcal, resting)
        val fat = energy * FAT_SHARE / 9
        val protein = minOf(PROTEIN_G_PER_KG * weightKg, energy * (1 - FAT_SHARE) / 4)
        val carbs = (energy - protein * 4 - fat * 9) / 4
        DailyGoals(
            (energy / 10).roundToInt() * 10,
            protein.roundToInt(),
            maxOf(carbs, 0.0).roundToInt(),
            fat.roundToInt(),
        )
    }
}
