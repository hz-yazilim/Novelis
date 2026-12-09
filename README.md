# Novelis

Novelis is a native Android writing studio for fiction and nonfiction authors.

## Current foundation
- Kotlin + Jetpack Compose + Material 3
- Single-activity app architecture
- Dark/light system-aware theme foundation
- Feature-first package structure
- Android-first; no Flutter

## Open in Android Studio
Open this repository as a project. Use JDK 17 and Android SDK 36. Allow Gradle sync to finish before running the app.

## Planned architecture
- `core/`: design system, navigation, database, networking, security
- `feature/`: dashboard, library, projects, editor, readers, AI studio, export
- `domain/`: models, repositories, use cases
- `data/`: repository implementations and data sources

## Product principles
- Manuscript content is never overwritten by AI without explicit author acceptance.
- Local-first editing with recoverable revisions and later cloud sync.
- Each project/document has an isolated AI memory scope.
- API secrets and usage enforcement belong on the backend, never in the Android client.

This is the initial application foundation; backend integrations and feature modules will be added incrementally.
