/// Interactive state controller for crossword selection, keyboard navigation,
/// Chinese IME text commits, and submit-only evaluation.
library;

import 'package:flutter/foundation.dart';

import '../domain/game_session.dart';
import '../domain/models.dart';

/// Bridges a pure-Dart [GameSession] with interactive Flutter grid and clue
/// panel state.
class CrosswordController extends ChangeNotifier {
  CrosswordController(CrosswordPuzzle puzzle, {bool restoredSolved = false})
    : _session = GameSession(puzzle),
      _selectedCell = _initialCell(puzzle),
      _activeDirection = _initialDirection(puzzle),
      _isLocked = restoredSolved {
    if (restoredSolved) {
      _session.restoreSolved();
    }
  }

  GameSession _session;
  GridPoint _selectedCell;
  Direction _activeDirection;
  String _composingText = '';
  bool _isLocked;
  int _selectionVersion = 0;

  /// Active puzzle being played.
  CrosswordPuzzle get puzzle => _session.puzzle;

  /// Underlying submit-only game session.
  GameSession get session => _session;

  /// Currently focused playable grid cell.
  GridPoint get selectedCell => _selectedCell;

  /// Active typing and navigation direction.
  Direction get activeDirection => _activeDirection;

  /// Transient IME pre-edit text displayed on the selected cell while composing.
  String get composingText => _composingText;

  /// Whether cell editing is locked (e.g. a completed Daily Roulette board).
  /// Selection and navigation remain enabled so players can inspect clues.
  bool get isLocked => _isLocked;

  /// Monotonically increasing counter incremented on explicit selection or
  /// navigation actions so UI panels can scroll the matching clue(s) into view.
  int get selectionVersion => _selectionVersion;

  /// Active placed entry covering [selectedCell], preferring [activeDirection]
  /// and falling back to its perpendicular direction if needed.
  PlacedEntry? get activeEntry =>
      puzzle.entryAt(_selectedCell, _activeDirection) ??
      puzzle.entryAt(_selectedCell, _activeDirection.opposite);

  /// All placed entries ordered for Tab cycling: Across then Down, sorted by
  /// clue number within each direction.
  List<PlacedEntry> get orderedEntries => <PlacedEntry>[
    ...puzzle.acrossEntries,
    ...puzzle.downEntries,
  ];

  /// Replaces the current puzzle and resets selection, inputs, and submission.
  ///
  /// When [restoredSolved] is true, populates the solved grid and locks editing.
  void loadPuzzle(CrosswordPuzzle newPuzzle, {bool restoredSolved = false}) {
    _session = GameSession(newPuzzle);
    _selectedCell = _initialCell(newPuzzle);
    _activeDirection = _initialDirection(newPuzzle);
    _composingText = '';
    _isLocked = restoredSolved;
    if (restoredSolved) {
      _session.restoreSolved();
    }
    _selectionVersion++;
    notifyListeners();
  }

  /// Restores the current puzzle to a locked, fully solved state.
  void restoreSolved() {
    _composingText = '';
    _isLocked = true;
    _session.restoreSolved();
    notifyListeners();
  }

  /// Locks cell editing while preserving selection and navigation.
  void lockInput() {
    if (_isLocked) return;
    _composingText = '';
    _isLocked = true;
    notifyListeners();
  }

  /// Updates the live IME composing preview without modifying [GameSession].
  void setComposingText(String text) {
    if (_isLocked) return;
    if (_composingText == text) return;
    _composingText = text;
    notifyListeners();
  }

  /// Selects a playable cell.
  ///
  /// Clicking the already-selected cell toggles [activeDirection] when a
  /// perpendicular entry also covers that cell. Clicking a different cell keeps
  /// [activeDirection] if valid there, otherwise switches to the covering
  /// direction.
  void selectCell(GridPoint point) {
    if (!puzzle.isPlayablePoint(point)) return;

    _composingText = '';

    if (point == _selectedCell) {
      final opposite = _activeDirection.opposite;
      if (puzzle.entryAt(point, opposite) != null) {
        _activeDirection = opposite;
      }
    } else {
      _selectedCell = point;
      if (puzzle.entryAt(point, _activeDirection) == null) {
        final opposite = _activeDirection.opposite;
        if (puzzle.entryAt(point, opposite) != null) {
          _activeDirection = opposite;
        }
      }
    }

    // Always bump selectionVersion and notify so tapping a cell scrolls its
    // corresponding clues back into view even if the same cell was tapped.
    _selectionVersion++;
    notifyListeners();
  }

