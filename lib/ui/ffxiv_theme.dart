/// Final Fantasy XIV-inspired light and dark themes and semantic crossword
/// color tokens.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';

/// Bundled subsetted MiSans font family registered in `pubspec.yaml`.
const String bundledCjkFontFamily = 'MiSans';

/// Preferred Simplified Chinese font fallbacks across Windows, macOS, and Web.
const List<String> cjkFontFallback = <String>[
  if (kIsWeb) bundledCjkFontFamily,
  'Microsoft YaHei',
  'PingFang SC',
  if (!kIsWeb) bundledCjkFontFamily,
  'Noto Sans SC',
  'Hiragino Sans GB',
  'Source Han Sans SC',
];

/// Semantic color tokens for FFXIV Crossword board cells, banners, and tier
/// accents across light and dark themes.
@immutable
class FfxivCrosswordColors extends ThemeExtension<FfxivCrosswordColors> {
  const FfxivCrosswordColors({
    required this.boardBackdrop,
    required this.boardBorder,
    required this.cellBackground,
    required this.cellBorder,
    required this.cellHighlighted,
    required this.cellSelected,
    required this.cellSelectedText,
    required this.cellSelectedBorder,
    required this.cellCorrectBg,
    required this.cellCorrectFg,
    required this.cellIncorrectBg,
    required this.cellIncorrectFg,
    required this.cellEmptyBg,
    required this.cellEmptyFg,
    required this.goldAccent,
    required this.aetheryteAccent,
    required this.difficultyEasy,
    required this.difficultyMedium,
    required this.difficultyHard,
    required this.solvedBannerBg,
    required this.solvedBannerFg,
  });

  final Color boardBackdrop;
  final Color boardBorder;
  final Color cellBackground;
  final Color cellBorder;
  final Color cellHighlighted;
  final Color cellSelected;
  final Color cellSelectedText;
  final Color cellSelectedBorder;
  final Color cellCorrectBg;
  final Color cellCorrectFg;
  final Color cellIncorrectBg;
  final Color cellIncorrectFg;
  final Color cellEmptyBg;
  final Color cellEmptyFg;
  final Color goldAccent;
  final Color aetheryteAccent;
  final Color difficultyEasy;
  final Color difficultyMedium;
  final Color difficultyHard;
  final Color solvedBannerBg;
  final Color solvedBannerFg;

  /// Warm Eorzean parchment and Aetheryte sapphire light palette.
  static const FfxivCrosswordColors light = FfxivCrosswordColors(
    boardBackdrop: Color(0xFF1C2331),
    boardBorder: Color(0xFFC29B52),
    cellBackground: Color(0xFFFFFDF8),
    cellBorder: Color(0xFFD6CEBE),
    cellHighlighted: Color(0xFFDCEBF8),
    cellSelected: Color(0xFFBEDBF5),
    cellSelectedText: Color(0xFF102A43),
    cellSelectedBorder: Color(0xFF1E5B94),
    cellCorrectBg: Color(0xFFD9F3E1),
    cellCorrectFg: Color(0xFF14532D),
    cellIncorrectBg: Color(0xFFFCE1DF),
    cellIncorrectFg: Color(0xFF8C1D18),
    cellEmptyBg: Color(0xFFFFF3CC),
    cellEmptyFg: Color(0xFF7A5901),
    goldAccent: Color(0xFFB58938),
    aetheryteAccent: Color(0xFF1E5B94),
    difficultyEasy: Color(0xFF237A4B),
    difficultyMedium: Color(0xFFB87914),
    difficultyHard: Color(0xFFA63446),
    solvedBannerBg: Color(0xFFD9F3E1),
    solvedBannerFg: Color(0xFF14532D),
  );

  /// Classic FFXIV dark-slate HUD with antique gold trim and luminous
  /// Aetheryte crystal blue highlights.
  static const FfxivCrosswordColors dark = FfxivCrosswordColors(
    boardBackdrop: Color(0xFF0D1119),
    boardBorder: Color(0xFFCFA85E),
    cellBackground: Color(0xFF212938),
    cellBorder: Color(0xFF39445A),
    cellHighlighted: Color(0xFF243B55),
    cellSelected: Color(0xFF2E547A),
    cellSelectedText: Color(0xFFF5F8FC),
    cellSelectedBorder: Color(0xFFE0B96B),
    cellCorrectBg: Color(0xFF1B432B),
    cellCorrectFg: Color(0xFFC6F6D5),
    cellIncorrectBg: Color(0xFF542228),
    cellIncorrectFg: Color(0xFFFFD6D9),
    cellEmptyBg: Color(0xFF4C3C18),
    cellEmptyFg: Color(0xFFFFE7A3),
    goldAccent: Color(0xFFD9B36C),
    aetheryteAccent: Color(0xFF6BB6FF),
    difficultyEasy: Color(0xFF56C285),
    difficultyMedium: Color(0xFFE5AE4E),
    difficultyHard: Color(0xFFE86A7D),
    solvedBannerBg: Color(0xFF1A4326),
    solvedBannerFg: Color(0xFFC8F7D1),
  );

