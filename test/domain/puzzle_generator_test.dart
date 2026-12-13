import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/domain/puzzle_generator.dart';
import 'package:ffxiv_crossword/domain/puzzle_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_fixtures.dart';

void main() {
  const generator = PuzzleGenerator();
  const validator = PuzzleValidator();

  group('PuzzleGenerator', () {
    test('generates valid 20-entry puzzles for all five random modes', () {
      final lexicon = buildRichChineseTestLexicon();

      for (final mode in GameMode.randomModes) {
        final puzzle = generator.generate(
          lexicon: lexicon,
          mode: mode,
          seed: 100 + mode.index,
        );
        final validation = validator.validatePuzzle(puzzle);
        expect(
          validation.isValid,
          isTrue,
          reason: '${mode.name} failed validation: ${validation.issues}',
        );
        expect(puzzle.seed, 100 + mode.index);
        expect(puzzle.date, isNull);
        expect(puzzle.width, lessThanOrEqualTo(GameMode.maxGridDimension));
        expect(puzzle.height, lessThanOrEqualTo(GameMode.maxGridDimension));
      }
    });

    test('is deterministic for identical seeds and varies across seeds', () {
      final lexicon = buildRichChineseTestLexicon();

      final first = generator.generate(
        lexicon: lexicon,
        mode: GameMode.raids,
        seed: 20261211,
      );
      final second = generator.generate(
        lexicon: lexicon,
        mode: GameMode.raids,
        seed: 20261211,
      );
      final different = generator.generate(
        lexicon: lexicon,
        mode: GameMode.raids,
        seed: 99999,
      );

      expect(second.width, first.width);
      expect(second.height, first.height);
      expect(second.entries, equals(first.entries));
      expect(different.entries, isNot(equals(first.entries)));
    });

    test('records a reproducible seed when seed is omitted', () {
      final lexicon = buildRichChineseTestLexicon();
      final unseeded = generator.generate(
        lexicon: lexicon,
        mode: GameMode.trials,
      );
      expect(unseeded.seed, isNotNull);
      expect(validator.validatePuzzle(unseeded).isValid, isTrue);

      final replayed = generator.generate(
        lexicon: lexicon,
        mode: GameMode.trials,
        seed: unseeded.seed,
      );
      expect(replayed.entries, equals(unseeded.entries));
    });

    test('respects 25x25 bounds with long 12-to-15-character entries', () {
      final base = buildRichChineseTestLexicon();
      final longEntries = <LexiconEntry>[
        ...base.entries,
        const LexiconEntry(
          id: 'long_1',
          answer: '艾欧泽亚光之战士晓之血盟骑士团',
          clue: '超长十五字测试词条一',
          category: LexiconCategory.factionsOrganizations,
          difficulty: Difficulty.easy,
        ),
        const LexiconEntry(
          id: 'long_2',
          answer: '拉诺西亚利姆萨罗敏萨黑涡团总司令',
          clue: '超长十五字测试词条二',
          category: LexiconCategory.regionsLocations,
          difficulty: Difficulty.easy,
        ),
        const LexiconEntry(
          id: 'long_3',
          answer: '大迷宫巴哈姆特真源之章亚拉戈帝国',
          clue: '超长十五字测试词条三',
          category: LexiconCategory.dutiesPvp,
          difficulty: Difficulty.medium,
        ),
      ];
      final puzzle = generator.generate(
        lexicon: Lexicon(version: 1, entries: longEntries),
        mode: GameMode.savage,
        seed: 4242,
      );
      expect(validator.validatePuzzle(puzzle).isValid, isTrue);
      expect(puzzle.width, lessThanOrEqualTo(GameMode.maxGridDimension));
      expect(puzzle.height, lessThanOrEqualTo(GameMode.maxGridDimension));
    });

    test('reliably produces valid grids across multiple seeds and modes', () {
      final lexicon = buildRichChineseTestLexicon();

      for (var seed = 1; seed <= 15; seed++) {
        final mode = GameMode.randomModes[seed % GameMode.randomModes.length];
        final puzzle = generator.generate(
          lexicon: lexicon,
          mode: mode,
          seed: seed * 37,
        );
        final result = validator.validatePuzzle(puzzle);
        expect(
          result.isValid,
          isTrue,
          reason: 'seed=${seed * 37}, mode=${mode.name}: ${result.issues}',
        );
      }
    });

    test('rejects GameMode.dailyRoulette', () {
      final lexicon = buildRichChineseTestLexicon();
      expect(
        () => generator.generate(
          lexicon: lexicon,
          mode: GameMode.dailyRoulette,
          seed: 1,
        ),
        throwsArgumentError,
      );
    });

    test('fails cleanly when lexicon lacks entries for a required tier', () {
      final smallLexicon = Lexicon(
        version: 1,
        entries: const [
          LexiconEntry(
            id: 'e1',
            answer: '骑士',
            clue: '线索1',
            category: LexiconCategory.jobsClasses,
            difficulty: Difficulty.easy,
          ),
        ],
      );

      expect(
        () => generator.generate(
          lexicon: smallLexicon,
          mode: GameMode.hallOfTheNovice,
          seed: 1,
        ),
        throwsA(isA<PuzzleGenerationException>()),
      );
    });

    test('fails cleanly when entries share no characters at all', () {
      // 20 valid entries with completely disjoint characters cannot intersect.
      const distinctChars = '甲乙丙丁戊己庚辛壬癸子丑寅卯辰巳午未申酉戌亥金木水火土东西南北中上下左右前后天地玄黄';
      final entries = <LexiconEntry>[];
      for (var i = 0; i < 20; i++) {
        final answer = distinctChars.substring(i * 2, i * 2 + 2);
        entries.add(
          LexiconEntry(
            id: 'iso_$i',
            answer: answer,
            clue: '线索$i',
            category: LexiconCategory.loreTheTwelve,
            difficulty: i < 16 ? Difficulty.easy : Difficulty.medium,
          ),
        );
      }

      const fastGenerator = PuzzleGenerator(
        maxAttempts: 5,
        maxSearchNodesPerAttempt: 50,
      );

      expect(
        () => fastGenerator.generate(
          lexicon: Lexicon(version: 1, entries: entries),
          mode: GameMode.hallOfTheNovice,
          seed: 7,
        ),
        throwsA(isA<PuzzleGenerationException>()),
      );
    });

    test(
      'biases selection toward under-used entries when usageCounts is set',
      () {
        final lexicon = buildRichChineseTestLexicon();
        final baseline = generator.generate(
          lexicon: lexicon,
          mode: GameMode.raids,
          seed: 20261213,
        );
        final baselineIds = baseline.entries.map((e) => e.id!).toSet();

        // Penalize entries chosen in the baseline puzzle so the next generation
        // prefers entries with zero recorded usage.
        final usageCounts = <String, int>{
          for (final entry in lexicon.entries)
            entry.id: baselineIds.contains(entry.id) ? 5 : 0,
        };

        final balanced = generator.generate(
          lexicon: lexicon,
          mode: GameMode.raids,
          seed: 20261213,
          usageCounts: usageCounts,
        );
        expect(validator.validatePuzzle(balanced).isValid, isTrue);

        final balancedIds = balanced.entries.map((e) => e.id!).toSet();
        final overlap = balancedIds.intersection(baselineIds).length;
        expect(
          overlap,
          lessThan(GameMode.requiredEntryCount ~/ 2),
          reason: 'Expected usageCounts to shift selection away from over-used entries.',
        );
      },
    );

    test(
      'caps entries per category at 4 and avoids placing entries with shared tags',
      () {
        final base = buildRichChineseTestLexicon();
        // Assign shared cluster tags to closely related entries that share
        // characters and would otherwise intersect eagerly.
        final taggedEntries = base.entries.map((entry) {
          if (entry.answer.contains('亚历山大')) {
            return LexiconEntry(
              id: entry.id,
              answer: entry.answer,
              clue: entry.clue,
              category: entry.category,
              difficulty: entry.difficulty,
              tags: const ['亚历山大机神城', '亚历山大'],
            );
          }
          if (entry.answer.contains('巴哈姆特')) {
            return LexiconEntry(
              id: entry.id,
              answer: entry.answer,
              clue: entry.clue,
              category: entry.category,
              difficulty: entry.difficulty,
              tags: const ['巴哈姆特大迷宫', '巴哈姆特'],
            );
          }
          if (entry.answer.contains('水晶')) {
            return LexiconEntry(
              id: entry.id,
              answer: entry.answer,
              clue: entry.clue,
              category: entry.category,
              difficulty: entry.difficulty,
              tags: const ['水晶塔'],
            );
          }
          return entry;
        }).toList();

        final taggedLexicon = Lexicon(version: 1, entries: taggedEntries);

        for (var seed = 1; seed <= 10; seed++) {
          final puzzle = generator.generate(
            lexicon: taggedLexicon,
            mode: GameMode.raids,
            seed: seed * 101,
          );
          expect(validator.validatePuzzle(puzzle).isValid, isTrue);

          final categoryCounts = <LexiconCategory, int>{};
          final seenTags = <String>{};
          for (final entry in puzzle.entries) {
            categoryCounts[entry.category] =
                (categoryCounts[entry.category] ?? 0) + 1;
            for (final tag in entry.tags) {
              expect(
                seenTags.add(tag),
                isTrue,
                reason:
                    'seed=${seed * 101}: tag "$tag" repeated on ${entry.answer}',
              );
            }
          }

          for (final count in categoryCounts.values) {
            expect(count, lessThanOrEqualTo(generator.maxEntriesPerCategory));
          }
          expect(
            categoryCounts.length,
            greaterThanOrEqualTo(10),
            reason: 'Expected broad category coverage across the 20 entries.',
          );
        }
      },
    );
  });
}
