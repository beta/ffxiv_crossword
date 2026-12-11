import 'package:ffxiv_crossword/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  group('Enums and game mode mixes', () {
    test('Difficulty round-trips canonical keys and rejects unknown keys', () {
      for (final d in Difficulty.values) {
        expect(Difficulty.fromKey(d.key), d);
      }
      expect(() => Difficulty.fromKey('extreme'), throwsFormatException);
    });

    test('LexiconCategory has 14 canonical keys and rejects unknown keys', () {
      expect(LexiconCategory.values.length, 14);
      for (final c in LexiconCategory.values) {
        expect(LexiconCategory.fromKey(c.key), c);
      }
      expect(() => LexiconCategory.fromKey('unknown'), throwsFormatException);
    });

    test('Direction provides deltas, opposites, and key parsing', () {
      expect(Direction.across.dRow, 0);
      expect(Direction.across.dCol, 1);
      expect(Direction.across.opposite, Direction.down);
      expect(Direction.down.dRow, 1);
      expect(Direction.down.dCol, 0);
      expect(Direction.down.opposite, Direction.across);
      expect(Direction.fromKey('across'), Direction.across);
      expect(Direction.fromKey('down'), Direction.down);
      expect(() => Direction.fromKey('diagonal'), throwsFormatException);
    });

    test('GameMode difficulty counts sum to 20 and match D-009 mixes', () {
      for (final mode in GameMode.values) {
        final total = mode.easyCount + mode.mediumCount + mode.hardCount;
        expect(total, GameMode.requiredEntryCount);
      }

      expect(GameMode.dailyRoulette.isDaily, isTrue);
      expect(
        (
          GameMode.dailyRoulette.easyCount,
          GameMode.dailyRoulette.mediumCount,
          GameMode.dailyRoulette.hardCount,
        ),
        (10, 6, 4),
      );
      expect(
        (
          GameMode.hallOfTheNovice.easyCount,
          GameMode.hallOfTheNovice.mediumCount,
          GameMode.hallOfTheNovice.hardCount,
        ),
        (16, 4, 0),
      );
      expect(
        (
          GameMode.trials.easyCount,
          GameMode.trials.mediumCount,
          GameMode.trials.hardCount,
        ),
        (12, 6, 2),
      );
      expect(
        (
          GameMode.raids.easyCount,
          GameMode.raids.mediumCount,
          GameMode.raids.hardCount,
        ),
        (10, 6, 4),
      );
      expect(
        (
          GameMode.savage.easyCount,
          GameMode.savage.mediumCount,
          GameMode.savage.hardCount,
        ),
        (6, 8, 6),
      );
      expect(
        (
          GameMode.ultimate.easyCount,
          GameMode.ultimate.mediumCount,
          GameMode.ultimate.hardCount,
        ),
        (4, 6, 10),
      );
      expect(GameMode.randomModes.length, 5);
    });
  });

  group('Answer normalization and Unicode splitting', () {
    test('strips whitespace, middle dots, dashes, and Chinese punctuation', () {
      expect(normalizeAnswer('利姆萨·罗敏萨'), '利姆萨罗敏萨');
      expect(normalizeAnswer('  “光之战士”—艾欧泽亚！ '), '光之战士艾欧泽亚');
      expect(normalizeAnswer('MGP'), 'MGP');
      expect(normalizeAnswer('巴哈姆特·零式'), '巴哈姆特零式');
    });

    test('validates normalized answer length bounds (2 to 15 chars)', () {
      expect(isNormalizedAnswer('神'), isFalse);
      expect(isNormalizedAnswer('骑士'), isTrue);
      expect(isNormalizedAnswer('一二三四五六七八九十十一十二三'), isTrue);
      expect(isNormalizedAnswer('一二三四五六七八九十十一十二三四'), isFalse);
      expect(isNormalizedAnswer('利姆萨·罗敏萨'), isFalse);
      expect(isNormalizedAnswer('光之 战士'), isFalse);
    });

    test('treats supplementary-plane CJK characters as single cells', () {
      // U+20000 is a CJK Extension B character represented as a surrogate pair.
      const supplementary = '\u{20000}龙';
      expect(splitUnicodeChars(supplementary), ['\u{20000}', '龙']);
      expect(isNormalizedAnswer(supplementary), isTrue);
    });
  });

  group('GridPoint, clue numbering, and CrosswordPuzzle helpers', () {
    test('assignClueNumbers assigns 1-based row-major shared numbers', () {
      final numbers = assignClueNumbers(const [
        GridPoint(2, 0),
        GridPoint(0, 5),
        GridPoint(0, 0),
        GridPoint(0, 0), // Duplicate start shared by Across and Down.
        GridPoint(1, 3),
      ]);

      expect(numbers, {
        const GridPoint(0, 0): 1,
        const GridPoint(0, 5): 2,
        const GridPoint(1, 3): 3,
        const GridPoint(2, 0): 4,
      });
    });

    test('CrosswordPuzzle exposes across/down lists and cell lookups', () {
      final puzzle = buildValidTestPuzzle();
      expect(puzzle.acrossEntries.length, 10);
      expect(puzzle.downEntries.length, 10);
      expect(puzzle.isPlayable(0, 0), isTrue);
      expect(puzzle.isPlayable(1, 1), isFalse);

      final originEntries = puzzle.entriesAt(const GridPoint(0, 0));
      expect(originEntries.length, 2);
      expect(
        puzzle.entryAt(const GridPoint(0, 0), Direction.across),
        isNotNull,
      );
      expect(puzzle.entryAt(const GridPoint(0, 0), Direction.down), isNotNull);
    });
  });
}
