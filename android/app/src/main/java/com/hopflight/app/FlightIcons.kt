package com.hopflight.app

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.hopflight.app.ui.theme.Blue

enum class FlightIcon(val path: String) {
    Swap("M8 19 V5 M4 9 L8 5 L12 9 M16 5 V19 M12 15 L16 19 L20 15"),
    Calendar("M4 6 H20 V20 H4 Z M8 3 V8 M16 3 V8 M4 11 H20"),
    People("M8 12 A3 3 0 1 1 8 6 A3 3 0 1 1 8 12 M2 20 V18 Q2 14 8 14 Q14 14 14 18 V20 M16 6 Q21 7 18 12 M17 15 Q22 15 22 20"),
    Stops("M3 18 H8 V7 H16 V18 H21 M3 16 V20 M21 16 V20"),
    Cabin("M6 3 L8 13 H17 Q20 13 20 16 H8 Q6 16 5 14 L3 5 M8 16 L6 21 M17 16 L19 21"),
    Expand("M4 10 V4 H10 M14 4 H20 V10 M20 14 V20 H14 M10 20 H4 V14"),
    Back("M19 12 H5 M11 6 L5 12 L11 18"),
    Arrow("M4 12 H20 M14 6 L20 12 L14 18"),
    Chevron("M9 6 L15 12 L9 18"),
    Search("M10 17 A7 7 0 1 1 10 3 A7 7 0 1 1 10 17 M15 15 L21 21"),
    Check("M4 12 L10 18 L21 6")
}

@Composable
fun Glyph(icon: FlightIcon, color: Color = Blue, size: Dp = 22.dp) {
    val path = remember(icon) { PathParser().parsePathString(icon.path).toPath() }
    Canvas(Modifier.size(size)) {
        scale(this.size.width / 24f, this.size.height / 24f, androidx.compose.ui.geometry.Offset.Zero) {
            drawPath(path, color, style = Stroke(width = 1.7f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
    }
}
