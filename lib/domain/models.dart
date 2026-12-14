/// Core pure-Dart domain models for FFXIV Crossword.
///
/// This library contains zero Flutter imports so domain logic remains fast to
/// unit-test and decoupled from UI concerns.
library;

/// Familiarity-based difficulty tier for a lexicon entry.
enum Difficulty {
  easy('easy'),
  medium('medium'),
  hard('hard');

  const Difficulty(this.key);

  /// Canonical JSON key defined in `.agent/context/puzzle-schema.md`.
  final String key;

  /// Parses a canonical JSON difficulty key.
  static Difficulty fromKey(String key) {
    for (final value in values) {
      if (value.key == key) {
        return value;
      }
    }
    throw FormatException('Unknown difficulty key: "$key".');
  }
}

/// Canonical FFXIV lexicon categories defined in `.agent/context/lexicon-spec.md`.
enum LexiconCategory {
  regionsLocations('regions_locations'),
  npcNames('npc_names'),
  jobsClasses('jobs_classes'),
  actionsSkills('actions_skills'),
  dutiesPvp('duties_pvp'),
  bossNames('boss_names'),
  gameplaySystems('gameplay_systems'),
  factionsOrganizations('factions_organizations'),
  racesAlliedSocieties('races_allied_societies'),
  loreTheTwelve('lore_the_twelve'),
  mountsMinions('mounts_minions'),
  seasonalEvents('seasonal_events'),
  currenciesItems('currencies_items'),
  statusesMechanics('statuses_mechanics'),
  housing('housing'),
  equipmentGlamour('equipment_glamour'),
  questsChronicles('quests_chronicles'),
  craftingGathering('crafting_gathering'),
  socialCommunity('social_community'),
  goldSaucer('gold_saucer'),
  behindTheScenes('behind_the_scenes');

  const LexiconCategory(this.key);

  /// Canonical JSON key defined in `.agent/context/puzzle-schema.md`.
  final String key;

  /// Parses a canonical JSON category key.
  static LexiconCategory fromKey(String key) {
    for (final value in values) {
      if (value.key == key) {
        return value;
      }
    }
    throw FormatException('Unknown category key: "$key".');
  }
}

/// Orientation of a placed crossword entry.
enum Direction {
  across('across', 0, 1),
  down('down', 1, 0);

  const Direction(this.key, this.dRow, this.dCol);

  /// Canonical JSON key (`"across"` or `"down"`).
  final String key;

  /// Row increment per character step.
  final int dRow;

  /// Column increment per character step.
  final int dCol;

  /// The perpendicular direction.
  Direction get opposite =>
      this == Direction.across ? Direction.down : Direction.across;

  /// Parses a canonical JSON direction key.
  static Direction fromKey(String key) {
    for (final value in values) {
      if (value.key == key) {
        return value;
      }
    }
    throw FormatException('Unknown direction key: "$key".');
  }
}

/// Playable game modes and their fixed Easy:Medium:Hard word counts for a
/// 20-entry puzzle.
enum GameMode {
  dailyRoulette(isDaily: true, easyCount: 10, mediumCount: 6, hardCount: 4),
  hallOfTheNovice(isDaily: false, easyCount: 16, mediumCount: 4, hardCount: 0),
  trials(isDaily: false, easyCount: 12, mediumCount: 6, hardCount: 2),
  raids(isDaily: false, easyCount: 10, mediumCount: 6, hardCount: 4),
  savage(isDaily: false, easyCount: 6, mediumCount: 8, hardCount: 6),
  ultimate(isDaily: false, easyCount: 4, mediumCount: 6, hardCount: 10);

  const GameMode({
    required this.isDaily,
    required this.easyCount,
    required this.mediumCount,
    required this.hardCount,
  });

  /// Required total entries per puzzle.
  static const int requiredEntryCount = 20;

  /// Required entries per direction (10 Across, 10 Down).
  static const int requiredEntriesPerDirection = 10;

  /// Maximum allowed grid width and height.
  static const int maxGridDimension = 25;

  /// Maximum allowed connected components of placed entries.
  static const int maxConnectedComponents = 2;

