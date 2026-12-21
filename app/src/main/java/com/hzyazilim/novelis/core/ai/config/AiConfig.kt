package com.hzyazilim.novelis.core.ai.config

import com.hzyazilim.novelis.core.ai.model.AiProvider

object AiConfig {
    /**
     * Geliştirici Master API Anahtarları
     * Kullanıcıların API anahtarı girmesine gerek kalmadan, uygulama içi üyelik / abonelik
     * sistemi üzerinden kullanım başına ücretlendirme yapabilmeniz için entegre edilmiştir.
     *
     * Buradaki tırnak içine kendi API anahtarlarınızı yazmanız yeterlidir.
     */
    const val MASTER_OPENAI_API_KEY = "YOUR_OPENAI_API_KEY_HERE"
    const val MASTER_GEMINI_API_KEY = "YOUR_GEMINI_API_KEY_HERE"
    const val MASTER_CLAUDE_API_KEY = "YOUR_CLAUDE_API_KEY_HERE"

    val DEFAULT_PROVIDER = AiProvider.OPENAI
}
