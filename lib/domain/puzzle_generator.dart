/// Deterministic runtime crossword generator for random difficulty modes.
library;

import 'dart:math';

import 'models.dart';

/// Thrown when [PuzzleGenerator] cannot assemble a valid 20-entry puzzle from
/// the provided lexicon within its search budget.
class PuzzleGenerationException implements Exception {
  const PuzzleGenerationException(this.message);

  final String message;

  @override
  String toString() => 'PuzzleGenerationException: $message';
}

/// Seedable crossword generator producing valid 20-entry (10 Across, 10 Down)
/// connected grids within 25x25 bounds for any random [GameMode].
class PuzzleGenerator {
  const PuzzleGenerator({
    this.maxAttempts = 40,
    this.maxSearchNodesPerAttempt = 250,
    this.maxBranchingFactor = 12,
    this.maxBucketScan = 40,
    this.maxEntriesPerCategory = 4,
  });

  /// Number of randomized backtracking restarts before failing.
  final int maxAttempts;

  /// Backtracking node budget per restart attempt.
  final int maxSearchNodesPerAttempt;

  /// Maximum candidate placements explored at each search depth.
  final int maxBranchingFactor;

  /// Maximum unused entries inspected per `(difficulty, character)` bucket at a
  /// single anchor cell; keeps generation fast on large lexicons while staying
  /// exhaustive on small ones.
  final int maxBucketScan;

  /// Hard upper bound on how many entries from the same [LexiconCategory] may
  /// appear on a single generated board.
  final int maxEntriesPerCategory;

  /// Generates a valid [CrosswordPuzzle] for a random [mode].
  ///
  /// Supply [seed] for deterministic, reproducible layouts. When omitted, a
  /// random seed is chosen and recorded on the returned puzzle.
  ///
  /// Supply [usageCounts] (keyed by lexicon entry ID) to bias starter and
  /// candidate selection toward under-used entries within each difficulty tier
  /// when generating multi-puzzle batches.
  ///
  /// Throws [ArgumentError] if [mode] is [GameMode.dailyRoulette], and
  /// [PuzzleGenerationException] if no valid layout can be found.
  CrosswordPuzzle generate({
    required Lexicon lexicon,
    required GameMode mode,
    int? seed,
    Map<String, int>? usageCounts,
  }) {
    if (mode.isDaily) {
      throw ArgumentError.value(
        mode,
        'mode',
        'Daily Roulette puzzles are pre-authored and cannot be generated at '
            'runtime.',
      );
    }

    final resolvedSeed = seed ?? Random().nextInt(0x7fffffff);
    final rng = Random(resolvedSeed);

    final pool = _preparePool(lexicon, mode);
    final excessUsageByIndex = usageCounts == null
        ? null
        : _buildExcessUsageByIndex(pool.entries, usageCounts);
    final charIndex = _buildCharIndex(pool.entries, excessUsageByIndex);
    final charFrequency = _buildCharFrequency(pool.entries);

    // Pre-rank starter candidates so depth 0 begins with an eligible word that
    // can cross other words (and is under-used when usageCounts is provided).
    final starterIndices = <int>[];
    for (var i = 0; i < pool.entries.length; i++) {
      if (mode.countFor(pool.entries[i].entry.difficulty) > 0) {
        starterIndices.add(i);
      }
    }
    if (excessUsageByIndex != null) {
      final connectable = starterIndices
          .where((i) => _connectivityScore(pool.entries[i], charFrequency) > 0)
          .toList();
      if (connectable.isNotEmpty) {
        starterIndices
          ..clear()
          ..addAll(connectable);
      }
      starterIndices.sort((a, b) {
        final usageCmp = excessUsageByIndex[a].compareTo(excessUsageByIndex[b]);
        if (usageCmp != 0) return usageCmp;
        final scoreCmp = _connectivityScore(
          pool.entries[b],
          charFrequency,
        ).compareTo(_connectivityScore(pool.entries[a], charFrequency));
        return scoreCmp != 0 ? scoreCmp : a.compareTo(b);
      });
    } else {
      starterIndices.sort((a, b) {
        final scoreCmp = _connectivityScore(
          pool.entries[b],
          charFrequency,
        ).compareTo(_connectivityScore(pool.entries[a], charFrequency));
        return scoreCmp != 0 ? scoreCmp : a.compareTo(b);
      });
    }

    final topStarterPoolSize = min(
      starterIndices.length,
      max(12, starterIndices.length ~/ 2),
    );
    var lowUsageStarterPoolSize = topStarterPoolSize;
    if (excessUsageByIndex != null && starterIndices.isNotEmpty) {
      final minExcess = excessUsageByIndex[starterIndices.first];
      var minExcessCount = 0;
      while (minExcessCount < starterIndices.length &&
          excessUsageByIndex[starterIndices[minExcessCount]] == minExcess) {
        minExcessCount++;
      }
      lowUsageStarterPoolSize = min(
        starterIndices.length,
        max(12, minExcessCount),
      );
    }

    // Strictly forbid any shared tag across placed entries during the first
    // half of attempts; fall back to heavy tag-overlap penalties on the
    // remaining attempts so scarce tiers (e.g., Hard in Ultimate mode) still
    // reliably produce valid connected boards.
    final strictTagAttemptLimit = max(1, maxAttempts ~/ 2);

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final forbidTagOverlap = attempt < strictTagAttemptLimit;
      final starterPoolSize =
          excessUsageByIndex != null && attempt < maxAttempts ~/ 2
          ? lowUsageStarterPoolSize
          : topStarterPoolSize;
      final starterIndex = starterIndices[rng.nextInt(starterPoolSize)];
      final starter = pool.entries[starterIndex];
      final initialDirection = rng.nextBool()
          ? Direction.across
          : Direction.down;

      final state = _SearchState(
        mode: mode,
        availableByDifficulty: Map<Difficulty, int>.from(
          pool.countsByDifficulty,
        ),
      );
      state.place(starter, initialDirection, 0, 0);

      final budget = _SearchBudget(maxSearchNodesPerAttempt);
      if (_search(
        state: state,
        entries: pool.entries,
        charIndex: charIndex,
        charFrequency: charFrequency,
        excessUsageByIndex: excessUsageByIndex,
        forbidTagOverlap: forbidTagOverlap,
        rng: rng,
        budget: budget,
      )) {
        return _buildPuzzle(
          placements: state.placements,
          mode: mode,
          seed: resolvedSeed,
        );
      }
    }

