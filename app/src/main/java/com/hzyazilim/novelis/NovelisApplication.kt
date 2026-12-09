package com.hzyazilim.novelis

import android.app.Application
import androidx.room.Room
import com.hzyazilim.novelis.core.database.NovelisDatabase

class NovelisApplication : Application() {
    val database: NovelisDatabase by lazy {
        Room.databaseBuilder(
            applicationContext,
            NovelisDatabase::class.java,
            "novelis-local.db"
        ).build()
    }
}
