/// Pure-Dart data model and JSON codec for `ffxiv_crossword`'s `lexicon.json`.
library;

import 'dart:convert';

/// Supported difficulty levels for lexicon entries.
enum LexiconDifficulty {
  easy('easy', '简单'),
  medium('medium', '中等'),
  hard('hard', '困难');

  const LexiconDifficulty(this.key, this.labelZh);

  /// Canonical JSON key stored in `lexicon.json`.
  final String key;

  /// Simplified Chinese display label.
  final String labelZh;

  /// Parses a canonical JSON difficulty key.
  static LexiconDifficulty fromKey(String key) {
    for (final value in values) {
      if (value.key == key) {
        return value;
      }
    }
    throw FormatException('Unknown difficulty key: "$key".');
  }
}

/// Simplified Chinese labels for the 14 canonical `ffxiv_crossword` categories.
const Map<String, String> canonicalCategoryLabelsZh = <String, String>{
  'regions_locations': '地区与地点',
  'npc_names': '角色与NPC',
  'jobs_classes': '职业',
  'actions_skills': '技能',
  'duties_pvp': '副本与PvP',
  'boss_names': '首领与Boss',
  'gameplay_systems': '玩法系统',
  'factions_organizations': '势力与组织',
  'races_allied_societies': '种族与友好部族',
  'lore_the_twelve': '世界观与十二神',
  'mounts_minions': '坐骑与宠物',
  'seasonal_events': '季节活动',
  'currencies_items': '货币与道具',
  'statuses_mechanics': '状态与机制',
};

/// Returns the Simplified Chinese display label for [categoryKey], falling back
/// to the raw key when an unrecognized category is encountered.
String categoryDisplayLabel(String categoryKey) =>
    canonicalCategoryLabelsZh[categoryKey] ?? categoryKey;

/// A single entry in `lexicon.json`.
class LexiconEntry {
  const LexiconEntry({
    required this.id,
    required this.answer,
    required this.clue,
    required this.category,
    required this.difficulty,
    this.tags = const <String>[],
  });

  final String id;
  final String answer;
  final String clue;
  final String category;
  final LexiconDifficulty difficulty;
  final List<String> tags;

  /// Returns a copy with updated editable fields.
  LexiconEntry copyWith({
    String? answer,
    String? clue,
    LexiconDifficulty? difficulty,
    List<String>? tags,
  }) => LexiconEntry(
    id: id,
    answer: answer ?? this.answer,
    clue: clue ?? this.clue,
    category: category,
    difficulty: difficulty ?? this.difficulty,
    tags: tags ?? this.tags,
  );

  /// Parses a single JSON object from `entries`.
  factory LexiconEntry.fromJson(Map<String, dynamic> json, {int? index}) {
    final context = index == null ? 'lexicon entry' : 'entries[$index]';
    return LexiconEntry(
      id: _requireString(json, 'id', context),
      answer: _requireString(json, 'answer', context),
      clue: _requireString(json, 'clue', context),
      category: _requireString(json, 'category', context),
      difficulty: LexiconDifficulty.fromKey(
        _requireString(json, 'difficulty', context),
      ),
      tags: _optionalStringList(json, 'tags', context),
    );
  }

  /// Serializes this entry to a JSON-encodable map matching `lexicon.json`.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'answer': answer,
    'clue': clue,
    'category': category,
    'difficulty': difficulty.key,
    'tags': tags,
  };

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

/// Top-level `lexicon.json` document.
class LexiconDocument {
  LexiconDocument({required this.version, required List<LexiconEntry> entries})
    : entries = List<LexiconEntry>.unmodifiable(entries);

  final int version;
  final List<LexiconEntry> entries;

  /// Parses a `lexicon.json` source string.
  ///
  /// Throws [FormatException] when the JSON syntax or schema is invalid.
  static LexiconDocument decodeJson(String source) {
    final dynamic decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected top-level JSON object.');
    }

    final rawVersion = decoded['version'];
    if (rawVersion is! int) {
      throw const FormatException('Expected integer field "version".');
    }

    final rawEntries = decoded['entries'];
    if (rawEntries is! List<dynamic>) {
      throw const FormatException('Expected array field "entries".');
    }

    final entries = <LexiconEntry>[];
    for (var i = 0; i < rawEntries.length; i++) {
      final item = rawEntries[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('Expected JSON object at entries[$i].');
      }
      entries.add(LexiconEntry.fromJson(item, index: i));
    }

    return LexiconDocument(version: rawVersion, entries: entries);
  }

  /// Serializes this document to formatted JSON matching `assets/lexicon.json`.
  String encodeJson({bool pretty = true}) {
    final map = <String, dynamic>{
      'version': version,
      'entries': entries.map((entry) => entry.toJson()).toList(growable: false),
    };
    if (pretty) {
      return const JsonEncoder.withIndent('  ').convert(map);
    }
    return jsonEncode(map);
  }

  /// Returns a copy with [entries] replaced.
  LexiconDocument copyWith({List<LexiconEntry>? entries}) =>
      LexiconDocument(version: version, entries: entries ?? this.entries);
}

String _requireString(Map<String, dynamic> json, String key, String context) {
  final value = json[key];
  if (value is! String) {
    throw FormatException('Expected string field "$key" in $context.');
  }
  return value;
}

List<String> _optionalStringList(
  Map<String, dynamic> json,
  String key,
  String context,
) {
  if (!json.containsKey(key) || json[key] == null) {
    return const <String>[];
  }
  final value = json[key];
  if (value is! List<dynamic>) {
    throw FormatException('Expected array field "$key" in $context.');
  }
  final result = <String>[];
  for (var i = 0; i < value.length; i++) {
    final item = value[i];
    if (item is! String) {
      throw FormatException(
        'Expected string element at "$key[$i]" in $context.',
      );
    }
    result.add(item);
  }
  return List<String>.unmodifiable(result);
}

bool _stringListsEqual(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