  /// Minimum number of entries required in each connected component.
  static const int minEntriesPerComponent = 4;

  /// Minimum normalized answer length in Unicode scalar values.
  static const int minAnswerLength = 2;

  /// Maximum normalized answer length in Unicode scalar values.
  static const int maxAnswerLength = 15;

  /// Whether this mode uses pre-authored date-keyed daily puzzles.
  final bool isDaily;

  final int easyCount;
  final int mediumCount;
  final int hardCount;

  /// Required entry count for [difficulty] in this mode.
  int countFor(Difficulty difficulty) => switch (difficulty) {
    Difficulty.easy => easyCount,
    Difficulty.medium => mediumCount,
    Difficulty.hard => hardCount,
  };

  /// All runtime-generated random difficulty modes.
  static List<GameMode> get randomModes =>
      values.where((mode) => !mode.isDaily).toList(growable: false);
}

/// Immutable 0-based grid coordinate `(row, col)`.
class GridPoint implements Comparable<GridPoint> {
  const GridPoint(this.row, this.col);

  final int row;
  final int col;

  /// Returns the coordinate offset by [steps] along [direction].
  GridPoint step(Direction direction, [int steps = 1]) =>
      GridPoint(row + direction.dRow * steps, col + direction.dCol * steps);

  @override
  int compareTo(GridPoint other) {
    final rowCmp = row.compareTo(other.row);
    return rowCmp != 0 ? rowCmp : col.compareTo(other.col);
  }

  @override
  bool operator ==(Object other) =>
      other is GridPoint && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row, $col)';
}

/// Splits [text] into single Unicode scalar value strings so supplementary-plane
/// CJK characters are treated as one grid cell rather than two UTF-16 units.
List<String> splitUnicodeChars(String text) =>
    text.runes.map(String.fromCharCode).toList(growable: false);

// Matches whitespace and ASCII/CJK/Unicode punctuation that must be stripped
// from normalized lexicon answers.
final RegExp _punctuationAndWhitespacePattern = RegExp(
  r'[\s\p{P}\p{S}]',
  unicode: true,
);

/// Strips all whitespace, punctuation, and symbol characters from [raw].
String normalizeAnswer(String raw) =>
    raw.replaceAll(_punctuationAndWhitespacePattern, '');

/// Returns true if [answer] is non-empty, contains no stripped characters, and
/// has length within `[GameMode.minAnswerLength, GameMode.maxAnswerLength]`.
bool isNormalizedAnswer(String answer) {
  if (answer != normalizeAnswer(answer)) {
    return false;
  }
  final length = answer.runes.length;
  return length >= GameMode.minAnswerLength &&
      length <= GameMode.maxAnswerLength;
}

/// A single FFXIV lexicon entry from `assets/lexicon.json`.
class LexiconEntry {
  const LexiconEntry({
    required this.id,
    required this.answer,
    required this.clue,
    required this.category,
    required this.difficulty,
    this.tags = const <String>[],
  });

  /// Maximum number of keyword tags permitted on a single lexicon entry.
  static const int maxTags = 5;

  final String id;
  final String answer;
  final String clue;
  final LexiconCategory category;
  final Difficulty difficulty;

  /// Up to [maxTags] reusable keyword tags describing this entry's theme or
  /// domain associations.
  final List<String> tags;

  /// Unicode scalar characters of [answer].
  List<String> get characters => splitUnicodeChars(answer);

  /// Length of [answer] in Unicode scalar values.
  int get length => answer.runes.length;

  @override
  bool operator ==(Object other) =>
      other is LexiconEntry &&
      other.id == id &&
      other.answer == answer &&
      other.clue == clue &&
      other.category == category &&
      other.difficulty == difficulty &&
      _stringListsEqual(other.tags, tags);

  @override
  int get hashCode =>
      Object.hash(id, answer, clue, category, difficulty, Object.hashAll(tags));
}

/// Collection of FFXIV lexicon entries matching `assets/lexicon.json`.
class Lexicon {
  Lexicon({required this.version, required List<LexiconEntry> entries})
    : entries = List<LexiconEntry>.unmodifiable(entries);

