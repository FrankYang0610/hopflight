package com.hopflight.app

import android.app.Application
import com.google.firebase.appcheck.FirebaseAppCheck

class HopFlightApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        FirebaseAppCheck.getInstance().installAppCheckProviderFactory(appCheckProviderFactory())
    }
}
