package com.hzyazilim.novelis.ui.components

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.Send
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.EditNote
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.outlined.Warning
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.AssistChip
import androidx.compose.material3.AssistChipDefaults
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.core.ai.model.AiSettings
import com.hzyazilim.novelis.core.ai.repository.AiRepository
import kotlinx.coroutines.launch

enum class AiActionType(val title: String, val icon: String) {
    CONTINUE("Devam Et", "✍️"),
    ENRICH("Zenginleştir", "🎨"),
    DIALOGUE("Diyalog İyileştir", "💬"),
    FIX_GRAMMAR("Yazım Düzelt", "🔍"),
    BRAINSTORM("Beyin Fırtınası", "💡"),
    CUSTOM("Özel İstek", "⚡")
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun AiAssistantDialog(
    aiRepository: AiRepository,
    chapterText: String,
    selectedText: String,
    onDismiss: () -> Unit,
    onAppendText: (String) -> Unit,
    onReplaceSelectedText: (String) -> Unit,
    onNavigateSettings: () -> Unit
) {
    val settings by aiRepository.settings.collectAsState()
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    var selectedAction by remember { mutableStateOf(AiActionType.CONTINUE) }
    var instruction by remember { mutableStateOf("") }
    var generatedText by remember { mutableStateOf<String?>(null) }
    var isGenerating by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    val activeProvider = settings.selectedProvider
    val activeModel = settings.getActiveModel()
    val isConfigured = settings.isConfigured()

    fun runAiGeneration() {
        if (!isConfigured) {
            errorMessage = "${activeProvider.displayName} için API anahtarı tanımlanmamış."
            return
        }

        isGenerating = true
        errorMessage = null
        generatedText = null

        scope.launch {
            val targetText = selectedText.ifBlank { chapterText }

            val result = when (selectedAction) {
                AiActionType.CONTINUE -> aiRepository.continueStory(targetText, instruction)
                AiActionType.ENRICH -> aiRepository.enrichScene(targetText, instruction)
                AiActionType.DIALOGUE -> aiRepository.enhanceDialogue(targetText)
                AiActionType.FIX_GRAMMAR -> aiRepository.fixGrammarAndTone(targetText)
                AiActionType.BRAINSTORM -> aiRepository.brainstormIdeas(chapterText, instruction.ifBlank { "Devam eden bölüm için fikirler ver." })
                AiActionType.CUSTOM -> aiRepository.customPrompt(instruction, chapterContext = chapterText)
            }

            isGenerating = false
            result.fold(
                onSuccess = { res ->
                    generatedText = res
                },
                onFailure = { err ->
                    errorMessage = err.localizedMessage ?: "Bir hata oluştu."
                }
            )
        }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        Icons.Outlined.AutoAwesome,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.padding(end = 8.dp)
                    )
                    Text("Novelis AI Asistanı", fontWeight = FontWeight.Bold, fontSize = 18.sp)
                }

                IconButton(onClick = onNavigateSettings) {
                    Icon(Icons.Outlined.Settings, contentDescription = "AI Ayarları")
                }
            }
        },
        text = {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
            ) {
                // Active Model Badge
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(8.dp))
                        .background(MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.4f))
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "Aktif AI: ${activeProvider.displayName} ($activeModel)",
                        style = MaterialTheme.typography.labelSmall,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.onPrimaryContainer
                    )
                    Text(
                        text = "Ayarla",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.clickable { onNavigateSettings() }
                    )
                }

                Spacer(Modifier.height(12.dp))

                // Action Chips
                Text("Eylem Seçin:", fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
                Spacer(Modifier.height(6.dp))

                FlowRow(
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                    modifier = Modifier.fillMaxWidth()
                ) {
                    AiActionType.entries.forEach { action ->
                        val isSelected = selectedAction == action
                        AssistChip(
                            onClick = { selectedAction = action },
                            label = { Text("${action.icon} ${action.title}", fontSize = 12.sp) },
                            colors = AssistChipDefaults.assistChipColors(
                                containerColor = if (isSelected) MaterialTheme.colorScheme.primaryContainer else MaterialTheme.colorScheme.surface
                            )
                        )
                    }
                }

                Spacer(Modifier.height(12.dp))

                if (selectedText.isNotBlank()) {
                    Text(
                        "Seçili metin işlenecek (${selectedText.length} karakter)",
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.primary
                    )
                    Spacer(Modifier.height(6.dp))
                }

                OutlinedTextField(
                    value = instruction,
                    onValueChange = { instruction = it },
                    label = { Text(if (selectedAction == AiActionType.CUSTOM) "İsteğinizi yazın..." else "Ek yönlendirme / not (isteğe bağlı)") },
                    placeholder = { Text("Örn: Hüzünlü bir hava kat, sahneyi geceye taşı...") },
                    modifier = Modifier.fillMaxWidth(),
                    maxLines = 3
                )

                if (isGenerating) {
                    Spacer(Modifier.height(16.dp))
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally
                    ) {
                        CircularProgressIndicator(modifier = Modifier.size(36.dp))
                        Spacer(Modifier.height(8.dp))
                        Text(
                            "${activeProvider.displayName} metin oluşturuyor…",
                            style = MaterialTheme.typography.labelSmall
                        )
                    }
                }

                errorMessage?.let { err ->
                    Spacer(Modifier.height(12.dp))
                    Text(
                        text = "Hata: $err",
                        color = MaterialTheme.colorScheme.error,
                        style = MaterialTheme.typography.bodySmall
                    )
                }

                generatedText?.let { output ->
                    Spacer(Modifier.height(16.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text("AI Yanıtı / Önerisi:", fontWeight = FontWeight.Bold, fontSize = 13.sp)
                        IconButton(onClick = {
                            val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                            val clip = ClipData.newPlainText("AI Output", output)
                            clipboard.setPrimaryClip(clip)
                            Toast.makeText(context, "Metin kopyalandı", Toast.LENGTH_SHORT).show()
                        }) {
                            Icon(Icons.Outlined.ContentCopy, contentDescription = "Kopyala")
                        }
                    }
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(max = 200.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.4f))
                            .border(1.dp, MaterialTheme.colorScheme.outlineVariant, RoundedCornerShape(8.dp))
                            .padding(12.dp)
                            .verticalScroll(rememberScrollState())
                    ) {
                        Text(output, fontSize = 14.sp, lineHeight = 20.sp)
                    }
                }
            }
        },
        confirmButton = {
            if (generatedText == null) {
                Button(
                    onClick = { runAiGeneration() },
                    enabled = !isGenerating
                ) {
                    Icon(
                        Icons.AutoMirrored.Outlined.Send,
                        contentDescription = null,
                        modifier = Modifier.padding(end = 6.dp).size(16.dp)
                    )
                    Text("Oluştur")
                }
            } else {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    if (selectedText.isNotBlank()) {
                        OutlinedButton(
                            onClick = {
                                onReplaceSelectedText(generatedText!!)
                                onDismiss()
                            }
                        ) {
                            Text("Seçileni Değiştir")
                        }
                    }
                    Button(
                        onClick = {
                            onAppendText(generatedText!!)
                            onDismiss()
                        }
                    ) {
                        Text("Metne Ekle")
                    }
                }
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Kapat")
            }
        }
    )
}
