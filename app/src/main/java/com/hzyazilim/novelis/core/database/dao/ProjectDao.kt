package com.hzyazilim.novelis.core.database.dao

import androidx.room.Dao
import androidx.room.Delete
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Update
import com.hzyazilim.novelis.core.database.entity.ChapterEntity
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.core.database.entity.RevisionEntity
import com.hzyazilim.novelis.core.database.entity.SceneEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface ProjectDao {
    @Query("SELECT * FROM projects WHERE isArchived = 0 ORDER BY updatedAt DESC")
    fun observeActiveProjects(): Flow<List<ProjectEntity>>

    @Query("SELECT * FROM projects WHERE id = :projectId LIMIT 1")
    fun observeProject(projectId: Long): Flow<ProjectEntity?>

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertProject(project: ProjectEntity): Long

    @Update
    suspend fun updateProject(project: ProjectEntity)

    @Delete
    suspend fun deleteProject(project: ProjectEntity)
}

@Dao
interface ChapterDao {
    @Query("SELECT * FROM chapters WHERE projectId = :projectId ORDER BY position ASC")
    fun observeChapters(projectId: Long): Flow<List<ChapterEntity>>

    @Insert
    suspend fun insertChapter(chapter: ChapterEntity): Long

    @Update
    suspend fun updateChapter(chapter: ChapterEntity)

    @Query("SELECT * FROM scenes WHERE chapterId = :chapterId ORDER BY position ASC")
    fun observeScenes(chapterId: Long): Flow<List<SceneEntity>>

    @Insert
    suspend fun insertScene(scene: SceneEntity): Long

    @Update
    suspend fun updateScene(scene: SceneEntity)
}

@Dao
interface RevisionDao {
    @Query("SELECT * FROM chapter_revisions WHERE chapterId = :chapterId ORDER BY createdAt DESC")
    fun observeRevisions(chapterId: Long): Flow<List<RevisionEntity>>

    @Insert
    suspend fun insertRevision(revision: RevisionEntity): Long
}
