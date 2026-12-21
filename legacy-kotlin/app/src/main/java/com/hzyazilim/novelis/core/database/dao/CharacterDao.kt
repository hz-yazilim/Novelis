package com.hzyazilim.novelis.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Update
import com.hzyazilim.novelis.core.database.entity.CharacterEntity
import com.hzyazilim.novelis.core.database.entity.CharacterRelationshipEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface CharacterDao {
    @Query("SELECT * FROM characters WHERE projectId = :projectId ORDER BY name ASC")
    fun observeCharacters(projectId: String): Flow<List<CharacterEntity>>

    @Query("SELECT * FROM characters WHERE projectId = :projectId ORDER BY name ASC")
    suspend fun getCharacters(projectId: String): List<CharacterEntity>

    @Query("SELECT * FROM characters WHERE id = :characterId LIMIT 1")
    suspend fun getCharacter(characterId: String): CharacterEntity?

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertCharacter(character: CharacterEntity)

    @Update
    suspend fun updateCharacter(character: CharacterEntity)

    @Query("DELETE FROM characters WHERE id = :characterId AND projectId = :projectId")
    suspend fun deleteCharacter(characterId: String, projectId: String)

    @Query("SELECT * FROM character_relationships WHERE projectId = :projectId ORDER BY createdAt ASC")
    fun observeRelationships(projectId: String): Flow<List<CharacterRelationshipEntity>>

    @Query("SELECT * FROM character_relationships WHERE projectId = :projectId ORDER BY createdAt ASC")
    suspend fun getRelationships(projectId: String): List<CharacterRelationshipEntity>

    @Insert(onConflict = OnConflictStrategy.ABORT)
    suspend fun insertRelationship(relationship: CharacterRelationshipEntity)

    @Update
    suspend fun updateRelationship(relationship: CharacterRelationshipEntity)

    @Query("DELETE FROM character_relationships WHERE id = :relationshipId AND projectId = :projectId")
    suspend fun deleteRelationship(relationshipId: String, projectId: String)
}
