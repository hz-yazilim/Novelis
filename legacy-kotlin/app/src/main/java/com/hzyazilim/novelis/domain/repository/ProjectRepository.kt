package com.hzyazilim.novelis.domain.repository

import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import kotlinx.coroutines.flow.Flow

interface ProjectRepository {
    fun observeActiveProjects(): Flow<List<ProjectEntity>>
    suspend fun createProject(
        title: String,
        description: String,
        type: String
    ): Long
}