    throw PuzzleGenerationException(
      'Unable to generate a valid 20-entry ${mode.name} puzzle within '
      '$maxAttempts attempts (seed=$resolvedSeed).',
    );
  }

  _PreparedPool _preparePool(Lexicon lexicon, GameMode mode) {
    final entries = <_IndexedEntry>[];
    final seenAnswers = <String>{};
    final countsByDifficulty = <Difficulty, int>{
      Difficulty.easy: 0,
      Difficulty.medium: 0,
      Difficulty.hard: 0,
    };

    for (final entry in lexicon.entries) {
      if (mode.countFor(entry.difficulty) == 0) continue;
      if (!isNormalizedAnswer(entry.answer)) continue;
      if (entry.clue.trim().isEmpty) continue;
      if (!seenAnswers.add(entry.answer)) continue;

      entries.add(
        _IndexedEntry(
          index: entries.length,
          entry: entry,
          chars: entry.characters,
        ),
      );
      countsByDifficulty[entry.difficulty] =
          countsByDifficulty[entry.difficulty]! + 1;
    }

    for (final difficulty in Difficulty.values) {
      final needed = mode.countFor(difficulty);
      final available = countsByDifficulty[difficulty]!;
      if (available < needed) {
        throw PuzzleGenerationException(
          'Insufficient ${difficulty.key} lexicon entries for ${mode.name}: '
          'need $needed, found $available.',
        );
      }
    }

    return _PreparedPool(
      entries: entries,
      countsByDifficulty: countsByDifficulty,
    );
  }

  /// Computes per-entry usage above the minimum usage within the same
  /// difficulty tier so cross-tier frequency differences (e.g. smaller Hard
  /// pools) do not distort difficulty balancing.
  List<int> _buildExcessUsageByIndex(
    List<_IndexedEntry> entries,
    Map<String, int> usageCounts,
  ) {
    final minByDifficulty = <Difficulty, int>{};
    for (final indexed in entries) {
      final count = usageCounts[indexed.entry.id] ?? 0;
      final diff = indexed.entry.difficulty;
      final currentMin = minByDifficulty[diff];
      if (currentMin == null || count < currentMin) {
        minByDifficulty[diff] = count;
      }
    }
    return List<int>.generate(entries.length, (i) {
      final entry = entries[i].entry;
      final count = usageCounts[entry.id] ?? 0;
      return count - (minByDifficulty[entry.difficulty] ?? 0);
    }, growable: false);
  }

  Map<(Difficulty, String), List<_CharOccurrence>> _buildCharIndex(
    List<_IndexedEntry> entries,
    List<int>? excessUsageByIndex,
  ) {
    final index = <(Difficulty, String), List<_CharOccurrence>>{};
    for (final indexed in entries) {
      final difficulty = indexed.entry.difficulty;
      for (var i = 0; i < indexed.chars.length; i++) {
        final key = (difficulty, indexed.chars[i]);
        index
            .putIfAbsent(key, () => <_CharOccurrence>[])
            .add(_CharOccurrence(indexed, i));
      }
    }
    if (excessUsageByIndex != null) {
      for (final bucket in index.values) {
        bucket.sort((a, b) {
          final usageCmp = excessUsageByIndex[a.indexed.index].compareTo(
            excessUsageByIndex[b.indexed.index],
          );
          if (usageCmp != 0) return usageCmp;
          final indexCmp = a.indexed.index.compareTo(b.indexed.index);
          return indexCmp != 0 ? indexCmp : a.charIndex.compareTo(b.charIndex);
        });
      }
    }
    return index;
  }

  Map<String, int> _buildCharFrequency(List<_IndexedEntry> entries) {
    final freq = <String, int>{};
    for (final indexed in entries) {
      // Count distinct entries containing each character rather than repeated
      // occurrences inside one word.
      for (final char in indexed.chars.toSet()) {
        freq[char] = (freq[char] ?? 0) + 1;
      }
    }
    return freq;
  }

  int _connectivityScore(
    _IndexedEntry indexed,
    Map<String, int> charFrequency,
  ) {
    var score = 0;
    for (final char in indexed.chars) {
      final count = (charFrequency[char] ?? 1) - 1;
      score += min(count, 10);
    }
    return score;
  }

  bool _search({
    required _SearchState state,
    required List<_IndexedEntry> entries,
    required Map<(Difficulty, String), List<_CharOccurrence>> charIndex,
    required Map<String, int> charFrequency,
    required List<int>? excessUsageByIndex,
    required bool forbidTagOverlap,
    required Random rng,
    required _SearchBudget budget,
  }) {
    if (state.placements.length == GameMode.requiredEntryCount) {
      return true;
    }
    if (!budget.consume()) {
      return false;
    }

    final candidates = _collectCandidates(
      state: state,
      charIndex: charIndex,
      charFrequency: charFrequency,
      excessUsageByIndex: excessUsageByIndex,
      forbidTagOverlap: forbidTagOverlap,
      rng: rng,
    );
    if (candidates.isEmpty) {
      return false;
    }

    candidates.sort((a, b) {
      final scoreCmp = b.score.compareTo(a.score);
      if (scoreCmp != 0) return scoreCmp;
      final indexCmp = a.indexed.index.compareTo(b.indexed.index);
      if (indexCmp != 0) return indexCmp;
      final dirCmp = a.direction.index.compareTo(b.direction.index);
      if (dirCmp != 0) return dirCmp;
      final rowCmp = a.row.compareTo(b.row);
      if (rowCmp != 0) return rowCmp;
      return a.col.compareTo(b.col);
    });

    // Limit placements tried per distinct word so backtracking explores diverse
    // words instead of getting trapped in equivalent positions of one word.
    final triedPerEntry = <int, int>{};
    var explored = 0;

    for (final candidate in candidates) {
      if (explored >= maxBranchingFactor) break;
      final countForEntry = triedPerEntry[candidate.indexed.index] ?? 0;
      if (countForEntry >= 2) continue;
      triedPerEntry[candidate.indexed.index] = countForEntry + 1;
      explored++;

      final undo = state.place(
        candidate.indexed,
        candidate.direction,
        candidate.row,
        candidate.col,
      );
      if (_search(
        state: state,
        entries: entries,
        charIndex: charIndex,
        charFrequency: charFrequency,
        excessUsageByIndex: excessUsageByIndex,
        forbidTagOverlap: forbidTagOverlap,
        rng: rng,
        budget: budget,
      )) {
        return true;
      }
      state.undo(undo);
    }

    return false;
  }

  List<_CandidatePlacement> _collectCandidates({
    required _SearchState state,
    required Map<(Difficulty, String), List<_CharOccurrence>> charIndex,
    required Map<String, int> charFrequency,
    required List<int>? excessUsageByIndex,
    required bool forbidTagOverlap,
    required Random rng,
  }) {
    final neededDifficulties = <Difficulty>[
      for (final d in Difficulty.values)
        if (state.remainingNeed[d]! > 0) d,
    ];
    final allowedDirections = <Direction>[
      if (state.acrossCount < GameMode.requiredEntriesPerDirection)
        Direction.across,
      if (state.downCount < GameMode.requiredEntriesPerDirection)
        Direction.down,
    ];

    final candidates = <_CandidatePlacement>[];
    final seenPlacements = <(int, Direction, int, int)>{};

    for (final direction in allowedDirections) {
      // Only cells belonging strictly to the opposite direction can serve as
      // anchors for a new entry in [direction].
      final anchorSource = direction == Direction.across
          ? state.downCells
          : state.acrossCells;
      final sameDirectionCells = direction == Direction.across
          ? state.acrossCells
          : state.downCells;

      for (final anchor in anchorSource) {
        if (sameDirectionCells.contains(anchor)) continue;
        final anchorChar = state.cells[anchor]!;

        for (final difficulty in neededDifficulties) {
          final bucket = charIndex[(difficulty, anchorChar)];
          if (bucket == null || bucket.isEmpty) continue;

          final bucketLen = bucket.length;
          // Buckets are pre-sorted by excess usage when usage balancing is
          // active, so start at index 0 to inspect least-used entries first.
          final startOffset =
              excessUsageByIndex == null && bucketLen > maxBucketScan
              ? rng.nextInt(bucketLen)
              : 0;
          var inspected = 0;

          for (var step = 0; step < bucketLen; step++) {
            final occurrence = bucket[(startOffset + step) % bucketLen];
            final indexed = occurrence.indexed;
            if (state.usedEntryIndices.contains(indexed.index)) continue;
            if (state.categoryCount(indexed.entry.category) >=
                maxEntriesPerCategory) {
              continue;
            }
            if (forbidTagOverlap && state.hasOverlappingTag(indexed.entry)) {
              continue;
            }

            inspected++;
            final startRow = anchor.row - direction.dRow * occurrence.charIndex;
            final startCol = anchor.col - direction.dCol * occurrence.charIndex;

            final key = (indexed.index, direction, startRow, startCol);
            if (!seenPlacements.add(key)) {
              if (inspected >= maxBucketScan) break;
              continue;
            }

            final score = _evaluatePlacement(
              state: state,
              indexed: indexed,
              direction: direction,
              startRow: startRow,
              startCol: startCol,
              charFrequency: charFrequency,
              excessUsage: excessUsageByIndex?[indexed.index] ?? 0,
              forbidTagOverlap: forbidTagOverlap,
              rng: rng,
            );
            if (score != null) {
              candidates.add(
                _CandidatePlacement(
                  indexed: indexed,
                  direction: direction,
                  row: startRow,
                  col: startCol,
                  score: score,
                ),
              );
            }

            if (inspected >= maxBucketScan) break;
          }
        }
      }
    }

    return candidates;
  }

  /// Validates placing [indexed] at `(startRow, startCol)` in [direction]
  /// against all incremental crossword invariants and returns a heuristic
  /// priority score, or `null` if invalid.
  double? _evaluatePlacement({
    required _SearchState state,
    required _IndexedEntry indexed,
    required Direction direction,
    required int startRow,
    required int startCol,
    required Map<String, int> charFrequency,
    required int excessUsage,
    required bool forbidTagOverlap,
    required Random rng,
  }) {
    final categoryCount = state.categoryCount(indexed.entry.category);
    if (categoryCount >= maxEntriesPerCategory) {
      return null;
    }
    final tagOverlapCount = state.countOverlappingTags(indexed.entry);
    if (forbidTagOverlap && tagOverlapCount > 0) {
      return null;
    }

    final chars = indexed.chars;
    final length = chars.length;
    final endRow = startRow + direction.dRow * (length - 1);
    final endCol = startCol + direction.dCol * (length - 1);

    final newMinRow = min(state.minRow, startRow);
    final newMaxRow = max(state.maxRow, endRow);
    final newMinCol = min(state.minCol, startCol);
    final newMaxCol = max(state.maxCol, endCol);

    final newHeight = newMaxRow - newMinRow + 1;
    final newWidth = newMaxCol - newMinCol + 1;
    if (newHeight > GameMode.maxGridDimension ||
        newWidth > GameMode.maxGridDimension) {
      return null;
    }

    // Cells immediately before start and after end must be unoccupied.
    final beforeStart = GridPoint(
      startRow - direction.dRow,
      startCol - direction.dCol,
    );
    if (state.cells.containsKey(beforeStart)) return null;

    final afterEnd = GridPoint(
      endRow + direction.dRow,
      endCol + direction.dCol,
    );
    if (state.cells.containsKey(afterEnd)) return null;

    final sameDirCells = direction == Direction.across
        ? state.acrossCells
        : state.downCells;
    final perp = direction.opposite;

    var intersections = 0;
    var addedOpenConnectivity = 0;

    for (var i = 0; i < length; i++) {
      final point = GridPoint(
        startRow + direction.dRow * i,
        startCol + direction.dCol * i,
      );
      final existing = state.cells[point];

      if (existing != null) {
        if (existing != chars[i]) return null;
        if (sameDirCells.contains(point)) return null;
        intersections++;
      } else {
        // Newly written cells must not touch any occupied cell orthogonally
        // along the perpendicular axis; this preserves the maximal-run
        // invariant at every step.
        final sideA = point.step(perp, -1);
        final sideB = point.step(perp, 1);
        if (state.cells.containsKey(sideA) || state.cells.containsKey(sideB)) {
          return null;
        }
        addedOpenConnectivity += min((charFrequency[chars[i]] ?? 1) - 1, 8);
      }
    }

    if (intersections == 0) return null;

    final oldHeight = state.maxRow - state.minRow + 1;
    final oldWidth = state.maxCol - state.minCol + 1;
    final areaExpansion = (newWidth - oldWidth) + (newHeight - oldHeight);
    final aspectPenalty = (newWidth - newHeight).abs() * 0.25;

    final difficulty = indexed.entry.difficulty;
    final remainingNeed = state.remainingNeed[difficulty]!;
    final remainingAvailable = max(1, state.availableByDifficulty[difficulty]!);
    final scarcityBonus = (remainingNeed / remainingAvailable) * 40.0;

    final thisDirCount = direction == Direction.across
        ? state.acrossCount
        : state.downCount;
    final otherDirCount = direction == Direction.across
        ? state.downCount
        : state.acrossCount;
    final balanceBonus = thisDirCount < otherDirCount ? 2.5 : 0.0;

    // Strongly favor covering unseen categories and progressively penalize
    // repeated categories (hard-capped at maxEntriesPerCategory above).
    final categoryDiversityScore = switch (categoryCount) {
      0 => 18.0,
      1 => -6.0,
      2 => -22.0,
      _ => -42.0,
    };

    // In fallback mode (when forbidTagOverlap is false), penalize any
    // candidate sharing tags with already-placed entries while still letting
    // scarce difficulty tiers compete for branching slots.
    final tagOverlapPenalty = tagOverlapCount * 24.0;

    // Cap the excess-usage penalty so a single low-connectivity outlier in a
    // small difficulty tier (e.g., Hard) cannot produce an unbounded penalty
    // that starves connectable entries in that tier out of the branching factor.
    final usagePenalty = min(excessUsage, 4) * 5.0;

    return intersections * 12.0 -
        areaExpansion * 1.4 -
        aspectPenalty +
        scarcityBonus +
        balanceBonus +
        categoryDiversityScore -
        tagOverlapPenalty +
        addedOpenConnectivity * 0.35 -
        usagePenalty +
        rng.nextDouble() * 3.0;
  }

  CrosswordPuzzle _buildPuzzle({
    required List<_PendingPlacement> placements,
    required GameMode mode,
    required int seed,
  }) {
    var minRow = placements.first.row;
    var maxRow = placements.first.endRow;
    var minCol = placements.first.col;
    var maxCol = placements.first.endCol;

    for (final p in placements) {
      if (p.row < minRow) minRow = p.row;
      if (p.endRow > maxRow) maxRow = p.endRow;
      if (p.col < minCol) minCol = p.col;
      if (p.endCol > maxCol) maxCol = p.endCol;
    }

    final width = maxCol - minCol + 1;
    final height = maxRow - minRow + 1;

    final normalizedStarts = placements.map(
      (p) => GridPoint(p.row - minRow, p.col - minCol),
    );
    final clueNumbers = assignClueNumbers(normalizedStarts);

    final placedEntries = placements.map((p) {
      final normRow = p.row - minRow;
      final normCol = p.col - minCol;
      final number = clueNumbers[GridPoint(normRow, normCol)]!;
      final entry = p.indexed.entry;
      return PlacedEntry(
        id: entry.id,
        number: number,
        direction: p.direction,
        row: normRow,
        col: normCol,
        answer: entry.answer,
        clue: entry.clue,
        category: entry.category,
        difficulty: entry.difficulty,
        tags: entry.tags,
      );
    }).toList();

    placedEntries.sort((a, b) {
      final numCmp = a.number.compareTo(b.number);
      if (numCmp != 0) return numCmp;
      return a.direction.index.compareTo(b.direction.index);
    });

    return CrosswordPuzzle(
      width: width,
      height: height,
      entries: placedEntries,
      mode: mode,
      seed: seed,
    );
  }
}

