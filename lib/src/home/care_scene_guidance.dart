import '../config/app_config.dart';
import 'care_scene_progress.dart';

/// 首页「一起长大」入口卡那几张照片分别讲哪件事。
///
/// 顺序**必须**与 `PetAssets.homeCarePhotos` 一致
/// （玩耍 / 洗澡 / 看病 / 学习 / 比赛 / 出门）：卡面滑到哪一帧，就用这个下标去取
/// 那个场景的引导文案。有聚焦用例守着两者的长度与顺序。
///
/// 2026-09-16 调序：默认停的那一帧是**玩耍**（天天都会发生的事），
/// 「出门」挪到最后——它指的是**出门闯荡世界 = 去没去过的地方打卡**，
/// 不是每天遛弯。
enum CareScene { play, bath, vet, school, match, outing }

/// 一帧的照护引导，写成**两句话**（见 ui 调整日志 2026-09-16「引导改动作句 + 依据句」）：
/// - [action]：现在该做的那件事，一句话说清（「本周该洗澡了」）；
/// - [basis]：凭什么这么说——像知识库那样给依据（「中长毛 2~3 周洗一次更合适」）。
///
/// 入口是**动作**、依据做支撑，因此不再出现疑问句，也不是「点进去问一句」的问答形态。
final class CareSceneGuidance {
  const CareSceneGuidance({required this.action, required this.basis});

  /// 该做的那件事（卡面第一行，最重的一行）。
  final String action;

  /// 这么建议的依据（卡面第二行，弱一档，像知识库的口吻）。
  final String basis;
}

/// 照护引导文案目录（中英双语，禁止 UI 层硬编码）。
///
/// 现在是**静态口径**：六帧各一句话，先把观感定下来。下一步接状态后会按
/// 「该做了 / 刚做完 / 还没到期」分档，届时这里换成 `switch ((scene, state))` 即可，
/// 卡面结构不用动。
final class CareGuidanceMessageCatalog {
  const CareGuidanceMessageCatalog(this.language);

  const CareGuidanceMessageCatalog.chinese() : language = AppLanguage.chinese;

  const CareGuidanceMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  /// 某一帧的引导（顺序与 `PetAssets.homeCarePhotos` 对齐）。
  ///
  /// [breed] / [ageYears] / [isCat] 是毛球的档案：目前**只有「玩耍」这一帧**会用它
  /// （玩什么、玩多久本来就取决于品种和年龄），其余五帧仍是静态口径。档案缺失时
  /// 各自退回不带品种 / 年龄的说法。
  CareSceneGuidance forScene(
    CareScene scene, {
    String? breed,
    int? ageYears,
    bool isCat = false,
    CareSceneProgress? progress,
  }) {
    if (_english) {
      return switch (scene) {
        CareScene.outing => CareSceneGuidance(
          action: _placeAction(progress),
          basis: _placeBasis(progress),
        ),
        CareScene.bath => CareSceneGuidance(
          action: 'Due for a bath this week',
          basis: _bathBasis(progress, breed: breed),
        ),
        CareScene.vet => CareSceneGuidance(
          action: _vetAction(progress),
          basis: _vetBasis(progress),
        ),
        CareScene.school => CareSceneGuidance(
          action: _skillAction(progress),
          basis: _skillBasis(progress),
        ),
        CareScene.match => CareSceneGuidance(
          action: _contestAction(progress),
          basis: _contestBasis(progress),
        ),
        CareScene.play => _playGuidance(
          breed: breed,
          ageYears: ageYears,
          isCat: isCat,
        ),
      };
    }
    return switch (scene) {
      CareScene.outing => CareSceneGuidance(
        // 「出门」这一帧讲的是**闯荡世界**：带它去没去过的地方打卡，
        // 不是每天遛弯（遛弯那件事由「玩耍」那一帧承接）。
        action: _placeAction(progress),
        basis: _placeBasis(progress),
      ),
      CareScene.bath => CareSceneGuidance(
        action: '本周该洗澡了',
        basis: _bathBasis(progress, breed: breed),
      ),
      CareScene.vet => CareSceneGuidance(
        action: _vetAction(progress),
        basis: _vetBasis(progress),
      ),
      CareScene.school => CareSceneGuidance(
        action: _skillAction(progress),
        basis: _skillBasis(progress),
      ),
      CareScene.match => CareSceneGuidance(
        action: _contestAction(progress),
        basis: _contestBasis(progress),
      ),
      CareScene.play => _playGuidance(
        breed: breed,
        ageYears: ageYears,
        isCat: isCat,
      ),
    };
  }

