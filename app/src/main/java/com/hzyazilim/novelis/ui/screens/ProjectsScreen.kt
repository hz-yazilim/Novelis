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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.Archive
import androidx.compose.material.icons.outlined.AutoStories
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.MenuBook
import androidx.compose.material.icons.outlined.MoreVert
import androidx.compose.material.icons.outlined.WorkspacePremium
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Button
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
import androidx.compose.material3.TopAppBarDefaults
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.domain.model.Project
import com.hzyazilim.novelis.domain.model.ProjectType
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.GoldDark
import com.hzyazilim.novelis.ui.theme.LightContainer
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ProjectsScreen(
    repository: NovelisRepository,
    onProjectClick: (String) -> Unit,
    onNavigateArchived: () -> Unit,
    onNavigateDeleted: () -> Unit,
    onNavigateSubscription: () -> Unit,
    onNavigateAiSettings: () -> Unit = {},
    onOpenPdf: (Uri) -> Unit
) {
    val projects by repository.observeActiveProjects().collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()
    val context = androidx.compose.ui.platform.LocalContext.current
    val pdfPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            runCatching {
                context.contentResolver
                    .takePersistableUriPermission(uri, android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            onOpenPdf(uri)
        }
    }

    var showProjectDialog by remember { mutableStateOf(false) }
    var editingProject by remember { mutableStateOf<Project?>(null) }
    var projectToArchive by remember { mutableStateOf<Project?>(null) }
    var projectToDelete by remember { mutableStateOf<Project?>(null) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        "Novelis",
                        fontWeight = FontWeight.ExtraBold,
                        letterSpacing = (-0.5).sp
                    )
                },
                actions = {
                    IconButton(onClick = onNavigateAiSettings) {
                        Icon(Icons.Outlined.AutoAwesome, contentDescription = "AI Ayarları")
                    }
                    TextButton(onClick = { pdfPicker.launch(arrayOf("application/pdf")) }) {
                        Text("PDF Aç")
                    }
                    IconButton(onClick = onNavigateArchived) {
                        Icon(Icons.Outlined.Archive, contentDescription = "Arşiv")
                    }
                    IconButton(onClick = onNavigateDeleted) {
                        Icon(Icons.Outlined.Delete, contentDescription = "Çöp Kutusu")
                    }
                    IconButton(onClick = onNavigateSubscription) {
                        Icon(Icons.Outlined.WorkspacePremium, contentDescription = "Novelis Pro")
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = MaterialTheme.colorScheme.background
                )
            )
        },
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = {
                    editingProject = null
                    showProjectDialog = true
                },
                icon = { Icon(Icons.Outlined.Add, contentDescription = null) },
                text = { Text("Yeni proje") }
            )
        }
    ) { innerPadding ->
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding),
            contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp)
        ) {
            item {
                Text(
                    "Yazı masan",
                    fontSize = 28.sp,
                    fontWeight = FontWeight.ExtraBold
                )
                Spacer(Modifier.height(6.dp))
                Text(
                    "Fikirlerini düzenle, bölümlerini yaz ve kitabını adım adım tamamla.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                Spacer(Modifier.height(20.dp))
            }

            if (projects.isEmpty()) {
                item {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 40.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Column(horizontalAlignment = Alignment.CenterHorizontally) {
                            Icon(
                                Icons.Outlined.AutoStories,
                                contentDescription = null,
                                modifier = Modifier.size(56.dp),
                                tint = MaterialTheme.colorScheme.primary
                            )
                            Spacer(Modifier.height(16.dp))
                            Text("Henüz bir projen yok. İlk kitabını oluşturarak başlayabilirsin.")
                            Spacer(Modifier.height(18.dp))
                            TextButton(onClick = {
                                editingProject = null
                                showProjectDialog = true
                            }) {
                                Text("İlk projeni oluştur")
                            }
                            Spacer(Modifier.height(10.dp))
                            Button(onClick = { pdfPicker.launch(arrayOf("application/pdf")) }) {
                                Text("Dosyalardan PDF Aç")
                            }
                        }
                    }
                }
            } else {
                items(projects, key = { it.id }) { project ->
                    ProjectCard(
                        project = project,
                        onClick = { onProjectClick(project.id) },
                        onEdit = {
                            editingProject = project
                            showProjectDialog = true
                        },
                        onArchive = { projectToArchive = project },
                        onDelete = { projectToDelete = project }
                    )
                    Spacer(Modifier.height(12.dp))
                }
            }
        }
    }

    if (showProjectDialog) {
        ProjectDialog(
            project = editingProject,
            onDismiss = { showProjectDialog = false },
            onSave = { title, description, type ->
                scope.launch {
                    if (editingProject == null) {
                        repository.createProject(title, description, type)
                    } else {
                        repository.updateProject(editingProject!!.id, title, description, type)
                    }
                    showProjectDialog = false
                }
            }
        )
    }

    projectToArchive?.let { project ->
        AlertDialog(
            onDismissRequest = { projectToArchive = null },
            title = { Text("Proje arşivlensin mi?") },
            text = { Text("\"${project.title}\" arşive taşınacak. Bölümler ve metinler silinmeyecek; arşivden tekrar açabilirsin.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.archiveProject(project.id)
                        projectToArchive = null
                    }
                }) {
                    Text("Arşivle")
                }
            },
            dismissButton = {
                TextButton(onClick = { projectToArchive = null }) {
                    Text("Vazgeç")
                }
            }
        )
    }

    projectToDelete?.let { project ->
        AlertDialog(
            onDismissRequest = { projectToDelete = null },
            title = { Text("Proje silinsin mi?") },
            text = { Text("\"${project.title}\" silinmiş olarak işaretlenecek ve Çöp Kutusu'na aktarılacak.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.softDeleteProject(project.id)
                        projectToDelete = null
                    }
                }) {
                    Text("Sil", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { projectToDelete = null }) {
                    Text("Vazgeç")
                }
            }
        )
    }
}

