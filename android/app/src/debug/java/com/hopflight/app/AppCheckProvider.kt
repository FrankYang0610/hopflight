package com.hopflight.app

import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory

internal fun appCheckProviderFactory() = DebugAppCheckProviderFactory.getInstance()
