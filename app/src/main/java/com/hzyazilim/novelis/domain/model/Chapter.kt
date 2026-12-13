package com.hzyazilim.novelis.domain.model

data class Chapter(
    val id: String,
    val projectId: String,
    val title: String,
    val body: String,
    val sortOrder: Int,
    val createdAt: Long,
    val updatedAt: Long
)

data class ChapterRevision(
    val id: String,
    val chapterId: String,
    val bodySnapshot: String,
    val wordCount: Int,
    val createdAt: Long
)
