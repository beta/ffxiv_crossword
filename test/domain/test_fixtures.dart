/// Shared pure-Dart test fixtures for `test/domain/`.
library;

import 'package:ffxiv_crossword/domain/models.dart';

/// Builds a guaranteed valid 20-entry (10 Across, 10 Down) 19x9 crossword
/// puzzle matching [mode]'s difficulty counts.
CrosswordPuzzle buildValidTestPuzzle({
  GameMode mode = GameMode.raids,
  String? date,
}) {
  const width = 19;
  const height = 9;

  // Pool of distinct Simplified Chinese characters for deterministic cell fills.
  const chars = [
    '艾',
    '欧',
    '泽',
    '亚',
    '利',
    '姆',
    '萨',
    '罗',
    '敏',
    '格',
    '里',
    '达',
    '尼',
    '乌',
    '尔',
    '伊',
    '修',
    '加',
    '德',
    '海',
    '森',
    '沙',
    '光',
    '暗',
    '晓',
    '血',
    '盟',
    '骑',
    '士',
    '战',
    '魔',
    '导',
    '龙',
    '神',
    '圣',
    '剑',
    '风',
    '火',
    '冰',
    '雷',
    '水',
    '土',
    '星',
    '月',
    '日',
    '天',
    '地',
    '玄',
    '黄',
    '宇',
  ];

  String cellChar(int r, int c) => chars[(r * 7 + c * 3) % chars.length];

  final specs = <(Direction dir, int row, int col, int len)>[
    // 10 Across entries on even rows 0, 2, 4, 6, 8 (bridged across col 10).
    (Direction.across, 0, 0, 11),
    (Direction.across, 0, 12, 7),
    (Direction.across, 2, 0, 9),
    (Direction.across, 2, 10, 9),
    (Direction.across, 4, 0, 9),
    (Direction.across, 4, 10, 9),
    (Direction.across, 6, 0, 9),
    (Direction.across, 6, 10, 9),
    (Direction.across, 8, 0, 9),
    (Direction.across, 8, 10, 9),
    // 10 Down entries on even cols 0, 2, ..., 18 spanning rows 0..8.
    for (var col = 0; col <= 18; col += 2) (Direction.down, 0, col, 9),
  ];

  final difficulties = <Difficulty>[
    ...List<Difficulty>.filled(mode.easyCount, Difficulty.easy),
    ...List<Difficulty>.filled(mode.mediumCount, Difficulty.medium),
    ...List<Difficulty>.filled(mode.hardCount, Difficulty.hard),
  ];

  final numbers = assignClueNumbers(
    specs.map((spec) => GridPoint(spec.$2, spec.$3)),
  );

  final entries = <PlacedEntry>[];
  for (var i = 0; i < specs.length; i++) {
    final (dir, row, col, len) = specs[i];
    final buffer = StringBuffer();
    for (var k = 0; k < len; k++) {
      buffer.write(cellChar(row + dir.dRow * k, col + dir.dCol * k));
    }
    entries.add(
      PlacedEntry(
        id: 'test_$i',
        number: numbers[GridPoint(row, col)]!,
        direction: dir,
        row: row,
        col: col,
        answer: buffer.toString(),
        clue: '测试线索$i',
        category: LexiconCategory.values[i % LexiconCategory.values.length],
        difficulty: difficulties[i],
      ),
    );
  }

  entries.sort((a, b) {
    final numCmp = a.number.compareTo(b.number);
    if (numCmp != 0) return numCmp;
    return a.direction.index.compareTo(b.direction.index);
  });

  return CrosswordPuzzle(
    width: width,
    height: height,
    entries: entries,
    mode: mode,
    date: date ?? (mode.isDaily ? '2026-12-11' : null),
  );
}

/// Builds a [Lexicon] containing every [PlacedEntry] in [puzzle] keyed by its
/// `id`, for testing `daily_puzzles.json` ID-reference resolution.
Lexicon buildTestLexiconForPuzzle(CrosswordPuzzle puzzle) => Lexicon(
  version: 1,
  entries: [
    for (final entry in puzzle.entries)
      LexiconEntry(
        id: entry.id!,
        answer: entry.answer,
        clue: entry.clue,
        category: entry.category,
        difficulty: entry.difficulty,
      ),
  ],
);