class _PreparedPool {
  const _PreparedPool({
    required this.entries,
    required this.countsByDifficulty,
  });

  final List<_IndexedEntry> entries;
  final Map<Difficulty, int> countsByDifficulty;
}

class _IndexedEntry {
  const _IndexedEntry({
    required this.index,
    required this.entry,
    required this.chars,
  });

  final int index;
  final LexiconEntry entry;
  final List<String> chars;
}

class _CharOccurrence {
  const _CharOccurrence(this.indexed, this.charIndex);

  final _IndexedEntry indexed;
  final int charIndex;
}

class _CandidatePlacement {
  const _CandidatePlacement({
    required this.indexed,
    required this.direction,
    required this.row,
    required this.col,
    required this.score,
  });

  final _IndexedEntry indexed;
  final Direction direction;
  final int row;
  final int col;
  final double score;
}

class _PendingPlacement {
  const _PendingPlacement({
    required this.indexed,
    required this.direction,
    required this.row,
    required this.col,
  });

  final _IndexedEntry indexed;
  final Direction direction;
  final int row;
  final int col;

  int get endRow => row + direction.dRow * (indexed.chars.length - 1);
  int get endCol => col + direction.dCol * (indexed.chars.length - 1);
}

class _UndoRecord {
  const _UndoRecord({
    required this.indexed,
    required this.direction,
    required this.addedCells,
    required this.addedDirectionCells,
    required this.prevMinRow,
    required this.prevMaxRow,
    required this.prevMinCol,
    required this.prevMaxCol,
  });

