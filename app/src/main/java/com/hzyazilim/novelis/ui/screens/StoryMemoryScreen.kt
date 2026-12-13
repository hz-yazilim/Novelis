package com.hzyazilim.novelis.ui.screens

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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.MoreVert
import androidx.compose.material.icons.outlined.Public
import androidx.compose.material.icons.outlined.Timeline
import androidx.compose.material3.AlertDialog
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
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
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
import com.hzyazilim.novelis.domain.model.TimelineEvent
import com.hzyazilim.novelis.domain.model.WorldNote
import com.hzyazilim.novelis.domain.model.WorldNoteCategory
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.GoldDark
import com.hzyazilim.novelis.ui.theme.LightContainer
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun StoryMemoryScreen(
    projectId: String,
    repository: NovelisRepository,
    onBack: () -> Unit
) {
    var selectedTab by remember { mutableIntStateOf(0) }

    val worldNotes by repository.observeWorldNotes(projectId).collectAsState(initial = emptyList())
    val timelineEvents by repository.observeTimelineEvents(projectId).collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()

    var showNoteDialog by remember { mutableStateOf(false) }
    var editingNote by remember { mutableStateOf<WorldNote?>(null) }
    var noteToDelete by remember { mutableStateOf<WorldNote?>(null) }

    var showEventDialog by remember { mutableStateOf(false) }
    var editingEvent by remember { mutableStateOf<TimelineEvent?>(null) }
    var eventToDelete by remember { mutableStateOf<TimelineEvent?>(null) }

    Scaffold(
        topBar = {
            Column {
                TopAppBar(
                    title = { Text("Kurgu hafızası") },
                    navigationIcon = {
                        IconButton(onClick = onBack) {
                            Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                        }
                    }
                )
                TabRow(selectedTabIndex = selectedTab) {
                    Tab(
                        selected = selectedTab == 0,
                        onClick = { selectedTab = 0 },
                        text = { Text("Evren") },
                        icon = { Icon(Icons.Outlined.Public, contentDescription = null) }
                    )
                    Tab(
                        selected = selectedTab == 1,
                        onClick = { selectedTab = 1 },
                        text = { Text("Zaman çizelgesi") },
                        icon = { Icon(Icons.Outlined.Timeline, contentDescription = null) }
                    )
                }
            }
        },
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = {
                    if (selectedTab == 0) {
                        editingNote = null
                        showNoteDialog = true
                    } else {
                        editingEvent = null
                        showEventDialog = true
                    }
                },
                icon = { Icon(Icons.Outlined.Add, contentDescription = null) },
                text = { Text(if (selectedTab == 0) "Not ekle" else "Olay ekle") }
            )
        }
    ) { innerPadding ->
        if (selectedTab == 0) {
            // World Notes
            if (worldNotes.isEmpty()) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(innerPadding)
                        .padding(28.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        "Henüz evren bilgisi yok. Mekânları, kuralları, kültürleri ve önemli nesneleri burada saklayabilirsin.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                }
            } else {
                LazyColumn(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(innerPadding),
                    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 16.dp)
                ) {
                    items(worldNotes, key = { it.id }) { note ->
                        WorldNoteCard(
                            note = note,
                            onEdit = {
                                editingNote = note
                                showNoteDialog = true
                            },
                            onDelete = { noteToDelete = note }
                        )
                        Spacer(Modifier.height(10.dp))
                    }
                }
            }
        } else {
            // Timeline Events
            if (timelineEvents.isEmpty()) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(innerPadding)
                        .padding(28.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        "Henüz olay eklenmedi. Hikâyenin olaylarını sırayla kaydet.",
                        style = MaterialTheme.typography.bodyMedium
                    )
                }
            } else {
                LazyColumn(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(innerPadding),
                    contentPadding = PaddingValues(horizontal = 16.dp, vertical = 16.dp)
                ) {
                    itemsIndexed(timelineEvents, key = { _, ev -> ev.id }) { index, event ->
                        TimelineEventCard(
                            index = index + 1,
                            event = event,
                            onEdit = {
                                editingEvent = event
                                showEventDialog = true
                            },
                            onDelete = { eventToDelete = event }
                        )
                        Spacer(Modifier.height(10.dp))
                    }
                }
            }
        }
    }

    if (showNoteDialog) {
        WorldNoteDialog(
            note = editingNote,
            onDismiss = { showNoteDialog = false },
            onSave = { category, title, content ->
                scope.launch {
                    repository.saveWorldNote(
                        id = editingNote?.id,
                        projectId = projectId,
                        category = category,
                        title = title,
                        content = content
                    )
                    showNoteDialog = false
                }
            }
        )
    }

    if (showEventDialog) {
        TimelineEventDialog(
            event = editingEvent,
            onDismiss = { showEventDialog = false },
            onSave = { title, storyDate, desc ->
                scope.launch {
                    repository.saveTimelineEvent(
                        id = editingEvent?.id,
                        projectId = projectId,
                        title = title,
                        storyDate = storyDate,
                        description = desc
                    )
                    showEventDialog = false
                }
            }
        )
    }

    noteToDelete?.let { note ->
        AlertDialog(
            onDismissRequest = { noteToDelete = null },
            title = { Text("Evren notu silinsin mi?") },
            text = { Text("\"${note.title}\" notu kalıcı olarak silinecek.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.deleteWorldNote(projectId, note.id)
                        noteToDelete = null
                    }
                }) {
                    Text("Sil", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { noteToDelete = null }) { Text("Vazgeç") } }
        )
    }

    eventToDelete?.let { event ->
        AlertDialog(
            onDismissRequest = { eventToDelete = null },
            title = { Text("Olay silinsin mi?") },
            text = { Text("\"${event.title}\" olayı kalıcı olarak silinecek.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.deleteTimelineEvent(projectId, event.id)
                        eventToDelete = null
                    }
                }) {
                    Text("Sil", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { eventToDelete = null }) { Text("Vazgeç") } }
        )
    }
}

