package com.hzyazilim.novelis.ui.screens

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.History
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.hzyazilim.novelis.domain.model.ChapterRevision
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.GoldDark
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun RevisionHistoryScreen(
    chapterId: String,
    repository: NovelisRepository,
    onBack: () -> Unit
) {
    val revisions by repository.observeRevisions(chapterId).collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()
    var selectedRevision by remember { mutableStateOf<ChapterRevision?>(null) }

    val dateFormat = remember { SimpleDateFormat("dd.MM.yyyy HH:mm", Locale.getDefault()) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Sürüm geçmişi") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                }
            )
        }
    ) { innerPadding ->
        if (revisions.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(28.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    "Henüz kayıtlı bir eski sürüm yok. Bölümden çıkarken yapılan anlamlı değişiklikler burada saklanır.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
        } else {
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding),
                contentPadding = PaddingValues(16.dp)
            ) {
                items(revisions, key = { it.id }) { revision ->
                    Card(
                        modifier = Modifier.fillMaxWidth(),
                        shape = RoundedCornerShape(16.dp),
                        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
                    ) {
                        Column(modifier = Modifier.padding(16.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Outlined.History, contentDescription = null, tint = GoldDark)
                                Spacer(Modifier.width(8.dp))
                                Text(
                                    dateFormat.format(Date(revision.createdAt)),
                                    fontWeight = FontWeight.Bold,
                                    modifier = Modifier.weight(1f)
                                )
                                Text(
                                    "${revision.wordCount} kelime",
                                    style = MaterialTheme.typography.bodySmall,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                            }
                            Spacer(Modifier.height(10.dp))
                            val preview = if (revision.bodySnapshot.length > 140) {
                                revision.bodySnapshot.substring(0, 140) + "…"
                            } else revision.bodySnapshot.ifEmpty { "Boş metin" }
                            Text(preview, style = MaterialTheme.typography.bodyMedium)
                            Spacer(Modifier.height(12.dp))
                            Box(modifier = Modifier.align(Alignment.End)) {
                                OutlinedButton(onClick = { selectedRevision = revision }) {
                                    Text("Bu sürüme dön")
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                }
            }
        }
    }

    selectedRevision?.let { revision ->
        AlertDialog(
            onDismissRequest = { selectedRevision = null },
            title = { Text("Bu sürüme dönülsün mü?") },
            text = { Text("Mevcut metnin de sürüm geçmişine yedeklenecek. Bu işlem yalnızca bu bölümü etkiler.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.restoreRevision(chapterId, revision.id)
                        selectedRevision = null
                        onBack()
                    }
                }) {
                    Text("Sürümü geri yükle")
                }
            },
            dismissButton = {
                TextButton(onClick = { selectedRevision = null }) {
                    Text("Vazgeç")
                }
            }
        )
    }
}
