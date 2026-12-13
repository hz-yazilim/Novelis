package com.hzyazilim.novelis.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Update
import com.hzyazilim.novelis.core.database.entity.TimelineEventEntity
import com.hzyazilim.novelis.core.database.entity.WorldNoteEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface StoryMemoryDao {
    @Query("SELECT * FROM world_notes WHERE projectId = :projectId ORDER BY category ASC, title ASC")
    fun observeWorldNotes(projectId: String): Flow<List<WorldNoteEntity>>

    @Query("SELECT * FROM world_notes WHERE projectId = :projectId ORDER BY category ASC, title ASC")
    suspend fun getWorldNotes(projectId: String): List<WorldNoteEntity>

    @Query("SELECT * FROM world_notes WHERE id = :noteId LIMIT 1")
    suspend fun getWorldNote(noteId: String): WorldNoteEntity?

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertWorldNote(note: WorldNoteEntity)

    @Update
    suspend fun updateWorldNote(note: WorldNoteEntity)

    @Query("DELETE FROM world_notes WHERE id = :noteId AND projectId = :projectId")
    suspend fun deleteWorldNote(noteId: String, projectId: String)

    @Query("SELECT * FROM timeline_events WHERE projectId = :projectId ORDER BY sortOrder ASC, createdAt ASC")
    fun observeTimelineEvents(projectId: String): Flow<List<TimelineEventEntity>>

    @Query("SELECT * FROM timeline_events WHERE projectId = :projectId ORDER BY sortOrder ASC, createdAt ASC")
    suspend fun getTimelineEvents(projectId: String): List<TimelineEventEntity>

    @Query("SELECT COALESCE(MAX(sortOrder), -1) FROM timeline_events WHERE projectId = :projectId")
    suspend fun getMaxTimelineSortOrder(projectId: String): Int

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertTimelineEvent(event: TimelineEventEntity)

    @Update
    suspend fun updateTimelineEvent(event: TimelineEventEntity)

    @Query("DELETE FROM timeline_events WHERE id = :eventId AND projectId = :projectId")
    suspend fun deleteTimelineEvent(eventId: String, projectId: String)
}
