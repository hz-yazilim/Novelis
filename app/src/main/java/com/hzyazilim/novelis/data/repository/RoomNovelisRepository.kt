package com.hzyazilim.novelis.data.repository

import com.hzyazilim.novelis.core.database.NovelisDatabase
import com.hzyazilim.novelis.core.database.entity.ChapterEntity
import com.hzyazilim.novelis.core.database.entity.CharacterEntity
import com.hzyazilim.novelis.core.database.entity.CharacterRelationshipEntity
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.core.database.entity.RevisionEntity
import com.hzyazilim.novelis.core.database.entity.SourceEntity
import com.hzyazilim.novelis.core.database.entity.SyncTombstoneEntity
import com.hzyazilim.novelis.core.database.entity.TimelineEventEntity
import com.hzyazilim.novelis.core.database.entity.WorldNoteEntity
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
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import java.util.UUID

class RoomNovelisRepository(
    database: NovelisDatabase
) : NovelisRepository {

    private val projectDao = database.projectDao()
    private val chapterDao = database.chapterDao()
    private val revisionDao = database.revisionDao()
    private val characterDao = database.characterDao()
    private val sourceDao = database.sourceDao()
    private val storyMemoryDao = database.storyMemoryDao()
    private val syncDao = database.syncDao()

    // --- Mappers ---
    private fun ProjectEntity.toDomain() = Project(
        id = id,
        title = title,
        description = description,
        type = if (projectType == "nonfiction") ProjectType.NONFICTION else ProjectType.FICTION,
        createdAt = createdAt,
        updatedAt = updatedAt,
        archivedAt = archivedAt,
        deletedAt = deletedAt
    )

    private fun ChapterEntity.toDomain() = Chapter(
        id = id,
        projectId = projectId,
        title = title,
        body = body,
        sortOrder = sortOrder,
        createdAt = createdAt,
        updatedAt = updatedAt
    )

    private fun RevisionEntity.toDomain() = ChapterRevision(
        id = id,
        chapterId = chapterId,
        bodySnapshot = bodySnapshot,
        wordCount = wordCount,
        createdAt = createdAt
    )

    private fun CharacterEntity.toDomain() = StoryCharacter(
        id = id,
        projectId = projectId,
        name = name,
        role = role,
        description = description,
        traits = traits,
        backstory = backstory,
        createdAt = createdAt,
        updatedAt = updatedAt
    )

    private fun CharacterRelationshipEntity.toDomain() = CharacterRelationship(
        id = id,
        projectId = projectId,
        fromCharacterId = fromCharacterId,
        toCharacterId = toCharacterId,
        relationshipType = relationshipType,
        description = description,
        createdAt = createdAt,
        updatedAt = updatedAt
    )

    private fun SourceEntity.toDomain() = SourceReference(
        id = id,
        projectId = projectId,
        type = try { SourceType.valueOf(sourceType.uppercase()) } catch (e: Exception) { SourceType.OTHER },
        title = title,
        author = author,
        publisher = publisher,
        publicationYear = publicationYear,
        url = url,
        accessedAt = accessedAt,
        notes = notes,
        createdAt = createdAt,
        updatedAt = updatedAt
    )

    private fun WorldNoteEntity.toDomain() = WorldNote(
        id = id,
        projectId = projectId,
        category = try { WorldNoteCategory.valueOf(category.uppercase()) } catch (e: Exception) { WorldNoteCategory.OTHER },
        title = title,
        content = content,
        createdAt = createdAt,
        updatedAt = updatedAt
    )

    private fun TimelineEventEntity.toDomain() = TimelineEvent(
        id = id,
        projectId = projectId,
        title = title,
        storyDate = storyDate,
        description = description,
        sortOrder = sortOrder,
        createdAt = createdAt,
        updatedAt = updatedAt
    )

    private fun countWords(text: String): Int {
        val trimmed = text.trim()
        return if (trimmed.isEmpty()) 0 else trimmed.split(Regex("\\s+")).size
    }

    // --- Projects ---
    override fun observeActiveProjects(): Flow<List<Project>> =
        projectDao.observeActiveProjects().map { list -> list.map { it.toDomain() } }

    override fun observeArchivedProjects(): Flow<List<Project>> =
        projectDao.observeArchivedProjects().map { list -> list.map { it.toDomain() } }

    override fun observeDeletedProjects(): Flow<List<Project>> =
        projectDao.observeDeletedProjects().map { list -> list.map { it.toDomain() } }

    override fun observeProject(projectId: String): Flow<Project?> =
        projectDao.observeProject(projectId).map { it?.toDomain() }

    override suspend fun getProject(projectId: String): Project? =
        projectDao.getProject(projectId)?.toDomain()

    override suspend fun createProject(title: String, description: String, type: ProjectType): Project {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Proje başlığı boş olamaz." }
        val id = UUID.randomUUID().toString()
        val now = System.currentTimeMillis()
        val entity = ProjectEntity(
            id = id,
            title = normalizedTitle,
            description = description.trim(),
            projectType = if (type == ProjectType.NONFICTION) "nonfiction" else "fiction",
            createdAt = now,
            updatedAt = now
        )
        projectDao.insertProject(entity)
        return entity.toDomain()
    }

    override suspend fun updateProject(projectId: String, title: String, description: String, type: ProjectType) {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Proje başlığı boş olamaz." }
        val existing = projectDao.getProject(projectId) ?: throw IllegalStateException("Proje bulunamadı.")
        projectDao.updateProject(
            existing.copy(
                title = normalizedTitle,
                description = description.trim(),
                projectType = if (type == ProjectType.NONFICTION) "nonfiction" else "fiction",
                updatedAt = System.currentTimeMillis()
            )
        )
    }

    override suspend fun archiveProject(projectId: String) {
        val existing = projectDao.getProject(projectId) ?: throw IllegalStateException("Proje bulunamadı.")
        val now = System.currentTimeMillis()
        projectDao.updateProject(existing.copy(archivedAt = now, updatedAt = now))
    }

    override suspend fun restoreProject(projectId: String) {
        val existing = projectDao.getProject(projectId) ?: throw IllegalStateException("Proje bulunamadı.")
        val now = System.currentTimeMillis()
        projectDao.updateProject(existing.copy(archivedAt = null, updatedAt = now))
    }

    override suspend fun softDeleteProject(projectId: String) {
        val existing = projectDao.getProject(projectId) ?: throw IllegalStateException("Proje bulunamadı.")
        val now = System.currentTimeMillis()
        projectDao.updateProject(existing.copy(deletedAt = now, updatedAt = now))
    }

    override suspend fun restoreDeletedProject(projectId: String) {
        val existing = projectDao.getProject(projectId) ?: throw IllegalStateException("Proje bulunamadı.")
        val now = System.currentTimeMillis()
        projectDao.updateProject(existing.copy(deletedAt = null, archivedAt = null, updatedAt = now))
    }

    // --- Chapters ---
    override fun observeChapters(projectId: String): Flow<List<Chapter>> =
        chapterDao.observeChapters(projectId).map { list -> list.map { it.toDomain() } }

    override suspend fun getChapters(projectId: String): List<Chapter> =
        chapterDao.getChapters(projectId).map { it.toDomain() }

    override suspend fun getChapter(chapterId: String): Chapter? =
        chapterDao.getChapter(chapterId)?.toDomain()

    override fun observeChapter(chapterId: String): Flow<Chapter?> =
        chapterDao.observeChapter(chapterId).map { it?.toDomain() }

    override suspend fun createChapter(projectId: String, title: String): Chapter {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Bölüm başlığı boş olamaz." }
        val nextOrder = chapterDao.getMaxSortOrder(projectId) + 1
        val now = System.currentTimeMillis()
        val entity = ChapterEntity(
            id = UUID.randomUUID().toString(),
            projectId = projectId,
            title = normalizedTitle,
            body = "",
            sortOrder = nextOrder,
            createdAt = now,
            updatedAt = now
        )
        chapterDao.insertChapter(entity)
        return entity.toDomain()
    }

    override suspend fun createChapterWithBody(projectId: String, title: String, body: String): Chapter {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Bölüm başlığı boş olamaz." }
        val nextOrder = chapterDao.getMaxSortOrder(projectId) + 1
        val now = System.currentTimeMillis()
        val entity = ChapterEntity(
            id = UUID.randomUUID().toString(),
            projectId = projectId,
            title = normalizedTitle,
            body = body,
            sortOrder = nextOrder,
            createdAt = now,
            updatedAt = now
        )
        chapterDao.insertChapter(entity)
        return entity.toDomain()
    }

    override suspend fun updateChapterTitle(chapterId: String, title: String) {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Bölüm başlığı boş olamaz." }
        val chapter = chapterDao.getChapter(chapterId) ?: throw IllegalStateException("Bölüm bulunamadı.")
        val now = System.currentTimeMillis()
        chapterDao.updateChapter(chapter.copy(title = normalizedTitle, updatedAt = now))
    }

    override suspend fun saveChapterBody(chapterId: String, body: String, createRevision: Boolean) {
        val chapter = chapterDao.getChapter(chapterId) ?: throw IllegalStateException("Bölüm bulunamadı.")
        if (chapter.body == body) return
        val now = System.currentTimeMillis()

        if (createRevision) {
            revisionDao.insertRevision(
                RevisionEntity(
                    id = UUID.randomUUID().toString(),
                    chapterId = chapterId,
                    bodySnapshot = chapter.body,
                    wordCount = countWords(chapter.body),
                    createdAt = now
                )
            )
        }
        chapterDao.updateChapter(chapter.copy(body = body, updatedAt = now))
    }

    override suspend fun deleteChapter(chapterId: String) {
        val chapter = chapterDao.getChapter(chapterId) ?: return
        val now = System.currentTimeMillis()
        syncDao.insertTombstone(
            SyncTombstoneEntity(
                id = UUID.randomUUID().toString(),
                entityType = "chapter",
                recordId = chapterId,
                projectId = chapter.projectId,
                deletedAt = now
            )
        )
        chapterDao.deleteChapter(chapterId)
    }

    override suspend fun reorderChapters(projectId: String, chapterIds: List<String>) {
        val now = System.currentTimeMillis()
        chapterIds.forEachIndexed { index, chapterId ->
            val chapter = chapterDao.getChapter(chapterId) ?: return@forEachIndexed
            chapterDao.updateChapter(chapter.copy(sortOrder = index, updatedAt = now))
        }
    }

    // --- Revisions ---
    override fun observeRevisions(chapterId: String): Flow<List<ChapterRevision>> =
        revisionDao.observeRevisions(chapterId).map { list -> list.map { it.toDomain() } }

    override suspend fun createRevisionSnapshot(chapterId: String, bodySnapshot: String) {
        val latest = revisionDao.getLatestRevision(chapterId)
        if (latest != null && latest.bodySnapshot == bodySnapshot) return
        val now = System.currentTimeMillis()
        revisionDao.insertRevision(
            RevisionEntity(
                id = UUID.randomUUID().toString(),
                chapterId = chapterId,
                bodySnapshot = bodySnapshot,
                wordCount = countWords(bodySnapshot),
                createdAt = now
            )
        )
    }

    override suspend fun restoreRevision(chapterId: String, revisionId: String) {
        val chapter = chapterDao.getChapter(chapterId) ?: throw IllegalStateException("Bölüm bulunamadı.")
        val revision = revisionDao.getRevision(revisionId, chapterId) ?: throw IllegalStateException("Sürüm bulunamadı.")
        if (chapter.body == revision.bodySnapshot) return
        val now = System.currentTimeMillis()

        revisionDao.insertRevision(
            RevisionEntity(
                id = UUID.randomUUID().toString(),
                chapterId = chapterId,
                bodySnapshot = chapter.body,
                wordCount = countWords(chapter.body),
                createdAt = now
            )
        )
        chapterDao.updateChapter(chapter.copy(body = revision.bodySnapshot, updatedAt = now))
    }

    // --- Characters ---
    override fun observeCharacters(projectId: String): Flow<List<StoryCharacter>> =
        characterDao.observeCharacters(projectId).map { list -> list.map { it.toDomain() } }

    override suspend fun getCharacters(projectId: String): List<StoryCharacter> =
        characterDao.getCharacters(projectId).map { it.toDomain() }

    override suspend fun saveCharacter(
        characterId: String?,
        projectId: String,
        name: String,
        role: String,
        description: String,
        traits: String,
        backstory: String
    ) {
        val normalizedName = name.trim()
        require(normalizedName.isNotEmpty()) { "Karakter adı boş olamaz." }
        val now = System.currentTimeMillis()
        if (characterId == null) {
            characterDao.insertCharacter(
                CharacterEntity(
                    id = UUID.randomUUID().toString(),
                    projectId = projectId,
                    name = normalizedName,
                    role = role.trim(),
                    description = description.trim(),
                    traits = traits.trim(),
                    backstory = backstory.trim(),
                    createdAt = now,
                    updatedAt = now
                )
            )
        } else {
            val existing = characterDao.getCharacter(characterId) ?: throw IllegalStateException("Karakter bulunamadı.")
            characterDao.updateCharacter(
                existing.copy(
                    name = normalizedName,
                    role = role.trim(),
                    description = description.trim(),
                    traits = traits.trim(),
                    backstory = backstory.trim(),
                    updatedAt = now
                )
            )
        }
    }

    override suspend fun deleteCharacter(projectId: String, characterId: String) {
        val now = System.currentTimeMillis()
        syncDao.insertTombstone(
            SyncTombstoneEntity(
                id = UUID.randomUUID().toString(),
                entityType = "character",
                recordId = characterId,
                projectId = projectId,
                deletedAt = now
            )
        )
        characterDao.deleteCharacter(characterId, projectId)
    }

    override fun observeRelationships(projectId: String): Flow<List<CharacterRelationship>> =
        characterDao.observeRelationships(projectId).map { list -> list.map { it.toDomain() } }

    override suspend fun saveRelationship(
        relationshipId: String?,
        projectId: String,
        fromCharacterId: String,
        toCharacterId: String,
        relationshipType: String,
        description: String
    ) {
        val type = relationshipType.trim()
        require(type.isNotEmpty()) { "İlişki türü boş olamaz." }
        require(fromCharacterId != toCharacterId) { "Bir karakter kendisiyle ilişkilendirilemez." }
        val now = System.currentTimeMillis()
        if (relationshipId == null) {
            characterDao.insertRelationship(
                CharacterRelationshipEntity(
                    id = UUID.randomUUID().toString(),
                    projectId = projectId,
                    fromCharacterId = fromCharacterId,
                    toCharacterId = toCharacterId,
                    relationshipType = type,
                    description = description.trim(),
                    createdAt = now,
                    updatedAt = now
                )
            )
        } else {
            characterDao.updateRelationship(
                CharacterRelationshipEntity(
                    id = relationshipId,
                    projectId = projectId,
                    fromCharacterId = fromCharacterId,
                    toCharacterId = toCharacterId,
                    relationshipType = type,
                    description = description.trim(),
                    createdAt = now,
                    updatedAt = now
                )
            )
        }
    }

    override suspend fun deleteRelationship(projectId: String, relationshipId: String) {
        val now = System.currentTimeMillis()
        syncDao.insertTombstone(
            SyncTombstoneEntity(
                id = UUID.randomUUID().toString(),
                entityType = "relationship",
                recordId = relationshipId,
                projectId = projectId,
                deletedAt = now
            )
        )
        characterDao.deleteRelationship(relationshipId, projectId)
    }

    // --- Sources ---
    override fun observeSources(projectId: String): Flow<List<SourceReference>> =
        sourceDao.observeSources(projectId).map { list -> list.map { it.toDomain() } }

    override suspend fun saveSource(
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
    ) {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Kaynak başlığı boş olamaz." }
        val now = System.currentTimeMillis()
        if (sourceId == null) {
            sourceDao.insertSource(
                SourceEntity(
                    id = UUID.randomUUID().toString(),
                    projectId = projectId,
                    sourceType = type.name.lowercase(),
                    title = normalizedTitle,
                    author = author.trim(),
                    publisher = publisher.trim(),
                    publicationYear = publicationYear,
                    url = url.trim(),
                    accessedAt = accessedAt.trim(),
                    notes = notes.trim(),
                    createdAt = now,
                    updatedAt = now
                )
            )
        } else {
            val existing = sourceDao.getSource(sourceId) ?: throw IllegalStateException("Kaynak bulunamadı.")
            sourceDao.updateSource(
                existing.copy(
                    sourceType = type.name.lowercase(),
                    title = normalizedTitle,
                    author = author.trim(),
                    publisher = publisher.trim(),
                    publicationYear = publicationYear,
                    url = url.trim(),
                    accessedAt = accessedAt.trim(),
                    notes = notes.trim(),
                    updatedAt = now
                )
            )
        }
    }

    override suspend fun deleteSource(projectId: String, sourceId: String) {
        val now = System.currentTimeMillis()
        syncDao.insertTombstone(
            SyncTombstoneEntity(
                id = UUID.randomUUID().toString(),
                entityType = "source",
                recordId = sourceId,
                projectId = projectId,
                deletedAt = now
            )
        )
        sourceDao.deleteSource(sourceId, projectId)
    }

    // --- World Notes & Timeline ---
    override fun observeWorldNotes(projectId: String): Flow<List<WorldNote>> =
        storyMemoryDao.observeWorldNotes(projectId).map { list -> list.map { it.toDomain() } }

    override suspend fun saveWorldNote(
        id: String?,
        projectId: String,
        category: WorldNoteCategory,
        title: String,
        content: String
    ) {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Not başlığı boş olamaz." }
        val now = System.currentTimeMillis()
        if (id == null) {
            storyMemoryDao.insertWorldNote(
                WorldNoteEntity(
                    id = UUID.randomUUID().toString(),
                    projectId = projectId,
                    category = category.name.lowercase(),
                    title = normalizedTitle,
                    content = content.trim(),
                    createdAt = now,
                    updatedAt = now
                )
            )
        } else {
            val existing = storyMemoryDao.getWorldNote(id) ?: throw IllegalStateException("Evren notu bulunamadı.")
            storyMemoryDao.updateWorldNote(
                existing.copy(
                    category = category.name.lowercase(),
                    title = normalizedTitle,
                    content = content.trim(),
                    updatedAt = now
                )
            )
        }
    }

    override suspend fun deleteWorldNote(projectId: String, noteId: String) {
        val now = System.currentTimeMillis()
        syncDao.insertTombstone(
            SyncTombstoneEntity(
                id = UUID.randomUUID().toString(),
                entityType = "world_note",
                recordId = noteId,
                projectId = projectId,
                deletedAt = now
            )
        )
        storyMemoryDao.deleteWorldNote(noteId, projectId)
    }

    override fun observeTimelineEvents(projectId: String): Flow<List<TimelineEvent>> =
        storyMemoryDao.observeTimelineEvents(projectId).map { list -> list.map { it.toDomain() } }

    override suspend fun saveTimelineEvent(
        id: String?,
        projectId: String,
        title: String,
        storyDate: String,
        description: String
    ) {
        val normalizedTitle = title.trim()
        require(normalizedTitle.isNotEmpty()) { "Olay başlığı boş olamaz." }
        val now = System.currentTimeMillis()
        if (id == null) {
            val nextOrder = storyMemoryDao.getMaxTimelineSortOrder(projectId) + 1
            storyMemoryDao.insertTimelineEvent(
                TimelineEventEntity(
                    id = UUID.randomUUID().toString(),
                    projectId = projectId,
                    title = normalizedTitle,
                    storyDate = storyDate.trim(),
                    description = description.trim(),
                    sortOrder = nextOrder,
                    createdAt = now,
                    updatedAt = now
                )
            )
        } else {
            val existing = storyMemoryDao.getTimelineEvents(projectId).firstOrNull { it.id == id }
                ?: throw IllegalStateException("Olay bulunamadı.")
            storyMemoryDao.updateTimelineEvent(
                existing.copy(
                    title = normalizedTitle,
                    storyDate = storyDate.trim(),
                    description = description.trim(),
                    updatedAt = now
                )
            )
        }
    }

    override suspend fun deleteTimelineEvent(projectId: String, eventId: String) {
        val now = System.currentTimeMillis()
        syncDao.insertTombstone(
            SyncTombstoneEntity(
                id = UUID.randomUUID().toString(),
                entityType = "timeline_event",
                recordId = eventId,
                projectId = projectId,
                deletedAt = now
            )
        )
        storyMemoryDao.deleteTimelineEvent(eventId, projectId)
    }

    override suspend fun reorderTimelineEvents(projectId: String, eventIds: List<String>) {
        val now = System.currentTimeMillis()
        eventIds.forEachIndexed { index, eventId ->
            val event = storyMemoryDao.getTimelineEvents(projectId).firstOrNull { it.id == eventId } ?: return@forEachIndexed
            storyMemoryDao.updateTimelineEvent(event.copy(sortOrder = index, updatedAt = now))
        }
    }
}
