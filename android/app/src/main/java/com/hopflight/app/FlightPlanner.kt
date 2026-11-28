package com.hopflight.app

import android.app.DatePickerDialog
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.hopflight.app.planner.*
import com.hopflight.app.ui.theme.*
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

internal val panelShape = RoundedCornerShape(16.dp)
private enum class Page { Search, Results, Map }
private enum class Picker { From, To, Adults, Stops, Cabin }

@Composable
fun FlightPlanner(
    model: PlannerViewModel = viewModel(),
    findAirports: suspend (String) -> List<Airport> = (LocalContext.current.applicationContext as HopFlightApplication).airportDirectory::suggestions
) {
    val query = model.query
    var page by rememberSaveable { mutableStateOf(Page.Search) }
    var beforeMap by rememberSaveable { mutableStateOf(Page.Search) }
    var picker by rememberSaveable { mutableStateOf<Picker?>(null) }
    val results = (model.state as? SearchState.Results)?.items.orEmpty()
    val selected = results.getOrNull(model.selected)
    val context = LocalContext.current
    val mapHeight = (LocalConfiguration.current.screenHeightDp * 0.32f).coerceIn(140f, 330f).dp
    fun back() { page = if (page == Page.Map) beforeMap else Page.Search }
    fun openMap() {
        beforeMap = page
        page = Page.Map
    }
    BackHandler(page != Page.Search && picker == null) { back() }

    Column(Modifier.fillMaxSize().background(Paper).safeDrawingPadding().imePadding()) {
        if (page == Page.Search) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                Image(painterResource(R.drawable.hopflight_brand), contentDescription = null, modifier = Modifier.size(36.dp))
                Spacer(Modifier.width(9.dp))
                Text("HopFlight", fontSize = 22.sp, fontWeight = FontWeight.Bold, letterSpacing = (-0.7).sp, color = Ink)
            }
        } else {
            Row(Modifier.fillMaxWidth().heightIn(min = 54.dp).padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClick = { back() }, modifier = Modifier.semantics { contentDescription = "Back" }) { Glyph(FlightIcon.Back) }
                Text(if (page == Page.Map) "Route map" else "Flight results", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            }
        }

        when (page) {
            Page.Map -> RouteMap(query, selected, true, Modifier.fillMaxSize())
            Page.Results -> FlightResults(model.state, model.selected, model::select, model::search, ::openMap)
            Page.Search -> Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 18.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(Modifier.fillMaxWidth().height(mapHeight).clip(panelShape).border(1.dp, Line, panelShape)) {
                    RouteMap(query, selected, false, Modifier.fillMaxSize())
                    Surface(onClick = ::openMap, shape = RoundedCornerShape(10.dp), color = Color.White,
                        modifier = Modifier.align(Alignment.TopEnd).padding(8.dp)) {
                        Row(Modifier.padding(horizontal = 11.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                            Glyph(FlightIcon.Expand, size = 15.dp)
                            Spacer(Modifier.width(6.dp))
                            Text("Route map", color = Ink, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        }
                    }
                }
                Row(Modifier.fillMaxWidth().padding(top = 2.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Find flights", fontWeight = FontWeight.Bold, color = Ink, fontSize = 30.sp, letterSpacing = (-0.9).sp, modifier = Modifier.weight(1f))
                    Text("One-way", color = Muted, style = MaterialTheme.typography.labelLarge)
                }
                Surface(shape = panelShape, border = androidx.compose.foundation.BorderStroke(1.dp, Line)) {
                    Box {
                        Column {
                            PlaceRow("From", query.from) { picker = Picker.From }
                            HorizontalDivider(Modifier.padding(start = 18.dp, end = 62.dp), color = Line)
                            PlaceRow("To", query.to) { picker = Picker.To }
                        }
                        IconButton(onClick = { model.edit(query.copy(from = query.to, to = query.from)) },
                            modifier = Modifier.align(Alignment.CenterEnd).padding(end = 10.dp).semantics { contentDescription = "Swap airports" }) {
                            Box(Modifier.size(36.dp).background(Paper, CircleShape).border(1.dp, Line, CircleShape), contentAlignment = Alignment.Center) {
                                Glyph(FlightIcon.Swap, size = 18.dp)
                            }
                        }
                    }
                }
                val dateText = query.date.format(DateTimeFormatter.ofPattern("MM/dd/yyyy", Locale.US))
                val dateClick = {
                    val date = query.date
                    DatePickerDialog(context, { _, y, m, d -> model.edit(query.copy(date = LocalDate.of(y, m + 1, d))) },
                        date.year, date.monthValue - 1, date.dayOfMonth).apply {
                        datePicker.minDate = LocalDate.now().atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
                    }.show()
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OptionCell("Departure", dateText, FlightIcon.Calendar, Modifier.weight(1f), dateClick)
                    OptionCell("Travelers", "${query.adults} " + if (query.adults == 1) "adult" else "adults", FlightIcon.People,
                        Modifier.weight(1f)) { picker = Picker.Adults }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OptionCell("Cabin", query.cabin.label, FlightIcon.Cabin, Modifier.weight(1f)) { picker = Picker.Cabin }
                    OptionCell("Max. stops", stopLabel(query.stops), FlightIcon.Stops, Modifier.weight(1f)) { picker = Picker.Stops }
                }
                Button(onClick = {
                    when {
                        query.from == null -> picker = Picker.From
                        query.to == null -> picker = Picker.To
                        query.ready -> {
                            model.search()
                            page = Page.Results
                        }
                    }
                }, enabled = query.from == null || query.to == null || query.ready, shape = panelShape,
                    modifier = Modifier.fillMaxWidth().heightIn(min = 54.dp)) {
                    Glyph(FlightIcon.Search, Color.White, 19.dp)
                    Spacer(Modifier.width(10.dp))
                    Text("Search flights", fontSize = 16.sp, fontWeight = FontWeight.SemiBold)
                }
                if (query.from != null && query.to != null && !query.ready) Text("Choose two different airports.", color = MaterialTheme.colorScheme.error)
                Spacer(Modifier.height(4.dp))
            }
        }
    }

    val close = { picker = null }
    when (picker) {
        Picker.From, Picker.To -> {
            val from = picker == Picker.From
            AirportPicker(if (from) "Flying from" else "Flying to", close, findAirports) {
                model.edit(if (from) query.copy(from = it) else query.copy(to = it))
                close()
            }
        }
        Picker.Adults -> ChoiceSheet("Travelers", (1..9).map { "$it " + if (it == 1) "adult" else "adults" }, query.adults - 1, close) {
            model.edit(query.copy(adults = it + 1))
            close()
        }
        Picker.Stops -> ChoiceSheet("Maximum stops", (0..6).map(::stopLabel), query.stops, close) {
            model.edit(query.copy(stops = it))
            close()
        }
        Picker.Cabin -> ChoiceSheet("Cabin class", Cabin.entries.map { it.label }, query.cabin.ordinal, close) {
            model.edit(query.copy(cabin = Cabin.entries[it]))
            close()
        }
        null -> Unit
    }
}

fun stopLabel(count: Int) = when (count) {
    0 -> "Nonstop"
    1 -> "1 stop"
    else -> "$count stops"
}

@Composable
private fun PlaceRow(label: String, airport: Airport?, click: () -> Unit) {
    Column(Modifier.fillMaxWidth().clickable(onClick = click).padding(start = 18.dp, end = 67.dp, top = 10.dp, bottom = 10.dp)) {
        Text(label, color = Muted, style = MaterialTheme.typography.labelMedium)
        val name = airport?.let { if (it.label == it.code) it.code else "${it.label} · ${it.code}" }
        Text(name ?: "City or airport", color = if (airport == null) Muted else Ink, fontWeight = FontWeight.Medium,
            fontSize = 19.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun OptionCell(label: String, value: String, icon: FlightIcon, modifier: Modifier, click: () -> Unit) {
    Surface(onClick = click, modifier = modifier, shape = panelShape, border = androidx.compose.foundation.BorderStroke(1.dp, Line)) {
        Row(Modifier.padding(horizontal = 13.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            Glyph(icon, size = 19.dp)
            Column(Modifier.padding(start = 9.dp)) {
                Text(label, color = Muted, style = MaterialTheme.typography.labelMedium)
                Text(value, color = Ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}
