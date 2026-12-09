package com.hzyazilim.novelis

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoStories
import androidx.compose.material.icons.outlined.Create
import androidx.compose.material.icons.outlined.FolderOpen
import androidx.compose.material.icons.outlined.Lightbulb
import androidx.compose.material.icons.outlined.PersonOutline
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.hzyazilim.novelis.core.database.entity.ProjectEntity
import com.hzyazilim.novelis.ui.theme.NovelisTheme
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val database = (application as NovelisApplication).database
        setContent {
            NovelisTheme {
                NovelisApp(database = database)
            }
        }
    }
}

private data class Destination(
    val label: String,
    val icon: ImageVector
)

private val destinations = listOf(
    Destination("Ana Sayfa", Icons.Outlined.AutoStories),
    Destination("Kütüphane", Icons.Outlined.FolderOpen),
    Destination("Yazı", Icons.Outlined.Create),
    Destination("AI Stüdyo", Icons.Outlined.Lightbulb),
    Destination("Profil", Icons.Outlined.PersonOutline)
)

@Composable
private fun NovelisApp(database: com.hzyazilim.novelis.core.database.NovelisDatabase) {
    var selectedDestination by remember { mutableIntStateOf(0) }
    var showCreateDialog by remember { mutableStateOf(false) }
    val projects by database.projectDao().observeActiveProjects()
        .collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()

    Scaffold(
        bottomBar = {
            NavigationBar {
                destinations.forEachIndexed { index, destination ->
                    NavigationBarItem(
                        selected = selectedDestination == index,
                        onClick = { selectedDestination = index },
                        icon = { Icon(destination.icon, contentDescription = destination.label) },
                        label = { Text(destination.label) }
                    )
                }
            }
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(MaterialTheme.colorScheme.background)
                .padding(innerPadding)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 22.dp, vertical = 24.dp)
        ) {
            Text(
                text = "NOVELIS",
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.secondary,
                fontWeight = FontWeight.Bold
            )
            Spacer(Modifier.height(22.dp))
            Text(
                text = greetingFor(selectedDestination),
                style = MaterialTheme.typography.headlineMedium,
                fontWeight = FontWeight.SemiBold
            )
            Spacer(Modifier.height(8.dp))
            Text(
                text = "Fikirlerini düzenle, dünyalar kur, yazmaya devam et.",
                style = MaterialTheme.typography.bodyLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Spacer(Modifier.height(28.dp))

            if (selectedDestination == 0) {
                WritingPromptCard(onCreateProject = { showCreateDialog = true })
                Spacer(Modifier.height(22.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text("Çalışma alanın", style = MaterialTheme.typography.titleMedium)
                    Text(
                        "${projects.size} proje",
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.secondary
                    )
                }
                Spacer(Modifier.height(12.dp))
                ProjectCollection(projects)
            } else if (selectedDestination == 1) {
                Button(
                    onClick = { showCreateDialog = true },
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Icon(Icons.Outlined.Create, contentDescription = null)
                    Text("  Yeni proje")
                }
                Spacer(Modifier.height(16.dp))
                ProjectCollection(projects)
            } else {
                EmptyProjectsCard(title = emptyTitleFor(selectedDestination))
            }
        }
    }

    if (showCreateDialog) {
        CreateProjectDialog(
            onDismiss = { showCreateDialog = false },
            onCreate = { title, description, type ->
                scope.launch {
                    database.projectDao().insertProject(
                        ProjectEntity(
                            title = title.trim(),
                            description = description.trim(),
                            type = type
                        )
                    )
                    showCreateDialog = false
                    selectedDestination = 1
                }
            }
        )
    }
}

@Composable
private fun WritingPromptCard(onCreateProject: () -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surfaceVariant
        )
    ) {
        Column(Modifier.padding(22.dp)) {
            Text(
                "Bugün ne yazmak istersin?",
                style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.SemiBold
            )
            Spacer(Modifier.height(8.dp))
            Text(
                "Bir roman, araştırma dosyası ya da aklındaki ilk fikir… Başlamak için mükemmel zamanı bekleme.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant
            )
            Spacer(Modifier.height(18.dp))
            Button(onClick = onCreateProject) {
                Icon(Icons.Outlined.Create, contentDescription = null)
                Text("  Yeni proje oluştur")
            }
        }
    }
}

