package com.hzyazilim.novelis.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.FormatListBulleted
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.FindReplace
import androidx.compose.material.icons.outlined.FormatBold
import androidx.compose.material.icons.outlined.FormatItalic
import androidx.compose.material.icons.outlined.FormatQuote
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.Title
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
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
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.theme.TextDark
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChapterEditorScreen(
    chapterId: String,
    repository: NovelisRepository,
    onBack: () -> Unit,
    onNavigateRevisionHistory: (String) -> Unit
) {
    val chapter by repository.observeChapter(chapterId).collectAsState(initial = null)
    val scope = rememberCoroutineScope()
    val editorFocusRequester = remember { FocusRequester() }

    val currentChapter = chapter ?: return

    var textFieldValue by remember(chapterId) {
        mutableStateOf(TextFieldValue(currentChapter.body, TextRange(currentChapter.body.length)))
    }
    var isSaving by remember { mutableStateOf(false) }
    var saveError by remember { mutableStateOf<String?>(null) }
    var debounceJob by remember { mutableStateOf<Job?>(null) }

    var showFindReplaceDialog by remember { mutableStateOf(false) }
    var showAiAssistantDialog by remember { mutableStateOf(false) }

    val wordCount = remember(textFieldValue.text) {
        val trimmed = textFieldValue.text.trim()
        if (trimmed.isEmpty()) 0 else trimmed.split(Regex("\\s+")).size
    }

    suspend fun saveManuscript(createRevision: Boolean = false) {
        val textToSave = textFieldValue.text
        isSaving = true
        saveError = null
        try {
            repository.saveChapterBody(chapterId, textToSave, createRevision = createRevision)
        } catch (e: Exception) {
            saveError = e.localizedMessage
        } finally {
            isSaving = false
        }
    }

    fun onTextChanged(newValue: TextFieldValue) {
        textFieldValue = newValue
        debounceJob?.cancel()
        debounceJob = scope.launch {
            delay(850)
            saveManuscript(createRevision = false)
        }
    }

    fun leaveEditor() {
        debounceJob?.cancel()
        scope.launch {
            saveManuscript(createRevision = false)
            onBack()
        }
    }

    BackHandler {
        leaveEditor()
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        currentChapter.title,
                        maxLines = 1
                    )
                },
                navigationIcon = {
                    IconButton(onClick = { leaveEditor() }) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                },
                actions = {
                    IconButton(onClick = { showFindReplaceDialog = true }) {
                        Icon(Icons.Outlined.FindReplace, contentDescription = "Bul ve değiştir")
                    }
                    IconButton(onClick = { showAiAssistantDialog = true }) {
                        Icon(Icons.Outlined.AutoAwesome, contentDescription = "AI Asistanı")
                    }
                    IconButton(onClick = { onNavigateRevisionHistory(chapterId) }) {
                        Icon(Icons.Outlined.History, contentDescription = "Sürüm geçmişi")
                    }
                    Box(modifier = Modifier.padding(end = 12.dp)) {
                        Text(
                            text = when {
                                isSaving -> "Kaydediliyor…"
                                saveError != null -> "Kaydetme hatası"
                                else -> "Kaydedildi"
                            },
                            style = MaterialTheme.typography.labelSmall,
                            color = if (saveError != null) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
        ) {
            // Stats bar
            Text(
                text = "$wordCount kelime  ·  ${textFieldValue.text.length} karakter",
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)
            )
            HorizontalDivider()

            // Formatting toolbar: visible labels and selection-safe editing actions.
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState())
                    .padding(horizontal = 8.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                TextButton(onClick = {
                    val text = textFieldValue.text
                    val selection = textFieldValue.selection
                    val start = minOf(selection.start, selection.end).coerceIn(0, text.length)
                    val end = maxOf(selection.start, selection.end).coerceIn(0, text.length)
                    val selected = text.substring(start, end)
                    val replacement = if (selected.isEmpty()) "****" else "**$selected**"
                    val updated = text.replaceRange(start, end, replacement)
                    val cursor = if (selected.isEmpty()) start + 2 else start + replacement.length
                    onTextChanged(TextFieldValue(updated, TextRange(cursor)))
                    editorFocusRequester.requestFocus()
                }) { Text("Kalın") }

                TextButton(onClick = {
                    val text = textFieldValue.text
                    val selection = textFieldValue.selection
                    val start = minOf(selection.start, selection.end).coerceIn(0, text.length)
                    val end = maxOf(selection.start, selection.end).coerceIn(0, text.length)
                    val selected = text.substring(start, end)
                    val replacement = if (selected.isEmpty()) "**" else "*$selected*"
                    val updated = text.replaceRange(start, end, replacement)
                    val cursor = if (selected.isEmpty()) start + 1 else start + replacement.length
                    onTextChanged(TextFieldValue(updated, TextRange(cursor)))
                    editorFocusRequester.requestFocus()
                }) { Text("İtalik") }

                TextButton(onClick = {
                    val text = textFieldValue.text
                    val cursor = textFieldValue.selection.min.coerceIn(0, text.length)
                    val lineStart = text.lastIndexOf('\n', (cursor - 1).coerceAtLeast(0)) + 1
                    val updated = text.replaceRange(lineStart, lineStart, "## ")
                    onTextChanged(TextFieldValue(updated, TextRange(cursor + 3)))
                    editorFocusRequester.requestFocus()
                }) { Text("Başlık") }

                TextButton(onClick = {
                    val text = textFieldValue.text
                    val cursor = textFieldValue.selection.min.coerceIn(0, text.length)
                    val lineStart = text.lastIndexOf('\n', (cursor - 1).coerceAtLeast(0)) + 1
                    val updated = text.replaceRange(lineStart, lineStart, "> ")
                    onTextChanged(TextFieldValue(updated, TextRange(cursor + 2)))
                    editorFocusRequester.requestFocus()
                }) { Text("Alıntı") }

                TextButton(onClick = {
                    val text = textFieldValue.text
                    val cursor = textFieldValue.selection.min.coerceIn(0, text.length)
                    val lineStart = text.lastIndexOf('\n', (cursor - 1).coerceAtLeast(0)) + 1
                    val updated = text.replaceRange(lineStart, lineStart, "- ")
                    onTextChanged(TextFieldValue(updated, TextRange(cursor + 2)))
                    editorFocusRequester.requestFocus()
                }) { Text("Liste") }
            }
            HorizontalDivider()

            // Manuscript Editor
            BasicTextField(
                value = textFieldValue,
                onValueChange = { onTextChanged(it) },
                textStyle = TextStyle(
                    fontSize = 18.sp,
                    lineHeight = 30.sp,
                    color = TextDark
                ),
                modifier = Modifier
                    .fillMaxSize()
                    .focusRequester(editorFocusRequester)
                    .padding(24.dp),
                decorationBox = { innerTextField ->
                    if (textFieldValue.text.isEmpty()) {
                        Text(
                            "Yazmaya başla…",
                            style = TextStyle(
                                fontSize = 18.sp,
                                color = MaterialTheme.colorScheme.onSurfaceVariant
                            )
                        )
                    }
                    innerTextField()
                }
            )
        }
    }

    if (showFindReplaceDialog) {
        var findText by remember { mutableStateOf("") }
        var replaceText by remember { mutableStateOf("") }

        AlertDialog(
            onDismissRequest = { showFindReplaceDialog = false },
            title = { Text("Bul ve değiştir") },
            text = {
                Column {
                    OutlinedTextField(
                        value = findText,
                        onValueChange = { findText = it },
                        label = { Text("Bulunacak metin") },
                        modifier = Modifier.fillMaxWidth()
                    )
                    Spacer(Modifier.height(10.dp))
                    OutlinedTextField(
                        value = replaceText,
                        onValueChange = { replaceText = it },
                        label = { Text("Yeni metin") },
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        if (findText.isNotEmpty()) {
                            val updated = textFieldValue.text.replace(findText, replaceText)
                            onTextChanged(TextFieldValue(updated, TextRange(updated.length)))
                            showFindReplaceDialog = false
                        }
                    },
                    enabled = findText.isNotEmpty()
                ) {
                    Text("Tümünü değiştir")
                }
            },
            dismissButton = {
                TextButton(onClick = { showFindReplaceDialog = false }) {
                    Text("Vazgeç")
                }
            }
        )
    }

    if (showAiAssistantDialog) {
        var instruction by remember { mutableStateOf("") }
        var generatedText by remember { mutableStateOf<String?>(null) }
        var isGenerating by remember { mutableStateOf(false) }

        AlertDialog(
            onDismissRequest = { showAiAssistantDialog = false },
            title = { Text("Novelis AI Asistanı") },
            text = {
                Column {
                    Text("Yazma asistanı metnini inceleyerek öneri oluşturur. Öneri otomatik uygulanmaz.")
                    Spacer(Modifier.height(12.dp))
                    OutlinedTextField(
                        value = instruction,
                        onValueChange = { instruction = it },
                        label = { Text("Asistana ne yapmasını istediğini anlat") },
                        placeholder = { Text("Örn. Sahnenin gerilimini artır...") },
                        modifier = Modifier.fillMaxWidth()
                    )
                    if (isGenerating) {
                        Spacer(Modifier.height(16.dp))
                        CircularProgressIndicator(modifier = Modifier.align(Alignment.CenterHorizontally))
                    }
                    generatedText?.let { gen ->
                        Spacer(Modifier.height(16.dp))
                        Text("AI Önerisi:", fontWeight = FontWeight.Bold)
                        Spacer(Modifier.height(6.dp))
                        Text(gen)
                    }
                }
            },
            confirmButton = {
                if (generatedText == null) {
                    TextButton(
                        onClick = {
                            isGenerating = true
                            scope.launch {
                                delay(1200)
                                isGenerating = false
                                generatedText = "Devam eden sahnede karakter bir an duraksadı. Rüzgarın sesi pencereyi tıkırdatırken, masadaki eski defteri yavaşça açtı."
                            }
                        },
                        enabled = !isGenerating
                    ) {
                        Text("Öneri oluştur")
                    }
                } else {
                    TextButton(
                        onClick = {
                            val currentText = textFieldValue.text
                            val updated = if (currentText.isBlank()) generatedText!! else "$currentText\n\n${generatedText!!}"
                            onTextChanged(TextFieldValue(updated, TextRange(updated.length)))
                            showAiAssistantDialog = false
                        }
                    ) {
                        Text("Metne ekle")
                    }
                }
            },
            dismissButton = {
                TextButton(onClick = { showAiAssistantDialog = false }) {
                    Text("Kapat")
                }
            }
        )
    }
}

private fun TextRange.getSelectedText(text: String): String {
    return if (start in 0..text.length && end in 0..text.length && start < end) {
        text.substring(start, end)
    } else ""
}
