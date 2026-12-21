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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.CompareArrows
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.Hub
import androidx.compose.material.icons.outlined.PersonAdd
import androidx.compose.material.icons.outlined.PersonOutline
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.domain.model.StoryCharacter
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.GoldDark
import com.hzyazilim.novelis.ui.theme.LightContainer
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CharactersScreen(
    projectId: String,
    repository: NovelisRepository,
    onBack: () -> Unit
) {
    val characters by repository.observeCharacters(projectId).collectAsState(initial = emptyList())
    val relationships by repository.observeRelationships(projectId).collectAsState(initial = emptyList())
    val scope = rememberCoroutineScope()

    var showCharacterDialog by remember { mutableStateOf(false) }
    var editingCharacter by remember { mutableStateOf<StoryCharacter?>(null) }
    var characterToDelete by remember { mutableStateOf<StoryCharacter?>(null) }

    var showRelationshipDialog by remember { mutableStateOf(false) }

    val characterMap = remember(characters) { characters.associateBy { it.id } }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Karakterler") },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                },
                actions = {
                    IconButton(onClick = { showRelationshipDialog = true }) {
                        Icon(Icons.Outlined.Hub, contentDescription = "İlişki ekle")
                    }
                }
            )
        },
        floatingActionButton = {
            ExtendedFloatingActionButton(
                onClick = {
                    editingCharacter = null
                    showCharacterDialog = true
                },
                icon = { Icon(Icons.Outlined.PersonAdd, contentDescription = null) },
                text = { Text("Karakter ekle") }
            )
        }
    ) { innerPadding ->
        if (characters.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding)
                    .padding(28.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    "Henüz karakter eklemedin. Hikâyendeki kişileri burada tanımlayabilir, aralarındaki bağları kaydedebilirsin.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
        } else {
            LazyColumn(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(innerPadding),
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp)
            ) {
                item {
                    Text(
                        "${characters.size} karakter",
                        fontSize = 22.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Spacer(Modifier.height(12.dp))
                }

                items(characters, key = { it.id }) { character ->
                    CharacterCard(
                        character = character,
                        onEdit = {
                            editingCharacter = character
                            showCharacterDialog = true
                        },
                        onDelete = { characterToDelete = character }
                    )
                    Spacer(Modifier.height(10.dp))
                }

                item {
                    Spacer(Modifier.height(18.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            "Karakter ilişkileri",
                            fontSize = 20.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.weight(1f)
                        )
                        TextButton(onClick = { showRelationshipDialog = true }) {
                            Text("+ Ekle")
                        }
                    }
                    Spacer(Modifier.height(8.dp))
                }

                if (relationships.isEmpty()) {
                    item {
                        Text(
                            "Henüz ilişki tanımlanmadı.",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                } else {
                    items(relationships, key = { it.id }) { rel ->
                        val fromName = characterMap[rel.fromCharacterId]?.name ?: "Silinmiş"
                        val toName = characterMap[rel.toCharacterId]?.name ?: "Silinmiş"

                        Card(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(bottom = 8.dp),
                            shape = RoundedCornerShape(12.dp),
                            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface)
                        ) {
                            Row(
                                modifier = Modifier.padding(14.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(Icons.Outlined.CompareArrows, contentDescription = null, tint = GoldDark)
                                Spacer(Modifier.width(10.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("$fromName · ${rel.relationshipType} · $toName", fontWeight = FontWeight.Bold)
                                    if (rel.description.isNotBlank()) {
                                        Text(rel.description, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                }
                                IconButton(onClick = {
                                    scope.launch { repository.deleteRelationship(projectId, rel.id) }
                                }) {
                                    Icon(Icons.Outlined.Close, contentDescription = "Sil")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCharacterDialog) {
        CharacterDialog(
            character = editingCharacter,
            onDismiss = { showCharacterDialog = false },
            onSave = { name, role, desc, traits, backstory ->
                scope.launch {
                    repository.saveCharacter(
                        characterId = editingCharacter?.id,
                        projectId = projectId,
                        name = name,
                        role = role,
                        description = desc,
                        traits = traits,
                        backstory = backstory
                    )
                    showCharacterDialog = false
                }
            }
        )
    }

    if (showRelationshipDialog) {
        RelationshipDialog(
            characters = characters,
            onDismiss = { showRelationshipDialog = false },
            onSave = { fromId, toId, type, desc ->
                scope.launch {
                    repository.saveRelationship(
                        relationshipId = null,
                        projectId = projectId,
                        fromCharacterId = fromId,
                        toCharacterId = toId,
                        relationshipType = type,
                        description = desc
                    )
                    showRelationshipDialog = false
                }
            }
        )
    }

    characterToDelete?.let { character ->
        AlertDialog(
            onDismissRequest = { characterToDelete = null },
            title = { Text("Karakter silinsin mi?") },
            text = { Text("\"${character.name}\" ve bu karaktere bağlı ilişkiler silinecek.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        repository.deleteCharacter(projectId, character.id)
                        characterToDelete = null
                    }
                }) {
                    Text("Sil", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = {
                TextButton(onClick = { characterToDelete = null }) {
                    Text("Vazgeç")
                }
            }
        )
    }
}

@Composable
private fun CharacterCard(
    character: StoryCharacter,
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
                    Icon(Icons.Outlined.PersonOutline, contentDescription = null, tint = GoldDark)
                }
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(character.name, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.titleMedium)
                    Text(
                        character.role.ifBlank { "Rol belirtilmedi" },
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }

            if (expanded) {
                Spacer(Modifier.height(12.dp))
                if (character.description.isNotBlank()) {
                    InfoBlock(title = "Tanım", value = character.description)
                }
                if (character.traits.isNotBlank()) {
                    InfoBlock(title = "Özellikler", value = character.traits)
                }
                if (character.backstory.isNotBlank()) {
                    InfoBlock(title = "Geçmiş", value = character.backstory)
                }
                Row(modifier = Modifier.align(Alignment.End)) {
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
private fun InfoBlock(title: String, value: String) {
    Column(modifier = Modifier.padding(bottom = 8.dp)) {
        Text(
            title,
            style = MaterialTheme.typography.labelSmall,
            fontWeight = FontWeight.Bold,
            color = GoldDark
        )
        Text(value, style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun CharacterDialog(
    character: StoryCharacter?,
    onDismiss: () -> Unit,
    onSave: (String, String, String, String, String) -> Unit
) {
    var name by remember { mutableStateOf(character?.name ?: "") }
    var role by remember { mutableStateOf(character?.role ?: "") }
    var description by remember { mutableStateOf(character?.description ?: "") }
    var traits by remember { mutableStateOf(character?.traits ?: "") }
    var backstory by remember { mutableStateOf(character?.backstory ?: "") }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (character == null) "Yeni karakter" else "Karakteri düzenle") },
        text = {
            Column(modifier = Modifier.verticalScroll(rememberScrollState())) {
                OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("Karakter adı *") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = role, onValueChange = { role = it }, label = { Text("Hikâyedeki rolü") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = description, onValueChange = { description = it }, label = { Text("Genel tanım") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = traits, onValueChange = { traits = it }, label = { Text("Özellikler") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = backstory, onValueChange = { backstory = it }, label = { Text("Geçmiş hikâyesi") }, modifier = Modifier.fillMaxWidth())
            }
        },
        confirmButton = {
            TextButton(
                onClick = { if (name.isNotBlank()) onSave(name, role, description, traits, backstory) },
                enabled = name.isNotBlank()
            ) {
                Text("Kaydet")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Vazgeç") }
        }
    )
}

@Composable
private fun RelationshipDialog(
    characters: List<StoryCharacter>,
    onDismiss: () -> Unit,
    onSave: (String, String, String, String) -> Unit
) {
    if (characters.size < 2) return

    var fromId by remember { mutableStateOf(characters.first().id) }
    var toId by remember { mutableStateOf(characters[1].id) }
    var type by remember { mutableStateOf("") }
    var desc by remember { mutableStateOf("") }

    var fromExpanded by remember { mutableStateOf(false) }
    var toExpanded by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Karakter ilişkisi") },
        text = {
            Column {
                Box {
                    TextButton(onClick = { fromExpanded = true }) {
                        Text("1. Karakter: ${characters.firstOrNull { it.id == fromId }?.name} ▾")
                    }
                    DropdownMenu(expanded = fromExpanded, onDismissRequest = { fromExpanded = false }) {
                        characters.forEach { ch ->
                            DropdownMenuItem(text = { Text(ch.name) }, onClick = { fromId = ch.id; fromExpanded = false })
                        }
                    }
                }
                Spacer(Modifier.height(8.dp))
                Box {
                    TextButton(onClick = { toExpanded = true }) {
                        Text("2. Karakter: ${characters.firstOrNull { it.id == toId }?.name} ▾")
                    }
                    DropdownMenu(expanded = toExpanded, onDismissRequest = { toExpanded = false }) {
                        characters.filter { it.id != fromId }.forEach { ch ->
                            DropdownMenuItem(text = { Text(ch.name) }, onClick = { toId = ch.id; toExpanded = false })
                        }
                    }
                }
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = type, onValueChange = { type = it }, label = { Text("İlişki türü (örn. kardeş, rakip)") }, modifier = Modifier.fillMaxWidth())
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(value = desc, onValueChange = { desc = it }, label = { Text("Açıklama (isteğe bağlı)") }, modifier = Modifier.fillMaxWidth())
            }
        },
        confirmButton = {
            TextButton(
                onClick = { if (type.isNotBlank() && fromId != toId) onSave(fromId, toId, type, desc) },
                enabled = type.isNotBlank() && fromId != toId
            ) {
                Text("Kaydet")
            }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Vazgeç") } }
    )
}
