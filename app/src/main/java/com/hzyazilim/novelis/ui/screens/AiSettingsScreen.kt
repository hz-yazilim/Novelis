package com.hzyazilim.novelis.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.material.icons.automirrored.outlined.ArrowBack
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Psychology
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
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
import androidx.compose.ui.unit.sp
import com.hzyazilim.novelis.core.ai.model.AiProvider
import com.hzyazilim.novelis.core.ai.repository.AiRepository
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AiSettingsScreen(
    aiRepository: AiRepository,
    onBack: () -> Unit
) {
    val settings by aiRepository.settings.collectAsState()
    val scope = rememberCoroutineScope()
    val snackbarHostState = remember { SnackbarHostState() }

    var selectedProviderTab by remember(settings.selectedProvider) {
        mutableStateOf(settings.selectedProvider)
    }

    var openAiModel by remember(settings.openAiModel) { mutableStateOf(settings.openAiModel) }
    var geminiModel by remember(settings.geminiModel) { mutableStateOf(settings.geminiModel) }
    var claudeModel by remember(settings.claudeModel) { mutableStateOf(settings.claudeModel) }

    var isTestingConnection by remember { mutableStateOf(false) }
    var testResult by remember { mutableStateOf<Result<String>?>(null) }

    fun saveCurrentSettings() {
        aiRepository.updateSelectedProvider(selectedProviderTab)
        aiRepository.updateOpenAiModel(openAiModel)
        aiRepository.updateGeminiModel(geminiModel)
        aiRepository.updateClaudeModel(claudeModel)
        scope.launch {
            snackbarHostState.showSnackbar("AI tercihleri başarıyla kaydedildi.")
        }
    }

    fun runConnectionTest() {
        val modelToTest = when (selectedProviderTab) {
            AiProvider.OPENAI -> openAiModel
            AiProvider.GEMINI -> geminiModel
            AiProvider.CLAUDE -> claudeModel
        }

        isTestingConnection = true
        testResult = null

        scope.launch {
            val res = aiRepository.testConnection(
                provider = selectedProviderTab,
                model = modelToTest
            )
            isTestingConnection = false
            testResult = res
        }
    }

    Scaffold(
        snackbarHost = { SnackbarHost(snackbarHostState) },
        topBar = {
            TopAppBar(
                title = { Text("Yapay Zekâ Motoru", fontWeight = FontWeight.Bold) },
                navigationIcon = {
                    IconButton(onClick = onBack) {
                        Icon(Icons.AutoMirrored.Outlined.ArrowBack, contentDescription = "Geri")
                    }
                }
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .verticalScroll(rememberScrollState())
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            // Header card
            Card(
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.4f)
                ),
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(
                    modifier = Modifier.padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        Icons.Outlined.AutoAwesome,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.padding(end = 12.dp)
                    )
                    Column {
                        Text(
                            "Novelis AI Premium",
                            fontWeight = FontWeight.Bold,
                            style = MaterialTheme.typography.titleMedium
                        )
                        Text(
                            "Yapay zekâ asistanı, aboneliğiniz kapsamında yönetici anahtarlarıyla sınırsız ve sorunsuz çalışır.",
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                }
            }

            Text("Yapay Zekâ Sağlayıcısı", fontWeight = FontWeight.Bold, fontSize = 16.sp)

            // Provider Selector Tabs
            TabRow(
                selectedTabIndex = AiProvider.entries.indexOf(selectedProviderTab),
                modifier = Modifier.fillMaxWidth()
            ) {
                AiProvider.entries.forEach { provider ->
                    Tab(
                        selected = selectedProviderTab == provider,
                        onClick = {
                            selectedProviderTab = provider
                            testResult = null
                        },
                        text = {
                            Text(
                                provider.displayName,
                                maxLines = 1,
                                fontSize = 12.sp,
                                fontWeight = if (selectedProviderTab == provider) FontWeight.Bold else FontWeight.Normal
                            )
                        }
                    )
                }
            }

            // Provider Detail Card
            Card(
                modifier = Modifier.fillMaxWidth(),
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.3f)
                )
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    val currentProvider = selectedProviderTab
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Text(
                            currentProvider.displayName,
                            fontWeight = FontWeight.Bold,
                            style = MaterialTheme.typography.titleSmall
                        )
                        if (settings.selectedProvider == currentProvider) {
                            Text(
                                "● Aktif Seçili",
                                color = MaterialTheme.colorScheme.primary,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold
                            )
                        }
                    }

                    Spacer(Modifier.height(16.dp))

                    // Model Selection Dropdown
                    val currentModel = when (currentProvider) {
                        AiProvider.OPENAI -> openAiModel
                        AiProvider.GEMINI -> geminiModel
                        AiProvider.CLAUDE -> claudeModel
                    }

                    var dropdownExpanded by remember { mutableStateOf(false) }

                    Box(modifier = Modifier.fillMaxWidth()) {
                        OutlinedTextField(
                            value = currentModel,
                            onValueChange = {},
                            readOnly = true,
                            label = { Text("Model Sürümü") },
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { dropdownExpanded = true },
                            trailingIcon = {
                                TextButton(onClick = { dropdownExpanded = true }) {
                                    Text("Değiştir")
                                }
                            }
                        )

                        DropdownMenu(
                            expanded = dropdownExpanded,
                            onDismissRequest = { dropdownExpanded = false }
                        ) {
                            currentProvider.availableModels.forEach { m ->
                                DropdownMenuItem(
                                    text = { Text(m) },
                                    onClick = {
                                        when (currentProvider) {
                                            AiProvider.OPENAI -> openAiModel = m
                                            AiProvider.GEMINI -> geminiModel = m
                                            AiProvider.CLAUDE -> claudeModel = m
                                        }
                                        dropdownExpanded = false
                                        testResult = null
                                    }
                                )
                            }
                        }
                    }
                }
            }

            // Connection Test & Save Section
            Card(
                modifier = Modifier.fillMaxWidth(),
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.background
                )
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        OutlinedButton(
                            onClick = { runConnectionTest() },
                            enabled = !isTestingConnection
                        ) {
                            if (isTestingConnection) {
                                CircularProgressIndicator(
                                    modifier = Modifier.padding(end = 8.dp),
                                    strokeWidth = 2.dp
                                )
                                Text("Test ediliyor…")
                            } else {
                                Icon(
                                    Icons.Outlined.Psychology,
                                    contentDescription = null,
                                    modifier = Modifier.padding(end = 6.dp)
                                )
                                Text("Bağlantıyı Test Et")
                            }
                        }

                        Button(
                            onClick = { saveCurrentSettings() }
                        ) {
                            Text("Tercihleri Kaydet")
                        }
                    }

                    testResult?.let { res ->
                        Spacer(Modifier.height(12.dp))
                        res.fold(
                            onSuccess = { msg ->
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .background(
                                            MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.5f),
                                            RoundedCornerShape(8.dp)
                                        )
                                        .padding(12.dp)
                                ) {
                                    Icon(
                                        Icons.Outlined.CheckCircle,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.primary,
                                        modifier = Modifier.padding(end = 8.dp)
                                    )
                                    Text(
                                        "Bağlantı Başarılı!\n$msg",
                                        style = MaterialTheme.typography.bodySmall
                                    )
                                }
                            },
                            onFailure = { err ->
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .background(
                                            MaterialTheme.colorScheme.errorContainer.copy(alpha = 0.5f),
                                            RoundedCornerShape(8.dp)
                                        )
                                        .padding(12.dp)
                                ) {
                                    Icon(
                                        Icons.Outlined.ErrorOutline,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.error,
                                        modifier = Modifier.padding(end = 8.dp)
                                    )
                                    Text(
                                        "Bağlantı Başarısız:\n${err.localizedMessage}",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = MaterialTheme.colorScheme.onErrorContainer
                                    )
                                }
                            }
                        )
                    }
                }
            }
        }
    }
}
