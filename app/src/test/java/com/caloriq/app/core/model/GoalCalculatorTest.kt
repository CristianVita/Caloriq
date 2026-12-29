package com.caloriq.app.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class GoalCalculatorTest {

    private val man = BodyProfile(Sex.MALE, 30, 180.0, 80.0, ActivityLevel.SEDENTARY, WeightGoal.MAINTAIN)

    @Test
    fun followsMifflinStJeor() {
        // Resting: 800 + 1125 - 150 + 5 = 1780; times 1.2 = 2136.
        assertEquals(DailyGoals(2140, 128, 246, 71), GoalCalculator.calculate(man))
        // A woman of the same size rests at 1614.
        assertEquals(1940, GoalCalculator.calculate(man.copy(sex = Sex.FEMALE)).energyKcal)
    }

    @Test
    fun deficitNeverGoesBelowRestingEnergy() {
        assertEquals(1780, GoalCalculator.calculate(man.copy(goal = WeightGoal.LOSE)).energyKcal)
    }

    @Test
    fun macrosAddUpToTheEnergy() {
        for (activity in ActivityLevel.entries) {
            for (goal in WeightGoal.entries) {
                val g = GoalCalculator.calculate(man.copy(activity = activity, goal = goal, weightKg = 120.0))
                val fromMacros = g.protein!! * 4 + g.carbs!! * 4 + g.fat!! * 9
                assertTrue("$activity $goal $g", fromMacros in g.energyKcal - 20..g.energyKcal + 20)
            }
        }
    }
}
