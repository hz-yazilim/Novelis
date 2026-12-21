package com.hzyazilim.novelis.domain.model

data class StoryCharacter(
    val id: String,
    val projectId: String,
    val name: String,
    val role: String,
    val description: String,
    val traits: String,
    val backstory: String,
    val createdAt: Long,
    val updatedAt: Long
)

data class CharacterRelationship(
    val id: String,
    val projectId: String,
    val fromCharacterId: String,
    val toCharacterId: String,
    val relationshipType: String,
    val description: String,
    val createdAt: Long,
    val updatedAt: Long
)
