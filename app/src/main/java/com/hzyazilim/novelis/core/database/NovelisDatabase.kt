package com.hzyazilim.novelis.core.database

import androidx.room.Database
import androidx.room.RoomDatabase
import com.hzyazilim.novelis.core.database.dao.ChapterDao
import com.hzyazilim.novelis.core.database.dao.ProjectDao
import com.hzyazilim.novelis.core.database.dao.RevisionDao
import com.hzyazilim.novelis.core.database.entity.ChapterEntity
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.core.database.entity.RevisionEntity
import com.hzyazilim.novelis.core.database.entity.SceneEntity

@Database(
    entities = [
        ProjectEntity::class,
        ChapterEntity::class,
        SceneEntity::class,
        RevisionEntity::class
    ],
    version = 1,
    exportSchema = true
)
abstract class NovelisDatabase : RoomDatabase() {
    abstract fun projectDao(): ProjectDao
    abstract fun chapterDao(): ChapterDao
    abstract fun revisionDao(): RevisionDao
}