/// Builds a rich Simplified Chinese FFXIV-styled test [Lexicon] with plenty of
/// Easy, Medium, and Hard entries sharing common Hanzi characters so the
/// runtime generator can be tested across all five random difficulty modes.
Lexicon buildRichChineseTestLexicon() {
  const easyWords = <String>[
    '利姆萨罗敏萨',
    '格里达尼亚',
    '乌尔达哈',
    '伊修加德',
    '旧萨雷安',
    '拉诺西亚',
    '萨纳兰',
    '库尔札斯',
    '黑衣森林',
    '艾欧泽亚',
    '光之战士',
    '晓之血盟',
    '海之都',
    '森之都',
    '沙之都',
    '黑涡团',
    '双蛇党',
    '恒辉队',
    '加雷马帝国',
    '水晶都',
    '骑士',
    '战士',
    '暗黑骑士',
    '绝枪战士',
    '白魔法师',
    '黑魔法师',
    '赤魔法师',
    '青魔法师',
    '龙骑士',
    '武士',
    '学者',
    '占星术士',
    '贤者',
    '召唤师',
    '吟游诗人',
    '机工士',
    '舞者',
    '忍者',
    '武僧',
    '镰刀师',
    '巴哈姆特',
    '亚历山大',
    '伊弗利特',
    '泰坦',
    '迦楼罗',
    '希瓦',
    '利维亚桑',
    '拉姆',
    '海德林',
    '佐迪亚克',
    '雅修特拉',
    '古拉哈提亚',
    '埃斯蒂尼安',
    '阿尔菲诺',
    '阿莉塞',
    '桑克瑞德',
    '于里昂热',
    '塔塔露',
    '可露儿',
    '芝诺斯',
    '陆行鸟',
    '莫古力',
    '拉拉菲尔',
    '猫魅族',
    '敖龙族',
    '以太之光',
    '超越之力',
    '星芒节',
    '红莲节',
    '金碟游乐场',
    '魔导城',
    '水晶塔',
    '神圣领域',
    '钢铁意志',
    '圣光幕帘',
  ];

  const mediumWords = <String>[
    '奥萨德',
    '伊尔萨巴德',
    '萨维奈岛',
    '图拉尔',
    '阿尔迪纳德',
    '阿伦瓦尔德',
    '埃马内兰',
    '阿尔托阿莱',
    '莱楠',
    '诺拉夏',
    '战逃反应',
    '盾牌猛击',
    '投盾',
    '厄运流转',
    '王权剑',
    '绝巴哈姆特',
    '绝神兵',
    '绝亚历山大',
    '绝龙诗战争',
    '绝欧米茄',
    '大迷宫巴哈姆特',
    '机工城亚历山大',
    '欧米茄时空狭缝',
    '伊甸希望乐园',
    '万魔殿',
    '水晶冲突',
    '纷争前线',
    '烈羽争锋',
    '尘封秘岩',
    '昂萨哈凯尔',
    '贝希摩斯',
    '奥丁',
    '玉藻御前',
    '九尾妖狐',
    '伊克西翁',
    '无影',
    '亚拉戈帝国',
    '十二神',
    '梅茵菲娜',
    '阿泽玛',
    '鲶鱼精',
    '仙子族',
    '兔兔族',
    '多玛',
    '黄金港',
    '魔晶石',
    '幻想药',
    '诗学神典石',
    '暗物质',
    '以太药',
    '衰弱',
    '濒死',
    '死之宣告',
    '受伤加重',
    '石化',
    '天穹街复兴',
    '老主顾交易',
    '天书奇谈',
    '初学者学堂',
    '乐谱',
  ];

  const hardWords = <String>[
    '盛夏农庄',
    '微风海岸',
    '海歌洞窟',
    '三里弯',
    '八分仪广场',
    '武藏斋',
    '真琴',
    '维凯贝',
    '乔伊',
    '希尔迪布兰德',
    '干预',
    '日珥斩',
    '圣灵',
    '真理之剑',
    '英勇之剑',
    '忏悔剑',
    '神圣魔法师',
    '赎罪剑',
    '祈祷',
    '圣环',
    '忠义之盾',
    '安魂祈祷',
    '暗影锋',
    '血乱',
    '弗雷',
    '行尸走肉',
    '黑盾',
    '天星冲日',
    '地星',
    '光速',
    '占卜',
    '星力',
    '神名',
    '神祝祷',
    '全大赦',
    '节制',
    '水流幕',
    '龙炎冲',
    '龙剑',
    '天龙点睛',
    '红莲龙血',
    '苍天龙血',
    '雪月花',
    '明镜止水',
    '彼岸花',
    '照破',
    '回返雪月花',
    '大火焰',
    '大冰结',
    '天语',
    '黑魔纹',
    '魔泉',
    '光辉神域',
    '暗之世界',
    '水晶塔暗之世界',
    '苍穹之禁城',
    '红莲之狂潮',
    '暗影之逆焰',
    '晓月之终途',
    '黄金之遗产',
    '重生之境',
    '星海',
  ];

  final entries = <LexiconEntry>[];
  var idCounter = 0;

  void addGroup(List<String> words, Difficulty difficulty) {
    final seen = <String>{};
    for (final raw in words) {
      final answer = normalizeAnswer(raw);
      if (!isNormalizedAnswer(answer) || !seen.add(answer)) continue;
      entries.add(
        LexiconEntry(
          id: '${difficulty.key}_${idCounter++}',
          answer: answer,
          clue: '关于$answer的线索',
          category:
              LexiconCategory.values[idCounter % LexiconCategory.values.length],
          difficulty: difficulty,
        ),
      );
    }
  }

  addGroup(easyWords, Difficulty.easy);
  addGroup(mediumWords, Difficulty.medium);
  addGroup(hardWords, Difficulty.hard);

  return Lexicon(version: 1, entries: entries);
}
