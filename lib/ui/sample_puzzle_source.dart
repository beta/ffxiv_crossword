/// Temporary Phase 3 sample puzzle source using a curated starter FFXIV
/// lexicon so all six game modes are playable prior to Phase 4 asset loading.
///
/// Phase 4 will replace this source with bundled `assets/lexicon.json` and
/// `assets/daily_puzzles.json` loaders under `lib/data/`.
library;

import '../domain/models.dart';
import '../domain/puzzle_generator.dart';

/// Callback signature for obtaining a puzzle for the requested [GameMode].
typedef PuzzleLoader = CrosswordPuzzle Function(GameMode mode, {int? seed});

/// Provides valid 20-entry FFXIV puzzles for all six modes using an in-memory
/// starter lexicon.
class SamplePuzzleSource {
  SamplePuzzleSource({PuzzleGenerator? generator, DateTime Function()? clock})
    : _generator = generator ?? const PuzzleGenerator(),
      _clock = clock ?? DateTime.now;

  final PuzzleGenerator _generator;
  final DateTime Function() _clock;

  late final Lexicon _lexicon = _buildStarterLexicon();

  /// Loads a puzzle for [mode].
  ///
  /// For [GameMode.dailyRoulette], builds a deterministic puzzle keyed to the
  /// current local ISO calendar date so the daily puzzle stays consistent
  /// throughout the day until Phase 4 introduces pre-authored daily JSON files.
  CrosswordPuzzle load(GameMode mode, {int? seed}) {
    if (mode.isDaily) {
      final now = _clock();
      final isoDate = _formatIsoDate(now);
      final dateSeed = seed ?? (now.year * 10000 + now.month * 100 + now.day);
      final generated = _generator.generate(
        lexicon: _lexicon,
        mode: GameMode.raids,
        seed: dateSeed,
      );
      return CrosswordPuzzle(
        width: generated.width,
        height: generated.height,
        entries: generated.entries,
        mode: GameMode.dailyRoulette,
        date: isoDate,
      );
    }

    return _generator.generate(lexicon: _lexicon, mode: mode, seed: seed);
  }