@Composable
private fun ProjectCard(
    project: Project,
    onClick: () -> Unit,
    onEdit: () -> Unit,
    onArchive: () -> Unit,
    onDelete: () -> Unit
) {
    var menuExpanded by remember { mutableStateOf(false) }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .clickable(onClick = onClick),
        shape = RoundedCornerShape(20.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
    ) {
        Row(
            modifier = Modifier.padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .background(LightContainer, CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = if (project.type == ProjectType.FICTION) Icons.Outlined.AutoStories else Icons.Outlined.MenuBook,
                    contentDescription = null,
                    tint = GoldDark
                )
            }
            Spacer(Modifier.width(14.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    project.title,
                    fontWeight = FontWeight.Bold,
                    style = MaterialTheme.typography.titleMedium
                )
                Spacer(Modifier.height(4.dp))
                Text(
                    text = if (project.description.isNotBlank()) project.description else if (project.type == ProjectType.FICTION) "Kurgu" else "Kurgu dışı",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2
                )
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
                        text = { Text("Düzenle") },
                        onClick = {
                            menuExpanded = false
                            onEdit()
                        }
                    )
                    DropdownMenuItem(
                        text = { Text("Arşivle") },
                        onClick = {
                            menuExpanded = false
                            onArchive()
                        }
                    )
                    DropdownMenuItem(
                        text = { Text("Sil") },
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

@Composable
private fun ProjectDialog(
    project: Project?,
    onDismiss: () -> Unit,
    onSave: (String, String, ProjectType) -> Unit
) {
    var title by remember { mutableStateOf(project?.title ?: "") }
    var description by remember { mutableStateOf(project?.description ?: "") }
    var type by remember { mutableStateOf(project?.type ?: ProjectType.FICTION) }
    var typeExpanded by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (project == null) "Yeni proje" else "Projeyi düzenle") },
        text = {
            Column {
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    label = { Text("Proje adı") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(12.dp))
                OutlinedTextField(
                    value = description,
                    onValueChange = { description = it },
                    label = { Text("Açıklama (isteğe bağlı)") },
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(12.dp))
                Box {
                    TextButton(onClick = { typeExpanded = true }) {
                        Text(if (type == ProjectType.FICTION) "Proje türü: Kurgu ▾" else "Proje türü: Kurgu dışı ▾")
                    }
                    DropdownMenu(
                        expanded = typeExpanded,
                        onDismissRequest = { typeExpanded = false }
                    ) {
                        DropdownMenuItem(
                            text = { Text("Kurgu") },
                            onClick = {
                                type = ProjectType.FICTION
                                typeExpanded = false
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("Kurgu dışı") },
                            onClick = {
                                type = ProjectType.NONFICTION
                                typeExpanded = false
                            }
                        )
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = { if (title.isNotBlank()) onSave(title, description, type) },
                enabled = title.isNotBlank()
            ) {
                Text(if (project == null) "Oluştur" else "Kaydet")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Vazgeç")
            }
        }
    )
}
