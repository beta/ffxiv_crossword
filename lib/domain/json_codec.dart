/// JSON serialization and parsing for `lexicon.json` and `daily_puzzles.json`
/// schemas defined in `.agent/context/puzzle-schema.md`.
library;

import 'dart:convert';

import 'models.dart';
import 'puzzle_validator.dart';

/// Parses a `lexicon.json` string into a [Lexicon].
///
/// Throws [FormatException] on malformed JSON, unsupported schema versions,
/// missing fields, wrong types, or invalid enum keys.
Lexicon decodeLexiconJson(String source) {
  final decoded = _decodeObject(source, 'lexicon');
  return lexiconFromJson(decoded);
}

/// Serializes [lexicon] into a `lexicon.json` string.
String encodeLexiconJson(Lexicon lexicon, {bool pretty = false}) =>
    _encodeObject(lexiconToJson(lexicon), pretty: pretty);

/// Parses a decoded `lexicon.json` object into a [Lexicon].
Lexicon lexiconFromJson(Map<String, dynamic> json) {
  final version = _requireInt(json, 'version', 'lexicon');
  if (version != PuzzleValidator.supportedSchemaVersion) {
    throw FormatException(
      'Unsupported lexicon schema version $version '
      '(expected ${PuzzleValidator.supportedSchemaVersion}).',
    );
  }
  final rawEntries = _requireList(json, 'entries', 'lexicon');
  final entries = <LexiconEntry>[
    for (var i = 0; i < rawEntries.length; i++)
      lexiconEntryFromJson(
        _requireMapElement(rawEntries[i], 'lexicon.entries[$i]'),
      ),
  ];
  return Lexicon(version: version, entries: entries);
}

/// Converts [lexicon] to a JSON-encodable map matching `lexicon.json`.
Map<String, dynamic> lexiconToJson(Lexicon lexicon) => <String, dynamic>{
  'version': lexicon.version,
  'entries': lexicon.entries.map(lexiconEntryToJson).toList(growable: false),
};

/// Parses a single lexicon entry map.
LexiconEntry lexiconEntryFromJson(Map<String, dynamic> json) {
  const ctx = 'lexicon entry';
  return LexiconEntry(
    id: _requireString(json, 'id', ctx),
    answer: _requireString(json, 'answer', ctx),
    clue: _requireString(json, 'clue', ctx),
    category: LexiconCategory.fromKey(_requireString(json, 'category', ctx)),
    difficulty: Difficulty.fromKey(_requireString(json, 'difficulty', ctx)),
    tags: _requireStringList(json, 'tags', ctx),
  );
}

/// Converts [entry] to a JSON-encodable map.
Map<String, dynamic> lexiconEntryToJson(LexiconEntry entry) =>
    <String, dynamic>{
      'id': entry.id,
      'answer': entry.answer,
      'clue': entry.clue,
      'category': entry.category.key,
      'difficulty': entry.difficulty.key,
      'tags': entry.tags,
    };

/// Parses a `daily_puzzles.json` string into a [DailyPuzzleBundle], resolving
/// each entry's `id` against [lexicon].
///
/// Throws [FormatException] on malformed JSON, unsupported schema versions,
/// missing fields, wrong types, invalid enum keys, or unknown lexicon IDs.
DailyPuzzleBundle decodeDailyPuzzlesJson(
  String source, {
  required Lexicon lexicon,
}) {
  final decoded = _decodeObject(source, 'daily_puzzles');
  return dailyPuzzleBundleFromJson(decoded, lexicon: lexicon);
}

/// Serializes [bundle] into a `daily_puzzles.json` string.
String encodeDailyPuzzlesJson(
  DailyPuzzleBundle bundle, {
  bool pretty = false,
}) => _encodeObject(dailyPuzzleBundleToJson(bundle), pretty: pretty);

/// Parses a decoded `daily_puzzles.json` object into a [DailyPuzzleBundle],
/// resolving each placed entry's `id` against [lexicon].
DailyPuzzleBundle dailyPuzzleBundleFromJson(
  Map<String, dynamic> json, {
  required Lexicon lexicon,
}) {
  final version = _requireInt(json, 'version', 'daily_puzzles');
  if (version != PuzzleValidator.supportedSchemaVersion) {
    throw FormatException(
      'Unsupported daily puzzles schema version $version '
      '(expected ${PuzzleValidator.supportedSchemaVersion}).',
    );
  }
  final rawPuzzles = _requireList(json, 'puzzles', 'daily_puzzles');
  final puzzles = <CrosswordPuzzle>[
    for (var i = 0; i < rawPuzzles.length; i++)
      dailyPuzzleFromJson(
        _requireMapElement(rawPuzzles[i], 'daily_puzzles.puzzles[$i]'),
        lexicon: lexicon,
      ),
  ];
  return DailyPuzzleBundle(version: version, puzzles: puzzles);
}

/// Converts [bundle] to a JSON-encodable map matching `daily_puzzles.json`.
Map<String, dynamic> dailyPuzzleBundleToJson(DailyPuzzleBundle bundle) =>
    <String, dynamic>{
      'version': bundle.version,
      'puzzles': bundle.puzzles.map(dailyPuzzleToJson).toList(growable: false),
    };

