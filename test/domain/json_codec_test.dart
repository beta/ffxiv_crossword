import 'dart:convert';

import 'package:ffxiv_crossword/domain/json_codec.dart';
import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/domain/puzzle_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  const validator = PuzzleValidator();

  group('Lexicon JSON codec', () {
    test('round-trips lexicon.json with exact schema keys', () {
      final original = Lexicon(
        version: 1,
        entries: const [
          LexiconEntry(
            id: 'loc_limsa_lominsa',
            answer: '利姆萨罗敏萨',
            clue: '拉诺西亚的海之都',
            category: LexiconCategory.regionsLocations,
            difficulty: Difficulty.easy,
          ),
          LexiconEntry(
            id: 'boss_bahamut',
            answer: '巴哈姆特',
            clue: '引发第七灵灾的蛮神',
            category: LexiconCategory.bossNames,
            difficulty: Difficulty.medium,
          ),
        ],
      );

      final encoded = encodeLexiconJson(original, pretty: true);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap.keys, unorderedEquals(['version', 'entries']));
      final firstEntry =
          (rawMap['entries'] as List<dynamic>).first as Map<String, dynamic>;
      expect(
        firstEntry.keys,
        unorderedEquals(['id', 'answer', 'clue', 'category', 'difficulty']),
      );
      expect(firstEntry['category'], 'regions_locations');
      expect(firstEntry['difficulty'], 'easy');

      final decoded = decodeLexiconJson(encoded);
      expect(decoded.version, original.version);
      expect(decoded.entries, equals(original.entries));
    });

    test('throws FormatException on invalid lexicon JSON', () {
      expect(() => decodeLexiconJson('[]'), throwsFormatException);
      expect(
        () => decodeLexiconJson('{"version": 2, "entries": []}'),
        throwsFormatException,
      );
      expect(
        () => decodeLexiconJson(
          '{"version": 1, "entries": [{"id": "a", "answer": "骑士", '
          '"clue": "x", "category": "invalid_cat", "difficulty": "easy"}]}',
        ),
        throwsFormatException,
      );
      expect(
        () => decodeLexiconJson(
          '{"version": 1, "entries": [{"id": 123, "answer": "骑士", '
          '"clue": "x", "category": "jobs_classes", "difficulty": "easy"}]}',
        ),
        throwsFormatException,
      );
    });
  });

  group('DailyPuzzleBundle JSON codec', () {
    test('round-trips daily_puzzles.json with exact schema keys', () {
      final puzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final bundle = DailyPuzzleBundle(version: 1, puzzles: [puzzle]);

      final encoded = encodeDailyPuzzlesJson(bundle, pretty: true);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap.keys, unorderedEquals(['version', 'puzzles']));
      final rawPuzzle =
          (rawMap['puzzles'] as List<dynamic>).first as Map<String, dynamic>;
      expect(
        rawPuzzle.keys,
        unorderedEquals(['date', 'width', 'height', 'entries']),
      );
      final rawEntry =
          (rawPuzzle['entries'] as List<dynamic>).first as Map<String, dynamic>;
      expect(
        rawEntry.keys,
        unorderedEquals([
          'number',
          'direction',
          'row',
          'col',
          'answer',
          'clue',
          'category',
          'difficulty',
        ]),
      );

      final decoded = decodeDailyPuzzlesJson(encoded);
      expect(decoded.version, 1);
      expect(decoded.puzzles.length, 1);
      expect(decoded.findByDate('2026-12-11'), isNotNull);
      expect(decoded.findByDate('2026-12-12'), isNull);

      final parsed = decoded.puzzles.first;
      expect(parsed.mode, GameMode.dailyRoulette);
      expect(parsed.date, '2026-12-11');
      expect(parsed.width, puzzle.width);
      expect(parsed.height, puzzle.height);
      expect(parsed.entries, equals(puzzle.entries));
      expect(validator.validateDailyBundle(decoded).isValid, isTrue);
    });

    test(
      'rejects serializing daily puzzle without date and malformed JSON',
      () {
        final undated = buildValidTestPuzzle(mode: GameMode.raids);
        expect(() => dailyPuzzleToJson(undated), throwsArgumentError);

        expect(() => decodeDailyPuzzlesJson('[]'), throwsFormatException);
        expect(
          () => decodeDailyPuzzlesJson('{"version": 99, "puzzles": []}'),
          throwsFormatException,
        );
        expect(
          () => decodeDailyPuzzlesJson(
            '{"version": 1, "puzzles": [{"date": "2026-12-11", "width": "15", '
            '"height": 15, "entries": []}]}',
          ),
          throwsFormatException,
        );
      },
    );
  });
}
