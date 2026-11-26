package com.hopflight.app.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

val Ink = Color(0xFF16384B)
val Muted = Color(0xFF516D7C)
val Blue = Color(0xFF076D99)
val Line = Color(0xFFCEDDE1)
val Paper = Color(0xFFF5F8F8)

private val colors = lightColorScheme(
    primary = Blue, onPrimary = Color.White, surface = Color.White, onSurface = Ink,
    onSurfaceVariant = Muted, background = Paper, onBackground = Ink, outline = Muted, outlineVariant = Line,
    primaryContainer = Color(0xFFDFEFF4), onPrimaryContainer = Ink,
)

@Composable
fun HopFlightTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = colors, content = content)
}
