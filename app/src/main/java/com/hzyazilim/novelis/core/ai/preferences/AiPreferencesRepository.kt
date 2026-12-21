package com.hzyazilim.novelis.core.ai.preferences

import android.content.Context
import android.content.SharedPreferences
import com.hzyazilim.novelis.core.ai.model.AiProvider
import com.hzyazilim.novelis.core.ai.model.AiSettings
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

class AiPreferencesRepository(context: Context) {
    private val prefs: SharedPreferences = context.getSharedPreferences("novelis_ai_settings", Context.MODE_PRIVATE)

    private val _settingsState = MutableStateFlow(loadSettings())
    val settingsState: StateFlow<AiSettings> = _settingsState.asStateFlow()

    private fun loadSettings(): AiSettings {
        val providerStr = prefs.getString(KEY_PROVIDER, AiProvider.OPENAI.id)
        val provider = AiProvider.fromId(providerStr)

        return AiSettings(
            selectedProvider = provider,
            openAiModel = prefs.getString(KEY_OPENAI_MODEL, AiProvider.OPENAI.defaultModel) ?: AiProvider.OPENAI.defaultModel,
            geminiModel = prefs.getString(KEY_GEMINI_MODEL, AiProvider.GEMINI.defaultModel) ?: AiProvider.GEMINI.defaultModel,
            claudeModel = prefs.getString(KEY_CLAUDE_MODEL, AiProvider.CLAUDE.defaultModel) ?: AiProvider.CLAUDE.defaultModel
        )
    }

    fun getSettings(): AiSettings = _settingsState.value

    fun updateSelectedProvider(provider: AiProvider) {
        prefs.edit().putString(KEY_PROVIDER, provider.id).apply()
        _settingsState.value = loadSettings()
    }

    fun updateOpenAiModel(model: String) {
        prefs.edit().putString(KEY_OPENAI_MODEL, model.ifBlank { AiProvider.OPENAI.defaultModel }).apply()
        _settingsState.value = loadSettings()
    }

    fun updateGeminiModel(model: String) {
        prefs.edit().putString(KEY_GEMINI_MODEL, model.ifBlank { AiProvider.GEMINI.defaultModel }).apply()
        _settingsState.value = loadSettings()
    }

    fun updateClaudeModel(model: String) {
        prefs.edit().putString(KEY_CLAUDE_MODEL, model.ifBlank { AiProvider.CLAUDE.defaultModel }).apply()
        _settingsState.value = loadSettings()
    }

    companion object {
        private const val KEY_PROVIDER = "ai_provider"
        private const val KEY_OPENAI_MODEL = "openai_model"
        private const val KEY_GEMINI_MODEL = "gemini_model"
        private const val KEY_CLAUDE_MODEL = "claude_model"
    }
}
