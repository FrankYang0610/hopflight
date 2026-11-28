package com.hopflight.app.planner

import android.content.res.AssetManager
import android.util.JsonReader
import android.util.JsonToken
import java.io.IOException
import java.io.Reader
import java.text.Normalizer
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val accentMarks = Regex("\\p{M}+")
private fun fold(text: String) = Normalizer.normalize(text.lowercase(Locale.ROOT), Normalizer.Form.NFKD).replace(accentMarks, "")

class AirportDirectory(assets: AssetManager) {
    private val index by lazy {
        assets.open("airline_routes.json").bufferedReader().use(AirportIndex::read)
    }

    suspend fun suggestions(query: String): List<Airport> = withContext(Dispatchers.IO) { index.search(query) }
}

internal class AirportIndex private constructor(private val entries: List<Entry>) {
    private data class Entry(val airport: Airport, val country: String, val destinations: Int) {
        val city = fold(airport.city)
        val searchable = fold("${airport.code} ${airport.city} ${airport.name} $country")
    }

    fun search(query: String): List<Airport> {
        val term = fold(query.trim())
        if (term.length < 2) return emptyList()
        return entries.filter { term in it.searchable }
            .sortedWith(compareByDescending<Entry> { it.airport.code.equals(term, ignoreCase = true) }
                .thenByDescending { it.city == term }.thenByDescending { it.destinations }.thenBy { it.airport.code })
            .take(12).map { it.airport }
    }

    companion object {
        fun read(source: Reader): AirportIndex = JsonReader(source).use { json ->
            val entries = mutableListOf<Entry>()
            json.beginObject()
            while (json.hasNext()) entries += readEntry(json, json.nextName())
            json.endObject()
            if (entries.isEmpty()) throw IOException("Empty airport directory.")
            AirportIndex(entries)
        }

        private fun readEntry(json: JsonReader, code: String): Entry {
            var name = ""
            var city = ""
            var country = ""
            var zone = ""
            var latitude: Double? = null
            var longitude: Double? = null
            var destinations = 0
            json.beginObject()
            while (json.hasNext()) {
                val field = json.nextName()
                if (json.peek() == JsonToken.NULL) {
                    json.nextNull()
                    continue
                }
                when (field) {
                    "name" -> name = json.nextString()
                    "city_name" -> city = json.nextString()
                    "country" -> country = json.nextString()
                    "timezone" -> zone = json.nextString()
                    "latitude" -> latitude = json.nextString().toDoubleOrNull()
                    "longitude" -> longitude = json.nextString().toDoubleOrNull()
                    "routes" -> {
                        json.beginArray()
                        while (json.hasNext()) {
                            json.skipValue()
                            destinations++
                        }
                        json.endArray()
                    }
                    else -> json.skipValue()
                }
            }
            json.endObject()
            return Entry(Airport(code, name, city, zone, latitude, longitude), country, destinations)
        }
    }
}
