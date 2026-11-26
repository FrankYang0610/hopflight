package com.hopflight.app.planner

import java.io.IOException
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.suspendCancellableCoroutine
import okhttp3.Call
import okhttp3.Callback
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONArray
import org.json.JSONObject

private fun JSONObject.text(key: String) = if (isNull(key)) "" else getString(key)
private fun JSONArray.objects() = (0 until length()).map(::getJSONObject)

private fun JSONObject.airport(code: String = getString("iata_code")) = Airport(
    code, text("name"), text("city_name"), text("time_zone"),
    optDouble("latitude").takeIf { it.isFinite() }, optDouble("longitude").takeIf { it.isFinite() },
)

object PlannerApi {
    private val base = "https://hopflight-api-411750161516.asia-east2.run.app/api/v1/planner/"
    private val client = OkHttpClient.Builder().readTimeout(400, TimeUnit.SECONDS).followRedirects(false).build()

    suspend fun search(query: FlightQuery): List<Itinerary> {
        val body = JSONObject().put("origin", query.from!!.code).put("destination", query.to!!.code)
            .put("departure_date", query.date.toString()).put("adults", query.adults)
            .put("cabin_class", query.cabin.apiValue).put("max_connections", query.stops)
        val post = Request.Builder().url(base + "routes").post(body.toString().toRequestBody("application/json".toMediaType())).build()
        return readItineraries(request(post))
    }

    private suspend fun request(request: Request): JSONObject = suspendCancellableCoroutine { result ->
        val call = client.newCall(request)
        result.invokeOnCancellation { call.cancel() }
        call.enqueue(object : Callback {
            override fun onFailure(call: Call, e: IOException) {
                if (result.isActive) result.resumeWithException(IOException("Could not reach the flight service."))
            }
            override fun onResponse(call: Call, response: Response) {
                try {
                    response.use {
                        if (it.code == 401 || it.code == 403) throw IOException("The flight service requires authorized app access.")
                        val text = it.body?.string().orEmpty()
                        if (!it.isSuccessful) {
                            val detail = runCatching { JSONObject(text).opt("detail") as? String }.getOrNull()
                            throw IOException(detail ?: "Flight service returned HTTP ${it.code}.")
                        }
                        result.resume(JSONObject(text))
                    }
                } catch (error: Exception) {
                    if (result.isActive) result.resumeWithException(error)
                }
            }
        })
    }
}

internal fun readItineraries(data: JSONObject): List<Itinerary> {
    val places = data.getJSONObject("places")
    fun airport(code: String, name: String): Airport {
        val place = places.optJSONObject(code)?.airport(code) ?: Airport(code)
        return if (name.isEmpty()) place else place.copy(name = name)
    }
    return data.getJSONArray("itineraries").objects().map { item ->
        val legs = item.getJSONArray("flights").objects().map { leg ->
            Leg(airport(leg.getString("origin"), leg.text("origin_name")), airport(leg.getString("destination"), leg.text("destination_name")),
                leg.getString("departure_local"), leg.getString("arrival_local"), leg.text("number"),
                leg.text("operating_airline").ifBlank { leg.text("airline") })
        }
        val stops = item.getJSONArray("layover_minutes")
        Itinerary(legs, item.getInt("elapsed_minutes"), if (item.isNull("total")) null else item.getInt("total"),
            item.getString("currency"), (0 until stops.length()).map { if (stops.isNull(it)) null else stops.getInt(it) },
            if (item.isNull("separate_at")) null else item.getInt("separate_at"))
    }
}