  final _IndexedEntry indexed;
  final Direction direction;
  final List<GridPoint> addedCells;
  final List<GridPoint> addedDirectionCells;
  final int prevMinRow;
  final int prevMaxRow;
  final int prevMinCol;
  final int prevMaxCol;
}

class _SearchBudget {
  _SearchBudget(this.remaining);

  int remaining;

  bool consume() {
    if (remaining <= 0) return false;
    remaining--;
    return true;
  }
}

class _SearchState {
  _SearchState({required GameMode mode, required this.availableByDifficulty})
    : remainingNeed = <Difficulty, int>{
        Difficulty.easy: mode.easyCount,
        Difficulty.medium: mode.mediumCount,
        Difficulty.hard: mode.hardCount,
      };

  final Map<GridPoint, String> cells = <GridPoint, String>{};
  final Set<GridPoint> acrossCells = <GridPoint>{};
  final Set<GridPoint> downCells = <GridPoint>{};
  final List<_PendingPlacement> placements = <_PendingPlacement>[];
  final Set<int> usedEntryIndices = <int>{};
  final Map<Difficulty, int> remainingNeed;
  final Map<Difficulty, int> availableByDifficulty;
  final Map<LexiconCategory, int> categoryCounts = <LexiconCategory, int>{};
  final Map<String, int> tagCounts = <String, int>{};

