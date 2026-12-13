package com.hzyazilim.novelis.core.database.entity

import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "revisions",
    foreignKeys = [
        ForeignKey(
            entity = ChapterEntity::class,
            parentColumns = ["id"],
            childColumns = ["chapterId"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index("chapterId"), Index(value = ["chapterId", "createdAt"])]
)
data class RevisionEntity(
    @PrimaryKey
    val id: String,
    val chapterId: String,
    val bodySnapshot: String,
    val wordCount: Int,
    val createdAt: Long = System.currentTimeMillis()
)
