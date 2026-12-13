package com.hzyazilim.novelis.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val LightColorScheme = lightColorScheme(
    primary = Gold,
    onPrimary = Color.White,
    secondary = GoldDark,
    onSecondary = Color.White,
    background = Paper,
    onBackground = Ink,
    surface = Color.White,
    onSurface = TextDark,
    surfaceVariant = Paper,
    onSurfaceVariant = Ink,
    outline = BorderColor
)

private val DarkColorScheme = darkColorScheme(
    primary = Gold,
    onPrimary = Ink,
    secondary = Gold,
    onSecondary = Ink,
    background = DarkBackground,
    onBackground = Color(0xFFF7F4EE),
    surface = DarkSurface,
    onSurface = Color(0xFFF7F4EE),
    surfaceVariant = DarkSurface,
    onSurfaceVariant = Color(0xFFEAE5DC),
    outline = Color(0xFF3D3A34)
)

@Composable
fun NovelisTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    val colorScheme = if (darkTheme) DarkColorScheme else LightColorScheme
    MaterialTheme(
        colorScheme = colorScheme,
        typography = NovelisTypography,
        content = content
    )
}
