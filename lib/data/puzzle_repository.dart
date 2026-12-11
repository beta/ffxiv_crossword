/// Bundled FFXIV puzzle and lexicon asset repository.
///
/// Loads `assets/lexicon.json` and `assets/daily_puzzles.json` via Flutter's
/// [AssetBundle], caches decoded domain objects in memory, and serves both
/// pre-authored Daily Roulette puzzles and runtime-generated random puzzles.
library;

import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/daily_progress.dart';
import '../domain/json_codec.dart';
import '../domain/models.dart';
import '../domain/puzzle_generator.dart';

/// Asset path for the bundled Simplified Chinese FFXIV lexicon.
const String lexiconAssetPath = 'assets/lexicon.json';

/// Asset path for the bundled pre-authored Daily Roulette puzzles.
const String dailyPuzzlesAssetPath = 'assets/daily_puzzles.json';

/// Callback signature for obtaining a puzzle for the requested [GameMode].
typedef PuzzleLoader = FutureOr<CrosswordPuzzle> Function(
  GameMode mode, {
  int? seed,
});

/// Loads and caches bundled FFXIV lexicon and daily puzzle JSON assets.
class PuzzleRepository {
  PuzzleRepository({
    AssetBundle? bundle,
    PuzzleGenerator? generator,
    DateTime Function()? clock,
  }) : _bundle = bundle ?? rootBundle,
       _generator = generator ?? const PuzzleGenerator(),
       _clock = clock ?? DateTime.now;

  final AssetBundle _bundle;
  final PuzzleGenerator _generator;
  final DateTime Function() _clock;

  Lexicon? _lexicon;
  DailyPuzzleBundle? _dailyBundle;
  Future<void>? _loadFuture;

  /// Whether both bundled assets have been decoded and cached.
  bool get isLoaded => _lexicon != null && _dailyBundle != null;

  /// Current local timestamp from this repository's clock.
  DateTime now() => _clock();

  /// Ensures both `assets/lexicon.json` and `assets/daily_puzzles.json` are
  /// loaded and decoded. Concurrent callers share a single in-flight load.
  Future<void> ensureLoaded() {
    if (isLoaded) return Future<void>.value();
    return _loadFuture ??= _loadAssets().catchError((
      Object error,
      StackTrace st,
    ) {
      _loadFuture = null;
      Error.throwWithStackTrace(error, st);
    });
  }

  Future<void> _loadAssets() async {
    final results = await Future.wait<String>(<Future<String>>[
      _bundle.loadString(lexiconAssetPath),
      _bundle.loadString(dailyPuzzlesAssetPath),
    ]);
    final lexicon = decodeLexiconJson(results[0]);
    final dailyBundle = decodeDailyPuzzlesJson(results[1], lexicon: lexicon);
    _lexicon = lexicon;
    _dailyBundle = dailyBundle;
  }

  /// Returns the cached [Lexicon], loading bundled assets if needed.
  Future<Lexicon> loadLexicon() async {
    await ensureLoaded();
    return _lexicon!;
  }

  /// Returns the cached [DailyPuzzleBundle], loading bundled assets if needed.
  Future<DailyPuzzleBundle> loadDailyBundle() async {
    await ensureLoaded();
    return _dailyBundle!;
  }

  /// Loads a puzzle synchronously once [isLoaded] is true.
  ///
  /// Throws [StateError] if bundled assets have not been loaded yet.
  CrosswordPuzzle loadPuzzleSync(GameMode mode, {int? seed}) {
    if (!isLoaded) {
      throw StateError('PuzzleRepository assets are not loaded yet.');
    }
    if (mode.isDaily) {
      return _resolveDailyPuzzle();
    }
    return _generator.generate(lexicon: _lexicon!, mode: mode, seed: seed);
  }

  /// Loads a puzzle for [mode].
  ///
  /// For [GameMode.dailyRoulette], returns today's pre-authored puzzle keyed to
  /// the local ISO calendar date, falling back to the most recent bundled daily
  /// puzzle on or before today (or the earliest bundled puzzle if all bundled
  /// dates are in the future).
  ///
  /// For random modes, generates a valid 20-entry puzzle at runtime from the
  /// bundled lexicon.
  Future<CrosswordPuzzle> loadPuzzle(GameMode mode, {int? seed}) async {
    await ensureLoaded();
    return loadPuzzleSync(mode, seed: seed);
  }

  CrosswordPuzzle _resolveDailyPuzzle() {
    final bundle = _dailyBundle!;
    if (bundle.puzzles.isEmpty) {
      throw StateError(
        'No pre-authored daily puzzles found in $dailyPuzzlesAssetPath.',
      );
    }

    final todayIso = formatIsoDate(_clock());
    final todayPuzzle = bundle.findByDate(todayIso);
    if (todayPuzzle != null) {
      return todayPuzzle;
    }

    // Fall back to the latest bundled puzzle on or before today, preserving
    // its authentic pre-authored date rather than fabricating a daily puzzle.
    final sorted = bundle.puzzles.toList()
      ..sort((a, b) => (a.date ?? '').compareTo(b.date ?? ''));

    CrosswordPuzzle? latestPast;
    for (final puzzle in sorted) {
      final date = puzzle.date ?? '';
      if (date.compareTo(todayIso) <= 0) {
        latestPast = puzzle;
      }
    }
    return latestPast ?? sorted.first;
  }

  /// Formats [date] as an ISO calendar date string (`YYYY-MM-DD`).
  static String formatIsoDate(DateTime date) =>
      DailyProgress.formatIsoDate(date);
}
