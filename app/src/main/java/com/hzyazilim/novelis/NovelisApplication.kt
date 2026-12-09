package com.hzyazilim.novelis

import android.app.Application
import androidx.room.Room
import com.hzyazilim.novelis.core.database.NovelisDatabase
import com.hzyazilim.novelis.data.repository.RoomProjectRepository
import com.hzyazilim.novelis.domain.repository.ProjectRepository

class NovelisApplication : Application() {
    val database: NovelisDatabase by lazy {
        Room.databaseBuilder(
            applicationContext,
            NovelisDatabase::class.java,
            "novelis-local.db"
        ).build()
    }

    val projectRepository: ProjectRepository by lazy {
        RoomProjectRepository(database.projectDao())
    }
}
