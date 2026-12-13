import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/ui/crossword_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../domain/test_fixtures.dart';

void main() {
  group('CrosswordController', () {
    test('initializes on first across entry start cell', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);

      expect(controller.selectedCell, puzzle.acrossEntries.first.start);
      expect(controller.activeDirection, Direction.across);
      expect(controller.activeEntry, puzzle.acrossEntries.first);
    });

    test(
      'selectCell toggles direction on repeat tap and ignores blocked cells',
      () {
        final puzzle = buildValidTestPuzzle();
        final controller = CrosswordController(puzzle);

        // (0, 0) is an intersection of 1-Across and 1-Down in test fixture.
        expect(controller.selectedCell, const GridPoint(0, 0));
        expect(controller.activeDirection, Direction.across);

        controller.selectCell(const GridPoint(0, 0));
        expect(controller.activeDirection, Direction.down);

        controller.selectCell(const GridPoint(0, 0));
        expect(controller.activeDirection, Direction.across);

        // (1, 1) is a blocked cell and must be ignored.
        controller.selectCell(const GridPoint(1, 1));
        expect(controller.selectedCell, const GridPoint(0, 0));

        // (1, 0) belongs only to Down; selecting it switches direction to Down.
        controller.selectCell(const GridPoint(1, 0));
        expect(controller.selectedCell, const GridPoint(1, 0));
        expect(controller.activeDirection, Direction.down);
      },
    );

    test('selectEntry jumps to first empty cell or start when filled', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);
      final target = puzzle.downEntries.first;

      controller.session.setInput(target.cellAt(0), '光');
      controller.selectEntry(target);

      expect(controller.activeDirection, Direction.down);
      expect(controller.selectedCell, target.cellAt(1));

      for (var i = 0; i < target.length; i++) {
        controller.session.setInput(target.cellAt(i), target.characters[i]);
      }
      controller.selectEntry(target);
      expect(controller.selectedCell, target.start);
    });

    test(
      'inputText handles multi-char Chinese IME commits and punctuation',
      () {
        final puzzle = buildValidTestPuzzle();
        final controller = CrosswordController(puzzle);
        final entry = puzzle.acrossEntries.first;

        controller.inputText('利姆·萨 ');
        expect(controller.session.inputAt(entry.cellAt(0)), '利');
        expect(controller.session.inputAt(entry.cellAt(1)), '姆');
        expect(controller.session.inputAt(entry.cellAt(2)), '萨');
        expect(controller.selectedCell, entry.cellAt(3));

        // Uppercases ASCII characters while preserving cursor progression.
        controller.inputText('a');
        expect(controller.session.inputAt(entry.cellAt(3)), 'A');
        expect(controller.selectedCell, entry.cellAt(4));

        // Oversized paste stops cleanly at the end of the active entry.
        controller.selectCell(entry.cellAt(entry.length - 2));
        controller.inputText('一二三四五');
        expect(controller.session.inputAt(entry.cellAt(entry.length - 2)), '一');
        expect(controller.session.inputAt(entry.cellAt(entry.length - 1)), '二');
        expect(controller.selectedCell, entry.end);
      },
    );

    test('handleBackspace clears filled cell or steps back on empty cell', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);
      final entry = puzzle.acrossEntries.first;

      controller.inputText('光之');
      expect(controller.selectedCell, entry.cellAt(2));

      // Cell 2 is empty -> steps back to cell 1 and clears it.
      controller.handleBackspace();
      expect(controller.selectedCell, entry.cellAt(1));
      expect(controller.session.inputAt(entry.cellAt(1)), isNull);
      expect(controller.session.inputAt(entry.cellAt(0)), '光');

      // Write into cell 1, stay on cell 1 if selected, backspace clears in place.
      controller.selectCell(entry.cellAt(0));
      controller.handleBackspace();
      expect(controller.selectedCell, entry.cellAt(0));
      expect(controller.session.inputAt(entry.cellAt(0)), isNull);
    });

    test('handleDelete clears current cell without moving cursor', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);
      final entry = puzzle.acrossEntries.first;

      controller.inputText('光');
      controller.selectCell(entry.cellAt(0));
      controller.handleDelete();

      expect(controller.selectedCell, entry.cellAt(0));
      expect(controller.session.inputAt(entry.cellAt(0)), isNull);
    });

    test('moveByArrow skips blocked cells and aligns axis direction', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);

      // Move right along row 0: (0,0) -> (0,1).
      controller.moveByArrow(Direction.across, 1);
      expect(controller.selectedCell, const GridPoint(0, 1));
      expect(controller.activeDirection, Direction.across);

      // Jump across blocked cell (0,11) from (0,10) to (0,12).
      controller.selectCell(const GridPoint(0, 10));
      controller.moveByArrow(Direction.across, 1);
      expect(controller.selectedCell, const GridPoint(0, 12));
      expect(controller.activeDirection, Direction.across);

      // Move down from (0,12) into Down entry at (1,12).
      controller.moveByArrow(Direction.down, 1);
      expect(controller.selectedCell, const GridPoint(1, 12));
      expect(controller.activeDirection, Direction.down);
    });

    test(
      'moveToNextEntry cycles forward and backward across all 20 entries',
      () {
        final puzzle = buildValidTestPuzzle();
        final controller = CrosswordController(puzzle);
        final ordered = controller.orderedEntries;
        expect(ordered.length, 20);

        controller.moveToNextEntry();
        expect(controller.activeEntry, ordered[1]);

        controller.moveToNextEntry(reverse: true);
        expect(controller.activeEntry, ordered[0]);

        // Wrapping backward from index 0 lands on the last Down entry.
        controller.moveToNextEntry(reverse: true);
        expect(controller.activeEntry, ordered.last);

        // Wrapping forward from last lands back on first Across entry.
        controller.moveToNextEntry();
        expect(controller.activeEntry, ordered.first);
      },
    );

    test('submit evaluates puzzle and subsequent edits clear submission', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);

      for (final entry in puzzle.solutionCells.entries) {
        controller.session.setInput(entry.key, entry.value);
      }

      final result = controller.submit();
      expect(result.isSolved, isTrue);
      expect(controller.session.isSubmitted, isTrue);
      expect(
        controller.evaluationForEntry(puzzle.acrossEntries.first)?.isCorrect,
        isTrue,
      );

      // Editing a cell invalidates the submission result.
      controller.selectCell(puzzle.acrossEntries.first.start);
      controller.handleDelete();
      expect(controller.session.isSubmitted, isFalse);
      expect(controller.evaluationForEntry(puzzle.acrossEntries.first), isNull);
    });

    test('restoredSolved locks edits while keeping navigation enabled', () {
      final puzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final controller = CrosswordController(puzzle, restoredSolved: true);

      expect(controller.isLocked, isTrue);
      expect(controller.session.isSolved, isTrue);

      final firstCell = puzzle.acrossEntries.first.start;
      final expectedChar = puzzle.solutionCells[firstCell]!;

      // Mutating inputs are ignored while locked.
      controller.inputText('错');
      controller.handleBackspace();
      controller.handleDelete();
      controller.clearAll();
      controller.setComposingText('cuo');
      expect(controller.session.inputAt(firstCell), expectedChar);
      expect(controller.session.isSolved, isTrue);
      expect(controller.composingText, isEmpty);

      // Selection and navigation continue working for inspecting clues.
      final secondEntry = puzzle.acrossEntries[1];
      controller.selectEntry(secondEntry);
      expect(controller.activeEntry, secondEntry);
      controller.moveToNextEntry();
      expect(controller.activeEntry, puzzle.acrossEntries[2]);
    });

    test('setActiveEntryText replaces active entry cells and respects fixed length', () {
      final puzzle = buildValidTestPuzzle();
      final controller = CrosswordController(puzzle);
      final entry = puzzle.acrossEntries.first;

      // Writes normalized text up to entry.length and truncates overflow.
      final exactFill = List<String>.filled(entry.length, '光').join();
      controller.setActiveEntryText(' $exactFill·多余字');
      expect(controller.entryInputPrefix(entry), exactFill);
      expect(controller.selectedCell, entry.end);

      // Replacing with shorter text clears trailing cells.
      controller.setActiveEntryText('ab');
      expect(controller.session.inputAt(entry.cellAt(0)), 'A');
      expect(controller.session.inputAt(entry.cellAt(1)), 'B');
      expect(controller.session.inputAt(entry.cellAt(2)), isNull);
      expect(controller.entryInputPrefix(entry), 'AB');
      expect(controller.selectedCell, entry.cellAt(2));

      // Replacing with empty string clears all cells of the active entry.
      controller.setActiveEntryText('');
      for (final cell in entry.cells) {
        expect(controller.session.inputAt(cell), isNull);
      }
      expect(controller.entryInputPrefix(entry), '');
      expect(controller.selectedCell, entry.start);

      // Leading gap stops entryInputPrefix at index 0.
      controller.session.setInput(entry.cellAt(1), '之');
      expect(controller.entryInputPrefix(entry), '');
    });
  });
}
