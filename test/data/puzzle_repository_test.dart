import 'package:ffxiv_crossword/data/puzzle_repository.dart';
import 'package:ffxiv_crossword/domain/models.dart';
import 'package:ffxiv_crossword/domain/puzzle_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Bundled FFXIV assets', () {
    test(
      'lexicon.json passes domain validation and covers all 21 categories',
      () async {
        const validator = PuzzleValidator();
        final repo = PuzzleRepository();
        final lexicon = await repo.loadLexicon();

        final result = validator.validateLexicon(lexicon);
        expect(
          result.isValid,
          isTrue,
          reason: 'Lexicon validation failed: ${result.issues}',
        );
        expect(lexicon.entries.length, greaterThanOrEqualTo(300));

        for (final category in LexiconCategory.values) {
          expect(
            lexicon.byCategory(category),
            isNotEmpty,
            reason: 'Expected entries in category ${category.key}.',
          );
        }

        for (final entry in lexicon.entries) {
          expect(
            entry.clue.contains(entry.answer),
            isFalse,
            reason: 'Clue for ${entry.id} must not leak exact answer.',
          );
          expect(
            entry.tags,
            isNotEmpty,
            reason: 'Entry ${entry.id} must define at least one tag.',
          );
          expect(
            entry.tags.length,
            lessThanOrEqualTo(LexiconEntry.maxTags),
            reason: 'Entry ${entry.id} exceeds ${LexiconEntry.maxTags} tags.',
          );
        }
      },
    );

    test('daily_puzzles.json passes domain bundle validation', () async {
      const validator = PuzzleValidator();
      final repo = PuzzleRepository();
      final bundle = await repo.loadDailyBundle();

      final result = validator.validateDailyBundle(bundle);
      expect(
        result.isValid,
        isTrue,
        reason: 'Daily bundle validation failed: ${result.issues}',
      );
      expect(bundle.puzzles.length, 212);
      expect(bundle.findByDate('2026-12-01'), isNotNull);
      expect(bundle.findByDate('2027-06-30'), isNotNull);
    });
  });

  group('PuzzleRepository', () {
    test('loads validator-passing puzzles for all six game modes', () async {
      const validator = PuzzleValidator();
      final repo = PuzzleRepository(clock: () => DateTime(2026, 12, 11));

      for (final mode in GameMode.values) {
        final puzzle = await repo.loadPuzzle(mode, seed: 101);
        final result = validator.validatePuzzle(puzzle);
        expect(
          result.isValid,
          isTrue,
          reason: 'Expected valid ${mode.name} puzzle, got: ${result.issues}',
        );
        if (mode.isDaily) {
          expect(puzzle.date, '2026-12-11');
        } else {
          final categoryCounts = <LexiconCategory, int>{};
          final seenTags = <String>{};
          var tagRepeats = 0;
          for (final entry in puzzle.entries) {
            categoryCounts[entry.category] =
                (categoryCounts[entry.category] ?? 0) + 1;
            for (final tag in entry.tags) {
              if (!seenTags.add(tag)) {
                tagRepeats++;
              }
            }
          }
          for (final count in categoryCounts.values) {
            expect(count, lessThanOrEqualTo(4));
          }
          expect(categoryCounts.length, greaterThanOrEqualTo(10));
          if (mode != GameMode.ultimate) {
            expect(
              tagRepeats,
              0,
              reason: '${mode.name} should avoid repeated tags.',
            );
          }
        }
      }

      expect(repo.isLoaded, isTrue);
    });

    test('resolves today and fallback daily dates cleanly', () async {
      final repoToday = PuzzleRepository(clock: () => DateTime(2026, 12, 11));
      final todayPuzzle = await repoToday.loadPuzzle(GameMode.dailyRoulette);
      expect(todayPuzzle.date, '2026-12-11');

      final repoFuture = PuzzleRepository(clock: () => DateTime(2028, 1, 15));
      final latestFallback = await repoFuture.loadPuzzle(
        GameMode.dailyRoulette,
      );
      expect(latestFallback.date, '2027-06-30');

      final repoPast = PuzzleRepository(clock: () => DateTime(2025, 1, 1));
      final earliestFallback = await repoPast.loadPuzzle(
        GameMode.dailyRoulette,
      );
      expect(earliestFallback.date, '2026-12-01');
    });
  });
}
