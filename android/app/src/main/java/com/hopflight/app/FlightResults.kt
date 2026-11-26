package com.hopflight.app

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hopflight.app.planner.*
import com.hopflight.app.ui.theme.*

@Composable
fun FlightResults(state: SearchState, selected: Int, select: (Int) -> Unit, retry: () -> Unit, openMap: () -> Unit) {
    when (state) {
        SearchState.Searching -> Column(Modifier.fillMaxWidth().padding(32.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            CircularProgressIndicator()
            Spacer(Modifier.height(12.dp))
            Text("Searching flights…")
        }
        is SearchState.Failed -> Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(state.message, color = Ink)
            OutlinedButton(onClick = retry) { Text("Try again") }
        }
        is SearchState.Results -> LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            item {
                Text(if (state.items.isEmpty()) "No matching flights. Try another date or stop limit."
                    else "${state.items.size} " + if (state.items.size == 1) "itinerary" else "itineraries",
                    color = Muted, style = MaterialTheme.typography.labelLarge)
            }
            itemsIndexed(state.items) { index, itinerary ->
                ItineraryCard(itinerary, selected == index, { select(if (selected == index) -1 else index) }, openMap)
            }
        }
        SearchState.Idle -> Text("Choose your airports to search for flights.", modifier = Modifier.padding(20.dp))
    }
}

@Composable
private fun ItineraryCard(itinerary: Itinerary, expanded: Boolean, select: () -> Unit, openMap: () -> Unit) {
    Surface(shape = panelShape, border = BorderStroke(1.dp, if (expanded) Blue else Line)) {
        Column {
            Surface(onClick = select, color = if (expanded) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface) {
                Column(Modifier.fillMaxWidth().padding(15.dp)) {
                    Text(itinerary.route, color = Ink, fontWeight = FontWeight.Bold, fontSize = 17.sp)
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("${stopLabel(itinerary.legs.size - 1)} · ${duration(itinerary.minutes)}", color = Muted)
                        Text(itinerary.fare, color = Blue, fontWeight = FontWeight.Bold)
                    }
                    if (itinerary.separateAt != null) Text("Separate tickets", color = Muted)
                }
            }
            if (expanded) {
                Column(Modifier.padding(horizontal = 15.dp, vertical = 6.dp)) {
                    itinerary.legs.forEachIndexed { index, leg ->
                        if (index > 0) {
                            HorizontalDivider(color = Line)
                            val previous = itinerary.legs[index - 1].to
                            val stop = when {
                                previous.code != leg.from.code -> "Change airports · ${previous.code} → ${leg.from.code}"
                                index == itinerary.separateAt -> "Self-transfer at ${leg.from.code}"
                                else -> "Layover at ${leg.from.code}"
                            }
                            val time = itinerary.layovers.getOrNull(index - 1)?.let { " · ${duration(it)}" }.orEmpty()
                            Text(stop + time, color = Blue, style = MaterialTheme.typography.labelLarge, modifier = Modifier.padding(top = 9.dp))
                        }
                        FlightLeg(leg)
                    }
                    TextButton(onClick = openMap) {
                        Glyph(FlightIcon.Expand, size = 16.dp)
                        Spacer(Modifier.width(7.dp))
                        Text("View route map")
                    }
                }
            }
        }
    }
}

@Composable
private fun FlightLeg(leg: Leg) {
    val bold = SpanStyle(fontWeight = FontWeight.Bold)
    Column(Modifier.fillMaxWidth().padding(vertical = 9.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        if (leg.number.isNotBlank() || leg.operator.isNotBlank()) Text(buildAnnotatedString {
            withStyle(bold) { append(leg.number) }
            if (leg.operator.isNotBlank()) {
                append(if (leg.number.isBlank()) "Operated by " else " · Operated by ")
                withStyle(bold) { append(leg.operator) }
            }
        }, color = Ink)
        for ((airport, local) in listOf(leg.from to leg.departure, leg.to to leg.arrival)) {
            Text(buildAnnotatedString {
                withStyle(bold) { append(airport.code) }
                if (airport.name.isNotBlank()) append(" · ${airport.name}")
            }, color = Ink)
            Text(airportClock(local, airport.zone), style = MaterialTheme.typography.bodySmall, color = Muted)
        }
    }
}
