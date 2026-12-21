package com.hzyazilim.novelis.core.ai.service

import com.hzyazilim.novelis.core.ai.model.AiProvider

interface AiService {
    val provider: AiProvider

    suspend fun generateContent(
        prompt: String,
        systemPrompt: String? = null,
        model: String,
        apiKey: String
    ): Result<String>
}
