package com.hzyazilim.novelis.data.repository

import com.hzyazilim.novelis.core.database.dao.ProjectDao
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.domain.repository.ProjectRepository
import kotlinx.coroutines.flow.Flow
import java.util.UUID

@Deprecated("Use RoomNovelisRepository instead")
class RoomProjectRepository(
    private val projectDao: ProjectDao
) : ProjectRepository {
    override fun observeActiveProjects(): Flow<List<ProjectEntity>> =
        projectDao.observeActiveProjects()

    override suspend fun createProject(
        title: String,
        description: String,
        type: String
    ): Long {
        require(title.isNotBlank()) { "Project title cannot be blank." }
        val entity = ProjectEntity(
            id = UUID.randomUUID().toString(),
            title = title.trim(),
            description = description.trim(),
            projectType = type
        )
        projectDao.insertProject(entity)
        return 1L
    }
}
