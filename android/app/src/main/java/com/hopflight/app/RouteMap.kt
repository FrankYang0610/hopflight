package com.hopflight.app

import android.content.Intent
import android.graphics.Color
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.viewinterop.AndroidView
import androidx.webkit.WebViewAssetLoader
import com.hopflight.app.planner.Airport
import com.hopflight.app.planner.FlightQuery
import com.hopflight.app.planner.Itinerary
import org.json.JSONArray
import org.json.JSONObject

private fun Airport.point() = JSONObject().put("iata_code", code).put("latitude", latitude).put("longitude", longitude)

private class MapView(context: android.content.Context, interactive: Boolean) : WebView(context) {
    private var loaded = false
    private var routeScript = ""
    init {
        setBackgroundColor(Color.rgb(169, 209, 223))
        val loader = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(context)).build()
        settings.javaScriptEnabled = true
        settings.allowContentAccess = false
        settings.allowFileAccess = false
        settings.userAgentString += " HopFlight/1.0 (Android; com.hopflight.app)"
        webChromeClient = WebChromeClient()
        webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? =
                loader.shouldInterceptRequest(request.url)?.apply {
                    if (request.url.path?.endsWith(".js") == true) mimeType = "text/javascript"
                }

            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (request.isForMainFrame && request.hasGesture() && request.url.host == "www.openstreetmap.org"
                    && request.url.scheme == "https") {
                    context.startActivity(Intent(Intent.ACTION_VIEW, request.url))
                }
                return true
            }
            override fun onPageFinished(view: WebView, url: String) {
                loaded = true
                resizeMap()
                evaluateJavascript(routeScript, null)
            }
        }
        val mode = if (interactive) "#interactive" else ""
        loadUrl("https://${WebViewAssetLoader.DEFAULT_DOMAIN}/assets/route-map.html$mode")
    }
    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        if (loaded) resizeMap()
    }
    private fun resizeMap() {
        val cssHeight = height / resources.displayMetrics.density
        evaluateJavascript("window.resizeRoute?.($cssHeight)", null)
    }
    fun show(script: String) {
        if (script == routeScript) return
        routeScript = script
        if (loaded) evaluateJavascript(script, null)
    }
}

@Composable
fun RouteMap(query: FlightQuery, itinerary: Itinerary?, interactive: Boolean, modifier: Modifier = Modifier) {
    val script = remember(query.from, query.to, itinerary) {
        val legs = JSONArray()
        if (itinerary != null) {
            itinerary.legs.forEach { legs.put(JSONArray().put(it.from.point()).put(it.to.point())) }
        } else if (query.from != null || query.to != null) {
            legs.put(JSONArray().put(query.from?.point() ?: JSONObject.NULL).put(query.to?.point() ?: JSONObject.NULL))
        }
        val mode = if (itinerary == null) "preview" else "live"
        "window.showRoute?.($legs, '$mode')"
    }
    AndroidView(factory = { MapView(it, interactive) }, modifier = modifier, onRelease = { it.destroy() }, update = { it.show(script) })
}
