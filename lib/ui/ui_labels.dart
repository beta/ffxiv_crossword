/// Simplified Chinese user-facing labels for domain enums and modes.
///
/// Game/UI copy is in Simplified Chinese per D-007 while engineering code and
/// comments remain English-only per D-002.
library;

import '../domain/models.dart';

/// User-facing application title.
const String appTitleZh = '狒狒填字';

/// Returns the Simplified Chinese display label for [mode].
String gameModeLabel(GameMode mode) => switch (mode) {
  GameMode.dailyRoulette => '日随',
  GameMode.hallOfTheNovice => '初学者学堂',
  GameMode.trials => '讨伐歼灭战',
  GameMode.raids => '大型任务',
  GameMode.savage => '零式',
  GameMode.ultimate => '绝境战',
};

/// Returns the compact difficulty mix ratio string (`E:M:H`) for [mode].
String gameModeRatioLabel(GameMode mode) => switch (mode) {
  GameMode.dailyRoulette => '5:3:2',
  GameMode.hallOfTheNovice => '8:2:0',
  GameMode.trials => '6:3:1',
  GameMode.raids => '5:3:2',
  GameMode.savage => '3:4:3',
  GameMode.ultimate => '2:3:5',
};

/// Returns the Simplified Chinese display label for [direction].
String directionLabel(Direction direction) => switch (direction) {
  Direction.across => '横向',
  Direction.down => '纵向',
};

/// Returns the Simplified Chinese display label for [difficulty].
String difficultyLabel(Difficulty difficulty) => switch (difficulty) {
  Difficulty.easy => '简单',
  Difficulty.medium => '中等',
  Difficulty.hard => '困难',
};

/// Returns the Simplified Chinese display label for [category].
String categoryLabel(LexiconCategory category) => switch (category) {
  LexiconCategory.regionsLocations => '地区与地点',
  LexiconCategory.npcNames => '角色与NPC',
  LexiconCategory.jobsClasses => '职业',
  LexiconCategory.actionsSkills => '技能',
  LexiconCategory.dutiesPvp => '副本与PvP',
  LexiconCategory.bossNames => '首领与Boss',
  LexiconCategory.gameplaySystems => '玩法系统',
  LexiconCategory.factionsOrganizations => '势力与组织',
  LexiconCategory.racesAlliedSocieties => '种族与友好部族',
  LexiconCategory.loreTheTwelve => '世界观与十二神',
  LexiconCategory.mountsMinions => '坐骑与宠物',
  LexiconCategory.seasonalEvents => '季节活动',
  LexiconCategory.currenciesItems => '货币与道具',
  LexiconCategory.statusesMechanics => '状态与机制',
  LexiconCategory.housing => '房屋系统',
  LexiconCategory.equipmentGlamour => '装备与幻化',
  LexiconCategory.questsChronicles => '任务与编年史',
  LexiconCategory.craftingGathering => '制作与采集',
  LexiconCategory.socialCommunity => '社交与社区',
  LexiconCategory.goldSaucer => '金碟游乐场',
  LexiconCategory.behindTheScenes => '幕后与开发',
};
