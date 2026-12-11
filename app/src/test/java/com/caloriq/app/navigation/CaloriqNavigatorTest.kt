package com.caloriq.app.navigation

import androidx.compose.runtime.mutableStateOf
import androidx.navigation3.runtime.NavBackStack
import androidx.navigation3.runtime.NavKey
import kotlinx.serialization.Serializable
import org.junit.Assert.assertEquals
import org.junit.Test

class CaloriqNavigatorTest {

    @Serializable
    private data object DetailRoute : NavKey

    private fun navigator() = CaloriqNavigator(
        currentTab = mutableStateOf(TopLevelDestination.START),
        backStacks = TopLevelDestination.entries.associateWith { NavBackStack(it.route) },
    )

    @Test
    fun startsOnToday() {
        val nav = navigator()
        assertEquals(TopLevelDestination.TODAY, nav.currentTopLevelDestination)
        assertEquals(listOf<NavKey>(TodayRoute), nav.backStack)
    }

    @Test
    fun switchingTabKeepsTodayUnderneath() {
        val nav = navigator()
        nav.navigateToTopLevel(TopLevelDestination.PROGRESS)
        assertEquals(listOf(TodayRoute, ProgressRoute), nav.backStack)
    }

    @Test
    fun backAtTabRootReturnsToToday() {
        val nav = navigator()
        nav.navigateToTopLevel(TopLevelDestination.SETTINGS)
        nav.goBack()
        assertEquals(TopLevelDestination.TODAY, nav.currentTopLevelDestination)
        assertEquals(listOf<NavKey>(TodayRoute), nav.backStack)
    }

    @Test
    fun tabsKeepTheirOwnHistory() {
        val nav = navigator()
        nav.navigateToTopLevel(TopLevelDestination.DIARY)
        nav.navigate(DetailRoute)
        nav.navigateToTopLevel(TopLevelDestination.PROGRESS)
        nav.navigateToTopLevel(TopLevelDestination.DIARY)
        assertEquals(listOf(TodayRoute, DiaryRoute, DetailRoute), nav.backStack)
    }

    @Test
    fun reselectingTabPopsToRoot() {
        val nav = navigator()
        nav.navigateToTopLevel(TopLevelDestination.DIARY)
        nav.navigate(DetailRoute)
        nav.navigateToTopLevel(TopLevelDestination.DIARY)
        assertEquals(listOf(TodayRoute, DiaryRoute), nav.backStack)
    }
}
