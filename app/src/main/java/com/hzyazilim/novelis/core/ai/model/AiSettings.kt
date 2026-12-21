package com.hzyazilim.novelis.core.ai.model

import com.hzyazilim.novelis.core.ai.config.AiConfig

data class AiSettings(
    val selectedProvider: AiProvider = AiConfig.DEFAULT_PROVIDER,
    val openAiModel: String = AiProvider.OPENAI.defaultModel,
    val geminiModel: String = AiProvider.GEMINI.defaultModel,
    val claudeModel: String = AiProvider.CLAUDE.defaultModel
) {
    fun getActiveApiKey(): String {
        return when (selectedProvider) {
            AiProvider.OPENAI -> AiConfig.MASTER_OPENAI_API_KEY
            AiProvider.GEMINI -> AiConfig.MASTER_GEMINI_API_KEY
            AiProvider.CLAUDE -> AiConfig.MASTER_CLAUDE_API_KEY
        }
    }

    fun getActiveModel(): String {
        return when (selectedProvider) {
            AiProvider.OPENAI -> openAiModel.ifBlank { AiProvider.OPENAI.defaultModel }
            AiProvider.GEMINI -> geminiModel.ifBlank { AiProvider.GEMINI.defaultModel }
            AiProvider.CLAUDE -> claudeModel.ifBlank { AiProvider.CLAUDE.defaultModel }
        }
    }

    fun isConfigured(): Boolean {
        val key = getActiveApiKey()
        return key.isNotBlank() && !key.startsWith("YOUR_")
    }
}
