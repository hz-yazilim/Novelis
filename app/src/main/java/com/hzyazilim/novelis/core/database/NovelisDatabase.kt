package com.hzyazilim.novelis.core.database

import androidx.room.Database
import androidx.room.RoomDatabase
import com.hzyazilim.novelis.core.database.dao.ChapterDao
import com.hzyazilim.novelis.core.database.dao.CharacterDao
import com.hzyazilim.novelis.core.database.dao.ProjectDao
import com.hzyazilim.novelis.core.database.dao.RevisionDao
import com.hzyazilim.novelis.core.database.dao.SourceDao
import com.hzyazilim.novelis.core.database.dao.StoryMemoryDao
import com.hzyazilim.novelis.core.database.dao.SyncDao
import com.hzyazilim.novelis.core.database.entity.ChapterEntity
import com.hzyazilim.novelis.core.database.entity.CharacterEntity
import com.hzyazilim.novelis.core.database.entity.CharacterRelationshipEntity
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.core.database.entity.RevisionEntity
import com.hzyazilim.novelis.core.database.entity.SourceEntity
import com.hzyazilim.novelis.core.database.entity.SyncStateEntity
import com.hzyazilim.novelis.core.database.entity.SyncTombstoneEntity
import com.hzyazilim.novelis.core.database.entity.TimelineEventEntity
import com.hzyazilim.novelis.core.database.entity.WorldNoteEntity

@Database(
    entities = [
        ProjectEntity::class,
        ChapterEntity::class,
        RevisionEntity::class,
        CharacterEntity::class,
        CharacterRelationshipEntity::class,
        SourceEntity::class,
        WorldNoteEntity::class,
        TimelineEventEntity::class,
        SyncStateEntity::class,
        SyncTombstoneEntity::class
    ],
    version = 2,
    exportSchema = false
)
abstract class NovelisDatabase : RoomDatabase() {
    abstract fun projectDao(): ProjectDao
    abstract fun chapterDao(): ChapterDao
    abstract fun revisionDao(): RevisionDao
    abstract fun characterDao(): CharacterDao
    abstract fun sourceDao(): SourceDao
    abstract fun storyMemoryDao(): StoryMemoryDao
    abstract fun syncDao(): SyncDao
}
