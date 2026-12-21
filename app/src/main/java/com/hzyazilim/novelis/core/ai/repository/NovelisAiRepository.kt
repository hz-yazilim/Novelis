package com.hzyazilim.novelis.core.ai.repository

import com.hzyazilim.novelis.core.ai.model.AiProvider
import com.hzyazilim.novelis.core.ai.model.AiSettings
import com.hzyazilim.novelis.core.ai.preferences.AiPreferencesRepository
import com.hzyazilim.novelis.core.ai.service.AiService
import com.hzyazilim.novelis.core.ai.service.ClaudeService
import com.hzyazilim.novelis.core.ai.service.GeminiService
import com.hzyazilim.novelis.core.ai.service.OpenAiService
import kotlinx.coroutines.flow.StateFlow

class NovelisAiRepository(
    private val preferencesRepository: AiPreferencesRepository,
    private val openAiService: AiService = OpenAiService(),
    private val geminiService: AiService = GeminiService(),
    private val claudeService: AiService = ClaudeService()
) : AiRepository {

    override val settings: StateFlow<AiSettings> = preferencesRepository.settingsState

    override fun updateSelectedProvider(provider: AiProvider) {
        preferencesRepository.updateSelectedProvider(provider)
    }

    override fun updateOpenAiModel(model: String) {
        preferencesRepository.updateOpenAiModel(model)
    }

    override fun updateGeminiModel(model: String) {
        preferencesRepository.updateGeminiModel(model)
    }

    override fun updateClaudeModel(model: String) {
        preferencesRepository.updateClaudeModel(model)
    }

    private fun getServiceForProvider(provider: AiProvider): AiService {
        return when (provider) {
            AiProvider.OPENAI -> openAiService
            AiProvider.GEMINI -> geminiService
            AiProvider.CLAUDE -> claudeService
        }
    }

    override suspend fun generateText(
        prompt: String,
        systemPrompt: String?
    ): Result<String> {
        val currentSettings = settings.value
        val provider = currentSettings.selectedProvider
        val apiKey = currentSettings.getActiveApiKey()
        val model = currentSettings.getActiveModel()

        if (!currentSettings.isConfigured()) {
            return Result.failure(
                IllegalStateException("Yapay zekâ anahtarı sistemde tanımlanmamış. Lütfen uygulama yöneticinizle görüşün.")
            )
        }

        val service = getServiceForProvider(provider)
        return service.generateContent(
            prompt = prompt,
            systemPrompt = systemPrompt ?: WRITER_SYSTEM_PROMPT,
            model = model,
            apiKey = apiKey
        )
    }

    override suspend fun testConnection(
        provider: AiProvider,
        model: String
    ): Result<String> {
        val currentSettings = settings.value
        val apiKey = currentSettings.getActiveApiKey()

        if (apiKey.isBlank() || apiKey.startsWith("YOUR_")) {
            return Result.failure(IllegalArgumentException("Master API anahtarı AiConfig içinde tanımlanmamış."))
        }

        val service = getServiceForProvider(provider)
        return service.generateContent(
            prompt = "Merhaba! Bağlantı testi için kısa bir selam ver.",
            systemPrompt = "Sen nazik bir roman yazarı asistanısın.",
            model = model.ifBlank { provider.defaultModel },
            apiKey = apiKey
        )
    }

    override suspend fun continueStory(existingText: String, instruction: String?): Result<String> {
        val prompt = buildString {
            append("Aşağıdaki metnin akışına uygun olarak hikayeyi devam ettir:\n\n")
            append("--- MEVCUT METİN ---\n")
            append(existingText.takeLast(2500))
            append("\n-------------------\n\n")
            if (!instruction.isNullOrBlank()) {
                append("Kullanıcı Özel İsteği: ").append(instruction).append("\n\n")
            }
            append("Lütfen doğrudan hikaye devam metnini Türkçe olarak yaz. Giriş/açıklama cümlesi ekleme.")
        }

        return generateText(prompt = prompt)
    }

    override suspend fun enrichScene(existingText: String, instruction: String?): Result<String> {
        val prompt = buildString {
            append("Aşağıdaki sahneyi duyusal detaylar (ses, koku, atmosfer, duygu) ekleyerek zenginleştir ve edebi tonunu güçlendir:\n\n")
            append("--- SAHNE METNİ ---\n")
            append(existingText)
            append("\n-------------------\n\n")
            if (!instruction.isNullOrBlank()) {
                append("Ek Talimat: ").append(instruction).append("\n\n")
            }
            append("Lütfen zenginleştirilmiş metni doğrudan yaz.")
        }

        return generateText(prompt = prompt)
    }

    override suspend fun enhanceDialogue(dialogueText: String): Result<String> {
        val prompt = buildString {
            append("Aşağıdaki diyaloğu karakterlerin duygularını, mimiklerini ve alt metnini (subtext) daha belirgin kılacak şekilde iyileştir:\n\n")
            append("--- DİYALOG METNİ ---\n")
            append(dialogueText)
            append("\n---------------------\n\n")
            append("Doğrudan geliştirilmiş diyaloğu ve karakter tepkilerini yaz.")
        }

        return generateText(prompt = prompt)
    }

    override suspend fun fixGrammarAndTone(text: String): Result<String> {
        val prompt = buildString {
            append("Aşağıdaki metindeki yazım hatalarını, noktalama eksikliklerini ve anlatım bozukluklarını düzelt, akıcılığı artır:\n\n")
            append("--- METİN ---\n")
            append(text)
            append("\n-------------\n\n")
            append("Sadece düzeltilmiş nihai metni ver.")
        }

        return generateText(prompt = prompt)
    }

    override suspend fun brainstormIdeas(chapterContext: String, userPrompt: String): Result<String> {
        val prompt = buildString {
            append("Mevcut bölüm bağlamı:\n")
            append(chapterContext.takeLast(1500))
            append("\n\nSoru / Beyin Fırtınası İsteği: ").append(userPrompt).append("\n\n")
            append("Yazara ilham verecek 3-5 yaratıcı olay örgüsü veya karakter kararı fikri öner.")
        }

        return generateText(prompt = prompt)
    }

    override suspend fun customPrompt(userPrompt: String, chapterContext: String?): Result<String> {
        val prompt = buildString {
            if (!chapterContext.isNullOrBlank()) {
                append("--- BÖLÜM BAĞLAMI ---\n")
                append(chapterContext.takeLast(2000))
                append("\n--------------------\n\n")
            }
            append("İstek: ").append(userPrompt)
        }

        return generateText(prompt = prompt)
    }

    companion object {
        const val WRITER_SYSTEM_PROMPT =
            "Sen Novelis yazarlık uygulamasının profesyonel roman ve kurgu asistanısın. " +
            "Usta bir edebiyatçı diliyle Türkçe yanıtlar üretirsin. Yanıtlarında gereksiz açıklamalardan ve 'İşte metniniz:' gibi klişe girişlerden kaçınır, " +
            "doğrudan yazarın hikayesine katkı sunacak estetik ve akıcı metinler sağlarsın."
    }
}
