package com.hzyazilim.novelis.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import com.hzyazilim.novelis.core.database.entity.RevisionEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface RevisionDao {
    @Query("SELECT * FROM revisions WHERE chapterId = :chapterId ORDER BY createdAt DESC")
    fun observeRevisions(chapterId: String): Flow<List<RevisionEntity>>

    @Query("SELECT * FROM revisions WHERE chapterId = :chapterId ORDER BY createdAt DESC")
    suspend fun getRevisions(chapterId: String): List<RevisionEntity>

    @Query("SELECT * FROM revisions WHERE id = :revisionId AND chapterId = :chapterId LIMIT 1")
    suspend fun getRevision(revisionId: String, chapterId: String): RevisionEntity?

    @Query("SELECT * FROM revisions WHERE chapterId = :chapterId ORDER BY createdAt DESC LIMIT 1")
    suspend fun getLatestRevision(chapterId: String): RevisionEntity?

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertRevision(revision: RevisionEntity)
}
