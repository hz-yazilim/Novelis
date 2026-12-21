package com.hzyazilim.novelis.ui.screens

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.LibraryBooks
import androidx.compose.material.icons.automirrored.outlined.MenuBook
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.MoreVert
import androidx.compose.material.icons.outlined.PeopleAlt
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.domain.model.Chapter
import com.hzyazilim.novelis.domain.model.ProjectType
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.GoldDark
import com.hzyazilim.novelis.ui.theme.LightContainer
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProjectDetailScreen(
    projectId: String,
    repository: NovelisRepository,
    onBack: () -> Unit,
    onChapterClick: (String) -> Unit,
    onNavigateCharacters: (String) -> Unit,
    onNavigateStoryMemory: (String) -> Unit,
    onNavigateSources: (String) -> Unit,
    onOpenPdf: (Uri) -> Unit,
    onReadChapter: (String) -> Unit
) {
    val project by repository.observeProject(projectId).collectAsState(initial = null)
    val chapters by repository.observeChapters(projectId).collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()
    val context = androidx.compose.ui.platform.LocalContext.current
    val pdfPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            runCatching { context.contentResolver.takePersistableUriPermission(uri, android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION) }
            onOpenPdf(uri)
        }
    }

    var showCreateChapterDialog by remember { mutableStateOf(false) }
    var chapterToRename by remember { mutableStateOf<Chapter?>(null) }
    var chapterToDelete by remember { mutableStateOf<Chapter?>(null) }
    var menuExpanded by remember { mutableStateOf(false) }

    val currentProject = project ?: return

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(currentProject.title) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                },
                actions = {
                    Box {
                        IconButton(onClick = { menuExpanded = true }) {
                            Icon(Icons.Outlined.MoreVert, contentDescription = "Dışa aktar / İçe aktar")
                        }
                        DropdownMenu(
                            expanded = menuExpanded,
                            onDismissRequest = { menuExpanded = false }
                        ) {
                            DropdownMenuItem(
                                text = { Text("Kitabın tamamını TXT aktar") },
                                onClick = { menuExpanded = false }
                            )
                            DropdownMenuItem(
                                text = { Text("Kitabın tamamını Markdown aktar") },
                                onClick = { menuExpanded = false }
                            )
                            DropdownMenuItem(
                                text = { Text("Kitabın tamamını Word (DOCX) aktar") },
                                onClick = { menuExpanded = false }
                            )
                            DropdownMenuItem(
                                text = { Text("Kitabın tamamını EPUB aktar") },
                                onClick = { menuExpanded = false }
                            )
                        }
                    }

                    if (currentProject.type == ProjectType.FICTION) {
                        IconButton(onClick = { onNavigateCharacters(projectId) }) {
                            Icon(Icons.Outlined.PeopleAlt, contentDescription = "Karakterler")
                        }
                        IconButton(onClick = { onNavigateStoryMemory(projectId) }) {
                            Icon(Icons.Outlined.Public, contentDescription = "Kurgu hafızası")
                        }
                    } else {
                        IconButton(onClick = { onNavigateSources(projectId) }) {
                            Icon(Icons.AutoMirrored.Outlined.LibraryBooks, contentDescription = "Kaynakça")
                        }
                    }
                }
            )
        },
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = { showCreateChapterDialog = true },
                icon = { Icon(Icons.Outlined.Add, contentDescription = null) },
                text = { Text("Yeni bölüm") }
            )
        }
    ) { innerPadding ->
        if (chapters.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(28.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Icon(
                        Icons.AutoMirrored.Outlined.MenuBook,
                        contentDescription = null,
                        modifier = Modifier.size(54.dp),
                        tint = MaterialTheme.colorScheme.primary
                    )
                    Spacer(Modifier.height(14.dp))
                    Text("Bu projede henüz bölüm yok.")
                    Spacer(Modifier.height(12.dp))
                    Button(onClick = { pdfPicker.launch(arrayOf("application/pdf")) }) { Text("Dosyalardan PDF Aç") }
                    Spacer(Modifier.height(8.dp))
                    if (currentProject.type == ProjectType.FICTION) {
                        TextButton(onClick = { onNavigateCharacters(projectId) }) { Text("Karakterleri yönet") }
                        TextButton(onClick = { onNavigateStoryMemory(projectId) }) { Text("Dünya ve kurgu hafızası") }
                    } else {
                        TextButton(onClick = { onNavigateSources(projectId) }) { Text("Kaynakça ve referanslar") }
                    }
                    Spacer(Modifier.height(12.dp))
                    TextButton(onClick = { showCreateChapterDialog = true }) {
                        Text("İlk bölümü oluştur")
                    }
                }
            }
        } else {
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding),
                contentPadding = PaddingValues(horizontal = 20.dp, vertical = 16.dp)
            ) {
                item {
                    Card(modifier = Modifier.fillMaxWidth().padding(bottom = 14.dp)) {
                        Column(modifier = Modifier.padding(12.dp)) {
                            Text("Kitap araçları", fontWeight = FontWeight.Bold)
                            Spacer(Modifier.height(8.dp))
                            Button(
                                onClick = { pdfPicker.launch(arrayOf("application/pdf")) },
                                modifier = Modifier.fillMaxWidth()
                            ) { Text("Telefon dosyalarından PDF aç") }
                            if (currentProject.type == ProjectType.FICTION) {
                                TextButton(onClick = { onNavigateCharacters(projectId) }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Karakterleri yönet")
                                }
                                TextButton(onClick = { onNavigateStoryMemory(projectId) }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Dünya ve kurgu hafızası")
                                }
                            } else {
                                TextButton(onClick = { onNavigateSources(projectId) }, modifier = Modifier.fillMaxWidth()) {
                                    Text("Kaynakça ve referanslar")
                                }
                            }
                        }
                    }
                }
                itemsIndexed(chapters, key = { _, ch -> ch.id }) { index, chapter ->
                    ChapterCard(
                        index = index + 1,
                        chapter = chapter,
                        onClick = { onChapterClick(chapter.id) },
                        onRead = { onReadChapter(chapter.id) },
                        onRename = { chapterToRename = chapter },
                        onDelete = { chapterToDelete = chapter }
                    )
                    Spacer(Modifier.height(10.dp))
                }
            }
        }
    }

    if (showCreateChapterDialog) {
        var chapterTitle by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showCreateChapterDialog = false },
            title = { Text("Yeni bölüm") },
            text = {
                OutlinedTextField(
                    value = chapterTitle,
                    onValueChange = { chapterTitle = it },
                    label = { Text("Bölüm adı") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        if (chapterTitle.isNotBlank()) {
                            scope.launch {
                                repository.createChapter(projectId, chapterTitle)
                                showCreateChapterDialog = false
                            }
                        }
                    },
                    enabled = chapterTitle.isNotBlank()
                ) {
                    Text("Oluştur")
                }
            },
            dismissButton = {
                TextButton(onClick = { showCreateChapterDialog = false }) {
                    Text("Vazgeç")
                }
            }
        )
    }

    chapterToRename?.let { chapter ->
        var newTitle by remember { mutableStateOf(chapter.title) }
        AlertDialog(
            onDismissRequest = { chapterToRename = null },
            title = { Text("Bölüm adını düzenle") },
            text = {
                OutlinedTextField(
                    value = newTitle,
                    onValueChange = { newTitle = it },
                    label = { Text("Bölüm adı") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        if (newTitle.isNotBlank()) {
                            scope.launch {
                                repository.updateChapterTitle(chapter.id, newTitle)
                                chapterToRename = null
                            }
                        }
                    },
                    enabled = newTitle.isNotBlank()
                ) {
                    Text("Kaydet")
                }
            },
            dismissButton = {
                TextButton(onClick = { chapterToRename = null }) {
                    Text("Vazgeç")
                }
            }
        )
    }

    chapterToDelete?.let { chapter ->
        AlertDialog(
            onDismissRequest = { chapterToDelete = null },
            title = { Text("Bölüm silinsin mi?") },
            text = { Text("\"${chapter.title}\" ve bu bölüme ait sürüm geçmişi kalıcı olarak silinecek.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        scope.launch {
                            repository.deleteChapter(chapter.id)
                            chapterToDelete = null
                        }
                    }
                ) {
                    Text("Sil", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { chapterToDelete = null }) {
                    Text("Vazgeç")
                }
            }
        )
    }
}

