import 'package:ffxiv_crossword/data/daily_progress_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DailyProgressRepository', () {
    test('loads empty progress when SharedPreferences has no record', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final repo = DailyProgressRepository(clock: () => DateTime(2026, 12, 11));

      expect(repo.isLoaded, isFalse);
      await repo.ensureLoaded();

      expect(repo.isLoaded, isTrue);
      expect(repo.isTodayCompleted, isFalse);
      expect(repo.currentStreak, 0);
    });

    test('persists today completion and reloads across instances', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        dailyCompletedDatesPrefsKey: <String>['2026-12-09', '2026-12-10'],
      });

      final repo = DailyProgressRepository(clock: () => DateTime(2026, 12, 11));
      await repo.ensureLoaded();
      expect(repo.isTodayCompleted, isFalse);
      expect(repo.currentStreak, 2);

      await repo.markTodayCompleted();
      expect(repo.isTodayCompleted, isTrue);
      expect(repo.currentStreak, 3);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(dailyCompletedDatesPrefsKey), <String>[
        '2026-12-09',
        '2026-12-10',
        '2026-12-11',
      ]);

      // A fresh repository instance reads back the persisted completion.
      final reloaded = DailyProgressRepository(
        clock: () => DateTime(2026, 12, 11),
      );
      await reloaded.ensureLoaded();
      expect(reloaded.isTodayCompleted, isTrue);
      expect(reloaded.currentStreak, 3);
    });

    test(
      'merges existing stored history if markTodayCompleted runs before load',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          dailyCompletedDatesPrefsKey: <String>['2026-12-10'],
        });

        final repo = DailyProgressRepository(
          clock: () => DateTime(2026, 12, 11),
        );
        await repo.markTodayCompleted();

        expect(repo.isLoaded, isTrue);
        expect(repo.isTodayCompleted, isTrue);
        expect(repo.currentStreak, 2);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getStringList(dailyCompletedDatesPrefsKey), <String>[
          '2026-12-10',
          '2026-12-11',
        ]);
      },
    );

    test(
      'falls back to in-memory tracking on MissingPluginException',
      () async {
        final repo = DailyProgressRepository(
          preferencesProvider: () => Future<SharedPreferences>.error(
            MissingPluginException('no plugin'),
          ),
          clock: () => DateTime(2026, 12, 11),
        );

        await repo.ensureLoaded();
        expect(repo.isLoaded, isTrue);
        expect(repo.isTodayCompleted, isFalse);

        await repo.markTodayCompleted();
        expect(repo.isTodayCompleted, isTrue);
        expect(repo.currentStreak, 1);
      },
    );
  });
}
