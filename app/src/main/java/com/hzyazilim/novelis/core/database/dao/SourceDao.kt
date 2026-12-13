package com.hzyazilim.novelis.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Update
import com.hzyazilim.novelis.core.database.entity.SourceEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface SourceDao {
    @Query("SELECT * FROM sources WHERE projectId = :projectId ORDER BY title ASC")
    fun observeSources(projectId: String): Flow<List<SourceEntity>>

    @Query("SELECT * FROM sources WHERE projectId = :projectId ORDER BY title ASC")
    suspend fun getSources(projectId: String): List<SourceEntity>

    @Query("SELECT * FROM sources WHERE id = :sourceId LIMIT 1")
    suspend fun getSource(sourceId: String): SourceEntity?

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertSource(source: SourceEntity)

    @Update
    suspend fun updateSource(source: SourceEntity)

    @Query("DELETE FROM sources WHERE id = :sourceId AND projectId = :projectId")
    suspend fun deleteSource(sourceId: String, projectId: String)
}
