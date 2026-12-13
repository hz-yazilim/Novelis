package com.hzyazilim.novelis.domain.model

enum class SourceType(val label: String) {
    BOOK("Kitap"),
    ARTICLE("Makale"),
    WEBSITE("Web sitesi"),
    REPORT("Rapor"),
    OTHER("Diğer")
}

data class SourceReference(
    val id: String,
    val projectId: String,
    val type: SourceType,
    val title: String,
    val author: String,
    val publisher: String,
    val publicationYear: Int?,
    val url: String,
    val accessedAt: String,
    val notes: String,
    val createdAt: Long,
    val updatedAt: Long
) {
    val citationText: String
        get() {
            val parts = mutableListOf<String>()
            if (author.isNotBlank()) parts.add(author)
            if (publicationYear != null) parts.add("($publicationYear).")
            parts.add("$title.")
            if (publisher.isNotBlank()) parts.add("$publisher.")
            if (url.isNotBlank()) parts.add(url)
            return parts.joinToString(" ")
        }
}
