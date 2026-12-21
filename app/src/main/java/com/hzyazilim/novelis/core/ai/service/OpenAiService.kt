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

class OpenAiService(
    private val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .build()
) : AiService {
    override val provider: AiProvider = AiProvider.OPENAI

    override suspend fun generateContent(
        prompt: String,
        systemPrompt: String?,
        model: String,
        apiKey: String
    ): Result<String> = withContext(Dispatchers.IO) {
        if (apiKey.isBlank()) {
            return@withContext Result.failure(IllegalArgumentException("OpenAI API anahtarı girilmemiş."))
        }

        try {
            val jsonBody = JSONObject().apply {
                put("model", model.ifBlank { provider.defaultModel })
                val messages = JSONArray()

                if (!systemPrompt.isNullOrBlank()) {
                    messages.put(JSONObject().apply {
                        put("role", "system")
                        put("content", systemPrompt)
                    })
                }

                messages.put(JSONObject().apply {
                    put("role", "user")
                    put("content", prompt)
                })

                put("messages", messages)
                put("temperature", 0.7)
            }

            val request = Request.Builder()
                .url("https://api.openai.com/v1/chat/completions")
                .header("Authorization", "Bearer $apiKey")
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
                    return@withContext Result.failure(Exception("OpenAI Hatası: $errorMsg"))
                }

                val jsonResponse = JSONObject(responseBodyStr)
                val choices = jsonResponse.getJSONArray("choices")
                if (choices.length() > 0) {
                    val content = choices.getJSONObject(0).getJSONObject("message").getString("content")
                    Result.success(content.trim())
                } else {
                    Result.failure(Exception("OpenAI'dan yanıt alınamadı."))
                }
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
}