@Composable
private fun ProjectCollection(projects: List<ProjectEntity>) {
    if (projects.isEmpty()) {
        EmptyProjectsCard()
    } else {
        projects.forEach { project ->
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 10.dp),
                shape = RoundedCornerShape(18.dp),
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.surface
                )
            ) {
                Column(Modifier.padding(18.dp)) {
                    Text(
                        project.title,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.SemiBold
                    )
                    if (project.description.isNotBlank()) {
                        Spacer(Modifier.height(5.dp))
                        Text(
                            project.description,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                    Spacer(Modifier.height(10.dp))
                    Text(
                        if (project.type == "FICTION") "Kurgu" else "Kurgu dışı",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.secondary
                    )
                }
            }
        }
    }
}

@Composable
private fun CreateProjectDialog(
    onDismiss: () -> Unit,
    onCreate: (String, String, String) -> Unit
) {
    var title by remember { mutableStateOf("") }
    var description by remember { mutableStateOf("") }
    var type by remember { mutableStateOf("FICTION") }
    var typeMenuExpanded by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Yeni çalışma oluştur") },
        text = {
            Column {
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    label = { Text("Proje adı") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(10.dp))
                OutlinedTextField(
                    value = description,
                    onValueChange = { description = it },
                    label = { Text("Kısa açıklama (isteğe bağlı)") },
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(Modifier.height(10.dp))
                Box {
                    TextButton(onClick = { typeMenuExpanded = true }) {
                        Text(if (type == "FICTION") "Kurgu projesi ▾" else "Kurgu dışı proje ▾")
                    }
                    DropdownMenu(
                        expanded = typeMenuExpanded,
                        onDismissRequest = { typeMenuExpanded = false }
                    ) {
                        DropdownMenuItem(
                            text = { Text("Kurgu") },
                            onClick = {
                                type = "FICTION"
                                typeMenuExpanded = false
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("Kurgu dışı") },
                            onClick = {
                                type = "NON_FICTION"
                                typeMenuExpanded = false
                            }
                        )
                    }
                }
            }
        },
        confirmButton = {
            Button(
                onClick = { onCreate(title, description, type) },
                enabled = title.isNotBlank()
            ) {
                Text("Oluştur")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Vazgeç")
            }
        }
    )
}

@Composable
private fun EmptyProjectsCard(title: String = "Henüz bir projen yok") {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(20.dp),
        colors = CardDefaults.cardColors(
            containerColor = MaterialTheme.colorScheme.surface
        )
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(26.dp),
            contentAlignment = Alignment.Center
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Icon(
                    Icons.Outlined.AutoStories,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.secondary
                )
                Spacer(Modifier.height(10.dp))
                Text(title, fontWeight = FontWeight.Medium)
                Spacer(Modifier.height(4.dp))
                Text(
                    "İlk çalışmanı oluşturduğunda burada görünecek.",
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
    }
}

private fun greetingFor(index: Int): String = when (index) {
    1 -> "Kütüphanen"
    2 -> "Yazı alanın"
    3 -> "AI Stüdyon"
    4 -> "Hesabın"
    else -> "Yeniden hoş geldin."
}

private fun emptyTitleFor(index: Int): String = when (index) {
    1 -> "Kütüphanen şimdilik boş"
    2 -> "Yazmaya başlamak için bir proje aç"
    3 -> "AI araçların burada olacak"
    4 -> "Profil ayarların burada olacak"
    else -> "Henüz içerik yok"
}
