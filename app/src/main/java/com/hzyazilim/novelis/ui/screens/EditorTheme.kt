package com.hzyazilim.novelis.ui.screens

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import com.hzyazilim.novelis.ui.theme.EditorDarkVelvetBg
import com.hzyazilim.novelis.ui.theme.EditorDarkVelvetText
import com.hzyazilim.novelis.ui.theme.EditorMidnightBg
import com.hzyazilim.novelis.ui.theme.EditorMidnightText
import com.hzyazilim.novelis.ui.theme.EditorPaperBg
import com.hzyazilim.novelis.ui.theme.EditorPaperText
import com.hzyazilim.novelis.ui.theme.EditorSepiaBg
import com.hzyazilim.novelis.ui.theme.EditorSepiaText

enum class EditorStyleTheme(
    val title: String,
    val backgroundColor: Color,
    val textColor: Color,
    val toolbarColor: Color
) {
    DARK_VELVET(
        title = "Siyahımsı (Kadife)",
        backgroundColor = EditorDarkVelvetBg,
        textColor = EditorDarkVelvetText,
        toolbarColor = Color(0xFF242320)
    ),
    CLASSIC_PAPER(
        title = "Klasik Kağıt",
        backgroundColor = EditorPaperBg,
        textColor = EditorPaperText,
        toolbarColor = Color(0xFFEFECE4)
    ),
    WARM_SEPIA(
        title = "Sıcak Sepya",
        backgroundColor = EditorSepiaBg,
        textColor = EditorSepiaText,
        toolbarColor = Color(0xFFE8DEC9)
    ),
    MIDNIGHT(
        title = "Gece Siyahı",
        backgroundColor = EditorMidnightBg,
        textColor = EditorMidnightText,
        toolbarColor = Color(0xFF1C1C1C)
    )
}

enum class EditorFontOption(
    val title: String,
    val fontFamily: FontFamily
) {
    SERIF("Edebi (Serif)", FontFamily.Serif),
    SANS("Modern (Sans)", FontFamily.SansSerif),
    MONO("Daktilo (Mono)", FontFamily.Monospace)
}
