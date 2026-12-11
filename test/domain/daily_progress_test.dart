import 'package:ffxiv_crossword/domain/daily_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DailyProgress', () {
    test('formats and parses strict ISO local calendar dates', () {
      expect(DailyProgress.formatIsoDate(DateTime(2026, 12, 1)), '2026-12-01');
      expect(DailyProgress.formatIsoDate(DateTime(2026, 1, 9)), '2026-01-09');

      expect(DailyProgress.parseIsoDate('2026-12-11'), DateTime(2026, 12, 11));
      expect(DailyProgress.parseIsoDate('2028-02-29'), DateTime(2028, 2, 29));
      expect(DailyProgress.parseIsoDate('2026-02-29'), isNull);
      expect(DailyProgress.parseIsoDate('2026-02-30'), isNull);
      expect(DailyProgress.parseIsoDate('2026-12-1'), isNull);
      expect(DailyProgress.parseIsoDate('invalid'), isNull);
    });

    test('fromDateKeys filters invalid entries and deduplicates keys', () {
      final progress = DailyProgress.fromDateKeys(<String>[
        '2026-12-11',
        '2026-12-09',
        '2026-12-11',
        '2026-02-30',
        'not-a-date',
      ]);

      expect(progress.toSortedDateKeys(), <String>['2026-12-09', '2026-12-11']);
      expect(progress.isCompletedDateKey('2026-12-11'), isTrue);
      expect(progress.isCompletedDateKey('2026-12-10'), isFalse);
    });

    test('markCompleted is immutable and idempotent', () {
      final day1 = DateTime(2026, 12, 11, 18, 30);
      final once = DailyProgress.empty.markCompleted(day1);
      final twice = once.markCompleted(DateTime(2026, 12, 11, 23, 59));

      expect(DailyProgress.empty.completedDates, isEmpty);
      expect(once.isCompletedOn(day1), isTrue);
      expect(identical(once, twice), isTrue);
    });

    test('computes consecutive streak when today is completed', () {
      final today = DateTime(2026, 12, 11);

      expect(
        DailyProgress.fromDateKeys(<String>['2026-12-11']).currentStreak(today),
        1,
      );
      expect(
        DailyProgress.fromDateKeys(<String>[
          '2026-12-09',
          '2026-12-10',
          '2026-12-11',
        ]).currentStreak(today),
        3,
      );
      // Gap on 2026-12-09 breaks earlier chain.
      expect(
        DailyProgress.fromDateKeys(<String>[
          '2026-12-08',
          '2026-12-10',
          '2026-12-11',
        ]).currentStreak(today),
        2,
      );
    });

    test('preserves ongoing streak from yesterday before today is solved', () {
      final today = DateTime(2026, 12, 11);

      expect(DailyProgress.empty.currentStreak(today), 0);
      expect(
        DailyProgress.fromDateKeys(<String>['2026-12-10']).currentStreak(today),
        1,
      );
      expect(
        DailyProgress.fromDateKeys(<String>[
          '2026-12-08',
          '2026-12-09',
          '2026-12-10',
        ]).currentStreak(today),
        3,
      );
      // Missing yesterday resets active streak to 0.
      expect(
        DailyProgress.fromDateKeys(<String>['2026-12-09']).currentStreak(today),
        0,
      );
    });

    test('handles month, year, and leap-year calendar boundaries', () {
      final yearBoundary = DailyProgress.fromDateKeys(<String>[
        '2026-12-30',
        '2026-12-31',
        '2027-01-01',
      ]);
      expect(yearBoundary.currentStreak(DateTime(2027, 1, 1)), 3);

      final leapBoundary = DailyProgress.fromDateKeys(<String>[
        '2028-02-28',
        '2028-02-29',
        '2028-03-01',
      ]);
      expect(leapBoundary.currentStreak(DateTime(2028, 3, 1)), 3);
    });

    test('ignores future dates when computing streak relative to today', () {
      final progress = DailyProgress.fromDateKeys(<String>[
        '2026-12-10',
        '2026-12-11',
        '2026-12-12',
      ]);
      expect(progress.currentStreak(DateTime(2026, 12, 11)), 2);
    });
  });
}
