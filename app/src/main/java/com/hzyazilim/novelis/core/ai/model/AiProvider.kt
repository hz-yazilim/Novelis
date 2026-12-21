package com.hzyazilim.novelis.core.ai.model

enum class AiProvider(
    val id: String,
    val displayName: String,
    val defaultModel: String,
    val availableModels: List<String>,
    val apiKeyHelpUrl: String
) {
    OPENAI(
        id = "openai",
        displayName = "ChatGPT (OpenAI)",
        defaultModel = "gpt-4o-mini",
        availableModels = listOf("gpt-4o-mini", "gpt-4o", "gpt-3.5-turbo"),
        apiKeyHelpUrl = "https://platform.openai.com/api-keys"
    ),
    GEMINI(
        id = "gemini",
        displayName = "Google Gemini",
        defaultModel = "gemini-2.5-flash",
        availableModels = listOf("gemini-2.5-flash", "gemini-1.5-flash", "gemini-2.5-pro", "gemini-1.5-pro"),
        apiKeyHelpUrl = "https://aistudio.google.com/app/apikey"
    ),
    CLAUDE(
        id = "claude",
        displayName = "Anthropic Claude",
        defaultModel = "claude-3-5-haiku-20241022",
        availableModels = listOf("claude-3-5-haiku-20241022", "claude-3-5-sonnet-20241022", "claude-3-haiku-20240307"),
        apiKeyHelpUrl = "https://console.anthropic.com/settings/keys"
    );

    companion object {
        fun fromId(id: String?): AiProvider {
            return entries.find { it.id.equals(id, ignoreCase = true) } ?: GEMINI
        }
    }
}
