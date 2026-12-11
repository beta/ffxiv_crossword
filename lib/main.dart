import 'package:material_ui/material_ui.dart';

import 'domain/models.dart';
import 'ui/crossword_screen.dart';
import 'ui/sample_puzzle_source.dart';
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

class FfxivCrosswordApp extends StatelessWidget {
  const FfxivCrosswordApp({
    super.key,
    this.initialPuzzle,
    this.initialMode = GameMode.dailyRoulette,
    this.puzzleLoader,
  });

  final CrosswordPuzzle? initialPuzzle;
  final GameMode initialMode;
  final PuzzleLoader? puzzleLoader;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitleZh,
      locale: appLocaleZhCn,
      supportedLocales: const <Locale>[appLocaleZhCn],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2B5B84),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: CrosswordScreen(
        initialPuzzle: initialPuzzle,
        initialMode: initialMode,
        puzzleLoader: puzzleLoader,
      ),
    );
  }
}
