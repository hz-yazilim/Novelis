package com.hzyazilim.novelis.core.ai.repository

import com.hzyazilim.novelis.core.ai.model.AiProvider
import com.hzyazilim.novelis.core.ai.model.AiSettings
import kotlinx.coroutines.flow.StateFlow

interface AiRepository {
    val settings: StateFlow<AiSettings>

    fun updateSelectedProvider(provider: AiProvider)
    fun updateOpenAiModel(model: String)
    fun updateGeminiModel(model: String)
    fun updateClaudeModel(model: String)

    suspend fun generateText(
        prompt: String,
        systemPrompt: String? = null
    ): Result<String>

    suspend fun testConnection(
        provider: AiProvider,
        model: String
    ): Result<String>

    suspend fun continueStory(existingText: String, instruction: String?): Result<String>
    suspend fun enrichScene(existingText: String, instruction: String?): Result<String>
    suspend fun enhanceDialogue(dialogueText: String): Result<String>
    suspend fun fixGrammarAndTone(text: String): Result<String>
    suspend fun brainstormIdeas(chapterContext: String, userPrompt: String): Result<String>
    suspend fun customPrompt(userPrompt: String, chapterContext: String?): Result<String>
}