  /// Returns the theme-appropriate semantic palette for [context].
  static FfxivCrosswordColors of(BuildContext context) {
    final ext = Theme.of(context).extension<FfxivCrosswordColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  /// Returns the badge accent color corresponding to [difficulty].
  Color colorForDifficulty(Difficulty difficulty) => switch (difficulty) {
    Difficulty.easy => difficultyEasy,
    Difficulty.medium => difficultyMedium,
    Difficulty.hard => difficultyHard,
  };

  /// Returns a thematic accent color for each [GameMode].
  Color colorForMode(GameMode mode) => switch (mode) {
    GameMode.dailyRoulette => goldAccent,
    GameMode.hallOfTheNovice => difficultyEasy,
    GameMode.trials => aetheryteAccent,
    GameMode.raids => difficultyMedium,
    GameMode.savage => difficultyHard,
    GameMode.ultimate => const Color(0xFF9B6BE8),
  };

  @override
  FfxivCrosswordColors copyWith({
    Color? boardBackdrop,
    Color? boardBorder,
    Color? cellBackground,
    Color? cellBorder,
    Color? cellHighlighted,
    Color? cellSelected,
    Color? cellSelectedText,
    Color? cellSelectedBorder,
    Color? cellCorrectBg,
    Color? cellCorrectFg,
    Color? cellIncorrectBg,
    Color? cellIncorrectFg,
    Color? cellEmptyBg,
    Color? cellEmptyFg,
    Color? goldAccent,
    Color? aetheryteAccent,
    Color? difficultyEasy,
    Color? difficultyMedium,
    Color? difficultyHard,
    Color? solvedBannerBg,
    Color? solvedBannerFg,
  }) {
    return FfxivCrosswordColors(
      boardBackdrop: boardBackdrop ?? this.boardBackdrop,
      boardBorder: boardBorder ?? this.boardBorder,
      cellBackground: cellBackground ?? this.cellBackground,
      cellBorder: cellBorder ?? this.cellBorder,
      cellHighlighted: cellHighlighted ?? this.cellHighlighted,
      cellSelected: cellSelected ?? this.cellSelected,
      cellSelectedText: cellSelectedText ?? this.cellSelectedText,
      cellSelectedBorder: cellSelectedBorder ?? this.cellSelectedBorder,
      cellCorrectBg: cellCorrectBg ?? this.cellCorrectBg,
      cellCorrectFg: cellCorrectFg ?? this.cellCorrectFg,
      cellIncorrectBg: cellIncorrectBg ?? this.cellIncorrectBg,
      cellIncorrectFg: cellIncorrectFg ?? this.cellIncorrectFg,
      cellEmptyBg: cellEmptyBg ?? this.cellEmptyBg,
      cellEmptyFg: cellEmptyFg ?? this.cellEmptyFg,
      goldAccent: goldAccent ?? this.goldAccent,
      aetheryteAccent: aetheryteAccent ?? this.aetheryteAccent,
      difficultyEasy: difficultyEasy ?? this.difficultyEasy,
      difficultyMedium: difficultyMedium ?? this.difficultyMedium,
      difficultyHard: difficultyHard ?? this.difficultyHard,
      solvedBannerBg: solvedBannerBg ?? this.solvedBannerBg,
      solvedBannerFg: solvedBannerFg ?? this.solvedBannerFg,
    );
  }

  @override
  FfxivCrosswordColors lerp(
    covariant ThemeExtension<FfxivCrosswordColors>? other,
    double t,
  ) {
    if (other is! FfxivCrosswordColors) return this;
    return FfxivCrosswordColors(
      boardBackdrop: Color.lerp(boardBackdrop, other.boardBackdrop, t)!,
      boardBorder: Color.lerp(boardBorder, other.boardBorder, t)!,
      cellBackground: Color.lerp(cellBackground, other.cellBackground, t)!,
      cellBorder: Color.lerp(cellBorder, other.cellBorder, t)!,
      cellHighlighted: Color.lerp(cellHighlighted, other.cellHighlighted, t)!,
      cellSelected: Color.lerp(cellSelected, other.cellSelected, t)!,
      cellSelectedText: Color.lerp(
        cellSelectedText,
        other.cellSelectedText,
        t,
      )!,
      cellSelectedBorder: Color.lerp(
        cellSelectedBorder,
        other.cellSelectedBorder,
        t,
      )!,
      cellCorrectBg: Color.lerp(cellCorrectBg, other.cellCorrectBg, t)!,
      cellCorrectFg: Color.lerp(cellCorrectFg, other.cellCorrectFg, t)!,
      cellIncorrectBg: Color.lerp(cellIncorrectBg, other.cellIncorrectBg, t)!,
      cellIncorrectFg: Color.lerp(cellIncorrectFg, other.cellIncorrectFg, t)!,
      cellEmptyBg: Color.lerp(cellEmptyBg, other.cellEmptyBg, t)!,
      cellEmptyFg: Color.lerp(cellEmptyFg, other.cellEmptyFg, t)!,
      goldAccent: Color.lerp(goldAccent, other.goldAccent, t)!,
      aetheryteAccent: Color.lerp(aetheryteAccent, other.aetheryteAccent, t)!,
      difficultyEasy: Color.lerp(difficultyEasy, other.difficultyEasy, t)!,
      difficultyMedium: Color.lerp(
        difficultyMedium,
        other.difficultyMedium,
        t,
      )!,
      difficultyHard: Color.lerp(difficultyHard, other.difficultyHard, t)!,
      solvedBannerBg: Color.lerp(solvedBannerBg, other.solvedBannerBg, t)!,
      solvedBannerFg: Color.lerp(solvedBannerFg, other.solvedBannerFg, t)!,
    );
  }
}

/// Builds the FFXIV light theme.
///
/// On Web (CanvasKit), [useBundledFont] defaults to `true` so the bundled
/// subsetted [bundledCjkFontFamily] is used as the primary font family,
/// avoiding remote Google Fonts fetches for both Latin and Simplified Chinese.
ThemeData buildFfxivLightTheme({bool useBundledFont = kIsWeb}) {
  final baseScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1E5B94),
    brightness: Brightness.light,
  );
  final scheme = baseScheme.copyWith(
    primary: const Color(0xFF1E5B94),
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFD5E7F8),
    onPrimaryContainer: const Color(0xFF0E2B47),
    secondary: const Color(0xFFA3792C),
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFF3E6CB),
    onSecondaryContainer: const Color(0xFF3E2C0B),
    surface: const Color(0xFFF6F2E9),
    surfaceContainerLowest: const Color(0xFFFFFDF8),
    surfaceContainerLow: const Color(0xFFF2ECE0),
    surfaceContainer: const Color(0xFFEBE4D6),
    surfaceContainerHigh: const Color(0xFFE3DAC9),
    onSurface: const Color(0xFF1C2230),
    onSurfaceVariant: const Color(0xFF585E6B),
    outline: const Color(0xFFC2B7A3),
    outlineVariant: const Color(0xFFDDD5C6),
  );

  return _buildThemeFromScheme(
    scheme: scheme,
    colors: FfxivCrosswordColors.light,
    useBundledFont: useBundledFont,
  );
}

