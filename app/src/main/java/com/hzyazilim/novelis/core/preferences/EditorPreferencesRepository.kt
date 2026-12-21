package com.hzyazilim.novelis.core.preferences

import android.content.Context
import android.content.SharedPreferences
import com.hzyazilim.novelis.ui.screens.EditorFontOption
import com.hzyazilim.novelis.ui.screens.EditorStyleTheme
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

data class EditorSettings(
    val theme: EditorStyleTheme = EditorStyleTheme.DARK_VELVET,
    val font: EditorFontOption = EditorFontOption.SERIF,
    val fontSize: Int = 18,
    val targetWordCount: Int = 1000
)

class EditorPreferencesRepository(context: Context) {
    private val prefs: SharedPreferences = context.getSharedPreferences("novelis_editor_prefs", Context.MODE_PRIVATE)

    private val _settingsState = MutableStateFlow(loadSettings())
    val settingsState: StateFlow<EditorSettings> = _settingsState.asStateFlow()

    private fun loadSettings(): EditorSettings {
        val themeStr = prefs.getString(KEY_THEME, EditorStyleTheme.DARK_VELVET.name)
        val fontStr = prefs.getString(KEY_FONT, EditorFontOption.SERIF.name)

        val theme = try {
            EditorStyleTheme.valueOf(themeStr ?: EditorStyleTheme.DARK_VELVET.name)
        } catch (e: Exception) {
            EditorStyleTheme.DARK_VELVET
        }

        val font = try {
            EditorFontOption.valueOf(fontStr ?: EditorFontOption.SERIF.name)
        } catch (e: Exception) {
            EditorFontOption.SERIF
        }

        return EditorSettings(
            theme = theme,
            font = font,
            fontSize = prefs.getInt(KEY_FONT_SIZE, 18),
            targetWordCount = prefs.getInt(KEY_TARGET_WORDS, 1000)
        )
    }

    fun updateTheme(theme: EditorStyleTheme) {
        prefs.edit().putString(KEY_THEME, theme.name).apply()
        _settingsState.value = loadSettings()
    }

    fun updateFont(font: EditorFontOption) {
        prefs.edit().putString(KEY_FONT, font.name).apply()
        _settingsState.value = loadSettings()
    }

    fun updateFontSize(size: Int) {
        prefs.edit().putInt(KEY_FONT_SIZE, size).apply()
        _settingsState.value = loadSettings()
    }

    fun updateTargetWordCount(target: Int) {
        prefs.edit().putInt(KEY_TARGET_WORDS, target).apply()
        _settingsState.value = loadSettings()
    }

    companion object {
        private const val KEY_THEME = "editor_theme"
        private const val KEY_FONT = "editor_font"
        private const val KEY_FONT_SIZE = "editor_font_size"
        private const val KEY_TARGET_WORDS = "editor_target_words"
    }
}
