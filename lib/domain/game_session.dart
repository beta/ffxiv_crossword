/// Pure-Dart game session state and submit-only answer evaluation.
///
/// Enforces D-012: no per-cell/per-word live checking and no hint or reveal
/// mechanics. Correctness is computed exclusively when [GameSession.submit] is
/// invoked.
library;

import 'models.dart';

/// Evaluation outcome of a single playable cell upon submission.
enum CellEvaluation { correct, incorrect, empty }

/// Evaluation outcome of a single placed entry upon submission.
class EntryEvaluation {
  const EntryEvaluation({
    required this.entry,
    required this.isCorrect,
    required this.isComplete,
  });

  final PlacedEntry entry;

  /// True iff every cell in [entry] matches the expected solution character.
  final bool isCorrect;

  /// True iff every cell in [entry] has a non-empty player input.
  final bool isComplete;
}

/// Immutable result snapshot produced by [GameSession.submit].
class SubmissionResult {
  SubmissionResult({
    required this.isSolved,
    required this.correctCellCount,
    required this.totalCellCount,
    required this.correctEntryCount,
    required this.totalEntryCount,
    required Map<GridPoint, CellEvaluation> cellResults,
    required List<EntryEvaluation> entryResults,
  }) : cellResults = Map<GridPoint, CellEvaluation>.unmodifiable(cellResults),
       entryResults = List<EntryEvaluation>.unmodifiable(entryResults);

  final bool isSolved;
  final int correctCellCount;
  final int totalCellCount;
  final int correctEntryCount;
  final int totalEntryCount;
  final Map<GridPoint, CellEvaluation> cellResults;
  final List<EntryEvaluation> entryResults;
}

/// Manages player cell inputs and explicit submit-only verification for a
/// single [CrosswordPuzzle].
class GameSession {
  GameSession(this.puzzle);

  final CrosswordPuzzle puzzle;

  final Map<GridPoint, String> _inputs = <GridPoint, String>{};
  SubmissionResult? _lastSubmission;

  /// Unmodifiable view of currently filled cell inputs.
  Map<GridPoint, String> get inputs =>
      Map<GridPoint, String>.unmodifiable(_inputs);

  /// Result of the most recent submission, or `null` if not yet submitted or
  /// modified since the last submission.
  SubmissionResult? get lastSubmission => _lastSubmission;

  /// Whether a current (unmodified) submission result is available.
  bool get isSubmitted => _lastSubmission != null;

  /// Whether the latest submission solved the entire puzzle.
  bool get isSolved => _lastSubmission?.isSolved ?? false;

  /// Number of playable cells that currently contain an input character.
  int get filledCellCount => _inputs.length;

  /// Total number of playable cells in [puzzle].
  int get totalPlayableCellCount => puzzle.playableCellCount;

  /// True when every playable cell has a non-empty character input.
  bool get isComplete =>
      totalPlayableCellCount > 0 && filledCellCount == totalPlayableCellCount;

  /// Returns the player's current character at [point], or `null` if empty.
  ///
  /// Throws [ArgumentError] if [point] is not a playable cell in [puzzle].
  String? inputAt(GridPoint point) {
    _requirePlayable(point);
    return _inputs[point];
  }

  /// Returns the player's current inputs along [entry], with `null` for empty
  /// cells.
  List<String?> entryInputs(PlacedEntry entry) => List<String?>.generate(
    entry.length,
    (i) => _inputs[entry.cellAt(i)],
    growable: false,
  );

  /// Sets the single Unicode character at [point], or clears it if [value] is
  /// empty (`""`).
  ///
  /// Throws [ArgumentError] if [point] is not playable, or if [value] is
  /// whitespace or longer than one Unicode scalar value.
  void setInput(GridPoint point, String value) {
    _requirePlayable(point);

    if (value.isEmpty) {
      clearCell(point);
      return;
    }

    if (value.runes.length != 1) {
      throw ArgumentError.value(
        value,
        'value',
        'Cell input must be a single Unicode character or empty string.',
      );
    }
    if (value.trim().isEmpty) {
      throw ArgumentError.value(
        value,
        'value',
        'Cell input cannot be whitespace.',
      );
    }

    if (_inputs[point] != value) {
      _inputs[point] = value;
      _lastSubmission = null;
    }
  }

  /// Clears any player input at [point].
  ///
  /// Throws [ArgumentError] if [point] is not a playable cell in [puzzle].
  void clearCell(GridPoint point) {
    _requirePlayable(point);
    if (_inputs.remove(point) != null) {
      _lastSubmission = null;
    }
  }

  /// Clears all player inputs and resets submission state.
  void clearAll() {
    if (_inputs.isNotEmpty || _lastSubmission != null) {
      _inputs.clear();
      _lastSubmission = null;
    }
  }

  /// Populates every playable cell with [puzzle]'s solution and records a
  /// solved [SubmissionResult], used when restoring a previously completed
  /// Daily Roulette puzzle.
  SubmissionResult restoreSolved() {
    _inputs
      ..clear()
      ..addAll(puzzle.solutionCells);
    return submit();
  }

  /// Evaluates all playable cells and entries against [puzzle]'s solution.
  SubmissionResult submit() {
    final cellResults = <GridPoint, CellEvaluation>{};
    var correctCells = 0;

    for (final entry in puzzle.solutionCells.entries) {
      final point = entry.key;
      final expected = entry.value;
      final actual = _inputs[point];

      if (actual == null || actual.isEmpty) {
        cellResults[point] = CellEvaluation.empty;
      } else if (_charsMatch(actual, expected)) {
        cellResults[point] = CellEvaluation.correct;
        correctCells++;
      } else {
        cellResults[point] = CellEvaluation.incorrect;
      }
    }

    final entryResults = <EntryEvaluation>[];
    var correctEntries = 0;

    for (final placed in puzzle.entries) {
      var complete = true;
      var correct = true;
      for (var i = 0; i < placed.length; i++) {
        final actual = _inputs[placed.cellAt(i)];
        if (actual == null || actual.isEmpty) {
          complete = false;
          correct = false;
        } else if (!_charsMatch(actual, placed.characters[i])) {
          correct = false;
        }
      }
      if (correct) {
        correctEntries++;
      }
      entryResults.add(
        EntryEvaluation(
          entry: placed,
          isCorrect: correct,
          isComplete: complete,
        ),
      );
    }

    final totalCells = puzzle.solutionCells.length;
    final totalEntries = puzzle.entries.length;
    final solved =
        totalCells > 0 &&
        correctCells == totalCells &&
        correctEntries == totalEntries;

    final result = SubmissionResult(
      isSolved: solved,
      correctCellCount: correctCells,
      totalCellCount: totalCells,
      correctEntryCount: correctEntries,
      totalEntryCount: totalEntries,
      cellResults: cellResults,
      entryResults: entryResults,
    );
    _lastSubmission = result;
    return result;
  }

  // Case-insensitive match handles ASCII acronyms (e.g. "mgp" vs "MGP") while
  // remaining a no-op for Hanzi characters.
  bool _charsMatch(String actual, String expected) =>
      actual.toUpperCase() == expected.toUpperCase();

  void _requirePlayable(GridPoint point) {
    if (!puzzle.isPlayablePoint(point)) {
      throw ArgumentError.value(
        point,
        'point',
        'Coordinate $point is not a playable cell in this puzzle.',
      );
    }
  }
}