@Composable
private fun ChapterCard(
    index: Int,
    chapter: Chapter,
    onClick: () -> Unit,
    onRead: () -> Unit,
    onRename: () -> Unit,
    onDelete: () -> Unit
) {
    var menuExpanded by remember { mutableStateOf(false) }
    val wordCount = remember(chapter.body) {
        val trimmed = chapter.body.trim()
        if (trimmed.isEmpty()) 0 else trimmed.split(Regex("\\s+")).size
    }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .clickable(onClick = onClick),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 18.dp, vertical = 14.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .background(LightContainer, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = "$index",
                    fontWeight = FontWeight.Bold,
                    color = GoldDark,
                    fontSize = 14.sp
                )
            }
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    chapter.title,
                    fontWeight = FontWeight.Bold,
                    style = MaterialTheme.typography.titleMedium
                )
                Spacer(Modifier.height(2.dp))
                Text(
                    "$wordCount kelime",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Row {
                    TextButton(onClick = onRead) { Text("Oku") }
                    TextButton(onClick = onClick) { Text("Düzenle") }
                }
            }
            Box {
                IconButton(onClick = { menuExpanded = true }) {
                    Icon(Icons.Outlined.MoreVert, contentDescription = "İşlemler")
                }
                DropdownMenu(
                    expanded = menuExpanded,
                    onDismissRequest = { menuExpanded = false }
                ) {
                    DropdownMenuItem(
                        text = { Text("Adını düzenle") },
                        onClick = {
                            menuExpanded = false
                            onRename()
                        }
                    )
                    DropdownMenuItem(
                        text = { Text("Bölümü sil") },
                        onClick = {
                            menuExpanded = false
                            onDelete()
                        }
                    )
                }
            }
        }
    }
}