  /// 洗澡那一帧的依据：距上次多少天 + 按毛型给的频率（专业一点的口气）。
  String _bathBasis(CareSceneProgress? progress, {String? breed}) {
    final coat = _coatLabel(breed: breed);
    final days = progress?.daysSinceBath;
    if (days == null) {
      return _english
          ? 'A coat like this: every 2-3 weeks is enough'
          : '$coat 2–3 周洗一次更合适';
    }
    return _english
        ? 'Last bath $days days ago; $coat coats: every 2-3 weeks'
        : '距上次 $days 天，$coat建议 2–3 周一次';
  }

  /// 出门那一帧的动作：有推荐地点就直接说去哪，没有就提醒「这周还没去过新地方」。
  String _placeAction(CareSceneProgress? progress) {
    final place = progress?.suggestedPlace?.trim();
    if (place == null || place.isEmpty) {
      return _english ? 'No new place this week yet' : '这周还没去过新地方';
    }
    return _english ? 'Go see $place this week' : '这周去$place';
  }

  /// 出门那一帧的依据：本月解锁了哪些地方 + 上次玩得怎么样。
  String _placeBasis(CareSceneProgress? progress) {
    final names = _joinNames(progress?.unlockedPlaces ?? const <String>[]);
    final count = progress?.unlockedPlaceCount;
    final mood = progress?.lastPlaceMood?.trim();
    final hasMood = mood != null && mood.isNotEmpty;
    if (names == null && count == null && !hasMood) {
      return _english
          ? 'New routes count as travel: keep a photo from each'
          : '每个新地方留一张照片，就是它的旅行地图';
    }
    if (_english) {
      final unlocked = names == null
          ? (count == null ? 'New places unlocked' : '$count places unlocked')
          : 'Unlocked $names${count == null ? '' : ' and $count in all'}';
      return hasMood ? '$unlocked; the last trip was a blast' : unlocked;
    }
    final unlocked = names == null
        ? (count == null ? '旅行地图在长大' : '本月已解锁 $count 处')
        : '本月已解锁$names${count == null ? '' : '等 $count 处'}';
    return hasMood ? '$unlocked，上次$mood' : unlocked;
  }

  /// 看病那一帧的动作：还差几针疫苗（没有就提醒该驱虫了）。
  String _vetAction(CareSceneProgress? progress) {
    final vaccines = progress?.pendingVaccines;
    if (vaccines != null && vaccines > 0) {
      return _english ? '$vaccines vaccine shot left' : '还差 $vaccines 针疫苗没打';
    }
    return _english ? 'Deworming is due this week' : '这周该驱虫了';
  }

  /// 看病那一帧的依据：距上次驱虫多少天 + 一句健康小提醒。
  String _vetBasis(CareSceneProgress? progress) {
    final days = progress?.daysSinceDeworming;
    final tip = progress?.healthTip?.trim();
    final hasTip = tip != null && tip.isNotEmpty;
    if (days == null && !hasTip) {
      return _english
          ? 'Outside monthly, inside every 3 months'
          : '体外每月一次，体内每 3 个月';
    }
    if (_english) {
      final record = days == null
          ? 'Outside monthly, inside every 3 months'
          : 'Last deworming $days days ago; outside monthly';
      return hasTip ? '$record; $tip' : record;
    }
    final record = days == null ? '体外每月一次' : '距上次驱虫 $days 天，体外每月一次';
    return hasTip ? '$record，$tip' : record;
  }

  /// 本领那一帧的动作：有目标动作就说这周练什么。
  String _skillAction(CareSceneProgress? progress) {
    final goal = progress?.learningGoal?.trim();
    if (goal == null || goal.isEmpty) {
      return _english ? 'No new trick practiced today' : '今天还没练新动作';
    }
    return _english ? 'Practice $goal this week' : '这周练会$goal';
  }

  /// 本领那一帧的依据：已会什么 + 还差几个 + 达标后的说法。
  String _skillBasis(CareSceneProgress? progress) {
    final names = _joinNames(progress?.learnedSkills ?? const <String>[]);
    final remaining = progress?.remainingSkills;
    final standard = progress?.learningStandard?.trim();
    final hasStandard = standard != null && standard.isNotEmpty;
    if (names == null && remaining == null) {
      return _english
          ? '10 minutes a day, and vary the trick'
          : '每天 10 分钟，别连着练同一项';
    }
    if (_english) {
      final learned = names == null ? 'Some skills learned' : 'Knows $names';
      if (remaining == null) return learned;
      return hasStandard
          ? '$learned; $remaining more to be a good dog'
          : '$learned; $remaining more to go';
    }
    final learned = names == null ? '已经会了几个动作' : '已会$names';
    if (remaining == null) return learned;
    return hasStandard
        ? '$learned，还差 $remaining 项就是$standard'
        : '$learned，还差 $remaining 项';
  }

