package com.hzyazilim.novelis.core.database.entity

import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "sync_tombstones",
    indices = [Index(value = ["entityType", "recordId"], unique = true)]
)
data class SyncTombstoneEntity(
    @PrimaryKey
    val id: String,
    val entityType: String,
    val recordId: String,
    val projectId: String,
    val deletedAt: Long = System.currentTimeMillis()
)
