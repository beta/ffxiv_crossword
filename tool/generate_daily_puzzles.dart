/// Generates pre-authored Daily Roulette puzzles in `assets/daily_puzzles.json`
/// referencing entries in `assets/lexicon.json` by ID.
///
/// Usage:
///   dart run tool/generate_daily_puzzles.dart [--start YYYY-MM-DD] [--end YYYY-MM-DD]
library;

import 'dart:convert';
import 'dart:io';

import 'package:ffxiv_crossword/domain/daily_progress.dart';
import 'package:ffxiv_crossword/domain/json_codec.dart';
import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/domain/puzzle_generator.dart';
import 'package:ffxiv_crossword/domain/puzzle_validator.dart';

const String _defaultLexiconPath = 'assets/lexicon.json';
const String _defaultOutputPath = 'assets/daily_puzzles.json';
const String _defaultSummaryPath = 'summary.txt';
const String _defaultStartDate = '2026-12-01';
const String _defaultEndDate = '2027-06-30';

/// Minimum number of consecutive days during which a lexicon entry may appear
/// at most once (excludes entries used in the preceding 6 days).
const int _noRepeatWindowDays = 7;

void main(List<String> args) {
  var lexiconPath = _defaultLexiconPath;
  var outputPath = _defaultOutputPath;
  var summaryPath = _defaultSummaryPath;
  var startDateStr = _defaultStartDate;
  var endDateStr = _defaultEndDate;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--lexicon':
        lexiconPath = _requireArgValue(args, ++i, '--lexicon');
      case '--output':
        outputPath = _requireArgValue(args, ++i, '--output');
      case '--summary':
        summaryPath = _requireArgValue(args, ++i, '--summary');
      case '--start':
        startDateStr = _requireArgValue(args, ++i, '--start');
      case '--end':
        endDateStr = _requireArgValue(args, ++i, '--end');
      case '-h':
      case '--help':
        stdout.writeln(
          'Usage: dart run tool/generate_daily_puzzles.dart '
          '[--start YYYY-MM-DD] [--end YYYY-MM-DD] '
          '[--lexicon path] [--output path] [--summary path]',
        );
        return;
      default:
        throw ArgumentError('Unknown option: ${args[i]}');
    }
  }

  final startDate = _parseUtcDate(startDateStr);
  final endDate = _parseUtcDate(endDateStr);
  if (endDate.isBefore(startDate)) {
    throw ArgumentError(
      'End date $endDateStr must be on or after start date $startDateStr.',
    );
  }

  const validator = PuzzleValidator();
  final lexiconSource = File(lexiconPath).readAsStringSync(encoding: utf8);
  final lexicon = decodeLexiconJson(lexiconSource);
  final lexiconValidation = validator.validateLexicon(lexicon);
  if (!lexiconValidation.isValid) {
    stderr.writeln('Lexicon validation failed:');
    for (final issue in lexiconValidation.issues) {
      stderr.writeln('  - $issue');
    }
    exitCode = 1;
    return;
  }

  // Daily Roulette shares the exact 10:6:4 Easy:Medium:Hard mix with Raids.
  assert(
    GameMode.dailyRoulette.easyCount == GameMode.raids.easyCount &&
        GameMode.dailyRoulette.mediumCount == GameMode.raids.mediumCount &&
        GameMode.dailyRoulette.hardCount == GameMode.raids.hardCount,
  );

  const generator = PuzzleGenerator(maxAttempts: 80);
  final puzzles = <CrosswordPuzzle>[];
  final seenSignatures = <String>{};
  final usageCounts = <String, int>{
    for (final entry in lexicon.entries) entry.id: 0,
  };

  var current = startDate;
  var dayIndex = 0;
  while (!current.isAfter(endDate)) {
    final isoDate = DailyProgress.formatIsoDate(current);
    final excludedIds = _recentEntryIds(puzzles, _noRepeatWindowDays - 1);
    final availableLexicon = excludedIds.isEmpty
        ? lexicon
        : Lexicon(
            version: lexicon.version,
            entries: lexicon.entries
                .where((entry) => !excludedIds.contains(entry.id))
                .toList(growable: false),
          );
    final puzzle = _generateUniqueDailyPuzzle(
      generator: generator,
      validator: validator,
      lexicon: availableLexicon,
      isoDate: isoDate,
      dayIndex: dayIndex,
      seenSignatures: seenSignatures,
      usageCounts: usageCounts,
    );
    puzzles.add(puzzle);
    for (final entry in puzzle.entries) {
      final id = entry.id;
      if (id != null && usageCounts.containsKey(id)) {
        usageCounts[id] = usageCounts[id]! + 1;
      }
    }
    dayIndex++;
    current = DateTime.utc(current.year, current.month, current.day + 1);
  }

  final bundle = DailyPuzzleBundle(
    version: PuzzleValidator.supportedSchemaVersion,
    puzzles: puzzles,
  );
  final bundleValidation = validator.validateDailyBundle(bundle);
  if (!bundleValidation.isValid) {
    stderr.writeln('Generated daily bundle validation failed:');
    for (final issue in bundleValidation.issues) {
      stderr.writeln('  - $issue');
    }
    exitCode = 1;
    return;
  }

  final encoded = '${encodeDailyPuzzlesJson(bundle, pretty: true)}\n';

  // Verify round-trip decoding against the lexicon before writing to disk.
  final roundTripped = decodeDailyPuzzlesJson(encoded, lexicon: lexicon);
  final roundTripValidation = validator.validateDailyBundle(roundTripped);
  if (!roundTripValidation.isValid) {
    stderr.writeln('Round-trip validation failed:');
    for (final issue in roundTripValidation.issues) {
      stderr.writeln('  - $issue');
    }
    exitCode = 1;
    return;
  }

  final outFile = File(outputPath);
  outFile.writeAsStringSync(encoded, encoding: utf8);
  stdout.writeln(
    'Generated ${puzzles.length} daily puzzles ($startDateStr to $endDateStr) '
    '-> $outputPath (${outFile.lengthSync()} bytes).',
  );

  final summaryText = _buildSummaryReport(
    lexicon: lexicon,
    puzzles: puzzles,
    startDateStr: startDateStr,
    endDateStr: endDateStr,
  );
  final summaryFile = File(summaryPath);
  summaryFile.writeAsStringSync(summaryText, encoding: utf8);
  stdout.writeln(
    'Wrote lexicon usage summary -> $summaryPath '
    '(${summaryFile.lengthSync()} bytes).',
  );
}

