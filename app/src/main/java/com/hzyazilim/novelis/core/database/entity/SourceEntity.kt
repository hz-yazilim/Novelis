package com.hzyazilim.novelis.core.database.entity

import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "sources",
    foreignKeys = [
        ForeignKey(
            entity = ProjectEntity::class,
            parentColumns = ["id"],
            childColumns = ["projectId"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index("projectId")]
)
data class SourceEntity(
    @PrimaryKey
    val id: String,
    val projectId: String,
    val sourceType: String = "book",
    val title: String,
    val author: String = "",
    val publisher: String = "",
    val publicationYear: Int? = null,
    val url: String = "",
    val accessedAt: String = "",
    val notes: String = "",
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = System.currentTimeMillis()
)