/// Builds the FFXIV dark theme (inspired by the in-game HUD).
///
/// On Web (CanvasKit), [useBundledFont] defaults to `true` so the bundled
/// subsetted [bundledCjkFontFamily] is used as the primary font family,
/// avoiding remote Google Fonts fetches for both Latin and Simplified Chinese.
ThemeData buildFfxivDarkTheme({bool useBundledFont = kIsWeb}) {
  final baseScheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF4B9CE2),
    brightness: Brightness.dark,
  );
  final scheme = baseScheme.copyWith(
    primary: const Color(0xFF6BB6FF),
    onPrimary: const Color(0xFF0C1E33),
    primaryContainer: const Color(0xFF213C59),
    onPrimaryContainer: const Color(0xFFE1F0FF),
    secondary: const Color(0xFFD9B36C),
    onSecondary: const Color(0xFF261B07),
    secondaryContainer: const Color(0xFF3A301F),
    onSecondaryContainer: const Color(0xFFF5E3BC),
    surface: const Color(0xFF141923),
    surfaceContainerLowest: const Color(0xFF10151E),
    surfaceContainerLow: const Color(0xFF1B2230),
    surfaceContainer: const Color(0xFF212939),
    surfaceContainerHigh: const Color(0xFF283246),
    onSurface: const Color(0xFFEEEAE0),
    onSurfaceVariant: const Color(0xFFA7B0C0),
    outline: const Color(0xFF556075),
    outlineVariant: const Color(0xFF323C4F),
  );

  return _buildThemeFromScheme(
    scheme: scheme,
    colors: FfxivCrosswordColors.dark,
    useBundledFont: useBundledFont,
  );
}

ThemeData _buildThemeFromScheme({
  required ColorScheme scheme,
  required FfxivCrosswordColors colors,
  required bool useBundledFont,
}) {
  final fallback = useBundledFont
      ? <String>[
          bundledCjkFontFamily,
          ...cjkFontFallback.where((f) => f != bundledCjkFontFamily),
        ]
      : cjkFontFallback;

  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: useBundledFont ? bundledCjkFontFamily : null,
    fontFamilyFallback: fallback,
    scaffoldBackgroundColor: scheme.surface,
    extensions: <ThemeExtension<dynamic>>[colors],
  );

  final textTheme = base.textTheme.apply(fontFamilyFallback: fallback);

  return base.copyWith(
    textTheme: textTheme,
    primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: fallback),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surfaceContainerLow,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: scheme.surfaceContainerLowest,
      side: BorderSide(color: colors.goldAccent.withValues(alpha: 0.6)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.goldAccent.withValues(alpha: 0.55)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
}
