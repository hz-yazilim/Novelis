package com.hzyazilim.novelis

import android.app.Application
import androidx.room.Room
import com.hzyazilim.novelis.core.ai.preferences.AiPreferencesRepository
import com.hzyazilim.novelis.core.ai.repository.AiRepository
import com.hzyazilim.novelis.core.ai.repository.NovelisAiRepository
import com.hzyazilim.novelis.core.database.NovelisDatabase
import com.hzyazilim.novelis.core.preferences.EditorPreferencesRepository
import com.hzyazilim.novelis.data.repository.RoomNovelisRepository
import com.hzyazilim.novelis.domain.repository.NovelisRepository

class NovelisApplication : Application() {
    val database: NovelisDatabase by lazy {
        Room.databaseBuilder(
            applicationContext,
            NovelisDatabase::class.java,
            "novelis.db"
        ).fallbackToDestructiveMigration(dropAllTables = true).build()
    }

    val repository: NovelisRepository by lazy {
        RoomNovelisRepository(database)
    }

    val aiPreferencesRepository: AiPreferencesRepository by lazy {
        AiPreferencesRepository(applicationContext)
    }

    val aiRepository: AiRepository by lazy {
        NovelisAiRepository(aiPreferencesRepository)
    }

    val editorPreferencesRepository: EditorPreferencesRepository by lazy {
        EditorPreferencesRepository(applicationContext)
    }
}
