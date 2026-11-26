package com.hopflight.app

import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory

internal fun appCheckProviderFactory() = PlayIntegrityAppCheckProviderFactory.getInstance()