/// Parses a single puzzle object from `daily_puzzles.json`, resolving each
/// entry's `id` against [lexicon].
CrosswordPuzzle dailyPuzzleFromJson(
  Map<String, dynamic> json, {
  required Lexicon lexicon,
}) {
  const ctx = 'daily puzzle';
  final date = _requireString(json, 'date', ctx);
  final width = _requireInt(json, 'width', ctx);
  final height = _requireInt(json, 'height', ctx);
  final rawEntries = _requireList(json, 'entries', ctx);
  final entries = <PlacedEntry>[
    for (var i = 0; i < rawEntries.length; i++)
      placedEntryFromJson(
        _requireMapElement(rawEntries[i], '$ctx.entries[$i]'),
        lexicon: lexicon,
      ),
  ];

  return CrosswordPuzzle(
    width: width,
    height: height,
    entries: entries,
    mode: GameMode.dailyRoulette,
    date: date,
  );
}

/// Converts a Daily Roulette [puzzle] to a JSON-encodable map.
///
/// Throws [ArgumentError] if [puzzle.date] is `null` or any entry lacks a
/// lexicon `id`.
Map<String, dynamic> dailyPuzzleToJson(CrosswordPuzzle puzzle) {
  final date = puzzle.date;
  if (date == null) {
    throw ArgumentError.value(
      puzzle,
      'puzzle',
      'Cannot serialize a puzzle without a date to daily_puzzles.json.',
    );
  }
  return <String, dynamic>{
    'date': date,
    'width': puzzle.width,
    'height': puzzle.height,
    'entries': puzzle.entries.map(placedEntryToJson).toList(growable: false),
  };
}

/// Parses a single placed entry object from `daily_puzzles.json`, resolving
/// `answer`, `clue`, `category`, and `difficulty` from [lexicon] by `id`.
PlacedEntry placedEntryFromJson(
  Map<String, dynamic> json, {
  required Lexicon lexicon,
}) {
  const ctx = 'placed entry';
  final id = _requireString(json, 'id', ctx);
  final lexiconEntry = lexicon.findById(id);
  if (lexiconEntry == null) {
    throw FormatException('Unknown lexicon entry ID "$id" in $ctx.');
  }
  return PlacedEntry(
    id: lexiconEntry.id,
    number: _requireInt(json, 'number', ctx),
    direction: Direction.fromKey(_requireString(json, 'direction', ctx)),
    row: _requireInt(json, 'row', ctx),
    col: _requireInt(json, 'col', ctx),
    answer: lexiconEntry.answer,
    clue: lexiconEntry.clue,
    category: lexiconEntry.category,
    difficulty: lexiconEntry.difficulty,
    tags: lexiconEntry.tags,
  );
}

/// Converts [entry] to a JSON-encodable map referencing its lexicon [id].
///
/// Throws [ArgumentError] if [entry.id] is `null` or empty.
Map<String, dynamic> placedEntryToJson(PlacedEntry entry) {
  final id = entry.id;
  if (id == null || id.isEmpty) {
    throw ArgumentError.value(
      entry,
      'entry',
      'Cannot serialize a placed entry without a lexicon id to '
          'daily_puzzles.json.',
    );
  }
  return <String, dynamic>{
    'number': entry.number,
    'direction': entry.direction.key,
    'row': entry.row,
    'col': entry.col,
    'id': id,
  };
}

Map<String, dynamic> _decodeObject(String source, String context) {
  final dynamic decoded = jsonDecode(source);
  if (decoded is! Map<String, dynamic>) {
    throw FormatException('Expected top-level JSON object for $context.');
  }
  return decoded;
}

String _encodeObject(Map<String, dynamic> data, {required bool pretty}) {
  if (pretty) {
    return const JsonEncoder.withIndent('  ').convert(data);
  }
  return jsonEncode(data);
}

Map<String, dynamic> _requireMapElement(Object? value, String context) {
  if (value is! Map<String, dynamic>) {
    throw FormatException('Expected JSON object at $context.');
  }
  return value;
}

String _requireString(Map<String, dynamic> json, String key, String context) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Expected string field "$key" in $context.');
  }
  return value;
}

int _requireInt(Map<String, dynamic> json, String key, String context) {
  final value = json[key];
  if (value is! int) {
    throw FormatException('Expected integer field "$key" in $context.');
  }
  return value;
}

List<dynamic> _requireList(
  Map<String, dynamic> json,
  String key,
  String context,
) {
  final value = json[key];
  if (value is! List<dynamic>) {
    throw FormatException('Expected array field "$key" in $context.');
  }
  return value;
}

List<String> _requireStringList(
  Map<String, dynamic> json,
  String key,
  String context,
) {
  final rawList = _requireList(json, key, context);
  final result = <String>[];
  for (var i = 0; i < rawList.length; i++) {
    final item = rawList[i];
    if (item is! String) {
      throw FormatException(
        'Expected string element at "$key[$i]" in $context.',
      );
    }
    result.add(item);
  }
  return List<String>.unmodifiable(result);
}