  final int version;
  final List<LexiconEntry> entries;

  late final Map<String, LexiconEntry> _entriesById = _buildEntriesById();

  Map<String, LexiconEntry> _buildEntriesById() {
    final map = <String, LexiconEntry>{};
    for (final entry in entries) {
      map.putIfAbsent(entry.id, () => entry);
    }
    return Map<String, LexiconEntry>.unmodifiable(map);
  }

  /// Returns the lexicon entry with [id], or `null` if not present.
  LexiconEntry? findById(String id) => _entriesById[id];

  /// Returns entries matching [difficulty].
  List<LexiconEntry> byDifficulty(Difficulty difficulty) => entries
      .where((entry) => entry.difficulty == difficulty)
      .toList(growable: false);

  /// Returns entries matching [category].
  List<LexiconEntry> byCategory(LexiconCategory category) => entries
      .where((entry) => entry.category == category)
      .toList(growable: false);
}

/// A crossword entry placed at `(row, col)` in [direction] with a 1-based clue
/// [number].
class PlacedEntry {
  PlacedEntry({
    this.id,
    required this.number,
    required this.direction,
    required this.row,
    required this.col,
    required this.answer,
    required this.clue,
    required this.category,
    required this.difficulty,
    List<String> tags = const <String>[],
  }) : tags = List<String>.unmodifiable(tags),
       characters = splitUnicodeChars(answer);

  /// Optional stable lexicon entry ID (`assets/lexicon.json`), present on
  /// entries resolved from `daily_puzzles.json` or generated from a [Lexicon].
  final String? id;
  final int number;
  final Direction direction;
  final int row;
  final int col;
  final String answer;
  final String clue;
  final LexiconCategory category;
  final Difficulty difficulty;

  /// Reusable keyword tags inherited from the source [LexiconEntry].
  final List<String> tags;

  /// Pre-split Unicode scalar characters of [answer].
  final List<String> characters;

  /// Number of grid cells occupied by this entry.
  int get length => characters.length;

  /// Starting grid coordinate.
  GridPoint get start => GridPoint(row, col);

  /// Ending grid coordinate (inclusive).
  GridPoint get end => start.step(direction, length - 1);

  /// Coordinate of the character at [index].
  GridPoint cellAt(int index) => start.step(direction, index);

  /// Ordered coordinates occupied by this entry.
  List<GridPoint> get cells =>
      List<GridPoint>.generate(length, cellAt, growable: false);

  /// Returns the character index of [point] within this entry, or `-1` if this
  /// entry does not cover [point].
  int indexOfCell(GridPoint point) {
    if (direction == Direction.across) {
      if (point.row != row) return -1;
      final index = point.col - col;
      return (index >= 0 && index < length) ? index : -1;
    } else {
      if (point.col != col) return -1;
      final index = point.row - row;
      return (index >= 0 && index < length) ? index : -1;
    }
  }

  /// Creates a copy of this entry with an updated [id], [number], or origin.
  PlacedEntry copyWith({String? id, int? number, int? row, int? col}) =>
      PlacedEntry(
        id: id ?? this.id,
        number: number ?? this.number,
        direction: direction,
        row: row ?? this.row,
        col: col ?? this.col,
        answer: answer,
        clue: clue,
        category: category,
        difficulty: difficulty,
        tags: tags,
      );

  @override
  bool operator ==(Object other) =>
      other is PlacedEntry &&
      other.id == id &&
      other.number == number &&
      other.direction == direction &&
      other.row == row &&
      other.col == col &&
      other.answer == answer &&
      other.clue == clue &&
      other.category == category &&
      other.difficulty == difficulty &&
      _stringListsEqual(other.tags, tags);

  @override
  int get hashCode => Object.hash(
    id,
    number,
    direction,
    row,
    col,
    answer,
    clue,
    category,
    difficulty,
    Object.hashAll(tags),
  );
}

