package com.hopflight.app

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.hasSetTextAction
import com.hopflight.app.planner.*
import com.hopflight.app.ui.theme.HopFlightTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class FlightUiTest {
    @get:Rule val screen = createComposeRule()

    @Test fun editAndSwapAirportsAndOpenMap() {
        val airports = listOf(Airport("HKG", "Hong Kong International Airport", "Hong Kong"), Airport("DUT", "Unalaska", "Dutch Harbor"))
        screen.setContent { HopFlightTheme { FlightPlanner(findAirports = { query -> airports.filter { it.code.equals(query, true) } }) } }
        fun pick(label: String, code: String, name: String) {
            screen.onNodeWithText(label).performClick()
            screen.onNode(hasSetTextAction()).performTextInput(code)
            screen.waitUntil(5000) { screen.onAllNodes(androidx.compose.ui.test.hasText(name)).fetchSemanticsNodes().isNotEmpty() }
            screen.onNodeWithText(name).performClick()
        }
        pick("From", "hkg", "Hong Kong International Airport")
        pick("To", "dut", "Unalaska")
        screen.onNodeWithContentDescription("Swap airports").performClick()
        screen.onNodeWithText("Hong Kong · HKG").assertIsDisplayed()
        screen.onNodeWithText("4 stops").performScrollTo().performClick()
        screen.onNodeWithText("Nonstop").performClick()
        screen.onNodeWithText("Nonstop").assertIsDisplayed()
        screen.onNodeWithText("Route map").performScrollTo().performClick()
        screen.onNodeWithContentDescription("Back").performClick()
        screen.onNodeWithText("Find flights").assertIsDisplayed()
    }

    @Test fun showsLocalClocksTransfersAndSelectedMapAction() {
        val hkg = Airport("HKG", "Hong Kong International Airport", zone = "Asia/Hong_Kong")
        val sea = Airport("SEA", "Seattle–Tacoma International Airport", zone = "America/Los_Angeles")
        val anc = Airport("ANC", "Ted Stevens Anchorage International Airport", zone = "America/Anchorage")
        val flights = listOf(
            Leg(hkg, sea, "2027-03-02T09:10:00", "2027-03-02T06:00:00", "XX 1", "Example Air"),
            Leg(sea, anc, "2027-03-02T08:15:00", "2027-03-02T11:00:00", "XX 2", "Example Air"),
        )
        val route = Itinerary(flights, 1130, 9500, "HKD", listOf(135), 1)
        var mapOpened = false
        screen.setContent { HopFlightTheme { FlightResults(SearchState.Results(listOf(route)), 0, {}, {}, { mapOpened = true }) } }
        screen.onNodeWithText("HKD 9,500").assertIsDisplayed()
        screen.onNodeWithText("Self-transfer at SEA · 2h 15m").performScrollTo().assertIsDisplayed()
        screen.onNodeWithText("03/02/2027 09:10 (Asia/Hong_Kong GMT+08:00)").performScrollTo().assertIsDisplayed()
        screen.onNodeWithText("View route map").performScrollTo().performClick()
        screen.runOnIdle { assertEquals(true, mapOpened) }
    }
}
