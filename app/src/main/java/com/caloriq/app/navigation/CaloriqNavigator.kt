package com.caloriq.app.navigation

import androidx.compose.runtime.Composable
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.Stable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.navigation3.runtime.NavBackStack
import androidx.navigation3.runtime.NavKey
import androidx.navigation3.runtime.rememberNavBackStack

/**
 * Owns the app's navigation state: one back stack per top-level tab.
 *
 * With Navigation 3 the back stack is plain observable state that we own,
 * so tab behaviour is explicit here rather than hidden in a NavController:
 *  - each tab keeps its own history when you switch away and back;
 *  - Back inside a tab pops that tab; Back at a tab's root returns to Today;
 *  - re-selecting the current tab pops it to its root.
 */
@Stable
class CaloriqNavigator internal constructor(
    private val currentTab: MutableState<TopLevelDestination>,
    private val backStacks: Map<TopLevelDestination, NavBackStack<NavKey>>,
) {
    val currentTopLevelDestination: TopLevelDestination
        get() = currentTab.value

    /** What [androidx.navigation3.ui.NavDisplay] renders: Today's stack, then the current tab's. */
    val backStack: List<NavKey>
        get() = buildList {
            val start = TopLevelDestination.START
            if (currentTab.value != start) addAll(backStacks.getValue(start))
            addAll(backStacks.getValue(currentTab.value))
        }

    fun navigateToTopLevel(destination: TopLevelDestination) {
        if (destination == currentTab.value) {
            val stack = backStacks.getValue(destination)
            while (stack.size > 1) stack.removeAt(stack.lastIndex)
        } else {
            currentTab.value = destination
        }
    }

    /** Push a (non top-level) destination onto the current tab. */
    fun navigate(route: NavKey) {
        backStacks.getValue(currentTab.value).add(route)
    }

    /** Swap the screen on top for [route], so that Back skips it. */
    fun replace(route: NavKey) {
        val stack = backStacks.getValue(currentTab.value)
        if (stack.size > 1) stack[stack.lastIndex] = route else stack.add(route)
    }

    fun goBack() {
        val stack = backStacks.getValue(currentTab.value)
        when {
            stack.size > 1 -> stack.removeAt(stack.lastIndex)
            currentTab.value != TopLevelDestination.START -> currentTab.value = TopLevelDestination.START
        }
    }
}

@Composable
fun rememberCaloriqNavigator(): CaloriqNavigator {
    val currentTab = rememberSaveable { mutableStateOf(TopLevelDestination.START) }
    val backStacks = TopLevelDestination.entries.associateWith { rememberNavBackStack(it.route) }
    return remember(currentTab, backStacks) { CaloriqNavigator(currentTab, backStacks) }
}
