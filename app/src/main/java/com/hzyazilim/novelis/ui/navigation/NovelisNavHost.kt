package com.hzyazilim.novelis.ui.navigation

import android.net.Uri

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.hzyazilim.novelis.domain.repository.NovelisRepository
import com.hzyazilim.novelis.core.ai.repository.AiRepository
import com.hzyazilim.novelis.core.preferences.EditorPreferencesRepository
import com.hzyazilim.novelis.ui.screens.AiSettingsScreen
import com.hzyazilim.novelis.ui.screens.ArchivedProjectsScreen
import com.hzyazilim.novelis.ui.screens.ChapterEditorScreen
import com.hzyazilim.novelis.ui.screens.ChapterReaderScreen
import com.hzyazilim.novelis.ui.screens.CharactersScreen
import com.hzyazilim.novelis.ui.screens.DeletedProjectsScreen
import com.hzyazilim.novelis.ui.screens.ProjectDetailScreen
import com.hzyazilim.novelis.ui.screens.PdfViewerScreen
import com.hzyazilim.novelis.ui.screens.ProjectsScreen
import com.hzyazilim.novelis.ui.screens.RevisionHistoryScreen
import com.hzyazilim.novelis.ui.screens.SourcesScreen
import com.hzyazilim.novelis.ui.screens.StoryMemoryScreen
import com.hzyazilim.novelis.ui.screens.SubscriptionScreen

@Composable
fun NovelisNavHost(
    repository: NovelisRepository,
    aiRepository: AiRepository,
    editorPreferencesRepository: EditorPreferencesRepository,
    navController: NavHostController = rememberNavController()
) {
    NavHost(
        navController = navController,
        startDestination = "projects"
    ) {
        composable("projects") {
            ProjectsScreen(
                repository = repository,
                onProjectClick = { projectId ->
                    navController.navigate("project_detail/$projectId")
                },
                onNavigateArchived = {
                    navController.navigate("archived_projects")
                },
                onNavigateDeleted = {
                    navController.navigate("deleted_projects")
                },
                onNavigateSubscription = {
                    navController.navigate("subscription")
                },
                onNavigateAiSettings = { navController.navigate("ai_settings") },
                onOpenPdf = { uri ->
                    navController.currentBackStackEntry?.savedStateHandle?.set("selected_pdf_uri", uri.toString())
                    navController.navigate("pdf_viewer")
                }
            )
        }

        composable("ai_settings") {
            AiSettingsScreen(aiRepository = aiRepository, onBack = { navController.popBackStack() })
        }

        composable("archived_projects") {
            ArchivedProjectsScreen(
                repository = repository,
                onBack = { navController.popBackStack() },
                onProjectClick = { projectId ->
                    navController.navigate("project_detail/$projectId")
                }
            )
        }

        composable("deleted_projects") {
            DeletedProjectsScreen(
                repository = repository,
                onBack = { navController.popBackStack() }
            )
        }

        composable("subscription") {
            SubscriptionScreen(
                onBack = { navController.popBackStack() }
            )
        }

        composable("pdf_viewer") {
            val uriString = navController.previousBackStackEntry
                ?.savedStateHandle?.get<String>("selected_pdf_uri")
            if (uriString != null) {
                PdfViewerScreen(
                    documentUri = Uri.parse(uriString),
                    onBack = { navController.popBackStack() }
                )
            }
        }

        composable(
            route = "project_detail/{projectId}",
            arguments = listOf(navArgument("projectId") { type = NavType.StringType })
        ) { backStackEntry ->
            val projectId = backStackEntry.arguments?.getString("projectId") ?: return@composable
            ProjectDetailScreen(
                projectId = projectId,
                repository = repository,
                onBack = { navController.popBackStack() },
                onChapterClick = { chapterId ->
                    navController.navigate("chapter_editor/$chapterId")
                },
                onNavigateCharacters = { pId ->
                    navController.navigate("characters/$pId")
                },
                onNavigateStoryMemory = { pId ->
                    navController.navigate("story_memory/$pId")
                },
                onNavigateSources = { pId ->
                    navController.navigate("sources/$pId")
                },
                onOpenPdf = { uri ->
                    navController.currentBackStackEntry?.savedStateHandle?.set("selected_pdf_uri", uri.toString())
                    navController.navigate("pdf_viewer")
                },
                onReadChapter = { chId -> navController.navigate("chapter_reader/$chId") }
            )
        }

        composable(
            route = "chapter_reader/{chapterId}",
            arguments = listOf(navArgument("chapterId") { type = NavType.StringType })
        ) { backStackEntry ->
            val chapterId = backStackEntry.arguments?.getString("chapterId") ?: return@composable
            val chapter by repository.observeChapter(chapterId).collectAsState(initial = null)
            chapter?.let { ChapterReaderScreen(chapter = it, onBack = { navController.popBackStack() }) }
        }

        composable(
            route = "chapter_editor/{chapterId}",
            arguments = listOf(navArgument("chapterId") { type = NavType.StringType })
        ) { backStackEntry ->
            val chapterId = backStackEntry.arguments?.getString("chapterId") ?: return@composable
            ChapterEditorScreen(
                chapterId = chapterId,
                repository = repository,
                onBack = { navController.popBackStack() },
                onNavigateRevisionHistory = { chId ->
                    navController.navigate("revision_history/$chId")
                },
                aiRepository = aiRepository,
                editorPreferencesRepository = editorPreferencesRepository,
                onNavigateAiSettings = { navController.navigate("ai_settings") }
            )
        }

        composable(
            route = "revision_history/{chapterId}",
            arguments = listOf(navArgument("chapterId") { type = NavType.StringType })
        ) { backStackEntry ->
            val chapterId = backStackEntry.arguments?.getString("chapterId") ?: return@composable
            RevisionHistoryScreen(
                chapterId = chapterId,
                repository = repository,
                onBack = { navController.popBackStack() }
            )
        }

        composable(
            route = "characters/{projectId}",
            arguments = listOf(navArgument("projectId") { type = NavType.StringType })
        ) { backStackEntry ->
            val projectId = backStackEntry.arguments?.getString("projectId") ?: return@composable
            CharactersScreen(
                projectId = projectId,
                repository = repository,
                onBack = { navController.popBackStack() }
            )
        }

        composable(
            route = "story_memory/{projectId}",
            arguments = listOf(navArgument("projectId") { type = NavType.StringType })
        ) { backStackEntry ->
            val projectId = backStackEntry.arguments?.getString("projectId") ?: return@composable
            StoryMemoryScreen(
                projectId = projectId,
                repository = repository,
                onBack = { navController.popBackStack() }
            )
        }

        composable(
            route = "sources/{projectId}",
            arguments = listOf(navArgument("projectId") { type = NavType.StringType })
        ) { backStackEntry ->
            val projectId = backStackEntry.arguments?.getString("projectId") ?: return@composable
            SourcesScreen(
                projectId = projectId,
                repository = repository,
                onBack = { navController.popBackStack() }
            )
        }
    }
}
