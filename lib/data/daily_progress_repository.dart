/// Persistent storage for Daily Roulette completion history via
/// `shared_preferences`.
library;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/daily_progress.dart';

/// SharedPreferences key storing sorted ISO (`YYYY-MM-DD`) completion dates.
const String dailyCompletedDatesPrefsKey = 'daily_completed_dates';

/// Reads and writes Daily Roulette completion dates in [SharedPreferences].
class DailyProgressRepository {
  DailyProgressRepository({
    Future<SharedPreferences> Function()? preferencesProvider,
    DateTime Function()? clock,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance,
       _clock = clock ?? DateTime.now;

  final Future<SharedPreferences> Function() _preferencesProvider;
  final DateTime Function() _clock;

  SharedPreferences? _prefs;
  DailyProgress _progress = DailyProgress.empty;
  bool _isLoaded = false;
  Future<DailyProgress>? _loadFuture;

  /// Whether completion history has been loaded from persistent storage.
  bool get isLoaded => _isLoaded;

  /// Cached completion history (empty until [ensureLoaded] completes).
  DailyProgress get progress => _progress;

  /// Current local timestamp from the configured clock.
  DateTime now() => _clock();

  /// Current local ISO calendar date (`YYYY-MM-DD`).
  String get todayKey => DailyProgress.formatIsoDate(_clock());

  /// Whether today's Daily Roulette is recorded as completed.
  bool get isTodayCompleted => _progress.isCompletedOn(_clock());

  /// Active consecutive Daily Roulette completion streak as of today.
  int get currentStreak => _progress.currentStreak(_clock());

  /// Loads completion history from [SharedPreferences] once. Concurrent
  /// callers share a single in-flight read.
  Future<DailyProgress> ensureLoaded() {
    if (_isLoaded) return Future<DailyProgress>.value(_progress);
    return _loadFuture ??= _load().whenComplete(() {
      _loadFuture = null;
    });
  }

  Future<DailyProgress> _load() async {
    try {
      final prefs = _prefs ??= await _preferencesProvider();
      final rawDates = prefs.getStringList(dailyCompletedDatesPrefsKey);
      if (rawDates != null) {
        _progress = DailyProgress.fromDateKeys(<String>[
          ...rawDates,
          ..._progress.completedDates,
        ]);
      }
    } on MissingPluginException {
      // Allow widget tests without mocked SharedPreferences channels to keep
      // working with in-memory progress for the current session.
    }
    _isLoaded = true;
    return _progress;
  }

  /// Records today's Daily Roulette as completed and persists the updated
  /// history to [SharedPreferences].
  Future<DailyProgress> markTodayCompleted() => markCompleted(_clock());

  /// Records [date]'s local calendar date as completed and persists the
  /// updated history to [SharedPreferences].
  Future<DailyProgress> markCompleted(DateTime date) async {
    await ensureLoaded();
    _progress = _progress.markCompleted(date);
    try {
      final prefs = _prefs ??= await _preferencesProvider();
      await prefs.setStringList(
        dailyCompletedDatesPrefsKey,
        _progress.toSortedDateKeys(),
      );
    } on MissingPluginException {
      // Retain in-memory progress when the platform plugin is unavailable.
    }
    return _progress;
  }
}
