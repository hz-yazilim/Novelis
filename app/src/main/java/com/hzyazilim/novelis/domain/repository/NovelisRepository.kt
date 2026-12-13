package com.hzyazilim.novelis.domain.repository

import com.hzyazilim.novelis.domain.model.Chapter
import com.hzyazilim.novelis.domain.model.ChapterRevision
import com.hzyazilim.novelis.domain.model.CharacterRelationship
import com.hzyazilim.novelis.domain.model.Project
import com.hzyazilim.novelis.domain.model.ProjectType
import com.hzyazilim.novelis.domain.model.SourceReference
import com.hzyazilim.novelis.domain.model.SourceType
import com.hzyazilim.novelis.domain.model.StoryCharacter
import com.hzyazilim.novelis.domain.model.TimelineEvent
import com.hzyazilim.novelis.domain.model.WorldNote
import com.hzyazilim.novelis.domain.model.WorldNoteCategory
import kotlinx.coroutines.flow.Flow

interface NovelisRepository {
    // Projects
    fun observeActiveProjects(): Flow<List<Project>>
    fun observeArchivedProjects(): Flow<List<Project>>
    fun observeDeletedProjects(): Flow<List<Project>>
    fun observeProject(projectId: String): Flow<Project?>
    suspend fun getProject(projectId: String): Project?
    suspend fun createProject(title: String, description: String, type: ProjectType): Project
    suspend fun updateProject(projectId: String, title: String, description: String, type: ProjectType)
    suspend fun archiveProject(projectId: String)
    suspend fun restoreProject(projectId: String)
    suspend fun softDeleteProject(projectId: String)
    suspend fun restoreDeletedProject(projectId: String)

    // Chapters
    fun observeChapters(projectId: String): Flow<List<Chapter>>
    suspend fun getChapters(projectId: String): List<Chapter>
    suspend fun getChapter(chapterId: String): Chapter?
    fun observeChapter(chapterId: String): Flow<Chapter?>
    suspend fun createChapter(projectId: String, title: String): Chapter
    suspend fun createChapterWithBody(projectId: String, title: String, body: String): Chapter
    suspend fun updateChapterTitle(chapterId: String, title: String)
    suspend fun saveChapterBody(chapterId: String, body: String, createRevision: Boolean)
    suspend fun deleteChapter(chapterId: String)
    suspend fun reorderChapters(projectId: String, chapterIds: List<String>)

    // Revisions
    fun observeRevisions(chapterId: String): Flow<List<ChapterRevision>>
    suspend fun createRevisionSnapshot(chapterId: String, bodySnapshot: String)
    suspend fun restoreRevision(chapterId: String, revisionId: String)

    // Characters
    fun observeCharacters(projectId: String): Flow<List<StoryCharacter>>
    suspend fun getCharacters(projectId: String): List<StoryCharacter>
    suspend fun saveCharacter(
        characterId: String?,
        projectId: String,
        name: String,
        role: String,
        description: String,
        traits: String,
        backstory: String
    )
    suspend fun deleteCharacter(projectId: String, characterId: String)
    fun observeRelationships(projectId: String): Flow<List<CharacterRelationship>>
    suspend fun saveRelationship(
        relationshipId: String?,
        projectId: String,
        fromCharacterId: String,
        toCharacterId: String,
        relationshipType: String,
        description: String
    )
    suspend fun deleteRelationship(projectId: String, relationshipId: String)

    // Sources
    fun observeSources(projectId: String): Flow<List<SourceReference>>
    suspend fun saveSource(
        sourceId: String?,
        projectId: String,
        type: SourceType,
        title: String,
        author: String,
        publisher: String,
        publicationYear: Int?,
        url: String,
        accessedAt: String,
        notes: String
    )
    suspend fun deleteSource(projectId: String, sourceId: String)

    // World Notes & Timeline
    fun observeWorldNotes(projectId: String): Flow<List<WorldNote>>
    suspend fun saveWorldNote(
        id: String?,
        projectId: String,
        category: WorldNoteCategory,
        title: String,
        content: String
    )
    suspend fun deleteWorldNote(projectId: String, noteId: String)
    fun observeTimelineEvents(projectId: String): Flow<List<TimelineEvent>>
    suspend fun saveTimelineEvent(
        id: String?,
        projectId: String,
        title: String,
        storyDate: String,
        description: String
    )
    suspend fun deleteTimelineEvent(projectId: String, eventId: String)
    suspend fun reorderTimelineEvents(projectId: String, eventIds: List<String>)
}
