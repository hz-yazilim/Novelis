package com.hzyazilim.novelis

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.hzyazilim.novelis.ui.navigation.NovelisNavHost
import com.hzyazilim.novelis.ui.theme.NovelisTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val repository = (application as NovelisApplication).repository
        setContent {
            NovelisTheme {
                NovelisNavHost(repository = repository)
            }
        }
    }
}