  /// Selects [entry], sets [activeDirection] to [entry.direction], and moves
  /// the cursor to the entry's first empty cell (or its start if fully filled).
  void selectEntry(PlacedEntry entry) {
    _activeDirection = entry.direction;
    _composingText = '';

    GridPoint target = entry.start;
    for (final cell in entry.cells) {
      if (_session.inputAt(cell) == null) {
        target = cell;
        break;
      }
    }
    _selectedCell = target;
    _selectionVersion++;
    notifyListeners();
  }

  /// Toggles between Across and Down at [selectedCell] when both directions
  /// intersect at the current cell.
  void toggleDirection() {
    final opposite = _activeDirection.opposite;
    if (puzzle.entryAt(_selectedCell, opposite) != null) {
      _activeDirection = opposite;
      _composingText = '';
      _selectionVersion++;
      notifyListeners();
    }
  }

  /// Commits one or more characters (e.g., from a Chinese IME or keyboard)
  /// along [activeEntry], starting at [selectedCell].
  ///
  /// Whitespace and punctuation are stripped via [normalizeAnswer]. ASCII
  /// letters are uppercased for display consistency while Hanzi are preserved.
  void inputText(String rawText) {
    if (_isLocked) return;
    _composingText = '';
    final normalized = normalizeAnswer(rawText);
    if (normalized.isEmpty) {
      notifyListeners();
      return;
    }

    final chars = splitUnicodeChars(normalized);
    final entry = activeEntry;
    if (entry == null) {
      _session.setInput(_selectedCell, _formatCellChar(chars.first));
      notifyListeners();
      return;
    }

    _activeDirection = entry.direction;
    var index = entry.indexOfCell(_selectedCell);
    if (index < 0) index = 0;

    for (final char in chars) {
      if (index >= entry.length) break;
      final cell = entry.cellAt(index);
      _session.setInput(cell, _formatCellChar(char));
      if (index + 1 < entry.length) {
        index++;
      } else {
        // Stay on the final cell after filling the end of the active entry.
        _selectedCell = cell;
        notifyListeners();
        return;
      }
    }

    _selectedCell = entry.cellAt(index);
    notifyListeners();
  }

  /// Returns the contiguous filled prefix of [entry] starting at index 0.
  ///
  /// Stops at the first empty cell so a linear text box stays aligned with the
  /// entry's leading cells when crossing words have pre-filled later cells.
  String entryInputPrefix(PlacedEntry entry) {
    final buffer = StringBuffer();
    for (final cell in entry.cells) {
      final value = _session.inputAt(cell);
      if (value == null || value.isEmpty) break;
      buffer.write(value);
    }
    return buffer.toString();
  }

  /// Replaces the inputs of [activeEntry] with [rawText] (normalized and
  /// truncated to the entry's fixed length), clearing any remaining cells.
  void setActiveEntryText(String rawText) {
    if (_isLocked) return;
    final entry = activeEntry;
    if (entry == null) return;

    _composingText = '';
    _activeDirection = entry.direction;

    final normalized = normalizeAnswer(rawText);
    final chars = splitUnicodeChars(normalized);

    for (var i = 0; i < entry.length; i++) {
      final cell = entry.cellAt(i);
      if (i < chars.length) {
        _session.setInput(cell, _formatCellChar(chars[i]));
      } else {
        _session.clearCell(cell);
      }
    }

    if (chars.isEmpty) {
      _selectedCell = entry.start;
    } else if (chars.length >= entry.length) {
      _selectedCell = entry.end;
    } else {
      _selectedCell = entry.cellAt(chars.length);
    }

    notifyListeners();
  }

  /// Handles Backspace: clears [selectedCell] if filled; otherwise steps back
  /// one cell within [activeEntry] and clears that previous cell.
  void handleBackspace() {
    if (_isLocked) return;
    _composingText = '';
    final currentInput = _session.inputAt(_selectedCell);
    if (currentInput != null && currentInput.isNotEmpty) {
      _session.clearCell(_selectedCell);
      notifyListeners();
      return;
    }

    final entry = activeEntry;
    if (entry == null) return;

    final index = entry.indexOfCell(_selectedCell);
    if (index > 0) {
      final previousCell = entry.cellAt(index - 1);
      _selectedCell = previousCell;
      _session.clearCell(previousCell);
      notifyListeners();
    }
  }