  int acrossCount = 0;
  int downCount = 0;
  int minRow = 0;
  int maxRow = 0;
  int minCol = 0;
  int maxCol = 0;

  int categoryCount(LexiconCategory category) => categoryCounts[category] ?? 0;

  bool hasOverlappingTag(LexiconEntry entry) {
    for (final tag in entry.tags) {
      if ((tagCounts[tag] ?? 0) > 0) {
        return true;
      }
    }
    return false;
  }

  int countOverlappingTags(LexiconEntry entry) {
    var overlap = 0;
    for (final tag in entry.tags) {
      if ((tagCounts[tag] ?? 0) > 0) {
        overlap++;
      }
    }
    return overlap;
  }

  _UndoRecord place(
    _IndexedEntry indexed,
    Direction direction,
    int startRow,
    int startCol,
  ) {
    final prevMinRow = minRow;
    final prevMaxRow = maxRow;
    final prevMinCol = minCol;
    final prevMaxCol = maxCol;

    final chars = indexed.chars;
    final endRow = startRow + direction.dRow * (chars.length - 1);
    final endCol = startCol + direction.dCol * (chars.length - 1);

    if (placements.isEmpty) {
      minRow = startRow;
      maxRow = endRow;
      minCol = startCol;
      maxCol = endCol;
    } else {
      if (startRow < minRow) minRow = startRow;
      if (endRow > maxRow) maxRow = endRow;
      if (startCol < minCol) minCol = startCol;
      if (endCol > maxCol) maxCol = endCol;
    }

    final dirSet = direction == Direction.across ? acrossCells : downCells;
    final addedCells = <GridPoint>[];
    final addedDirectionCells = <GridPoint>[];

    for (var i = 0; i < chars.length; i++) {
      final point = GridPoint(
        startRow + direction.dRow * i,
        startCol + direction.dCol * i,
      );
      if (!cells.containsKey(point)) {
        cells[point] = chars[i];
        addedCells.add(point);
      }
      if (dirSet.add(point)) {
        addedDirectionCells.add(point);
      }
    }

    placements.add(
      _PendingPlacement(
        indexed: indexed,
        direction: direction,
        row: startRow,
        col: startCol,
      ),
    );
    usedEntryIndices.add(indexed.index);
    if (direction == Direction.across) {
      acrossCount++;
    } else {
      downCount++;
    }

    final diff = indexed.entry.difficulty;
    remainingNeed[diff] = remainingNeed[diff]! - 1;
    availableByDifficulty[diff] = availableByDifficulty[diff]! - 1;
    final cat = indexed.entry.category;
    categoryCounts[cat] = (categoryCounts[cat] ?? 0) + 1;
    for (final tag in indexed.entry.tags) {
      tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
    }

    return _UndoRecord(
      indexed: indexed,
      direction: direction,
      addedCells: addedCells,
      addedDirectionCells: addedDirectionCells,
      prevMinRow: prevMinRow,
      prevMaxRow: prevMaxRow,
      prevMinCol: prevMinCol,
      prevMaxCol: prevMaxCol,
    );
  }

