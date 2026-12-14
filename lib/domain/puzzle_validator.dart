/// Domain validation for crossword puzzles, lexicons, and daily puzzle bundles.
library;

import 'dart:collection';

import 'models.dart';

/// Machine-readable category for a domain validation failure.
enum ValidationCode {
  unsupportedVersion,
  invalidDate,
  duplicateDate,
  invalidMode,
  invalidEntryCount,
  invalidDirectionCount,
  duplicateAnswer,
  invalidDifficultyMix,
  invalidEntryId,
  duplicateEntryId,
  invalidAnswer,
  emptyClue,
  invalidTags,
  invalidDimensions,
  outOfBounds,
  nonTightBoundingBox,
  sameDirectionOverlap,
  intersectionMismatch,
  occupiedEndcap,
  unintendedAdjacency,
  disconnectedGrid,
  invalidClueNumber,
}

/// A single validation issue found in a puzzle, lexicon, or daily bundle.
class ValidationIssue {
  const ValidationIssue({required this.code, required this.message});

  final ValidationCode code;
  final String message;

  @override
  String toString() => '[${code.name}] $message';

  @override
  bool operator ==(Object other) =>
      other is ValidationIssue &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Result of validating a domain object.
class ValidationResult {
  ValidationResult(List<ValidationIssue> issues)
    : issues = List<ValidationIssue>.unmodifiable(issues);

  final List<ValidationIssue> issues;

  bool get isValid => issues.isEmpty;

  bool hasCode(ValidationCode code) =>
      issues.any((issue) => issue.code == code);
}

/// Verifies all schema and grid invariants defined in
/// `.agent/context/puzzle-schema.md` and `.agent/context/lexicon-spec.md`.
class PuzzleValidator {
  const PuzzleValidator();

  static const int supportedSchemaVersion = 1;

  static final RegExp _isoDatePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  // Printable non-whitespace ASCII identifiers (0x21..0x7E).
  static final RegExp _asciiIdPattern = RegExp(r'^[\x21-\x7E]+$');

  /// Returns true if [value] is a valid ISO calendar date (`YYYY-MM-DD`).
  static bool isValidIsoDate(String value) {
    final match = _isoDatePattern.firstMatch(value);
    if (match == null) return false;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return false;
    final parsed = DateTime.utc(year, month, day);
    return parsed.year == year && parsed.month == month && parsed.day == day;
  }

  /// Validates a [CrosswordPuzzle] against all composition, bounding-box,
  /// connectivity, intersection, adjacency, and clue-numbering invariants.
  ValidationResult validatePuzzle(CrosswordPuzzle puzzle) {
    final issues = <ValidationIssue>[];

    _validateDailyDate(puzzle, issues);
    _validateComposition(puzzle, issues);
    _validateEntryTexts(puzzle, issues);
    _validateBounds(puzzle, issues);
    _validateOverlapsAndIntersections(puzzle, issues);
    _validateAdjacency(puzzle, issues);
    _validateConnectivity(puzzle, issues);
    _validateClueNumbers(puzzle, issues);

    return ValidationResult(issues);
  }

