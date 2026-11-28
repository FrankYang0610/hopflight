package com.hopflight.app

import android.app.Application
import com.google.firebase.appcheck.FirebaseAppCheck
import com.hopflight.app.planner.AirportDirectory

class HopFlightApplication : Application() {
    val airportDirectory by lazy { AirportDirectory(assets) }

    override fun onCreate() {
        super.onCreate()
        FirebaseAppCheck.getInstance().installAppCheckProviderFactory(appCheckProviderFactory())
    }
}
