package com.hzyazilim.novelis.domain.model

enum class ProjectType { FICTION, NONFICTION }

data class Project(
    val id: String,
    val title: String,
    val description: String,
    val type: ProjectType,
    val createdAt: Long,
    val updatedAt: Long,
    val archivedAt: Long? = null,
    val deletedAt: Long? = null
)