  /// Validates a [Lexicon] document and all of its entries.
  ValidationResult validateLexicon(Lexicon lexicon) {
    final issues = <ValidationIssue>[];

    if (lexicon.version != supportedSchemaVersion) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.unsupportedVersion,
          message:
              'Expected lexicon schema version $supportedSchemaVersion, '
              'got ${lexicon.version}.',
        ),
      );
    }

    final seenIds = <String>{};
    final seenAnswers = <String>{};
    for (final entry in lexicon.entries) {
      if (entry.id.isEmpty || !_asciiIdPattern.hasMatch(entry.id)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidEntryId,
            message:
                'Lexicon entry ID "${entry.id}" must be non-empty printable '
                'ASCII without whitespace.',
          ),
        );
      } else if (!seenIds.add(entry.id)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.duplicateEntryId,
            message: 'Duplicate lexicon entry ID: "${entry.id}".',
          ),
        );
      }

      if (!isNormalizedAnswer(entry.answer)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidAnswer,
            message:
                'Lexicon entry "${entry.id}" has invalid answer '
                '"${entry.answer}" (must be ${GameMode.minAnswerLength}-'
                '${GameMode.maxAnswerLength} normalized characters).',
          ),
        );
      } else if (!seenAnswers.add(entry.answer)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.duplicateAnswer,
            message:
                'Duplicate lexicon answer "${entry.answer}" on entry '
                '"${entry.id}".',
          ),
        );
      }

      if (entry.clue.trim().isEmpty) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.emptyClue,
            message: 'Lexicon entry "${entry.id}" has an empty clue.',
          ),
        );
      }

      if (entry.tags.length > LexiconEntry.maxTags) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidTags,
            message:
                'Lexicon entry "${entry.id}" has ${entry.tags.length} tags '
                '(maximum is ${LexiconEntry.maxTags}).',
          ),
        );
      }
      final seenTags = <String>{};
      for (final tag in entry.tags) {
        if (tag.isEmpty || tag != tag.trim()) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.invalidTags,
              message:
                  'Lexicon entry "${entry.id}" has an empty or untrimmed '
                  'tag "$tag".',
            ),
          );
        } else if (!seenTags.add(tag)) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.invalidTags,
              message: 'Lexicon entry "${entry.id}" has duplicate tag "$tag".',
            ),
          );
        }
      }
    }

    return ValidationResult(issues);
  }

  /// Validates a [DailyPuzzleBundle], checking schema version, unique ISO
  /// dates, and every embedded daily puzzle.
  ValidationResult validateDailyBundle(DailyPuzzleBundle bundle) {
    final issues = <ValidationIssue>[];

    if (bundle.version != supportedSchemaVersion) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.unsupportedVersion,
          message:
              'Expected daily bundle schema version $supportedSchemaVersion, '
              'got ${bundle.version}.',
        ),
      );
    }

    final seenDates = <String>{};
    for (var i = 0; i < bundle.puzzles.length; i++) {
      final puzzle = bundle.puzzles[i];
      if (puzzle.mode != GameMode.dailyRoulette) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidMode,
            message:
                'Daily bundle puzzle[$i] must use GameMode.dailyRoulette, '
                'got ${puzzle.mode.name}.',
          ),
        );
      }

      final date = puzzle.date;
      if (date != null && !seenDates.add(date)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.duplicateDate,
            message: 'Duplicate daily puzzle date: "$date".',
          ),
        );
      }

      final puzzleResult = validatePuzzle(puzzle);
      for (final issue in puzzleResult.issues) {
        issues.add(
          ValidationIssue(
            code: issue.code,
            message: 'Puzzle[$i] (${date ?? "no-date"}): ${issue.message}',
          ),
        );
      }
    }

    return ValidationResult(issues);
  }

  void _validateDailyDate(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    if (!puzzle.mode.isDaily) {
      return;
    }
    final date = puzzle.date;
    if (date == null || !isValidIsoDate(date)) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.invalidDate,
          message:
              'Daily puzzle must specify a valid ISO date (YYYY-MM-DD), '
              'got "$date".',
        ),
      );
    }
  }

  void _validateComposition(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    if (puzzle.entries.length != GameMode.requiredEntryCount) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.invalidEntryCount,
          message:
              'Expected ${GameMode.requiredEntryCount} entries, '
              'got ${puzzle.entries.length}.',
        ),
      );
    }

    var acrossCount = 0;
    var downCount = 0;
    final difficultyCounts = <Difficulty, int>{
      Difficulty.easy: 0,
      Difficulty.medium: 0,
      Difficulty.hard: 0,
    };
    final seenAnswers = <String>{};

    for (final entry in puzzle.entries) {
      if (entry.direction == Direction.across) {
        acrossCount++;
      } else {
        downCount++;
      }
      difficultyCounts[entry.difficulty] =
          difficultyCounts[entry.difficulty]! + 1;

      if (!seenAnswers.add(entry.answer)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.duplicateAnswer,
            message: 'Duplicate answer in puzzle: "${entry.answer}".',
          ),
        );
      }
    }

    if (acrossCount != GameMode.requiredEntriesPerDirection ||
        downCount != GameMode.requiredEntriesPerDirection) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.invalidDirectionCount,
          message:
              'Expected ${GameMode.requiredEntriesPerDirection} across and '
              '${GameMode.requiredEntriesPerDirection} down entries, '
              'got $acrossCount across and $downCount down.',
        ),
      );
    }

    for (final difficulty in Difficulty.values) {
      final expected = puzzle.mode.countFor(difficulty);
      final actual = difficultyCounts[difficulty]!;
      if (actual != expected) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidDifficultyMix,
            message:
                'Mode ${puzzle.mode.name} expects $expected ${difficulty.key} '
                'entries, got $actual.',
          ),
        );
      }
    }
  }

  void _validateEntryTexts(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    for (final entry in puzzle.entries) {
      if (!isNormalizedAnswer(entry.answer)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidAnswer,
            message:
                'Entry ${entry.number}${entry.direction.key} has invalid '
                'answer "${entry.answer}" (must be ${GameMode.minAnswerLength}-'
                '${GameMode.maxAnswerLength} normalized characters).',
          ),
        );
      }
      if (entry.clue.trim().isEmpty) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.emptyClue,
            message:
                'Entry ${entry.number}${entry.direction.key} has an empty '
                'clue.',
          ),
        );
      }
    }
  }

  void _validateBounds(CrosswordPuzzle puzzle, List<ValidationIssue> issues) {
    final validDimensions =
        puzzle.width >= 1 &&
        puzzle.width <= GameMode.maxGridDimension &&
        puzzle.height >= 1 &&
        puzzle.height <= GameMode.maxGridDimension;

    if (!validDimensions) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.invalidDimensions,
          message:
              'Grid dimensions ${puzzle.width}x${puzzle.height} must be within '
              '1..${GameMode.maxGridDimension} in both axes.',
        ),
      );
    }

    if (puzzle.entries.isEmpty) {
      return;
    }

    int? minRow;
    int? maxRow;
    int? minCol;
    int? maxCol;
    var anyOutOfBounds = false;

    for (final entry in puzzle.entries) {
      if (entry.length == 0) continue;
      for (final point in entry.cells) {
        minRow = minRow == null || point.row < minRow ? point.row : minRow;
        maxRow = maxRow == null || point.row > maxRow ? point.row : maxRow;
        minCol = minCol == null || point.col < minCol ? point.col : minCol;
        maxCol = maxCol == null || point.col > maxCol ? point.col : maxCol;

        if (point.row < 0 ||
            point.row >= puzzle.height ||
            point.col < 0 ||
            point.col >= puzzle.width) {
          anyOutOfBounds = true;
          issues.add(
            ValidationIssue(
              code: ValidationCode.outOfBounds,
              message:
                  'Entry ${entry.number}${entry.direction.key} places cell '
                  '$point outside ${puzzle.width}x${puzzle.height} bounds.',
            ),
          );
          break;
        }
      }
    }

    if (!anyOutOfBounds &&
        minRow != null &&
        maxRow != null &&
        minCol != null &&
        maxCol != null) {
      if (minRow != 0 ||
          minCol != 0 ||
          maxRow != puzzle.height - 1 ||
          maxCol != puzzle.width - 1) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.nonTightBoundingBox,
            message:
                'Grid ${puzzle.width}x${puzzle.height} is not tightly bounded; '
                'occupied bounds are rows $minRow..$maxRow and cols '
                '$minCol..$maxCol.',
          ),
        );
      }
    }
  }

  void _validateOverlapsAndIntersections(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    final acrossCells = <GridPoint, ({PlacedEntry entry, String char})>{};
    final downCells = <GridPoint, ({PlacedEntry entry, String char})>{};

    for (final entry in puzzle.entries) {
      final sameDirMap = entry.direction == Direction.across
          ? acrossCells
          : downCells;
      final otherDirMap = entry.direction == Direction.across
          ? downCells
          : acrossCells;

      for (var i = 0; i < entry.length; i++) {
        final point = entry.cellAt(i);
        final char = entry.characters[i];

        final existingSame = sameDirMap[point];
        if (existingSame != null) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.sameDirectionOverlap,
              message:
                  'Same-direction overlap at $point between '
                  '${existingSame.entry.number}${existingSame.entry.direction.key} '
                  'and ${entry.number}${entry.direction.key}.',
            ),
          );
        } else {
          sameDirMap[point] = (entry: entry, char: char);
        }

        final existingOther = otherDirMap[point];
        if (existingOther != null && existingOther.char != char) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.intersectionMismatch,
              message:
                  'Character mismatch at $point: '
                  '${existingOther.entry.number}${existingOther.entry.direction.key} '
                  'has "${existingOther.char}" while '
                  '${entry.number}${entry.direction.key} has "$char".',
            ),
          );
        }
      }
    }
  }

  void _validateAdjacency(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    final occupied = <GridPoint>{};
    final acrossRuns = <(int row, int startCol, int length)>{};
    final downRuns = <(int startRow, int col, int length)>{};

    for (final entry in puzzle.entries) {
      if (entry.length == 0) continue;
      for (final point in entry.cells) {
        occupied.add(point);
      }
      if (entry.direction == Direction.across) {
        acrossRuns.add((entry.row, entry.col, entry.length));
      } else {
        downRuns.add((entry.row, entry.col, entry.length));
      }
    }

    // Rule 5a: cells immediately before start and after end must be empty.
    for (final entry in puzzle.entries) {
      if (entry.length == 0) continue;
      final beforeStart = entry.start.step(entry.direction, -1);
      if (occupied.contains(beforeStart)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.occupiedEndcap,
            message:
                'Cell $beforeStart immediately before '
                '${entry.number}${entry.direction.key} is occupied.',
          ),
        );
      }
      final afterEnd = entry.end.step(entry.direction, 1);
      if (occupied.contains(afterEnd)) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.occupiedEndcap,
            message:
                'Cell $afterEnd immediately after '
                '${entry.number}${entry.direction.key} is occupied.',
          ),
        );
      }
    }

    // Rule 5b: every maximal contiguous horizontal or vertical run of length
    // >= 2 must correspond to an exact entry in that direction. Otherwise,
    // parallel entries are touching orthogonally without a backing entry.
    final cellsByRow = <int, List<int>>{};
    final cellsByCol = <int, List<int>>{};
    for (final point in occupied) {
      cellsByRow.putIfAbsent(point.row, () => <int>[]).add(point.col);
      cellsByCol.putIfAbsent(point.col, () => <int>[]).add(point.row);
    }

    for (final mapEntry in cellsByRow.entries) {
      final row = mapEntry.key;
      final cols = mapEntry.value..sort();
      var runStart = cols.first;
      var prev = cols.first;
      for (var i = 1; i <= cols.length; i++) {
        final isContiguous = i < cols.length && cols[i] == prev + 1;
        if (isContiguous) {
          prev = cols[i];
          continue;
        }
        final runLength = prev - runStart + 1;
        if (runLength >= 2 &&
            !acrossRuns.contains((row, runStart, runLength))) {
          // Skip runs that already contain an across entry (reported above as
          // an endcap violation) to avoid redundant noise.
          final containsAcrossEntry = acrossRuns.any(
            (run) =>
                run.$1 == row &&
                run.$2 >= runStart &&
                run.$2 + run.$3 - 1 <= prev,
          );
          if (!containsAcrossEntry) {
            issues.add(
              ValidationIssue(
                code: ValidationCode.unintendedAdjacency,
                message:
                    'Unbacked horizontal run from ($row, $runStart) to '
                    '($row, $prev) has no matching across entry.',
              ),
            );
          }
        }
        if (i < cols.length) {
          runStart = cols[i];
          prev = cols[i];
        }
      }
    }

    for (final mapEntry in cellsByCol.entries) {
      final col = mapEntry.key;
      final rows = mapEntry.value..sort();
      var runStart = rows.first;
      var prev = rows.first;
      for (var i = 1; i <= rows.length; i++) {
        final isContiguous = i < rows.length && rows[i] == prev + 1;
        if (isContiguous) {
          prev = rows[i];
          continue;
        }
        final runLength = prev - runStart + 1;
        if (runLength >= 2 && !downRuns.contains((runStart, col, runLength))) {
          final containsDownEntry = downRuns.any(
            (run) =>
                run.$2 == col &&
                run.$1 >= runStart &&
                run.$1 + run.$3 - 1 <= prev,
          );
          if (!containsDownEntry) {
            issues.add(
              ValidationIssue(
                code: ValidationCode.unintendedAdjacency,
                message:
                    'Unbacked vertical run from ($runStart, $col) to '
                    '($prev, $col) has no matching down entry.',
              ),
            );
          }
        }
        if (i < rows.length) {
          runStart = rows[i];
          prev = rows[i];
        }
      }
    }
  }

  void _validateConnectivity(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    final count = puzzle.entries.length;
    if (count <= 1) return;

    final cellToEntries = <GridPoint, List<int>>{};
    for (var i = 0; i < count; i++) {
      for (final point in puzzle.entries[i].cells) {
        cellToEntries.putIfAbsent(point, () => <int>[]).add(i);
      }
    }

    final visited = <int>{};
    final componentSizes = <int>[];

    for (var i = 0; i < count; i++) {
      if (!visited.add(i)) continue;
      var componentSize = 0;
      final queue = Queue<int>()..add(i);

      while (queue.isNotEmpty) {
        final current = queue.removeFirst();
        componentSize++;
        for (final point in puzzle.entries[current].cells) {
          final neighbors = cellToEntries[point];
          if (neighbors == null) continue;
          for (final neighbor in neighbors) {
            if (visited.add(neighbor)) {
              queue.add(neighbor);
            }
          }
        }
      }
      componentSizes.add(componentSize);
    }

    if (componentSizes.length > GameMode.maxConnectedComponents) {
      issues.add(
        ValidationIssue(
          code: ValidationCode.disconnectedGrid,
          message:
              'Puzzle entries form ${componentSizes.length} connected '
              'components (maximum allowed is '
              '${GameMode.maxConnectedComponents}).',
        ),
      );
    }

    if (count >= GameMode.minEntriesPerComponent) {
      for (var i = 0; i < componentSizes.length; i++) {
        if (componentSizes[i] < GameMode.minEntriesPerComponent) {
          issues.add(
            ValidationIssue(
              code: ValidationCode.disconnectedGrid,
              message:
                  'Connected component $i has ${componentSizes[i]} '
                  '${componentSizes[i] == 1 ? 'entry' : 'entries'} '
                  '(minimum allowed is ${GameMode.minEntriesPerComponent}).',
            ),
          );
        }
      }
    }
  }

  void _validateClueNumbers(
    CrosswordPuzzle puzzle,
    List<ValidationIssue> issues,
  ) {
    final expectedNumbers = assignClueNumbers(
      puzzle.entries.map((entry) => entry.start),
    );
    for (final entry in puzzle.entries) {
      final expected = expectedNumbers[entry.start]!;
      if (entry.number != expected) {
        issues.add(
          ValidationIssue(
            code: ValidationCode.invalidClueNumber,
            message:
                'Entry at ${entry.start} (${entry.direction.key}) has clue '
                'number ${entry.number}, expected $expected.',
          ),
        );
      }
    }
  }
}
