/// Pure-Dart Daily Roulette completion history and consecutive streak rules.
///
/// Contains zero Flutter imports so streak and date-key logic can be verified
/// with fast unit tests.
library;

/// Immutable record of calendar dates on which Daily Roulette was completed.
class DailyProgress {
  const DailyProgress._(this.completedDates);

  /// Empty completion history with no completed dates.
  static const DailyProgress empty = DailyProgress._(<String>{});

  static final RegExp _isoDatePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Unmodifiable set of canonical ISO local dates (`YYYY-MM-DD`).
  final Set<String> completedDates;

  /// Builds a [DailyProgress] from persisted date strings, ignoring malformed
  /// or invalid calendar dates and deduplicating entries.
  factory DailyProgress.fromDateKeys(Iterable<String> rawDates) {
    final valid = <String>{};
    for (final raw in rawDates) {
      final parsed = parseIsoDate(raw);
      if (parsed != null) {
        valid.add(formatIsoDate(parsed));
      }
    }
    if (valid.isEmpty) return empty;
    return DailyProgress._(Set<String>.unmodifiable(valid));
  }

  /// Formats [date] as an ISO local calendar date (`YYYY-MM-DD`).
  static String formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a strict `YYYY-MM-DD` calendar date, returning `null` for malformed
  /// strings or invalid calendar dates (such as `2026-02-30`).
  static DateTime? parseIsoDate(String raw) {
    final match = _isoDatePattern.firstMatch(raw);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;

    final parsed = DateTime(year, month, day);
    // Reject calendar rollovers such as February 30 becoming March 2.
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  /// Whether Daily Roulette was completed on [date]'s local calendar date.
  bool isCompletedOn(DateTime date) =>
      completedDates.contains(formatIsoDate(date));

  /// Whether Daily Roulette was completed on ISO date key [dateKey].
  bool isCompletedDateKey(String dateKey) => completedDates.contains(dateKey);

  /// Returns a [DailyProgress] including [date]'s local calendar date.
  DailyProgress markCompleted(DateTime date) {
    final key = formatIsoDate(date);
    if (completedDates.contains(key)) return this;
    return DailyProgress._(
      Set<String>.unmodifiable(<String>{...completedDates, key}),
    );
  }

  /// Computes the active consecutive Daily Roulette completion streak as of
  /// [today]'s local calendar date.
  ///
  /// Counts backward from [today] when today is completed, or from yesterday
  /// when today is not yet completed so an ongoing streak stays visible until
  /// a calendar day is missed.
  int currentStreak(DateTime today) {
    final todayDate = DateTime(today.year, today.month, today.day);
    var cursor = isCompletedOn(todayDate)
        ? todayDate
        : DateTime(todayDate.year, todayDate.month, todayDate.day - 1);

    var streak = 0;
    while (completedDates.contains(formatIsoDate(cursor))) {
      streak++;
      // Step by calendar day rather than Duration(days: 1) to stay DST-safe.
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  /// Returns all completed date keys sorted chronologically for persistence.
  List<String> toSortedDateKeys() {
    final sorted = completedDates.toList()..sort();
    return List<String>.unmodifiable(sorted);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DailyProgress) return false;
    return completedDates.length == other.completedDates.length &&
        completedDates.containsAll(other.completedDates);
  }

  @override
  int get hashCode => Object.hashAllUnordered(completedDates);
}