bool _stringListsEqual(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Computes canonical 1-based row-major clue numbers for unique starting
/// coordinates across [starts].
Map<GridPoint, int> assignClueNumbers(Iterable<GridPoint> starts) {
  final uniqueStarts = starts.toSet().toList()..sort();
  final numbers = <GridPoint, int>{};
  for (var i = 0; i < uniqueStarts.length; i++) {
    numbers[uniqueStarts[i]] = i + 1;
  }
  return Map<GridPoint, int>.unmodifiable(numbers);
}

/// A crossword puzzle containing placed entries within a `width x height` grid.
///
/// Construction does not reject invalid layouts so [PuzzleValidator] can report
/// all schema and grid invariant violations on parsed or authored puzzles.
class CrosswordPuzzle {
  CrosswordPuzzle({
    required this.width,
    required this.height,
    required List<PlacedEntry> entries,
    required this.mode,
    this.date,
    this.seed,
  }) : entries = List<PlacedEntry>.unmodifiable(entries);

  final int width;
  final int height;
  final List<PlacedEntry> entries;
  final GameMode mode;

  /// ISO calendar date (`YYYY-MM-DD`) for Daily Roulette puzzles.
  final String? date;

  /// Random seed used by the runtime generator, if generated at runtime.
  final int? seed;

  late final List<PlacedEntry> acrossEntries = List<PlacedEntry>.unmodifiable(
    entries.where((e) => e.direction == Direction.across).toList()
      ..sort((a, b) => a.number.compareTo(b.number)),
  );

  late final List<PlacedEntry> downEntries = List<PlacedEntry>.unmodifiable(
    entries.where((e) => e.direction == Direction.down).toList()
      ..sort((a, b) => a.number.compareTo(b.number)),
  );

  /// Expected character at each playable cell.
  ///
  /// For valid puzzles, overlapping Across/Down entries agree on every shared
  /// cell. If an invalid puzzle has conflicting overlaps, the first entry wins.
  late final Map<GridPoint, String> solutionCells = _buildSolutionCells();

  /// Map from entry start coordinates to their assigned clue number.
  late final Map<GridPoint, int> clueNumbers = _buildClueNumbers();

  Map<GridPoint, String> _buildSolutionCells() {
    final map = <GridPoint, String>{};
    for (final entry in entries) {
      for (var i = 0; i < entry.length; i++) {
        map.putIfAbsent(entry.cellAt(i), () => entry.characters[i]);
      }
    }
    return Map<GridPoint, String>.unmodifiable(map);
  }

  Map<GridPoint, int> _buildClueNumbers() {
    final map = <GridPoint, int>{};
    for (final entry in entries) {
      map.putIfAbsent(entry.start, () => entry.number);
    }
    return Map<GridPoint, int>.unmodifiable(map);
  }

  /// Total number of unique playable cells in the grid.
  int get playableCellCount => solutionCells.length;

  /// Returns true if `(row, col)` is covered by at least one entry.
  bool isPlayable(int row, int col) =>
      solutionCells.containsKey(GridPoint(row, col));

  /// Returns true if [point] is covered by at least one entry.
  bool isPlayablePoint(GridPoint point) => solutionCells.containsKey(point);

  /// Returns all placed entries covering [point].
  List<PlacedEntry> entriesAt(GridPoint point) => entries
      .where((entry) => entry.indexOfCell(point) != -1)
      .toList(growable: false);

  /// Returns the placed entry in [direction] covering [point], if any.
  PlacedEntry? entryAt(GridPoint point, Direction direction) {
    for (final entry in entries) {
      if (entry.direction == direction && entry.indexOfCell(point) != -1) {
        return entry;
      }
    }
    return null;
  }
}

/// Collection of pre-authored Daily Roulette puzzles matching
/// `assets/daily_puzzles.json`.
class DailyPuzzleBundle {
  DailyPuzzleBundle({
    required this.version,
    required List<CrosswordPuzzle> puzzles,
  }) : puzzles = List<CrosswordPuzzle>.unmodifiable(puzzles);

  final int version;
  final List<CrosswordPuzzle> puzzles;

  /// Finds the daily puzzle for ISO date [date] (`YYYY-MM-DD`), or `null`.
  CrosswordPuzzle? findByDate(String date) {
    for (final puzzle in puzzles) {
      if (puzzle.date == date) {
        return puzzle;
      }
    }
    return null;
  }
}
