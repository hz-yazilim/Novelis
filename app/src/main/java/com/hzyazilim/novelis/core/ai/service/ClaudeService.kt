package com.hzyazilim.novelis.core.ai.service

import com.hzyazilim.novelis.core.ai.model.AiProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.TimeUnit

class ClaudeService(
    private val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .build()
) : AiService {
    override val provider: AiProvider = AiProvider.CLAUDE

    override suspend fun generateContent(
        prompt: String,
        systemPrompt: String?,
        model: String,
        apiKey: String
    ): Result<String> = withContext(Dispatchers.IO) {
        if (apiKey.isBlank()) {
            return@withContext Result.failure(IllegalArgumentException("Claude API anahtarı girilmemiş."))
        }

        try {
            val jsonBody = JSONObject().apply {
                put("model", model.ifBlank { provider.defaultModel })
                put("max_tokens", 2048)

                if (!systemPrompt.isNullOrBlank()) {
                    put("system", systemPrompt)
                }

                val messages = JSONArray().apply {
                    put(JSONObject().apply {
                        put("role", "user")
                        put("content", prompt)
                    })
                }
                put("messages", messages)
            }

            val request = Request.Builder()
                .url("https://api.anthropic.com/v1/messages")
                .header("x-api-key", apiKey)
                .header("anthropic-version", "2023-06-01")
                .header("Content-Type", "application/json")
                .post(jsonBody.toString().toRequestBody("application/json".toMediaType()))
                .build()

            client.newCall(request).execute().use { response ->
                val responseBodyStr = response.body?.string() ?: ""

                if (!response.isSuccessful) {
                    val errorMsg = try {
                        JSONObject(responseBodyStr).getJSONObject("error").getString("message")
                    } catch (e: Exception) {
                        "HTTP ${response.code}: ${response.message}"
                    }
                    return@withContext Result.failure(Exception("Claude Hatası: $errorMsg"))
                }

                val jsonResponse = JSONObject(responseBodyStr)
                val contentArray = jsonResponse.optJSONArray("content")
                if (contentArray != null && contentArray.length() > 0) {
                    val firstContent = contentArray.getJSONObject(0)
                    val text = firstContent.optString("text", "")
                    if (text.isNotBlank()) {
                        Result.success(text.trim())
                    } else {
                        Result.failure(Exception("Claude yanıtında metin bulunamadı."))
                    }
                } else {
                    Result.failure(Exception("Claude'dan geçerli yanıt alınamadı."))
                }
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
}