  /// Clears [selectedCell] without moving the cursor.
  void handleDelete() {
    if (_isLocked) return;
    _composingText = '';
    if (_session.inputAt(_selectedCell) != null) {
      _session.clearCell(_selectedCell);
      notifyListeners();
    }
  }

  /// Moves selection along [axis] by [step] (`-1` or `1`), skipping blocked
  /// cells in the same row or column.
  ///
  /// When another playable cell is reached, [activeDirection] aligns with
  /// [axis] if an entry in that direction covers the destination cell. If no
  /// further playable cell exists in that direction, aligns [activeDirection]
  /// with [axis] at the current cell when possible.
  void moveByArrow(Direction axis, int step) {
    assert(step == -1 || step == 1);
    _composingText = '';

    var row = _selectedCell.row + axis.dRow * step;
    var col = _selectedCell.col + axis.dCol * step;

    while (row >= 0 && row < puzzle.height && col >= 0 && col < puzzle.width) {
      final candidate = GridPoint(row, col);
      if (puzzle.isPlayablePoint(candidate)) {
        _selectedCell = candidate;
        if (puzzle.entryAt(candidate, axis) != null) {
          _activeDirection = axis;
        } else if (puzzle.entryAt(candidate, _activeDirection) == null) {
          final fallback = _activeDirection.opposite;
          if (puzzle.entryAt(candidate, fallback) != null) {
            _activeDirection = fallback;
          }
        }
        _selectionVersion++;
        notifyListeners();
        return;
      }
      row += axis.dRow * step;
      col += axis.dCol * step;
    }

    // At the grid boundary along [axis], still align direction if valid here.
    if (_activeDirection != axis &&
        puzzle.entryAt(_selectedCell, axis) != null) {
      _activeDirection = axis;
      _selectionVersion++;
      notifyListeners();
    }
  }

  /// Cycles to the next (or previous when [reverse] is true) clue in canonical
  /// order (Across entries, then Down entries).
  void moveToNextEntry({bool reverse = false}) {
    final ordered = orderedEntries;
    if (ordered.isEmpty) return;

    final current = activeEntry;
    final currentIndex = current == null ? -1 : ordered.indexOf(current);
    final nextIndex = currentIndex == -1
        ? 0
        : (currentIndex + (reverse ? -1 : 1) + ordered.length) % ordered.length;
    selectEntry(ordered[nextIndex]);
  }

  /// Evaluates all answers via [GameSession.submit] (submit-only per D-012).
  SubmissionResult submit() {
    _composingText = '';
    final result = _session.submit();
    notifyListeners();
    return result;
  }

  /// Clears every cell input and resets submission feedback.
  void clearAll() {
    if (_isLocked) return;
    _composingText = '';
    _session.clearAll();
    notifyListeners();
  }

  /// Returns the submission evaluation for [entry] when a current submission
  /// exists, or `null` while editing.
  EntryEvaluation? evaluationForEntry(PlacedEntry entry) {
    final submission = _session.lastSubmission;
    if (submission == null) return null;
    for (final eval in submission.entryResults) {
      if (eval.entry == entry) return eval;
    }
    return null;
  }

  static GridPoint _initialCell(CrosswordPuzzle puzzle) {
    if (puzzle.acrossEntries.isNotEmpty) {
      return puzzle.acrossEntries.first.start;
    }
    if (puzzle.downEntries.isNotEmpty) {
      return puzzle.downEntries.first.start;
    }
    return const GridPoint(0, 0);
  }

  static Direction _initialDirection(CrosswordPuzzle puzzle) {
    if (puzzle.acrossEntries.isNotEmpty) {
      return Direction.across;
    }
    return Direction.down;
  }

  static String _formatCellChar(String char) {
    // Uppercase ASCII letters (e.g., acronyms like MGP) while leaving CJK
    // characters unchanged.
    final codeUnit = char.codeUnitAt(0);
    if (char.length == 1 && codeUnit >= 0x61 && codeUnit <= 0x7A) {
      return char.toUpperCase();
    }
    return char;
  }
}
