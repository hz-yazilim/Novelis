package com.hzyazilim.novelis.data.repository

import com.hzyazilim.novelis.core.database.dao.ProjectDao
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.domain.repository.ProjectRepository
import kotlinx.coroutines.flow.Flow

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
        return projectDao.insertProject(
            ProjectEntity(
                title = title.trim(),
                description = description.trim(),
                type = type
            )
        )
    }
}
