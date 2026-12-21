package com.hzyazilim.novelis

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.hzyazilim.novelis.ui.navigation.NovelisNavHost
import com.hzyazilim.novelis.ui.theme.NovelisTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val app = application as NovelisApplication
        val repository = app.repository
        val aiRepository = app.aiRepository
        val editorPreferencesRepository = app.editorPreferencesRepository

        setContent {
            NovelisTheme {
                NovelisNavHost(
                    repository = repository,
                    aiRepository = aiRepository,
                    editorPreferencesRepository = editorPreferencesRepository
                )
            }
        }
    }
}
