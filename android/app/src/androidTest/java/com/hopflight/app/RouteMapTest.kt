package com.hopflight.app

import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import com.hopflight.app.planner.*
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import org.junit.Rule
import org.junit.Test

class RouteMapTest {
    @get:Rule val screen = createAndroidComposeRule<ComponentActivity>()

    private fun findMap(view: View): WebView? {
        if (view is WebView) return view
        if (view is ViewGroup) for (i in 0 until view.childCount) findMap(view.getChildAt(i))?.let { return it }
        return null
    }

    private fun evaluate(expression: String): String {
        val answer = CompletableFuture<String>()
        screen.activity.runOnUiThread {
            val map = checkNotNull(findMap(screen.activity.window.decorView))
            map.evaluateJavascript(expression) { answer.complete(it) }
        }
        return answer.get(5, TimeUnit.SECONDS)
    }

    @Test fun displaysTheWorldMapOnTheSearchScreen() {
        screen.setContent { com.hopflight.app.ui.theme.HopFlightTheme { FlightPlanner() } }
        screen.waitForIdle()
        val visibleWorld = """document.querySelector('#map')?.clientHeight > 100 &&
            document.querySelectorAll('.leaflet-offlineLand-pane svg path').length > 0"""
        screen.waitUntil(12000) { evaluate(visibleWorld) == "true" }
    }

    @Test fun redrawsTheSelectedItinerary() {
        val sea = Airport("SEA", latitude = 47.45, longitude = -122.31)
        val anc = Airport("ANC", latitude = 61.17, longitude = -150.00)
        val dut = Airport("DUT", latitude = 53.90, longitude = -166.54)
        fun leg(a: Airport, b: Airport) = Leg(a, b, "", "", "", "")
        val route = Itinerary(listOf(leg(sea, anc), leg(anc, dut)), 470, null, "HKD", listOf(95), null)
        val chosen = mutableStateOf<Itinerary?>(null)
        screen.setContent { RouteMap(FlightQuery(sea, dut), chosen.value, true, Modifier.fillMaxSize()) }
        screen.waitForIdle()
        val labels = "Array.from(document.querySelectorAll('.leaflet-tooltip'), t => t.textContent).join(' ')"
        screen.waitUntil(12000) { evaluate(labels) == "\"SEA DUT\"" }
        screen.runOnIdle { chosen.value = route }
        screen.waitUntil(5000) { evaluate(labels) == "\"SEA ANC DUT\"" }
    }
}