@Composable
private fun WorldNoteCard(
    note: WorldNote,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    var menuExpanded by remember { mutableStateOf(false) }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .clickable(onClick = onEdit),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    note.title,
                    fontWeight = FontWeight.Bold,
                    style = MaterialTheme.typography.titleMedium
                )
                Spacer(Modifier.height(4.dp))
                Text(
                    "${note.category.label} · ${note.content}",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 3
                )
            }
            Box {
                IconButton(onClick = { menuExpanded = true }) {
                    Icon(Icons.Outlined.MoreVert, contentDescription = "İşlemler")
                }
                DropdownMenu(expanded = menuExpanded, onDismissRequest = { menuExpanded = false }) {
                    DropdownMenuItem(text = { Text("Düzenle") }, onClick = { menuExpanded = false; onEdit() })
                    DropdownMenuItem(text = { Text("Sil") }, onClick = { menuExpanded = false; onDelete() })
                }
            }
        }
    }
}

@Composable
private fun TimelineEventCard(
    index: Int,
    event: TimelineEvent,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    var menuExpanded by remember { mutableStateOf(false) }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .clickable(onClick = onEdit),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .background(LightContainer, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Text("$index", fontWeight = FontWeight.Bold, color = GoldDark, fontSize = 14.sp)
            }
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(event.title, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
                Spacer(Modifier.height(2.dp))
                val subtitle = listOfNotNull(
                    event.storyDate.ifBlank { null },
                    event.description.ifBlank { null }
                ).joinToString(" · ")
                if (subtitle.isNotBlank()) {
                    Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant, maxLines = 3)
                }
            }
            Box {
                IconButton(onClick = { menuExpanded = true }) {
                    Icon(Icons.Outlined.MoreVert, contentDescription = "İşlemler")
                }
                DropdownMenu(expanded = menuExpanded, onDismissRequest = { menuExpanded = false }) {
                    DropdownMenuItem(text = { Text("Düzenle") }, onClick = { menuExpanded = false; onEdit() })
                    DropdownMenuItem(text = { Text("Sil") }, onClick = { menuExpanded = false; onDelete() })
                }
            }
        }
    }
}

@Composable
private fun WorldNoteDialog(
    note: WorldNote?,
    onDismiss: () -> Unit,
    onSave: (WorldNoteCategory, String, String) -> Unit
) {
    var category by remember { mutableStateOf(note?.category ?: WorldNoteCategory.PLACE) }
    var title by remember { mutableStateOf(note?.title ?: "") }
    var content by remember { mutableStateOf(note?.content ?: "") }
    var catExpanded by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (note == null) "Evren notu ekle" else "Evren notunu düzenle") },
        text = {
            Column {
                Box {
                    TextButton(onClick = { catExpanded = true }) {
                        Text("Kategori: ${category.label} ▾")
                    }
                    DropdownMenu(expanded = catExpanded, onDismissRequest = { catExpanded = false }) {
                        WorldNoteCategory.entries.forEach { cat ->
                            DropdownMenuItem(text = { Text(cat.label) }, onClick = { category = cat; catExpanded = false })
                        }
                    }
                }
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Başlık") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = content, onValueChange = { content = it }, label = { Text("Açıklama ve bilgiler") }, modifier = Modifier.fillMaxWidth())
            }
        },
        confirmButton = {
            TextButton(
                onClick = { if (title.isNotBlank()) onSave(category, title, content) },
                enabled = title.isNotBlank()
            ) { Text("Kaydet") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Vazgeç") } }
    )
}

@Composable
private fun TimelineEventDialog(
    event: TimelineEvent?,
    onDismiss: () -> Unit,
    onSave: (String, String, String) -> Unit
) {
    var title by remember { mutableStateOf(event?.title ?: "") }
    var date by remember { mutableStateOf(event?.storyDate ?: "") }
    var desc by remember { mutableStateOf(event?.description ?: "") }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (event == null) "Olay ekle" else "Olayı düzenle") },
        text = {
            Column {
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Olay başlığı") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = date, onValueChange = { date = it }, label = { Text("Hikâye zamanı (örn. 3. yıl, kış)") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = desc, onValueChange = { desc = it }, label = { Text("Açıklama") }, modifier = Modifier.fillMaxWidth())
            }
        },
        confirmButton = {
            TextButton(
                onClick = { if (title.isNotBlank()) onSave(title, date, desc) },
                enabled = title.isNotBlank()
            ) { Text("Kaydet") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Vazgeç") } }
    )
}
