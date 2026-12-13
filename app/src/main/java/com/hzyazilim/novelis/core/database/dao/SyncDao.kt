package com.hzyazilim.novelis.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import com.hzyazilim.novelis.core.database.entity.SyncStateEntity
import com.hzyazilim.novelis.core.database.entity.SyncTombstoneEntity

@Dao
interface SyncDao {
    @Query("SELECT * FROM sync_state WHERE `key` = :key LIMIT 1")
    suspend fun getSyncState(key: String): SyncStateEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun setSyncState(state: SyncStateEntity)

    @Query("SELECT * FROM sync_tombstones ORDER BY deletedAt ASC")
    suspend fun getTombstones(): List<SyncTombstoneEntity>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertTombstone(tombstone: SyncTombstoneEntity)

    @Query("DELETE FROM sync_tombstones WHERE id = :id")
    suspend fun deleteTombstone(id: String)
}
