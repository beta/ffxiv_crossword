import 'package:ffxiv_crossword/domain/game_session.dart';
import 'package:ffxiv_crossword/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  group('GameSession', () {
    test('starts empty with no submission result', () {
      final puzzle = buildValidTestPuzzle();
      final session = GameSession(puzzle);

      expect(session.filledCellCount, 0);
      expect(session.totalPlayableCellCount, puzzle.playableCellCount);
      expect(session.isComplete, isFalse);
      expect(session.isSubmitted, isFalse);
      expect(session.isSolved, isFalse);
      expect(session.lastSubmission, isNull);
      expect(session.inputAt(const GridPoint(0, 0)), isNull);
    });

    test('manages cell inputs, clearing, and argument validation', () {
      final puzzle = buildValidTestPuzzle();
      final session = GameSession(puzzle);

      session.setInput(const GridPoint(0, 0), '光');
      expect(session.inputAt(const GridPoint(0, 0)), '光');
      expect(session.filledCellCount, 1);

      // Clearing via empty string removes the input.
      session.setInput(const GridPoint(0, 0), '');
      expect(session.inputAt(const GridPoint(0, 0)), isNull);
      expect(session.filledCellCount, 0);

      // Rejects non-playable cell, multi-char input, and whitespace.
      expect(
        () => session.setInput(const GridPoint(1, 1), '光'),
        throwsArgumentError,
      );
      expect(() => session.inputAt(const GridPoint(1, 1)), throwsArgumentError);
      expect(
        () => session.setInput(const GridPoint(0, 0), '光暗'),
        throwsArgumentError,
      );
      expect(
        () => session.setInput(const GridPoint(0, 0), ' '),
        throwsArgumentError,
      );
    });

    test('evaluates partial and incorrect submissions accurately', () {
      final puzzle = buildValidTestPuzzle();
      final session = GameSession(puzzle);

      final originExpected = puzzle.solutionCells[const GridPoint(0, 0)]!;
      final nextExpected = puzzle.solutionCells[const GridPoint(0, 1)]!;
      final wrongChar = nextExpected == '终' ? '始' : '终';

      session.setInput(const GridPoint(0, 0), originExpected);
      session.setInput(const GridPoint(0, 1), wrongChar);

      final result = session.submit();
      expect(session.isSubmitted, isTrue);
      expect(session.isSolved, isFalse);
      expect(result.isSolved, isFalse);
      expect(result.correctCellCount, 1);
      expect(result.totalCellCount, puzzle.playableCellCount);
      expect(result.correctEntryCount, 0);
      expect(result.totalEntryCount, 20);
      expect(result.cellResults[const GridPoint(0, 0)], CellEvaluation.correct);
      expect(
        result.cellResults[const GridPoint(0, 1)],
        CellEvaluation.incorrect,
      );
      expect(result.cellResults[const GridPoint(0, 2)], CellEvaluation.empty);
    });

    test('marks puzzle solved when every playable cell matches', () {
      final puzzle = buildValidTestPuzzle();
      final session = GameSession(puzzle);

      for (final entry in puzzle.solutionCells.entries) {
        session.setInput(entry.key, entry.value);
      }
      expect(session.isComplete, isTrue);
      expect(session.isSubmitted, isFalse);

      final result = session.submit();
      expect(result.isSolved, isTrue);
      expect(session.isSolved, isTrue);
      expect(result.correctCellCount, puzzle.playableCellCount);
      expect(result.correctEntryCount, 20);
      expect(
        result.entryResults.every((e) => e.isCorrect && e.isComplete),
        isTrue,
      );

      // Modifying any cell clears stale submission state.
      session.clearCell(const GridPoint(0, 0));
      expect(session.isSubmitted, isFalse);
      expect(session.lastSubmission, isNull);
      expect(session.isComplete, isFalse);
    });

    test('compares ASCII acronyms case-insensitively on submission', () {
      final miniPuzzle = CrosswordPuzzle(
        width: 3,
        height: 1,
        mode: GameMode.raids,
        entries: [
          PlacedEntry(
            number: 1,
            direction: Direction.across,
            row: 0,
            col: 0,
            answer: 'MGP',
            clue: '金碟币简称',
            category: LexiconCategory.currenciesItems,
            difficulty: Difficulty.easy,
          ),
        ],
      );

      final session = GameSession(miniPuzzle);
      session.setInput(const GridPoint(0, 0), 'm');
      session.setInput(const GridPoint(0, 1), 'g');
      session.setInput(const GridPoint(0, 2), 'p');

      final result = session.submit();
      expect(result.isSolved, isTrue);
      expect(result.correctEntryCount, 1);
    });

    test('supports supplementary-plane Unicode characters in cells', () {
      const rareChar = '\u{20000}';
      final miniPuzzle = CrosswordPuzzle(
        width: 2,
        height: 1,
        mode: GameMode.raids,
        entries: [
          PlacedEntry(
            number: 1,
            direction: Direction.across,
            row: 0,
            col: 0,
            answer: '$rareChar龙',
            clue: '生僻字测试',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.hard,
          ),
        ],
      );

      final session = GameSession(miniPuzzle);
      session.setInput(const GridPoint(0, 0), rareChar);
      session.setInput(const GridPoint(0, 1), '龙');
      expect(session.entryInputs(miniPuzzle.entries.first), [rareChar, '龙']);
      expect(session.submit().isSolved, isTrue);
    });

    test('clearAll removes all inputs and resets submission', () {
      final puzzle = buildValidTestPuzzle();
      final session = GameSession(puzzle);
      session.setInput(const GridPoint(0, 0), '光');
      session.submit();
      expect(session.isSubmitted, isTrue);

      session.clearAll();
      expect(session.filledCellCount, 0);
      expect(session.isSubmitted, isFalse);
    });

    test('restoreSolved fills all solution cells and marks session solved', () {
      final puzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final session = GameSession(puzzle);

      final result = session.restoreSolved();
      expect(result.isSolved, isTrue);
      expect(session.isSubmitted, isTrue);
      expect(session.isSolved, isTrue);
      expect(session.isComplete, isTrue);
      expect(result.correctEntryCount, puzzle.entries.length);
      expect(result.correctCellCount, puzzle.playableCellCount);
      for (final cell in puzzle.solutionCells.entries) {
        expect(session.inputAt(cell.key), cell.value);
      }
    });
  });
}
