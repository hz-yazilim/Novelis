package com.hzyazilim.novelis.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.domain.model.Chapter

private enum class ReadingPageSize { A4, A5, NOVEL }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChapterReaderScreen(chapter: Chapter, onBack: () -> Unit) {
    var pageSize by remember { mutableStateOf(ReadingPageSize.NOVEL) }
    var pageIndex by remember(chapter.id) { mutableIntStateOf(0) }
    val wordsPerPage = when (pageSize) {
        ReadingPageSize.A4 -> 650
        ReadingPageSize.A5 -> 420
        ReadingPageSize.NOVEL -> 300
    }
    val pages = remember(chapter.body, wordsPerPage) {
        val words = chapter.body.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }
        if (words.isEmpty()) listOf("") else words.chunked(wordsPerPage).map { it.joinToString(" ") }
    }
    val safePage = pageIndex.coerceIn(0, pages.lastIndex)

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Okuma modu") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                }
            )
        },
        bottomBar = {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 10.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                TextButton(onClick = { if (safePage > 0) pageIndex = safePage - 1 }, enabled = safePage > 0) {
                    Text("Önceki")
                }
                Text("Sayfa ${safePage + 1} / ${pages.size}", style = MaterialTheme.typography.labelLarge)
                TextButton(onClick = { if (safePage < pages.lastIndex) pageIndex = safePage + 1 }, enabled = safePage < pages.lastIndex) {
                    Text("Sonraki")
                }
            }
        }
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding)) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.Center
            ) {
                TextButton(onClick = { pageSize = ReadingPageSize.A4; pageIndex = 0 }) { Text(if (pageSize == ReadingPageSize.A4) "✓ A4" else "A4") }
                TextButton(onClick = { pageSize = ReadingPageSize.A5; pageIndex = 0 }) { Text(if (pageSize == ReadingPageSize.A5) "✓ A5" else "A5") }
                TextButton(onClick = { pageSize = ReadingPageSize.NOVEL; pageIndex = 0 }) { Text(if (pageSize == ReadingPageSize.NOVEL) "✓ Roman" else "Roman") }
            }
            Box(
                modifier = Modifier.fillMaxSize().background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.25f)),
                contentAlignment = Alignment.TopCenter
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth(if (pageSize == ReadingPageSize.A4) 0.94f else if (pageSize == ReadingPageSize.A5) 0.84f else 0.78f)
                        .padding(top = 12.dp, bottom = 16.dp)
                        .background(MaterialTheme.colorScheme.surface)
                        .verticalScroll(rememberScrollState())
                        .padding(horizontal = 22.dp, vertical = 28.dp)
                ) {
                    Text(chapter.title, fontSize = 23.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(bottom = 22.dp))
                    Text(
                        pages[safePage],
                        fontSize = 17.sp,
                        lineHeight = 29.sp,
                        fontFamily = FontFamily.Serif,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                }
            }
        }
    }
}
