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
            tags: ['利姆萨罗敏萨', '拉诺西亚', '黑涡团'],
          ),
          LexiconEntry(
            id: 'boss_bahamut',
            answer: '巴哈姆特',
            clue: '引发第七灵灾的蛮神',
            category: LexiconCategory.bossNames,
            difficulty: Difficulty.medium,
            tags: ['巴哈姆特', '巴哈姆特大迷宫', '第七灵灾'],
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
        unorderedEquals([
          'id',
          'answer',
          'clue',
          'category',
          'difficulty',
          'tags',
        ]),
      );
      expect(firstEntry['category'], 'regions_locations');
      expect(firstEntry['difficulty'], 'easy');
      expect(firstEntry['tags'], ['利姆萨罗敏萨', '拉诺西亚', '黑涡团']);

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
          '"clue": "x", "category": "jobs_classes", "difficulty": "easy", '
          '"tags": []}]}',
        ),
        throwsFormatException,
      );
      expect(
        () => decodeLexiconJson(
          '{"version": 1, "entries": [{"id": "a", "answer": "骑士", '
          '"clue": "x", "category": "jobs_classes", "difficulty": "easy"}]}',
        ),
        throwsFormatException,
      );
      expect(
        () => decodeLexiconJson(
          '{"version": 1, "entries": [{"id": "a", "answer": "骑士", '
          '"clue": "x", "category": "jobs_classes", "difficulty": "easy", '
          '"tags": [123]}]}',
        ),
        throwsFormatException,
      );
    });
  });

  group('DailyPuzzleBundle JSON codec', () {
    test('round-trips daily_puzzles.json using lexicon entry IDs', () {
      final puzzle = buildValidTestPuzzle(
        mode: GameMode.dailyRoulette,
        date: '2026-12-11',
      );
      final lexicon = buildTestLexiconForPuzzle(puzzle);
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
        unorderedEquals(['number', 'direction', 'row', 'col', 'id']),
      );
      expect(rawEntry['id'], puzzle.entries.first.id);

      final decoded = decodeDailyPuzzlesJson(encoded, lexicon: lexicon);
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

    test('rejects missing date, missing entry id, unknown lexicon id, and '
        'malformed JSON', () {
      final emptyLexicon = Lexicon(version: 1, entries: const []);
      final undated = buildValidTestPuzzle(mode: GameMode.raids);
      expect(() => dailyPuzzleToJson(undated), throwsArgumentError);

      final entryWithoutId = PlacedEntry(
        number: 1,
        direction: Direction.across,
        row: 0,
        col: 0,
        answer: '骑士',
        clue: '测试线索',
        category: LexiconCategory.jobsClasses,
        difficulty: Difficulty.easy,
      );
      expect(() => placedEntryToJson(entryWithoutId), throwsArgumentError);

      expect(
        () => decodeDailyPuzzlesJson('[]', lexicon: emptyLexicon),
        throwsFormatException,
      );
      expect(
        () => decodeDailyPuzzlesJson(
          '{"version": 99, "puzzles": []}',
          lexicon: emptyLexicon,
        ),
        throwsFormatException,
      );
      expect(
        () => decodeDailyPuzzlesJson(
          '{"version": 1, "puzzles": [{"date": "2026-12-11", "width": "15", '
          '"height": 15, "entries": []}]}',
          lexicon: emptyLexicon,
        ),
        throwsFormatException,
      );
      expect(
        () => decodeDailyPuzzlesJson(
          '{"version": 1, "puzzles": [{"date": "2026-12-11", "width": 15, '
          '"height": 15, "entries": [{"number": 1, "direction": "across", '
          '"row": 0, "col": 0, "id": "missing_id"}]}]}',
          lexicon: emptyLexicon,
        ),
        throwsFormatException,
      );
    });
  });
}
