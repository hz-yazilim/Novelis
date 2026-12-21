import 'package:flutter/material.dart';
import '../features/projects/presentation/projects_screen.dart';

class NovelisApp extends StatelessWidget {
  const NovelisApp({super.key});

  static const _ink = Color(0xFF171717);
  static const _gold = Color(0xFFC7A66A);
  static const _paper = Color(0xFFF7F4EE);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Novelis',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _paper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _gold,
          brightness: Brightness.light,
          surface: _paper,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _ink,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFEAE5DC)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7F4EE),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF191816),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7952C7),
          brightness: Brightness.dark,
          surface: const Color(0xFF191816),
        ).copyWith(
          primary: const Color(0xFFB69AFF),
          secondary: const Color(0xFFC7A66A),
          surface: const Color(0xFF191816),
          surfaceContainer: const Color(0xFF242321),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF191816),
          foregroundColor: Color(0xFFF7F4EE),
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF242321),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFF302E2A)),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF56358E),
          foregroundColor: Color(0xFFF7F1FF),
          elevation: 4,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF302E2A),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      themeMode: ThemeMode.system,
      home: const ProjectsScreen(),
    );
  }
}
