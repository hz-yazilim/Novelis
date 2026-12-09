package com.hzyazilim.novelis.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val Ink = Color(0xFF171717)
private val Paper = Color(0xFFF7F5F0)
private val Gold = Color(0xFFC5A46D)
private val DarkSurface = Color(0xFF242321)
private val LightSurface = Color(0xFFFFFFFF)

private val DarkColors = darkColorScheme(
    primary = Gold,
    onPrimary = Ink,
    secondary = Gold,
    background = Ink,
    onBackground = Color(0xFFF3F0E9),
    surface = DarkSurface,
    onSurface = Color(0xFFF3F0E9),
    surfaceVariant = Color(0xFF302E2A),
    onSurfaceVariant = Color(0xFFC5C0B6)
)

private val LightColors = lightColorScheme(
    primary = Color(0xFF765B32),
    onPrimary = Color.White,
    secondary = Color(0xFF8A6A3D),
    background = Paper,
    onBackground = Ink,
    surface = LightSurface,
    onSurface = Ink,
    surfaceVariant = Color(0xFFECE7DD),
    onSurfaceVariant = Color(0xFF625D54)
)

@Composable
fun NovelisTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = if (darkTheme) DarkColors else LightColors,
        typography = NovelisTypography,
        content = content
    )
}
