package com.caloriq.app.core.model

/** Where a moved or copied food goes: a meal that exists, or one to be created first. */
sealed interface MealTarget {
    data class Existing(val mealId: Long) : MealTarget

    data class New(val draft: MealDraft) : MealTarget
}
