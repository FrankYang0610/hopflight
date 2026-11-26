package com.hopflight.app.planner

import java.text.NumberFormat
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

data class Airport(
    val code: String,
    val name: String = "",
    val city: String = "",
    val zone: String = "",
    val latitude: Double? = null,
    val longitude: Double? = null,
) {
    val label get() = city.ifBlank { name.ifBlank { code } }
}

enum class Cabin(val label: String, val apiValue: String) {
    Economy("Economy", "economy"), Premium("Premium economy", "premium_economy"),
    Business("Business", "business"), First("First", "first")
}

data class FlightQuery(
    val from: Airport? = null,
    val to: Airport? = null,
    val date: LocalDate = LocalDate.now().plusDays(1),
    val adults: Int = 1,
    val stops: Int = 4,
    val cabin: Cabin = Cabin.Economy,
) {
    val ready get() = from != null && to != null && !from.code.equals(to.code, ignoreCase = true)
}

data class Leg(val from: Airport, val to: Airport, val departure: String, val arrival: String, val number: String, val operator: String)

data class Itinerary(
    val legs: List<Leg>, val minutes: Int, val price: Int?, val currency: String,
    val layovers: List<Int?>, val separateAt: Int?,
) {
    val route get() = buildList {
        legs.forEachIndexed { index, leg ->
            if (index == 0 || legs[index - 1].to.code != leg.from.code) add(leg.from.code)
            add(leg.to.code)
        }
    }.joinToString(" → ")
    val fare get() = price?.let { "$currency ${NumberFormat.getIntegerInstance(Locale.US).format(it)}" } ?: "Price unavailable"
}

fun duration(minutes: Int): String = listOfNotNull(
    (minutes / 60).takeIf { it > 0 }?.let { "${it}h" },
    (minutes % 60).takeIf { it > 0 || minutes == 0 }?.let { "${it}m" },
).joinToString(" ")

private val clockFormat = DateTimeFormatter.ofPattern("MM/dd/yyyy HH:mm", Locale.US)

fun airportClock(value: String, zone: String): String {
    val local = LocalDateTime.parse(value)
    val offsets = if (zone.isBlank()) emptyList() else runCatching {
        ZoneId.of(zone).rules.getValidOffsets(local).map { "GMT" + if (it.totalSeconds == 0) "+00:00" else it.id }
    }.getOrDefault(emptyList())
    val label = listOf(zone, offsets.joinToString(" / ")).filter { it.isNotBlank() }.joinToString(" ")
    return "${clockFormat.format(local)} (${label.ifBlank { "time zone unavailable" }})"
}
