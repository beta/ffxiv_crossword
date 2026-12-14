import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/domain/puzzle_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  const validator = PuzzleValidator();

  group('PuzzleValidator.validatePuzzle', () {
    test('accepts valid 20-entry puzzle for every game mode', () {
      for (final mode in GameMode.values) {
        final puzzle = buildValidTestPuzzle(
          mode: mode,
          date: mode.isDaily ? '2026-12-11' : null,
        );
        final result = validator.validatePuzzle(puzzle);
        expect(
          result.isValid,
          isTrue,
          reason: '${mode.name}: ${result.issues}',
        );
      }
    });

    test('rejects wrong entry count and wrong direction split', () {
      final base = buildValidTestPuzzle();
      final missingOne = CrosswordPuzzle(
        width: base.width,
        height: base.height,
        entries: base.entries.sublist(0, 19),
        mode: base.mode,
      );

      final result = validator.validatePuzzle(missingOne);
      expect(result.hasCode(ValidationCode.invalidEntryCount), isTrue);
      expect(result.hasCode(ValidationCode.invalidDirectionCount), isTrue);
    });

    test('rejects duplicate answers', () {
      final base = buildValidTestPuzzle();
      final modified = base.entries.toList();
      final target = modified.last;
      modified[modified.length - 1] = PlacedEntry(
        number: target.number,
        direction: target.direction,
        row: target.row,
        col: target.col,
        answer: modified.first.answer,
        clue: target.clue,
        category: target.category,
        difficulty: target.difficulty,
      );

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: modified,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.duplicateAnswer), isTrue);
    });

    test('rejects mismatched difficulty mix for mode', () {
      final raidsPuzzle = buildValidTestPuzzle(mode: GameMode.raids);
      final wrongModePuzzle = CrosswordPuzzle(
        width: raidsPuzzle.width,
        height: raidsPuzzle.height,
        entries: raidsPuzzle.entries,
        mode: GameMode.ultimate,
      );

      final result = validator.validatePuzzle(wrongModePuzzle);
      expect(result.hasCode(ValidationCode.invalidDifficultyMix), isTrue);
    });

    test('rejects unnormalized answers, bad lengths, and empty clues', () {
      final base = buildValidTestPuzzle();
      final modified = base.entries.toList();
      final first = modified.first;
      modified[0] = PlacedEntry(
        number: first.number,
        direction: first.direction,
        row: first.row,
        col: first.col,
        answer: '利·姆',
        clue: '   ',
        category: first.category,
        difficulty: first.difficulty,
      );

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: modified,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.invalidAnswer), isTrue);
      expect(result.hasCode(ValidationCode.emptyClue), isTrue);
    });

    test('rejects dimensions exceeding 25x25 and out-of-bounds cells', () {
      final base = buildValidTestPuzzle();
      final oversized = CrosswordPuzzle(
        width: 26,
        height: base.height,
        entries: base.entries,
        mode: base.mode,
      );
      expect(
        validator
            .validatePuzzle(oversized)
            .hasCode(ValidationCode.invalidDimensions),
        isTrue,
      );

      final tooSmall = CrosswordPuzzle(
        width: base.width - 1,
        height: base.height,
        entries: base.entries,
        mode: base.mode,
      );
      expect(
        validator.validatePuzzle(tooSmall).hasCode(ValidationCode.outOfBounds),
        isTrue,
      );
    });

    test('rejects non-tight bounding box', () {
      final base = buildValidTestPuzzle();
      final padded = CrosswordPuzzle(
        width: base.width + 1,
        height: base.height + 1,
        entries: base.entries,
        mode: base.mode,
      );
      expect(
        validator
            .validatePuzzle(padded)
            .hasCode(ValidationCode.nonTightBoundingBox),
        isTrue,
      );

      final shifted = CrosswordPuzzle(
        width: base.width + 1,
        height: base.height + 1,
        entries: base.entries
            .map((e) => e.copyWith(row: e.row + 1, col: e.col + 1))
            .toList(),
        mode: base.mode,
      );
      expect(
        validator
            .validatePuzzle(shifted)
            .hasCode(ValidationCode.nonTightBoundingBox),
        isTrue,
      );
    });

    test('rejects conflicting character at Across/Down intersection', () {
      final base = buildValidTestPuzzle();
      final modified = base.entries.toList();
      final first = modified.first;
      // Mutate the first character while keeping the same length.
      final alteredAnswer = '终${first.answer.substring(1)}';
      modified[0] = PlacedEntry(
        number: first.number,
        direction: first.direction,
        row: first.row,
        col: first.col,
        answer: alteredAnswer,
        clue: first.clue,
        category: first.category,
        difficulty: first.difficulty,
      );

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: modified,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.intersectionMismatch), isTrue);
    });

    test('rejects same-direction overlapping entries', () {
      final base = buildValidTestPuzzle();
      final modified = base.entries.toList();
      final secondAcrossIndex = modified.indexWhere(
        (e) => e.direction == Direction.across && e.row == 0 && e.col == 12,
      );
      final target = modified[secondAcrossIndex];
      // Shift col from 12 to 10 so it overlaps the first across entry (0..10).
      modified[secondAcrossIndex] = target.copyWith(col: 10);

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: modified,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.sameDirectionOverlap), isTrue);
    });

    test('rejects occupied endcap immediately before or after an entry', () {
      // Two collinear across words abutting directly: (0,0..1) and (0,2..3).
      final puzzle = CrosswordPuzzle(
        width: 4,
        height: 1,
        mode: GameMode.raids,
        entries: [
          PlacedEntry(
            number: 1,
            direction: Direction.across,
            row: 0,
            col: 0,
            answer: '骑士',
            clue: '线索1',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 2,
            direction: Direction.across,
            row: 0,
            col: 2,
            answer: '战士',
            clue: '线索2',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
          ),
        ],
      );

      final result = validator.validatePuzzle(puzzle);
      expect(result.hasCode(ValidationCode.occupiedEndcap), isTrue);
    });

    test('rejects parallel entries touching orthogonally without perpendicular entry', () {
      // Two Across words stacked on rows 0 and 1 at cols 0..1 with only one
      // Down word at col 0; col 1 forms an unbacked vertical run.
      final puzzle = CrosswordPuzzle(
        width: 2,
        height: 2,
        mode: GameMode.raids,
        entries: [
          PlacedEntry(
            number: 1,
            direction: Direction.across,
            row: 0,
            col: 0,
            answer: '光暗',
            clue: '线索1',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 2,
            direction: Direction.across,
            row: 1,
            col: 0,
            answer: '星月',
            clue: '线索2',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 1,
            direction: Direction.down,
            row: 0,
            col: 0,
            answer: '光星',
            clue: '线索3',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
        ],
      );

      final result = validator.validatePuzzle(puzzle);
      expect(result.hasCode(ValidationCode.unintendedAdjacency), isTrue);
    });

    test('allows parallel entries touching orthogonally when backed by perpendicular entries', () {
      // Complete 2x2 valid crossword block: both columns backed by Down words.
      final puzzle = CrosswordPuzzle(
        width: 2,
        height: 2,
        mode: GameMode.raids,
        entries: [
          PlacedEntry(
            number: 1,
            direction: Direction.across,
            row: 0,
            col: 0,
            answer: '光暗',
            clue: '线索1',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 3,
            direction: Direction.across,
            row: 1,
            col: 0,
            answer: '星月',
            clue: '线索2',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 1,
            direction: Direction.down,
            row: 0,
            col: 0,
            answer: '光星',
            clue: '线索3',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 2,
            direction: Direction.down,
            row: 0,
            col: 1,
            answer: '暗月',
            clue: '线索4',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
        ],
      );

      final result = validator.validatePuzzle(puzzle);
      expect(result.hasCode(ValidationCode.unintendedAdjacency), isFalse);
      expect(result.hasCode(ValidationCode.occupiedEndcap), isFalse);
      expect(result.hasCode(ValidationCode.intersectionMismatch), isFalse);
    });

    test('accepts two connected grid components', () {
      // Split the valid 19x9 puzzle by shortening the bridging across entry
      // at row 0 so left half (cols 0..8) and right half (cols 10..18) form
      // two connected components.
      final base = buildValidTestPuzzle();
      final twoComponents = base.entries.map((e) {
        if (e.direction == Direction.across && e.row == 0 && e.col == 0) {
          // Shorten from cols 0..10 to cols 0..8.
          return PlacedEntry(
            number: e.number,
            direction: e.direction,
            row: e.row,
            col: e.col,
            answer: e.answer.substring(0, 9),
            clue: e.clue,
            category: e.category,
            difficulty: e.difficulty,
          );
        }
        return e;
      }).toList();

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: twoComponents,
          mode: base.mode,
        ),
      );
      expect(
        result.isValid,
        isTrue,
        reason: 'Unexpected issues: ${result.issues}',
      );
      expect(result.hasCode(ValidationCode.disconnectedGrid), isFalse);
    });

    test('rejects a connected component with fewer than 4 entries', () {
      // Detach only col 18 (1 entry) from the remaining 19 entries so there are
      // two components of sizes 19 and 1 (< GameMode.minEntriesPerComponent).
      final base = buildValidTestPuzzle();
      final undersized = base.entries.map((e) {
        if (e.direction == Direction.across && e.row == 0 && e.col == 12) {
          return PlacedEntry(
            number: e.number,
            direction: e.direction,
            row: e.row,
            col: e.col,
            answer: e.answer.substring(0, 5),
            clue: e.clue,
            category: e.category,
            difficulty: e.difficulty,
          );
        }
        if (e.direction == Direction.across && e.col == 10) {
          return PlacedEntry(
            number: e.number,
            direction: e.direction,
            row: e.row,
            col: e.col,
            answer: e.answer.substring(0, 7),
            clue: e.clue,
            category: e.category,
            difficulty: e.difficulty,
          );
        }
        return e;
      }).toList();

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: undersized,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.disconnectedGrid), isTrue);
    });

    test('rejects more than two connected grid components', () {
      // Split into three components: cols 0..8, cols 10..16, and col 18.
      final base = buildValidTestPuzzle();
      final threeComponents = base.entries.map((e) {
        if (e.direction == Direction.across && e.row == 0 && e.col == 0) {
          return PlacedEntry(
            number: e.number,
            direction: e.direction,
            row: e.row,
            col: e.col,
            answer: e.answer.substring(0, 9),
            clue: e.clue,
            category: e.category,
            difficulty: e.difficulty,
          );
        }
        if (e.direction == Direction.across && e.row == 0 && e.col == 12) {
          return PlacedEntry(
            number: e.number,
            direction: e.direction,
            row: e.row,
            col: e.col,
            answer: e.answer.substring(0, 5),
            clue: e.clue,
            category: e.category,
            difficulty: e.difficulty,
          );
        }
        if (e.direction == Direction.across && e.col == 10) {
          return PlacedEntry(
            number: e.number,
            direction: e.direction,
            row: e.row,
            col: e.col,
            answer: e.answer.substring(0, 7),
            clue: e.clue,
            category: e.category,
            difficulty: e.difficulty,
          );
        }
        return e;
      }).toList();

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: threeComponents,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.disconnectedGrid), isTrue);
    });

    test('rejects incorrect clue numbering', () {
      final base = buildValidTestPuzzle();
      final badNumbers = base.entries
          .map((e) => e.copyWith(number: e.number + 1))
          .toList();

      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: badNumbers,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.invalidClueNumber), isTrue);
    });

    test('validates ISO calendar dates on daily puzzles', () {
      expect(PuzzleValidator.isValidIsoDate('2026-12-11'), isTrue);
      expect(PuzzleValidator.isValidIsoDate('2024-02-29'), isTrue);
      expect(PuzzleValidator.isValidIsoDate('2026-02-29'), isFalse);
      expect(PuzzleValidator.isValidIsoDate('2026-13-01'), isFalse);
      expect(PuzzleValidator.isValidIsoDate('2026/12/11'), isFalse);

      final missingDate = CrosswordPuzzle(
        width: 19,
        height: 9,
        entries: buildValidTestPuzzle(mode: GameMode.dailyRoulette).entries,
        mode: GameMode.dailyRoulette,
        date: null,
      );
      expect(
        validator
            .validatePuzzle(missingDate)
            .hasCode(ValidationCode.invalidDate),
        isTrue,
      );

      final badDate = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-02-30',
      );
      expect(
        validator.validatePuzzle(badDate).hasCode(ValidationCode.invalidDate),
        isTrue,
      );
    });

    test('rejects empty puzzles and non-positive dimensions safely', () {
      final empty = CrosswordPuzzle(
        width: 0,
        height: 0,
        entries: const [],
        mode: GameMode.raids,
      );
      final result = validator.validatePuzzle(empty);
      expect(result.hasCode(ValidationCode.invalidDimensions), isTrue);
      expect(result.hasCode(ValidationCode.invalidEntryCount), isTrue);
      expect(result.hasCode(ValidationCode.invalidDirectionCount), isTrue);
      expect(result.hasCode(ValidationCode.invalidDifficultyMix), isTrue);
    });

    test('rejects negative coordinates as out of bounds', () {
      final base = buildValidTestPuzzle();
      final entries = base.entries.toList();
      entries[0] = entries[0].copyWith(row: -1);
      final result = validator.validatePuzzle(
        CrosswordPuzzle(
          width: base.width,
          height: base.height,
          entries: entries,
          mode: base.mode,
        ),
      );
      expect(result.hasCode(ValidationCode.outOfBounds), isTrue);
    });

    test('rejects parallel Down entries touching horizontally without an Across entry', () {
      final puzzle = CrosswordPuzzle(
        width: 2,
        height: 2,
        mode: GameMode.raids,
        entries: [
          PlacedEntry(
            number: 1,
            direction: Direction.down,
            row: 0,
            col: 0,
            answer: '光星',
            clue: '线索1',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 2,
            direction: Direction.down,
            row: 0,
            col: 1,
            answer: '暗月',
            clue: '线索2',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
          PlacedEntry(
            number: 1,
            direction: Direction.across,
            row: 0,
            col: 0,
            answer: '光暗',
            clue: '线索3',
            category: LexiconCategory.loreTheTwelve,
            difficulty: Difficulty.easy,
          ),
        ],
      );

      final result = validator.validatePuzzle(puzzle);
      expect(result.hasCode(ValidationCode.unintendedAdjacency), isTrue);
    });
  });

  group('PuzzleValidator.validateLexicon and validateDailyBundle', () {
    test(
      'accepts valid lexicon and flags bad IDs, duplicates, and version',
      () {
        final valid = buildRichChineseTestLexicon();
        expect(validator.validateLexicon(valid).isValid, isTrue);

        final invalid = Lexicon(
          version: 2,
          entries: const [
            LexiconEntry(
              id: 'bad id',
              answer: '骑士',
              clue: '线索',
              category: LexiconCategory.jobsClasses,
              difficulty: Difficulty.easy,
            ),
            LexiconEntry(
              id: 'dup_id',
              answer: '战士',
              clue: '线索',
              category: LexiconCategory.jobsClasses,
              difficulty: Difficulty.easy,
            ),
            LexiconEntry(
              id: 'dup_id',
              answer: '战士',
              clue: '',
              category: LexiconCategory.jobsClasses,
              difficulty: Difficulty.easy,
            ),
          ],
        );

        final result = validator.validateLexicon(invalid);
        expect(result.hasCode(ValidationCode.unsupportedVersion), isTrue);
        expect(result.hasCode(ValidationCode.invalidEntryId), isTrue);
        expect(result.hasCode(ValidationCode.duplicateEntryId), isTrue);
        expect(result.hasCode(ValidationCode.duplicateAnswer), isTrue);
        expect(result.hasCode(ValidationCode.emptyClue), isTrue);
      },
    );

    test('flags invalid lexicon entry tags', () {
      final invalid = Lexicon(
        version: 1,
        entries: const [
          LexiconEntry(
            id: 'too_many_tags',
            answer: '骑士',
            clue: '线索1',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
            tags: ['标签一', '标签二', '标签三', '标签四', '标签五', '标签六'],
          ),
          LexiconEntry(
            id: 'empty_tag',
            answer: '战士',
            clue: '线索2',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
            tags: [''],
          ),
          LexiconEntry(
            id: 'untrimmed_tag',
            answer: '武僧',
            clue: '线索3',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
            tags: [' 近战职业 '],
          ),
          LexiconEntry(
            id: 'dup_tag',
            answer: '忍者',
            clue: '线索4',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
            tags: ['近战职业', '近战职业'],
          ),
        ],
      );

      final result = validator.validateLexicon(invalid);
      expect(result.hasCode(ValidationCode.invalidTags), isTrue);
      expect(
        result.issues
            .where((issue) => issue.code == ValidationCode.invalidTags)
            .length,
        4,
      );
    });

    test('validates daily puzzle bundle and detects duplicate dates', () {
      final p1 = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final p2 = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-12',
      );
      expect(
        validator
            .validateDailyBundle(
              DailyPuzzleBundle(version: 1, puzzles: [p1, p2]),
            )
            .isValid,
        isTrue,
      );

      final dupBundle = DailyPuzzleBundle(version: 1, puzzles: [p1, p1]);
      expect(
        validator
            .validateDailyBundle(dupBundle)
            .hasCode(ValidationCode.duplicateDate),
        isTrue,
      );

      final wrongMode = buildValidTestPuzzle(mode: GameMode.raids);
      final badModeBundle = DailyPuzzleBundle(version: 1, puzzles: [wrongMode]);
      expect(
        validator
            .validateDailyBundle(badModeBundle)
            .hasCode(ValidationCode.invalidMode),
        isTrue,
      );
    });
  });
}