  static String _formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

typedef _StarterSpec = (String answer, String clue, LexiconCategory category);

Lexicon _buildStarterLexicon() {
  const easySpecs = <_StarterSpec>[
    ('利姆萨罗敏萨', '拉诺西亚的海洋都市，黑涡团总部所在地', LexiconCategory.regionsLocations),
    ('格里达尼亚', '坐落于黑衣森林的森之都，双蛇党驻地', LexiconCategory.regionsLocations),
    ('乌尔达哈', '萨纳兰沙漠中的商业之都，恒辉队总部', LexiconCategory.regionsLocations),
    ('伊修加德', '库尔札斯高地的宗教骑士国度', LexiconCategory.regionsLocations),
    ('旧萨雷安', '北洋的学术之都，贤人们求学之地', LexiconCategory.regionsLocations),
    ('拉诺西亚', '海之都所在的威尔布兰德岛大区', LexiconCategory.regionsLocations),
    ('萨纳兰', '艾欧泽亚南部的沙漠地区，沙之都所在', LexiconCategory.regionsLocations),
    ('库尔札斯', '灵灾后终年积雪的高地地区', LexiconCategory.regionsLocations),
    ('黑衣森林', '由精灵守护的广袤林区', LexiconCategory.regionsLocations),
    ('艾欧泽亚', '阿尔迪纳德大陆与周边岛屿的统称', LexiconCategory.regionsLocations),
    ('光之战士', '玩家扮演的主角，被海德林选中的冒险者', LexiconCategory.loreTheTwelve),
    ('晓之血盟', '致力于拯救艾欧泽亚的贤人组织', LexiconCategory.factionsOrganizations),
    ('黑涡团', '利姆萨罗敏萨所属的大国防联军', LexiconCategory.factionsOrganizations),
    ('双蛇党', '格里达尼亚所属的大国防联军', LexiconCategory.factionsOrganizations),
    ('恒辉队', '乌尔达哈所属的大国防联军', LexiconCategory.factionsOrganizations),
    ('加雷马帝国', '以青磷魔导科技闻名的北方帝国', LexiconCategory.factionsOrganizations),
    ('水晶都', '第一世界雷克兰德围绕水晶塔建立的城市', LexiconCategory.regionsLocations),
    ('骑士', '持剑与盾守护同伴的防护职业', LexiconCategory.jobsClasses),
    ('战士', '挥舞双手战斧、驾驭原初之魂的防护职业', LexiconCategory.jobsClasses),
    ('暗黑骑士', '手持双手大剑、以暗黑之力守护他人的防护职业', LexiconCategory.jobsClasses),
    ('绝枪战士', '使用枪刃战斗的防护职业', LexiconCategory.jobsClasses),
    ('白魔法师', '源自幻术师、擅长纯治疗的职业', LexiconCategory.jobsClasses),
    ('黑魔法师', '掌控星极火与灵极冰的远程魔法职业', LexiconCategory.jobsClasses),
    ('赤魔法师', '融合黑白魔法并手持刺剑的法师职业', LexiconCategory.jobsClasses),
    ('青魔法师', '通过学习怪物技能战斗的特殊设限职业', LexiconCategory.jobsClasses),
    ('龙骑士', '精通跳跃战技、手持长枪的近战职业', LexiconCategory.jobsClasses),
    ('武士', '源自远东、施展居合术的近战职业', LexiconCategory.jobsClasses),
    ('学者', '携带小仙女与战术书的屏障治疗职业', LexiconCategory.jobsClasses),
    ('占星术士', '以天球仪与奥秘卡辅助队友的治疗职业', LexiconCategory.jobsClasses),
    ('贤者', '操控贤具提供护盾与治疗的萨雷安职业', LexiconCategory.jobsClasses),
    ('召唤师', '借用蛮神以太之力战斗的法师职业', LexiconCategory.jobsClasses),
    ('吟游诗人', '用弓箭与战歌支援小队的远程物理职业', LexiconCategory.jobsClasses),
    ('机工士', '使用火枪与魔导机械的远程物理职业', LexiconCategory.jobsClasses),
    ('舞者', '挥舞投掷武器并以舞步鼓舞舞伴的职业', LexiconCategory.jobsClasses),
    ('忍者', '结印施展忍术的近战敏捷职业', LexiconCategory.jobsClasses),
    ('武僧', '以拳套与疾风迅雷近身格斗的职业', LexiconCategory.jobsClasses),
    ('巴哈姆特', '引发第七灵灾的龙神蛮神', LexiconCategory.bossNames),
    ('亚历山大', '能够操控时间的巨大机械城蛮神', LexiconCategory.bossNames),
    ('伊弗利特', '蜥蜴人族召唤的炎神', LexiconCategory.bossNames),
    ('泰坦', '地灵族召唤的土神', LexiconCategory.bossNames),
    ('迦楼罗', '鸟人族召唤的岚神', LexiconCategory.bossNames),
    ('希瓦', '伊塞勒降神的冰神', LexiconCategory.bossNames),
    ('利维亚桑', '鱼人族召唤的水神', LexiconCategory.bossNames),
    ('拉姆', '妖精族召唤的雷神', LexiconCategory.bossNames),
    ('海德林', '赐予光之加护的母水晶意志', LexiconCategory.loreTheTwelve),
    ('佐迪亚克', '古代人召唤的最初蛮神，暗之意志', LexiconCategory.loreTheTwelve),
    ('雅修特拉', '晓之血盟的猫魅族魔女，擅长以太学术', LexiconCategory.npcNames),
    ('古拉哈提亚', '曾被称为水晶公的猫魅族学者', LexiconCategory.npcNames),
    ('埃斯蒂尼安', '被称为苍天之龙骑士的伊修加德英雄', LexiconCategory.npcNames),
    ('阿尔菲诺', '晓之血盟的精灵族少年，阿莉塞的孪生哥哥', LexiconCategory.npcNames),
    ('阿莉塞', '晓之血盟的赤魔法师少女，性格直爽', LexiconCategory.npcNames),
    ('桑克瑞德', '晓之血盟的谍报专家，后转职为绝枪战士', LexiconCategory.npcNames),
    ('于里昂热', '喜爱用古雅措辞表达的占星术士贤人', LexiconCategory.npcNames),
    ('塔塔露', '打理晓之血盟财务与后勤的拉拉菲尔族成员', LexiconCategory.npcNames),
    ('可露儿', '巴尔德西昂委员会成员，拥有出色的超越之力', LexiconCategory.npcNames),
    ('芝诺斯', '痴迷于与光之战士决斗的加雷马皇太子', LexiconCategory.npcNames),
    ('陆行鸟', '艾欧泽亚最具代表性的黄色骑行鸟类', LexiconCategory.mountsMinions),
    ('莫古力', '头顶绒球、口头禅是库啵的神秘种族', LexiconCategory.racesAlliedSocieties),
    ('拉拉菲尔', '身材娇小、头身比可爱的可选种族', LexiconCategory.racesAlliedSocieties),
    ('猫魅族', '拥有猫耳与长尾的可选种族', LexiconCategory.racesAlliedSocieties),
    ('敖龙族', '拥有龙角与鳞片、源自奥萨德的可选种族', LexiconCategory.racesAlliedSocieties),
    ('以太之光', '各地用于瞬间传送的大型水晶设施', LexiconCategory.loreTheTwelve),
    ('超越之力', '可以窥见他人过去并抵御蛮神精炼的能力', LexiconCategory.loreTheTwelve),
    ('星芒节', '艾欧泽亚冬季举行的传统节日活动', LexiconCategory.seasonalEvents),
    ('红莲节', '夏季在太阳海岸举办的海滨季节活动', LexiconCategory.seasonalEvents),
    ('金碟游乐场', '萨纳兰中汇聚各类小游戏的娱乐设施', LexiconCategory.gameplaySystems),
    ('魔导城', '帝国建造的堡垒，重生之境终章战场', LexiconCategory.dutiesPvp),
    ('水晶塔', '亚拉戈帝国遗留在摩杜纳的宏伟高塔', LexiconCategory.dutiesPvp),
    ('神圣领域', '骑士著名的无敌减伤技能', LexiconCategory.actionsSkills),
    ('钢铁意志', '骑士开启后提升仇恨获取的防御姿态', LexiconCategory.actionsSkills),
    ('圣光幕帘', '骑士为周围小队成员提供护盾的防御技能', LexiconCategory.actionsSkills),
  ];

  const mediumSpecs = <_StarterSpec>[
    ('奥萨德', '包含多玛与太阳神草原的东方次大陆', LexiconCategory.regionsLocations),
    ('伊尔萨巴德', '加雷马帝国本土所在的北方次大陆', LexiconCategory.regionsLocations),
    ('萨维奈岛', '近东的炼金与香料贸易之岛', LexiconCategory.regionsLocations),
    ('图拉尔', '黄金之遗产主线舞台所在的新大陆', LexiconCategory.regionsLocations),
    ('阿尔迪纳德', '构成艾欧泽亚主体的西方次大陆', LexiconCategory.regionsLocations),
    ('阿伦瓦尔德', '拥有超越之力的阿拉米格少年，晓之血盟盟友', LexiconCategory.npcNames),
    ('埃马内兰', '福尔唐家次子，性格风趣的伊修加德贵族', LexiconCategory.npcNames),
    ('阿尔托阿莱', '福尔唐家长子，沉稳负责的伊修加德骑士', LexiconCategory.npcNames),
    ('莱楠', '水晶都卫兵团长，古拉哈提亚信任的伙伴', LexiconCategory.npcNames),
    ('诺拉夏', '曾在沙之家协助晓之血盟的妖精族成员', LexiconCategory.npcNames),
    ('战逃反应', '骑士提高自身物理伤害输出的核心增益技能', LexiconCategory.actionsSkills),
    ('盾牌猛击', '骑士挥动盾牌使目标眩晕的战技', LexiconCategory.actionsSkills),
    ('投盾', '骑士向远距离目标投掷盾牌吸引仇恨的战技', LexiconCategory.actionsSkills),
    ('厄运流转', '骑士对周围敌人造成持续伤害的能力技', LexiconCategory.actionsSkills),
    ('王权剑', '骑士连击终结技之一，高威力斩击', LexiconCategory.actionsSkills),
    ('绝巴哈姆特', '首个绝境战，再现第七灵灾巴哈姆特之战', LexiconCategory.dutiesPvp),
    ('绝神兵', '以究极神兵与三蛮神为主题的绝境战', LexiconCategory.dutiesPvp),
    ('绝亚历山大', '围绕时间与机械神展开的80级绝境战', LexiconCategory.dutiesPvp),
    ('绝龙诗战争', '重演苍穹之禁城龙诗战争假想线的绝境战', LexiconCategory.dutiesPvp),
    ('绝欧米茄', '在时空狭缝中迎战欧米茄演化的绝境战', LexiconCategory.dutiesPvp),
    ('大迷宫巴哈姆特', '重生之境版本的高难度8人大型任务系列', LexiconCategory.dutiesPvp),
    ('机工城亚历山大', '苍穹之禁城版本的8人大型任务系列', LexiconCategory.dutiesPvp),
    ('欧米茄时空狭缝', '红莲之狂潮版本的8人大型任务系列', LexiconCategory.dutiesPvp),
    ('伊甸希望乐园', '暗影之逆焰版本的8人大型任务系列', LexiconCategory.dutiesPvp),
    ('万魔殿', '晓月之终途版本的8人大型任务系列', LexiconCategory.dutiesPvp),
    ('水晶冲突', '5对5护送战术水晶的快节奏PvP模式', LexiconCategory.dutiesPvp),
    ('纷争前线', '三大国防联军72人混战的大型PvP模式', LexiconCategory.dutiesPvp),
    ('烈羽争锋', '操纵机甲攻破敌方核心的PvP战场模式', LexiconCategory.dutiesPvp),
    ('尘封秘岩', '争夺亚拉戈信息石的纷争前线战场地图', LexiconCategory.dutiesPvp),
    ('昂萨哈凯尔', '位于太阳神草原的纷争前线战场地图', LexiconCategory.dutiesPvp),
    ('贝希摩斯', '库尔札斯西部高地出没的特殊大型FATE魔兽', LexiconCategory.bossNames),
    ('奥丁', '在黑衣森林带来斗神天气的特殊FATE首领', LexiconCategory.bossNames),
    ('玉藻御前', '延夏特殊连锁FATE的终极九尾妖狐首领', LexiconCategory.bossNames),
    ('伊克西翁', '基拉巴尼亚湖区雷暴天气出现的雷马首领', LexiconCategory.bossNames),
    ('无影', '在幕后推动灵灾与重现古代世界的黑袍使徒', LexiconCategory.factionsOrganizations),
    ('亚拉戈帝国', '第三星历统治世界的高度发达古代帝国', LexiconCategory.factionsOrganizations),
    ('十二神', '艾欧泽亚各地信仰的十二位守护神祇', LexiconCategory.loreTheTwelve),
    ('梅茵菲娜', '十二神中象征慈爱与双月的冰之女神', LexiconCategory.loreTheTwelve),
    ('阿泽玛', '十二神中象征太阳与审理的火之女神', LexiconCategory.loreTheTwelve),
    ('鲶鱼精', '生活在延夏与草原、擅长工艺的友好部族', LexiconCategory.racesAlliedSocieties),
    ('仙子族', '第一世界伊尔美格的调皮妖精友好部族', LexiconCategory.racesAlliedSocieties),
    ('兔兔族', '在叹息海负责建造登月船的友好部族', LexiconCategory.racesAlliedSocieties),
    ('多玛', '位于奥萨德东部、曾遭帝国占领的东方古国', LexiconCategory.regionsLocations),
    ('黄金港', '兴国开港迎客的远东贸易港口都市', LexiconCategory.regionsLocations),
    ('魔晶石', '可镶嵌在装备孔位中提升属性的结晶', LexiconCategory.currenciesItems),
    ('幻想药', '饮用后可以重新编辑角色种族与外观的药水', LexiconCategory.currenciesItems),
    ('诗学神典石', '用于兑换历代旧版本毕业装备的常驻神典石', LexiconCategory.currenciesItems),
    ('暗物质', '能工巧匠用于自行修理装备的消耗材料', LexiconCategory.currenciesItems),
    ('以太药', '战斗中使用后可立刻恢复魔力的炼金药剂', LexiconCategory.currenciesItems),
    ('衰弱', '战斗中复活后一段时间内降低主属性的负面状态', LexiconCategory.statusesMechanics),
    ('濒死', '带着衰弱再次倒下并复活后叠加的更强减益状态', LexiconCategory.statusesMechanics),
    ('死之宣告', '倒计时归零若未解除便会立刻无法战斗的状态', LexiconCategory.statusesMechanics),
    ('受伤加重', '失误吃下机制后叠加、提高所受伤害的减益状态', LexiconCategory.statusesMechanics),
    ('石化', '无法行动且外观化为石像的控制类负面状态', LexiconCategory.statusesMechanics),
    ('天穹街复兴', '伊修加德面向生产采集职业的重建玩法', LexiconCategory.gameplaySystems),
    ('老主顾交易', '每周向特定NPC交付收藏品换取报酬的系统', LexiconCategory.gameplaySystems),
    ('天书奇谈', '库洛提供的每周九宫格副本连线挑战玩法', LexiconCategory.gameplaySystems),
    ('初学者学堂', '指导新手学习职责基础机制的训练教学玩法', LexiconCategory.gameplaySystems),
  ];

  const hardSpecs = <_StarterSpec>[
    ('盛夏农庄', '中拉诺西亚的葡萄种植庄园据点', LexiconCategory.regionsLocations),
    ('微风海岸', '中拉诺西亚临近海都西侧的沿海地带', LexiconCategory.regionsLocations),
    ('海歌洞窟', '中拉诺西亚沿海的天然海蚀洞穴地标', LexiconCategory.regionsLocations),
    ('三里弯', '中拉诺西亚通往低地的标志性弯道地标', LexiconCategory.regionsLocations),
    ('八分仪广场', '利姆萨罗敏萨下层甲板的中心广场', LexiconCategory.regionsLocations),
    ('武藏斋', '武士特职任务中引路的老剑客导师', LexiconCategory.npcNames),
    ('真琴', '武士特职任务中在黄金港活跃的女剑士', LexiconCategory.npcNames),
    ('维凯贝', '利姆萨罗敏萨双剑师行会的重要成员', LexiconCategory.npcNames),
    ('乔伊', '乌尔达哈裁衣匠相关剧情中的重要配角', LexiconCategory.npcNames),
    ('希尔迪布兰德', '自称绅士的事件屋调查员，支线喜剧主角', LexiconCategory.npcNames),
    ('干预', '骑士消耗忠义值分担给一名队友的减伤技能', LexiconCategory.actionsSkills),
    ('日珥斩', '骑士范围连击的第二段战技', LexiconCategory.actionsSkills),
    ('圣灵', '骑士消耗魔力发动的单体远程圣属性魔法', LexiconCategory.actionsSkills),
    ('真理之剑', '骑士圣剑连击中紧接信念之剑的强力战技', LexiconCategory.actionsSkills),
    ('英勇之剑', '骑士圣剑连击终结技，召唤巨剑贯穿敌人', LexiconCategory.actionsSkills),
    ('忏悔剑', '骑士施展安魂祈祷后的爆发魔法终结技', LexiconCategory.actionsSkills),
    ('赎罪剑', '骑士在王权剑连击后触发的强力单体战技', LexiconCategory.actionsSkills),
    ('圣环', '骑士以自身为中心发动的范围圣属性魔法', LexiconCategory.actionsSkills),
    ('安魂祈祷', '骑士开启魔法连击窗口的核心能力技', LexiconCategory.actionsSkills),
    ('忠义之盾', '骑士为队友分担伤害与减伤的防御技艺', LexiconCategory.actionsSkills),
    ('暗影锋', '暗黑骑士消耗魔力释放的单体暗属性攻击能力', LexiconCategory.actionsSkills),
    ('血乱', '暗黑骑士让血溅无需消耗暗血的爆发增益技能', LexiconCategory.actionsSkills),
    ('行尸走肉', '暗黑骑士濒死触发活死人状态的无敌技能', LexiconCategory.actionsSkills),
    ('弗雷', '暗黑骑士特职任务中与主角对话的神秘同伴', LexiconCategory.npcNames),
    ('黑盾', '暗黑骑士以魔力生成、破碎后返还暗技的护盾技能', LexiconCategory.actionsSkills),
    ('天星冲日', '占星术士对周围队友施加瞬间治疗与护盾的能力', LexiconCategory.actionsSkills),
    ('地星', '占星术士在地面布置并延迟引爆的治疗攻击技能', LexiconCategory.actionsSkills),
    ('光速', '占星术士缩短魔法咏唱时间的经典机动能力', LexiconCategory.actionsSkills),
    ('占卜', '占星术士提高全队攻击伤害的团队爆发技能', LexiconCategory.actionsSkills),
    ('星力', '占星术士收集不同星徽后发动的自我强化能力', LexiconCategory.actionsSkills),
    ('神名', '白魔法师零咏唱的单体高额治疗能力技', LexiconCategory.actionsSkills),
    ('神祝祷', '白魔法师为单体目标施加护盾的能力技', LexiconCategory.actionsSkills),
    ('全大赦', '白魔法师强化后续范围治疗效果的辅助技能', LexiconCategory.actionsSkills),
    ('节制', '白魔法师展开光翼提升治疗并全队减伤的能力', LexiconCategory.actionsSkills),
    ('水流幕', '白魔法师为单个目标提供直接减伤的能力技', LexiconCategory.actionsSkills),
    ('龙炎冲', '龙骑士突进并引发范围火焰伤害的跳跃技', LexiconCategory.actionsSkills),
    ('龙剑', '龙骑士使下一次战技必定直击暴击的强化能力', LexiconCategory.actionsSkills),
    ('天龙点睛', '龙骑士积攒两层天龙眼后释放的直线穿透技能', LexiconCategory.actionsSkills),
    ('红莲龙血', '龙骑士开启后提升伤害并解锁龙眼的能力', LexiconCategory.actionsSkills),
    ('苍天龙血', '龙骑士在红莲龙血期间进一步解放的高阶状态', LexiconCategory.actionsSkills),
    ('雪月花', '武士集齐三闪后施展的高威力单体居合术', LexiconCategory.actionsSkills),
    ('明镜止水', '武士直接发动连击终结段以快速积闪的能力', LexiconCategory.actionsSkills),
    ('彼岸花', '武士消耗一闪对目标施加长持续伤害的居合术', LexiconCategory.actionsSkills),
    ('照破', '武士消耗三层剑压释放的高威力单体能力技', LexiconCategory.actionsSkills),
    ('回返雪月花', '武士通过燕回返立刻再次施展雪月花的技能', LexiconCategory.actionsSkills),
    ('大火焰', '黑魔法师消耗星极火强化的高威力单体火魔法', LexiconCategory.actionsSkills),
    ('大冰结', '黑魔法师切换至灵极冰阶段的核心冰系魔法', LexiconCategory.actionsSkills),
    ('天语', '黑魔法师维系星极火与灵极冰强化法术的核心状态', LexiconCategory.actionsSkills),
    ('黑魔纹', '黑魔法师在脚下绘制以加快咏唱速度的法阵', LexiconCategory.actionsSkills),
    ('魔泉', '黑魔法师瞬间恢复全部魔力并重置循环的能力', LexiconCategory.actionsSkills),
    ('光辉神域', '十二神守护并接引试炼者的神圣领域副本', LexiconCategory.dutiesPvp),
    ('暗之世界', '水晶塔24人大型任务三部曲的最终章节', LexiconCategory.dutiesPvp),
    ('水晶塔暗之世界', '水晶塔系列24人大型任务最终战的完整副本名', LexiconCategory.dutiesPvp),
    ('苍穹之禁城', '最终幻想14的3.0资料片副标题', LexiconCategory.loreTheTwelve),
    ('红莲之狂潮', '最终幻想14的4.0资料片副标题', LexiconCategory.loreTheTwelve),
    ('暗影之逆焰', '最终幻想14的5.0资料片副标题', LexiconCategory.loreTheTwelve),
    ('晓月之终途', '最终幻想14的6.0资料片副标题', LexiconCategory.loreTheTwelve),
    ('黄金之遗产', '最终幻想14的7.0资料片副标题', LexiconCategory.loreTheTwelve),
    ('重生之境', '最终幻想14的2.0基础版本副标题', LexiconCategory.loreTheTwelve),
    ('星海', '生命回归与以太循环流淌的星球深层之海', LexiconCategory.loreTheTwelve),
  ];

  final entries = <LexiconEntry>[];
  final seen = <String>{};
  var counter = 0;

  void addAll(List<_StarterSpec> specs, Difficulty difficulty) {
    for (final (rawAnswer, clue, category) in specs) {
      final answer = normalizeAnswer(rawAnswer);
      if (!isNormalizedAnswer(answer) || !seen.add(answer)) continue;
      entries.add(
        LexiconEntry(
          id: 'sample_${difficulty.key}_${counter++}',
          answer: answer,
          clue: clue,
          category: category,
          difficulty: difficulty,
        ),
      );
    }
  }

  addAll(easySpecs, Difficulty.easy);
  addAll(mediumSpecs, Difficulty.medium);
  addAll(hardSpecs, Difficulty.hard);

  return Lexicon(version: 1, entries: entries);
}