  void undo(_UndoRecord record) {
    placements.removeLast();
    usedEntryIndices.remove(record.indexed.index);

    if (record.direction == Direction.across) {
      acrossCount--;
    } else {
      downCount--;
    }

    final diff = record.indexed.entry.difficulty;
    remainingNeed[diff] = remainingNeed[diff]! + 1;
    availableByDifficulty[diff] = availableByDifficulty[diff]! + 1;
    final cat = record.indexed.entry.category;
    final nextCatCount = (categoryCounts[cat] ?? 1) - 1;
    if (nextCatCount <= 0) {
      categoryCounts.remove(cat);
    } else {
      categoryCounts[cat] = nextCatCount;
    }
    for (final tag in record.indexed.entry.tags) {
      final nextTagCount = (tagCounts[tag] ?? 1) - 1;
      if (nextTagCount <= 0) {
        tagCounts.remove(tag);
      } else {
        tagCounts[tag] = nextTagCount;
      }
    }

    final dirSet = record.direction == Direction.across
        ? acrossCells
        : downCells;
    for (final point in record.addedDirectionCells) {
      dirSet.remove(point);
    }
    for (final point in record.addedCells) {
      cells.remove(point);
    }

    minRow = record.prevMinRow;
    maxRow = record.prevMaxRow;
    minCol = record.prevMinCol;
    maxCol = record.prevMaxCol;
  }
}
