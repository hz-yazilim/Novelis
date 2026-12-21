package com.hzyazilim.novelis.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.LibraryBooks
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Edit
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.hzyazilim.novelis.domain.model.SourceReference
import com.hzyazilim.novelis.domain.model.SourceType
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.GoldDark
import com.hzyazilim.novelis.ui.theme.LightContainer
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SourcesScreen(
    projectId: String,
    repository: NovelisRepository,
    onBack: () -> Unit
) {
    val sources by repository.observeSources(projectId).collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    var showSourceDialog by remember { mutableStateOf(false) }
    var editingSource by remember { mutableStateOf<SourceReference?>(null) }
    var sourceToDelete by remember { mutableStateOf<SourceReference?>(null) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Kaynakça") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                }
            )
        },
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = {
                    editingSource = null
                    showSourceDialog = true
                },
                icon = { Icon(Icons.Outlined.Add, contentDescription = null) },
                text = { Text("Kaynak ekle") }
            )
        }
    ) { innerPadding ->
        if (sources.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(28.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    "Henüz kaynak eklemedin. Kitap, makale, web sayfası ve rapor künyelerini bu projede saklayabilirsin.",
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
                items(sources, key = { it.id }) { source ->
                    SourceCard(
                        source = source,
                        onCopyCitation = {
                            val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                            clipboard.setPrimaryClip(ClipData.newPlainText("Citation", source.citationText))
                            Toast.makeText(context, "Kaynak künyesi kopyalandı.", Toast.LENGTH_SHORT).show()
                        },
                        onEdit = {
                            editingSource = source
                            showSourceDialog = true
                        },
                        onDelete = { sourceToDelete = source }
                    )
                    Spacer(Modifier.height(10.dp))
                }
            }
        }
    }

    if (showSourceDialog) {
        SourceDialog(
            source = editingSource,
            onDismiss = { showSourceDialog = false },
            onSave = { type, title, author, publisher, year, url, accessed, notes ->
                scope.launch {
                    repository.saveSource(
                        sourceId = editingSource?.id,
                        projectId = projectId,
                        type = type,
                        title = title,
                        author = author,
                        publisher = publisher,
                        publicationYear = year,
                        url = url,
                        accessedAt = accessed,
                        notes = notes
                    )
                    showSourceDialog = false
                }
            }
        )
    }

    sourceToDelete?.let { source ->
        AlertDialog(
            onDismissRequest = { sourceToDelete = null },
            title = { Text("Kaynak silinsin mi?") },
            text = { Text("\"${source.title}\" kaynakçasından kaldırılacak.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.deleteSource(projectId, source.id)
                        sourceToDelete = null
                    }
                }) {
                    Text("Sil", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { sourceToDelete = null }) { Text("Vazgeç") } }
        )
    }
}

@Composable
private fun SourceCard(
    source: SourceReference,
    onCopyCitation: () -> Unit,
    onEdit: () -> Unit,
    onDelete: () -> Unit
) {
    var expanded by remember { mutableStateOf(false) }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .clickable { expanded = !expanded },
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
    ) {
        Column(modifier = Modifier.padding(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .background(LightContainer, CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(Icons.AutoMirrored.Outlined.LibraryBooks, contentDescription = null, tint = GoldDark)
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(source.title, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
                    val subtitle = listOfNotNull(
                        source.type.label,
                        source.author.ifBlank { null },
                        source.publicationYear?.toString()
                    ).joinToString(" · ")
                    Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }

            if (expanded) {
                Spacer(Modifier.height(12.dp))
                if (source.publisher.isNotBlank()) SourceDetail(label = "Yayıncı", value = source.publisher)
                if (source.url.isNotBlank()) SourceDetail(label = "URL", value = source.url)
                if (source.accessedAt.isNotBlank()) SourceDetail(label = "Erişim tarihi", value = source.accessedAt)
                if (source.notes.isNotBlank()) SourceDetail(label = "Notlar", value = source.notes)

                Spacer(Modifier.height(6.dp))
                Text(source.citationText, fontStyle = FontStyle.Italic, style = MaterialTheme.typography.bodySmall)

                Row(modifier = Modifier.align(Alignment.End)) {
                    TextButton(onClick = onCopyCitation) {
                        Icon(Icons.Outlined.ContentCopy, contentDescription = null)
                        Text(" Kopyala")
                    }
                    TextButton(onClick = onEdit) {
                        Icon(Icons.Outlined.Edit, contentDescription = null)
                        Text(" Düzenle")
                    }
                    TextButton(onClick = onDelete) {
                        Icon(Icons.Outlined.Delete, contentDescription = null)
                        Text(" Sil")
                    }
                }
            }
        }
    }
}

@Composable
private fun SourceDetail(label: String, value: String) {
    Column(modifier = Modifier.padding(bottom = 6.dp)) {
        Text(label, style = MaterialTheme.typography.labelSmall, fontWeight = FontWeight.Bold, color = GoldDark)
        Text(value, style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun SourceDialog(
    source: SourceReference?,
    onDismiss: () -> Unit,
    onSave: (SourceType, String, String, String, Int?, String, String, String) -> Unit
) {
    var type by remember { mutableStateOf(source?.type ?: SourceType.BOOK) }
    var title by remember { mutableStateOf(source?.title ?: "") }
    var author by remember { mutableStateOf(source?.author ?: "") }
    var publisher by remember { mutableStateOf(source?.publisher ?: "") }
    var yearStr by remember { mutableStateOf(source?.publicationYear?.toString() ?: "") }
    var url by remember { mutableStateOf(source?.url ?: "") }
    var accessed by remember { mutableStateOf(source?.accessedAt ?: "") }
    var notes by remember { mutableStateOf(source?.notes ?: "") }

    var typeExpanded by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (source == null) "Kaynak ekle" else "Kaynağı düzenle") },
        text = {
            Column(modifier = Modifier.verticalScroll(rememberScrollState())) {
                Box {
                    TextButton(onClick = { typeExpanded = true }) {
                        Text("Kaynak türü: ${type.label} ▾")
                    }
                    DropdownMenu(expanded = typeExpanded, onDismissRequest = { typeExpanded = false }) {
                        SourceType.entries.forEach { st ->
                            DropdownMenuItem(text = { Text(st.label) }, onClick = { type = st; typeExpanded = false })
                        }
                    }
                }
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = title, onValueChange = { title = it }, label = { Text("Başlık *") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = author, onValueChange = { author = it }, label = { Text("Yazar / kurum") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = publisher, onValueChange = { publisher = it }, label = { Text("Yayınevi / yayıncı") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = yearStr, onValueChange = { yearStr = it }, label = { Text("Yayın yılı") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = url, onValueChange = { url = it }, label = { Text("URL") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = accessed, onValueChange = { accessed = it }, label = { Text("Erişim tarihi") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = notes, onValueChange = { notes = it }, label = { Text("Notlar") }, modifier = Modifier.fillMaxWidth())
            }
        },
        confirmButton = {
            TextButton(
                onClick = {
                    if (title.isNotBlank()) {
                        val year = yearStr.toIntOrNull()
                        onSave(type, title, author, publisher, year, url, accessed, notes)
                    }
                },
                enabled = title.isNotBlank()
            ) { Text("Kaydet") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Vazgeç") } }
    )
}