/// Returns entry IDs used in the last [lookbackDays] generated puzzles.
Set<String> _recentEntryIds(List<CrosswordPuzzle> puzzles, int lookbackDays) {
  if (lookbackDays <= 0 || puzzles.isEmpty) {
    return const <String>{};
  }
  final start = puzzles.length > lookbackDays
      ? puzzles.length - lookbackDays
      : 0;
  final ids = <String>{};
  for (var i = start; i < puzzles.length; i++) {
    for (final entry in puzzles[i].entries) {
      final id = entry.id;
      if (id != null) {
        ids.add(id);
      }
    }
  }
  return ids;
}

/// Formats lexicon entry usage counts across [puzzles] sorted from highest to
/// lowest frequency (including entries with zero occurrences), followed by a
/// per-day breakdown of each daily puzzle's entries and their tags.
String _buildSummaryReport({
  required Lexicon lexicon,
  required List<CrosswordPuzzle> puzzles,
  required String startDateStr,
  required String endDateStr,
}) {
  final countsById = <String, int>{
    for (final entry in lexicon.entries) entry.id: 0,
  };
  for (final puzzle in puzzles) {
    for (final entry in puzzle.entries) {
      final id = entry.id;
      if (id != null && countsById.containsKey(id)) {
        countsById[id] = countsById[id]! + 1;
      }
    }
  }

  final sortedEntries = List<LexiconEntry>.from(lexicon.entries)
    ..sort((a, b) {
      final countCmp = countsById[b.id]!.compareTo(countsById[a.id]!);
      if (countCmp != 0) return countCmp;
      return a.id.compareTo(b.id);
    });

  final buffer = StringBuffer()
    ..writeln(
      'Date range: $startDateStr to $endDateStr (${puzzles.length} puzzles)',
    )
    ..writeln('Lexicon entries: ${lexicon.entries.length}')
    ..writeln();
  for (final entry in sortedEntries) {
    buffer.writeln('${entry.answer}\t${countsById[entry.id]}');
  }

  for (final puzzle in puzzles) {
    buffer
      ..writeln()
      ..writeln(puzzle.date ?? 'unknown-date');
    for (final entry in puzzle.entries) {
      buffer.writeln('${entry.answer}\t${entry.tags.join(', ')}');
    }
  }
  return buffer.toString();
}

CrosswordPuzzle _generateUniqueDailyPuzzle({
  required PuzzleGenerator generator,
  required PuzzleValidator validator,
  required Lexicon lexicon,
  required String isoDate,
  required int dayIndex,
  required Set<String> seenSignatures,
  required Map<String, int> usageCounts,
}) {
  const maxRetries = 20;
  for (var retry = 0; retry < maxRetries; retry++) {
    final seed = 20261201 + dayIndex * 7919 + retry * 104729;
    try {
      final generated = generator.generate(
        lexicon: lexicon,
        mode: GameMode.raids,
        seed: seed,
        usageCounts: usageCounts,
      );
      final ids = generated.entries.map((e) => e.id!).toList()..sort();
      final signature = ids.join(',');
      if (seenSignatures.contains(signature)) {
        continue;
      }
      final dailyPuzzle = CrosswordPuzzle(
        width: generated.width,
        height: generated.height,
        entries: generated.entries,
        mode: GameMode.dailyRoulette,
        date: isoDate,
      );
      if (validator.validatePuzzle(dailyPuzzle).isValid) {
        seenSignatures.add(signature);
        return dailyPuzzle;
      }
    } on PuzzleGenerationException {
      // Retry with the next deterministic seed.
    }
  }
  throw StateError(
    'Failed to generate a valid unique daily puzzle for $isoDate.',
  );
}

DateTime _parseUtcDate(String value) {
  if (!PuzzleValidator.isValidIsoDate(value)) {
    throw ArgumentError('Invalid ISO date: "$value" (expected YYYY-MM-DD).');
  }
  final parts = value.split('-');
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

String _requireArgValue(List<String> args, int index, String flag) {
  if (index >= args.length) {
    throw ArgumentError('Missing value for $flag');
  }
  return args[index];
}