  /// 比赛那一帧的动作：第几次参赛 + 报名有什么好处。
  String _contestAction(CareSceneProgress? progress) {
    final count = progress?.contestEntryCount;
    final prize = progress?.contestPrize?.trim();
    final hasPrize = prize != null && prize.isNotEmpty;
    if (count == null) {
      return _english ? 'Contest signup closes in 3 days' : '擂台报名还有 3 天';
    }
    if (_english) {
      return hasPrize
          ? 'Enter contest #$count, $prize'
          : 'Enter contest #$count';
    }
    return hasPrize ? '去比第 $count 场，$prize' : '去比第 $count 场擂台赛';
  }

  /// 比赛那一帧的依据：上次成绩 + 这次推荐报哪组。
  String _contestBasis(CareSceneProgress? progress) {
    final last = progress?.contestLastResult?.trim();
    final group = progress?.contestRecommendedGroup?.trim();
    final hasLast = last != null && last.isNotEmpty;
    final hasGroup = group != null && group.isNotEmpty;
    if (!hasLast && !hasGroup) {
      return _english
          ? 'First timers do better in the rookie group'
          : '第一次参赛先报体验组更稳';
    }
    if (_english) {
      if (hasLast && hasGroup) {
        return 'Last time $last; try the $group this time';
      }
      return hasGroup ? 'Try the $group this time' : 'Last time: $last';
    }
    if (hasLast && hasGroup) return '上次$last，这次推荐$group';
    return hasGroup ? '这次推荐$group' : '上次$last';
  }

  /// 按毛型给洗澡频率的口气：双层毛 / 长毛 / 短毛 / 卷毛。
  String _coatLabel({String? breed}) {
    final name = breed ?? '';
    if (_english) {
      if (name.contains('哈士奇') || name.contains('萨摩耶')) return 'double';
      if (name.contains('金毛') || name.contains('边牧')) return 'long';
      if (name.contains('泰迪') || name.contains('贵宾')) return 'curly';
      return 'short';
    }
    if (name.contains('哈士奇') || name.contains('萨摩耶')) return '双层毛';
    if (name.contains('金毛') || name.contains('边牧')) return '长毛';
    if (name.contains('泰迪') || name.contains('贵宾')) return '卷毛';
    return '短毛';
  }

  /// 「玩耍」这一帧：陪它玩什么、玩多久，本来就取决于**品种和年龄**。
  ///
  /// 口径分两步（**先年龄、再品种；年龄只做背后的判断，不写进文案**）：
  /// - 年龄决定时长与强度：幼犬分段短玩、成犬按精力给足、老年犬减半换玩法，
  ///   卡面上不出现「几岁」这类字眼（用户口径：年龄是隐藏逻辑，不必凸显）；
  /// - 品种决定「它爱玩什么」：玩法只取**家里真有的那几样**（皮球 / 飞盘 / 拔河 /
  ///   咬绳 / 漏食球 / 逗猫棒），不再写「嗅闻找零食」这类小众项目
  ///   （用户口径 2026-09-16：拔河和零食嗅闻太不普遍，要皮球、飞盘这些常见的）；
  /// - 精力旺的犬种在依据里点一句「玩不够小心拆家」；
  /// - 档案不全就退回「皮球、飞盘、拔河」这套通用玩法，不写「未知」这类字眼。
  CareSceneGuidance _playGuidance({
    String? breed,
    int? ageYears,
    required bool isCat,
  }) {
    final subject = _playSubject(breed: breed, isCat: isCat);
    final toys = _favouritePlay(breed: breed, isCat: isCat);
    final minutes = _playMinutes(
      breed: breed,
      ageYears: ageYears,
      isCat: isCat,
    );

    if (_english) {
      final action = subject == 'it'
          ? 'No playtime logged today'
          : 'No playtime yet for $subject';
      if (ageYears != null && ageYears < 1) {
        return CareSceneGuidance(
          action: action,
          basis: '$toys on rotation, 10 minutes at a time, 3-4 times a day',
        );
      }
      if (ageYears != null && ageYears >= 8) {
        return CareSceneGuidance(
          action: action,
          basis: 'Switch to slow walks and soft balls, $minutes minutes a day',
        );
      }
      return CareSceneGuidance(
        action: action,
        basis: '$toys on rotation; too little and it chews the house',
      );
    }

    // 幼犬不按「每天多少分钟」说，改说分几次、每次多久更实在。
    if (ageYears != null && ageYears < 1) {
      return CareSceneGuidance(
        action: '$subject今天还没玩够',
        basis: '$toys换着玩，每次 10 分钟、一天分 3–4 次',
      );
    }
    // 老年犬：时长减半并换低冲击玩法，避免关节负担。
    if (ageYears != null && ageYears >= 8) {
      return CareSceneGuidance(
        action: '$subject今天还没动够',
        basis: '换成慢走和软球，每天 $minutes 分钟就够',
      );
    }
    // 精力旺的犬种点一句拆家：这是它们玩不够时最典型的后果。
    if (_highEnergyBreeds.any((keyword) => (breed ?? '').contains(keyword))) {
      return CareSceneGuidance(
        action: '$subject今天还没玩够',
        basis: '$toys换着玩，玩不够小心拆家',
      );
    }
    return CareSceneGuidance(
      action: '$subject今天还没玩够',
      basis: '$toys换着玩，每天 $minutes 分钟',
    );
  }

