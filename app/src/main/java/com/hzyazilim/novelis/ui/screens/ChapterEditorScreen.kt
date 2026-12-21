package com.hzyazilim.novelis.ui.screens

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.automirrored.outlined.FormatListBulleted
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.CenterFocusStrong
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Compress
import androidx.compose.material.icons.outlined.Expand
import androidx.compose.material.icons.outlined.FindReplace
import androidx.compose.material.icons.outlined.FormatBold
import androidx.compose.material.icons.outlined.FormatItalic
import androidx.compose.material.icons.outlined.FormatQuote
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.Palette
import androidx.compose.material.icons.outlined.Remove
import androidx.compose.material.icons.outlined.Title
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.core.ai.repository.AiRepository
import com.hzyazilim.novelis.core.preferences.EditorPreferencesRepository
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.ui.components.AiAssistantDialog
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChapterEditorScreen(
    chapterId: String,
    repository: NovelisRepository,
    aiRepository: AiRepository,
    editorPreferencesRepository: EditorPreferencesRepository? = null,
    onBack: () -> Unit,
    onNavigateRevisionHistory: (String) -> Unit,
    onNavigateAiSettings: () -> Unit = {}
) {
    val chapter by repository.observeChapter(chapterId).collectAsState(initial = null)
    val editorSettings by (editorPreferencesRepository?.settingsState?.collectAsState()
        ?: remember { mutableStateOf(com.hzyazilim.novelis.core.preferences.EditorSettings()) })
    val scope = rememberCoroutineScope()

    val currentChapter = chapter ?: return

    var textFieldValue by remember(chapterId) {
        mutableStateOf(TextFieldValue(currentChapter.body, TextRange(currentChapter.body.length)))
    }
    var isSaving by remember { mutableStateOf(false) }
    var saveError by remember { mutableStateOf<String?>(null) }
    var debounceJob by remember { mutableStateOf<Job?>(null) }

    var showFindReplaceDialog by remember { mutableStateOf(false) }
    var showAiAssistantDialog by remember { mutableStateOf(false) }
    var showAppearanceDialog by remember { mutableStateOf(false) }
    var showTargetWordDialog by remember { mutableStateOf(false) }

    // Editor Appearance preferences backed by persistent storage
    val activeTheme = editorSettings.theme
    val activeFont = editorSettings.font
    val fontSize = editorSettings.fontSize
    val targetWordCount = editorSettings.targetWordCount

    var isFocusMode by remember { mutableStateOf(false) }

    val wordCount = remember(textFieldValue.text) {
        val trimmed = textFieldValue.text.trim()
        if (trimmed.isEmpty()) 0 else trimmed.split(Regex("\\s+")).size
    }

    val progressPercent = remember(wordCount, targetWordCount) {
        if (targetWordCount <= 0) 0f else (wordCount.toFloat() / targetWordCount.toFloat()).coerceIn(0f, 1f)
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

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(activeTheme.backgroundColor)
    ) {
        Scaffold(
            containerColor = activeTheme.backgroundColor,
            topBar = {
                AnimatedVisibility(
                    visible = !isFocusMode,
                    enter = fadeIn(),
                    exit = fadeOut()
                ) {
                    TopAppBar(
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = activeTheme.backgroundColor,
                            titleContentColor = activeTheme.textColor,
                            actionIconContentColor = activeTheme.textColor,
                            navigationIconContentColor = activeTheme.textColor
                        ),
                        title = {
                            Text(
                                currentChapter.title,
                                maxLines = 1,
                                fontWeight = FontWeight.Bold
                            )
                        },
                        navigationIcon = {
                            IconButton(onClick = { leaveEditor() }) {
                                Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                            }
                        },
                        actions = {
                            IconButton(onClick = { showAppearanceDialog = true }) {
                                Icon(Icons.Outlined.Palette, contentDescription = "Görünüm Ayarları")
                            }
                            IconButton(onClick = { isFocusMode = true }) {
                                Icon(Icons.Outlined.CenterFocusStrong, contentDescription = "Odak Modu")
                            }
                            IconButton(onClick = { showFindReplaceDialog = true }) {
                                Icon(Icons.Outlined.FindReplace, contentDescription = "Bul ve Değiştir")
                            }
                            IconButton(onClick = { showAiAssistantDialog = true }) {
                                Icon(Icons.Outlined.AutoAwesome, contentDescription = "AI Asistanı")
                            }
                            IconButton(onClick = { onNavigateRevisionHistory(chapterId) }) {
                                Icon(Icons.Outlined.History, contentDescription = "Sürüm Geçmişi")
                            }
                            Box(modifier = Modifier.padding(end = 12.dp)) {
                                Text(
                                    text = when {
                                        isSaving -> "Kaydediliyor…"
                                        saveError != null -> "Hata"
                                        else -> "Kaydedildi"
                                    },
                                    style = MaterialTheme.typography.labelSmall,
                                    color = if (saveError != null) MaterialTheme.colorScheme.error else activeTheme.textColor.copy(alpha = 0.7f)
                                )
                            }
                        }
                    )
                }
            },
            floatingActionButton = {
                if (!isFocusMode) {
                    FloatingActionButton(
                        onClick = { showAiAssistantDialog = true },
                        containerColor = MaterialTheme.colorScheme.primary,
                        contentColor = MaterialTheme.colorScheme.onPrimary
                    ) {
                        Icon(Icons.Outlined.AutoAwesome, contentDescription = "AI Asistanı")
                    }
                }
            }
        ) { innerPadding ->
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(if (isFocusMode) androidx.compose.foundation.layout.PaddingValues(0.dp) else innerPadding)
            ) {
                // Focus Mode Exit Bar
                if (isFocusMode) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 16.dp, end = 16.dp),
                        horizontalArrangement = Arrangement.End
                    ) {
                        Surface(
                            onClick = { isFocusMode = false },
                            shape = CircleShape,
                            color = activeTheme.toolbarColor.copy(alpha = 0.8f),
                            contentColor = activeTheme.textColor
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Icon(
                                    Icons.Outlined.Compress,
                                    contentDescription = null,
                                    modifier = Modifier.size(16.dp).padding(end = 4.dp)
                                )
                                Text("Odaktan Çık", fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }

                // Stats & Target Progress bar
                if (!isFocusMode) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 20.dp, vertical = 6.dp)
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Text(
                                text = "$wordCount kelime  ·  ${textFieldValue.text.length} karakter",
                                style = MaterialTheme.typography.labelSmall,
                                color = activeTheme.textColor.copy(alpha = 0.7f),
                                modifier = Modifier.clickable { showTargetWordDialog = true }
                            )

                            Text(
                                text = "Hedef: %${(progressPercent * 100).toInt()} ($wordCount/$targetWordCount)",
                                style = MaterialTheme.typography.labelSmall,
                                fontWeight = FontWeight.SemiBold,
                                color = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.clickable { showTargetWordDialog = true }
                            )
                        }

                        Spacer(Modifier.height(4.dp))
                        LinearProgressIndicator(
                            progress = { progressPercent },
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(3.dp)
                                .clip(RoundedCornerShape(2.dp)),
                            color = MaterialTheme.colorScheme.primary,
                            trackColor = activeTheme.textColor.copy(alpha = 0.1f)
                        )
                    }

                    HorizontalDivider(color = activeTheme.textColor.copy(alpha = 0.1f))

                    // Formatting & Punctuation toolbar
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(activeTheme.toolbarColor.copy(alpha = 0.4f))
                            .horizontalScroll(rememberScrollState())
                            .padding(horizontal = 12.dp, vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        IconButton(onClick = {
                            val text = textFieldValue.text
                            val sel = textFieldValue.selection
                            val start = minOf(sel.start, sel.end).coerceIn(0, text.length)
                            val end = maxOf(sel.start, sel.end).coerceIn(0, text.length)
                            val selected = text.substring(start, end)
                            val replacement = "**$selected**"
                            val updated = text.replaceRange(start, end, replacement)
                            onTextChanged(TextFieldValue(updated, TextRange(start + replacement.length)))
                        }) {
                            Icon(Icons.Outlined.FormatBold, contentDescription = "Kalın", tint = activeTheme.textColor)
                        }
                        IconButton(onClick = {
                            val text = textFieldValue.text
                            val sel = textFieldValue.selection
                            val start = minOf(sel.start, sel.end).coerceIn(0, text.length)
                            val end = maxOf(sel.start, sel.end).coerceIn(0, text.length)
                            val selected = text.substring(start, end)
                            val replacement = "*$selected*"
                            val updated = text.replaceRange(start, end, replacement)
                            onTextChanged(TextFieldValue(updated, TextRange(start + replacement.length)))
                        }) {
                            Icon(Icons.Outlined.FormatItalic, contentDescription = "İtalik", tint = activeTheme.textColor)
                        }
                        IconButton(onClick = {
                            val text = textFieldValue.text
                            val selection = textFieldValue.selection
                            val start = minOf(selection.start, selection.end).coerceIn(0, text.length)
                            val end = maxOf(selection.start, selection.end).coerceIn(0, text.length)
                            val lineStart = text.lastIndexOf('\n', (start - 1).coerceAtLeast(0)).let { it + 1 }
                            val selectedEnd = if (start == end) start else end
                            val selectedBlock = text.substring(lineStart, selectedEnd)
                            val prefixed = selectedBlock.lines().joinToString("\n") { line ->
                                if (line.startsWith("## ")) line else "## $line"
                            }
                            val updated = text.replaceRange(lineStart, selectedEnd, prefixed)
                            onTextChanged(TextFieldValue(updated, TextRange(lineStart + prefixed.length)))
                        }) {
                            Icon(Icons.Outlined.Title, contentDescription = "Başlık", tint = activeTheme.textColor)
                        }
                        IconButton(onClick = {
                            val text = textFieldValue.text
                            val selection = textFieldValue.selection
                            val start = minOf(selection.start, selection.end).coerceIn(0, text.length)
                            val end = maxOf(selection.start, selection.end).coerceIn(0, text.length)
                            val lineStart = text.lastIndexOf('\n', (start - 1).coerceAtLeast(0)).let { it + 1 }
                            val selectedEnd = if (start == end) start else end
                            val selectedBlock = text.substring(lineStart, selectedEnd)
                            val prefixed = selectedBlock.lines().joinToString("\n") { line ->
                                if (line.startsWith("> ")) line else "> $line"
                            }
                            val updated = text.replaceRange(lineStart, selectedEnd, prefixed)
                            onTextChanged(TextFieldValue(updated, TextRange(lineStart + prefixed.length)))
                        }) {
                            Icon(Icons.Outlined.FormatQuote, contentDescription = "Alıntı", tint = activeTheme.textColor)
                        }
                        IconButton(onClick = {
                            val text = textFieldValue.text
                            val selection = textFieldValue.selection
                            val start = minOf(selection.start, selection.end).coerceIn(0, text.length)
                            val end = maxOf(selection.start, selection.end).coerceIn(0, text.length)
                            val lineStart = text.lastIndexOf('\n', (start - 1).coerceAtLeast(0)).let { it + 1 }
                            val selectedEnd = if (start == end) start else end
                            val selectedBlock = text.substring(lineStart, selectedEnd)
                            val prefixed = selectedBlock.lines().joinToString("\n") { line ->
                                if (line.startsWith("- ")) line else "- $line"
                            }
                            val updated = text.replaceRange(lineStart, selectedEnd, prefixed)
                            onTextChanged(TextFieldValue(updated, TextRange(lineStart + prefixed.length)))
                        }) {
                            Icon(Icons.AutoMirrored.Outlined.FormatListBulleted, contentDescription = "Liste", tint = activeTheme.textColor)
                        }

                        // Quick Quotes & Dashes
                        TextButton(onClick = {
                            val sel = textFieldValue.selection
                            val text = textFieldValue.text
                            val newText = text.replaceRange(sel.start, sel.end, "“${sel.getSelectedText(text)}”")
                            onTextChanged(TextFieldValue(newText, TextRange(sel.start + 1 + sel.length)))
                        }) {
                            Text("“ ”", fontWeight = FontWeight.Bold, color = activeTheme.textColor)
                        }

                        TextButton(onClick = {
                            val sel = textFieldValue.selection
                            val text = textFieldValue.text
                            val newText = text.replaceRange(sel.start, sel.start, "— ")
                            onTextChanged(TextFieldValue(newText, TextRange(sel.start + 2)))
                        }) {
                            Text("—", fontWeight = FontWeight.Bold, color = activeTheme.textColor)
                        }
                    }

                    HorizontalDivider(color = activeTheme.textColor.copy(alpha = 0.1f))
                }

                // Manuscript Paper Container ("Siyahımsı Beyaz" Text Style & Smooth Writing Experience)
                Card(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(if (isFocusMode) 12.dp else 16.dp),
                    shape = RoundedCornerShape(16.dp),
                    colors = CardDefaults.cardColors(
                        containerColor = activeTheme.backgroundColor
                    ),
                    elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(horizontal = 24.dp, vertical = 20.dp)
                    ) {
                        BasicTextField(
                            value = textFieldValue,
                            onValueChange = { onTextChanged(it) },
                            textStyle = TextStyle(
                                fontSize = fontSize.sp,
                                lineHeight = (fontSize * 1.6).sp,
                                fontFamily = activeFont.fontFamily,
                                color = activeTheme.textColor
                            ),
                            cursorBrush = SolidColor(MaterialTheme.colorScheme.primary),
                            modifier = Modifier.fillMaxSize(),
                            decorationBox = { innerTextField ->
                                if (textFieldValue.text.isEmpty()) {
                                    Text(
                                        "Sayfaya fısıldamaya başla…",
                                        style = TextStyle(
                                            fontSize = fontSize.sp,
                                            fontFamily = activeFont.fontFamily,
                                            color = activeTheme.textColor.copy(alpha = 0.4f)
                                        )
                                    )
                                }
                                innerTextField()
                            }
                        )
                    }
                }
            }
        }
    }

    // Appearance Dialog (Theme, Font, Size)
    if (showAppearanceDialog) {
        AlertDialog(
            onDismissRequest = { showAppearanceDialog = false },
            title = { Text("Editör Görünümü Ayarları", fontWeight = FontWeight.Bold) },
            text = {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    // Theme Selector
                    Text("Tema (Renk Paleti)", fontWeight = FontWeight.SemiBold, fontSize = 14.sp)
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        EditorStyleTheme.entries.forEach { styleTheme ->
                            val isSelected = activeTheme == styleTheme
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(styleTheme.backgroundColor)
                                    .border(
                                        width = if (isSelected) 2.dp else 1.dp,
                                        color = if (isSelected) MaterialTheme.colorScheme.primary else Color.Gray.copy(alpha = 0.3f),
                                        shape = RoundedCornerShape(8.dp)
                                    )
                                    .clickable { editorPreferencesRepository?.updateTheme(styleTheme) }
                                    .padding(12.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Text(
                                    styleTheme.title,
                                    color = styleTheme.textColor,
                                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal
                                )
                                if (isSelected) {
                                    Icon(
                                        Icons.Outlined.CheckCircle,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.primary
                                    )
                                }
                            }
                        }
                    }

                    // Font Family Selector
                    Text("Yazı Tipi (Font)", fontWeight = FontWeight.SemiBold, fontSize = 14.sp)
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        EditorFontOption.entries.forEach { fontOpt ->
                            val isSelected = activeFont == fontOpt
                            OutlinedButton(
                                onClick = { editorPreferencesRepository?.updateFont(fontOpt) },
                                modifier = Modifier.weight(1f),
                                shape = RoundedCornerShape(8.dp),
                                border = if (isSelected) BorderStroke(1.5.dp, MaterialTheme.colorScheme.primary) else null
                            ) {
                                Text(
                                    fontOpt.title.split(" ").first(),
                                    fontFamily = fontOpt.fontFamily,
                                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal,
                                    fontSize = 12.sp
                                )
                            }
                        }
                    }

                    // Font Size Adjuster
                    Text("Yazı Boyutu ($fontSize sp)", fontWeight = FontWeight.SemiBold, fontSize = 14.sp)
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        IconButton(
                            onClick = { if (fontSize > 12) editorPreferencesRepository?.updateFontSize(fontSize - 1) },
                            enabled = fontSize > 12
                        ) {
                            Icon(Icons.Outlined.Remove, contentDescription = "Küçült")
                        }

                        Text("$fontSize sp", fontWeight = FontWeight.Bold, fontSize = 16.sp)

                        IconButton(
                            onClick = { if (fontSize < 32) editorPreferencesRepository?.updateFontSize(fontSize + 1) },
                            enabled = fontSize < 32
                        ) {
                            Icon(Icons.Outlined.Add, contentDescription = "Büyüt")
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { showAppearanceDialog = false }) {
                    Text("Tamam")
                }
            }
        )
    }

    // Word Target Dialog
    if (showTargetWordDialog) {
        var inputTarget by remember { mutableStateOf(targetWordCount.toString()) }

        AlertDialog(
            onDismissRequest = { showTargetWordDialog = false },
            title = { Text("Bölüm Kelime Hedefi") },
            text = {
                Column {
                    Text("Bu bölüm için hedeflediğiniz kelime sayısını girin.")
                    Spacer(Modifier.height(12.dp))
                    OutlinedTextField(
                        value = inputTarget,
                        onValueChange = { inputTarget = it },
                        label = { Text("Hedef Kelime Sayısı") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val parsed = inputTarget.toIntOrNull()
                        if (parsed != null && parsed > 0) {
                            editorPreferencesRepository?.updateTargetWordCount(parsed)
                        }
                        showTargetWordDialog = false
                    }
                ) {
                    Text("Kaydet")
                }
            },
            dismissButton = {
                TextButton(onClick = { showTargetWordDialog = false }) {
                    Text("Vazgeç")
                }
            }
        )
    }

    if (showFindReplaceDialog) {
        var findText by remember { mutableStateOf("") }
        var replaceText by remember { mutableStateOf("") }

        AlertDialog(
            onDismissRequest = { showFindReplaceDialog = false },
            title = { Text("Bul ve Değiştir") },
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
        val selectedText = textFieldValue.selection.getSelectedText(textFieldValue.text)
        AiAssistantDialog(
            aiRepository = aiRepository,
            chapterText = textFieldValue.text,
            selectedText = selectedText,
            onDismiss = { showAiAssistantDialog = false },
            onAppendText = { textToAppend ->
                val currentText = textFieldValue.text
                val updated = if (currentText.isBlank()) textToAppend else "$currentText\n\n$textToAppend"
                onTextChanged(TextFieldValue(updated, TextRange(updated.length)))
            },
            onReplaceSelectedText = { replacement ->
                val sel = textFieldValue.selection
                val text = textFieldValue.text
                val updated = text.replaceRange(sel.start, sel.end, replacement)
                onTextChanged(TextFieldValue(updated, TextRange(sel.start + replacement.length)))
            },
            onNavigateSettings = {
                showAiAssistantDialog = false
                onNavigateAiSettings()
            }
        )
    }
}

private fun TextRange.getSelectedText(text: String): String {
    return if (start in 0..text.length && end in 0..text.length && start < end) {
        text.substring(start, end)
    } else ""
}
