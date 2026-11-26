package com.hopflight.app.planner

import android.util.JsonReader
import android.util.JsonToken
import java.io.IOException
import java.io.Reader
import java.text.Normalizer
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request

private const val CATALOG_URL = "https://raw.githubusercontent.com/Jonty/airline-route-data/HEAD/airline_routes.json"
private val accentMarks = Regex("\\p{M}+")
private fun fold(text: String) = Normalizer.normalize(text.lowercase(Locale.ROOT), Normalizer.Form.NFKD).replace(accentMarks, "")

object AirportDirectory {
    private val client = OkHttpClient()
    private val index by lazy {
        val request = Request.Builder().url(CATALOG_URL).build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) throw IOException("Airport directory returned HTTP ${response.code}.")
            val body = response.body ?: throw IOException("Empty airport directory.")
            AirportIndex.read(body.charStream())
        }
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
