package com.hzyazilim.novelis.domain.model

enum class WorldNoteCategory(val label: String) {
    PLACE("Mekân"),
    ORGANIZATION("Kurum / grup"),
    RULE("Evren kuralı"),
    OBJECT("Önemli nesne"),
    CULTURE("Kültür"),
    OTHER("Diğer")
}

data class WorldNote(
    val id: String,
    val projectId: String,
    val category: WorldNoteCategory,
    val title: String,
    val content: String,
    val createdAt: Long,
    val updatedAt: Long
)

data class TimelineEvent(
    val id: String,
    val projectId: String,
    val title: String,
    val storyDate: String,
    val description: String,
    val sortOrder: Int,
    val createdAt: Long,
    val updatedAt: Long
)
