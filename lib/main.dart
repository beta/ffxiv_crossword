import 'package:material_ui/material_ui.dart';

import 'data/daily_progress_repository.dart';
import 'data/puzzle_repository.dart';
import 'domain/models.dart';
import 'ui/crossword_screen.dart';
import 'ui/ffxiv_theme.dart';
import 'ui/ui_labels.dart';

/// Default Simplified Chinese locale (`zh-Hans-CN`) used so platform text
/// shaping (especially on Windows) selects Simplified Chinese glyphs instead of
/// Japanese or Traditional variants.
const Locale appLocaleZhCn = Locale.fromSubtags(
  languageCode: 'zh',
  scriptCode: 'Hans',
  countryCode: 'CN',
);

void main() {
  runApp(const FfxivCrosswordApp());
}

class FfxivCrosswordApp extends StatefulWidget {
  const FfxivCrosswordApp({
    super.key,
    this.initialPuzzle,
    this.initialMode = GameMode.dailyRoulette,
    this.repository,
    this.dailyProgressRepository,
    this.puzzleLoader,
    this.initialThemeMode = ThemeMode.light,
    this.onLaunchUrl,
  });

  final CrosswordPuzzle? initialPuzzle;
  final GameMode initialMode;
  final PuzzleRepository? repository;
  final DailyProgressRepository? dailyProgressRepository;
  final PuzzleLoader? puzzleLoader;
  final ThemeMode initialThemeMode;
  final Future<bool> Function(Uri url)? onLaunchUrl;

  @override
  State<FfxivCrosswordApp> createState() => _FfxivCrosswordAppState();
}

class _FfxivCrosswordAppState extends State<FfxivCrosswordApp> {
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
  }

  void _toggleThemeMode() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitleZh,
      locale: appLocaleZhCn,
      supportedLocales: const <Locale>[appLocaleZhCn],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: buildFfxivLightTheme(),
      darkTheme: buildFfxivDarkTheme(),
      themeMode: _themeMode,
      home: CrosswordScreen(
        initialPuzzle: widget.initialPuzzle,
        initialMode: widget.initialMode,
        repository: widget.repository,
        dailyProgressRepository: widget.dailyProgressRepository,
        puzzleLoader: widget.puzzleLoader,
        themeMode: _themeMode,
        onToggleTheme: _toggleThemeMode,
        onLaunchUrl: widget.onLaunchUrl,
      ),
    );
  }
}