  /// 玩耍文案里的称呼：1岁的哈士奇 / 哈士奇 / 1岁的狗狗 / 它
  /// （英文：your 1-year-old husky / your husky / your dog / it）。
  ///
  /// 品种是中文串时英文口径退回 dog / cat，避免中英混排；档案什么都没有时用「它」，
  /// 不留「未知」这类字眼。
  String _playSubject({String? breed, required bool isCat}) {
    final name = breed?.trim();
    final named =
        name != null && name.isNotEmpty && (!_english || _isLatinName(name));
    if (_english) return named ? 'your $name' : 'it';
    return named ? name : '它';
  }

  /// 它爱玩什么（按品种关键词命中，命中不了退回通用玩法）。
  ///
  /// 只出**家里真有的那几样**：皮球 / 飞盘 / 拔河 / 咬绳 / 漏食球 / 逗猫棒。
  String _favouritePlay({String? breed, required bool isCat}) {
    final name = breed ?? '';
    final (zh, en) = switch (name) {
      final value
          when value.contains('哈士奇') ||
              value.contains('雪橇') ||
              value.contains('萨摩耶') =>
        ('皮球、飞盘、拔河', 'Ball, frisbee and tug'),
      final value when value.contains('边牧') || value.contains('牧羊') => (
        '飞盘、益智玩具、皮球',
        'Frisbee, puzzle toys and ball',
      ),
      final value when value.contains('金毛') || value.contains('拉布拉多') => (
        '皮球、飞盘、拔河',
        'Ball, frisbee and tug',
      ),
      final value when value.contains('柯基') || value.contains('柴犬') => (
        '拔河、咬绳、漏食球',
        'Tug, rope and treat ball',
      ),
      final value
          when isCat ||
              value.contains('猫') ||
              value.contains('英短') ||
              value.contains('橘') =>
        ('逗猫棒、纸球', 'Wand toy and paper ball'),
      _ => ('皮球、飞盘、拔河', 'Ball, frisbee and tug'),
    };
    return _english ? en : zh;
  }

  /// 每天玩多久（分钟）：年龄 + 精力档决定；猫另算。
  int _playMinutes({String? breed, int? ageYears, required bool isCat}) {
    if (isCat) return ageYears != null && ageYears >= 8 ? 15 : 30;
    if (ageYears != null && ageYears >= 8) return 30;
    final highEnergy = _highEnergyBreeds.any(
      (keyword) => (breed ?? '').contains(keyword),
    );
    if (ageYears != null && ageYears < 1) return 40;
    return highEnergy ? 60 : 45;
  }

  /// 精力偏旺的犬种（判断「每天该玩多久」用；命中不了按一般犬种算）。
  static const List<String> _highEnergyBreeds = <String>[
    '哈士奇',
    '雪橇',
    '边牧',
    '牧羊',
    '金毛',
    '拉布拉多',
    '柯基',
    '柴犬',
    '萨摩耶',
    '德牧',
    '杜宾',
  ];

  /// 英文口径只接拉丁字母的品种名，中文品种退回 dog / cat（避免中英混排）。
  bool _isLatinName(String? value) {
    if (value == null) return false;
    return RegExp(r'^[A-Za-z][A-Za-z .\-]*$').hasMatch(value.trim());
  }

  /// 把名字拼成「泰山、玄武湖」这种顿号串（最多两个，多的用「等」收尾）。
  ///
  /// 英文口径只接拉丁字母的名字：中文地名 / 技能名拼进英文句子会中英混排，
  /// 那种情况返回 null，让文案退回不带名字的说法。
  String? _joinNames(List<String> names) {
    final usable = names
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .where((name) => !_english || _isLatinName(name))
        .toList(growable: false);
    if (usable.isEmpty) return null;
    final head = usable.take(2).toList(growable: false);
    return _english ? head.join(' and ') : head.join('、');
  }
}
