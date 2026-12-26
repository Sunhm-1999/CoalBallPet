import 'dart:convert';
import 'dart:typed_data';

import '../data/pet_food_safety_catalog.dart';
import '../data/pet_sex.dart';
import '../home/home_models.dart';
import '../network/api_client.dart';
import 'pet_food_models.dart';

/// 拍照识别失败的类型（页面按它给不同提示，不把技术细节甩给用户）。
enum PetFoodScanFailureKind {
  /// 客户端没有配置百炼 API Key（直连必需）。
  notConfigured,

  /// Key 无效 / 无权限（401、403）。
  unauthorized,

  /// 请求超时（识别比普通接口慢，超时单独一档）。
  timeout,

  /// 连接层失败（没网 / DNS / 建连被拒）。
  network,

  /// 服务端 5xx 或其它非 2xx。
  server,

  /// 返回体不是约定的 JSON，或里面没有可辨认的食物。
  badResponse,

  /// 请求被取消（用户离开页面等）。
  cancelled,
}

/// 拍照识别失败。[statusCode] 只在服务端返回非 2xx 时有值，供日志排查。
final class PetFoodScanException implements Exception {
  const PetFoodScanException(this.kind, {this.statusCode, this.detail});

  final PetFoodScanFailureKind kind;
  final int? statusCode;

  /// 服务端原始错误信息（不直接展示给用户）。
  final String? detail;

  @override
  String toString() =>
      'PetFoodScanException($kind, statusCode: $statusCode, detail: $detail)';
}

/// 智能体识别出来的结果。
final class PetFoodScanOutcome {
  const PetFoodScanOutcome({
    required this.item,
    required this.fromKnowledgeBase,
    required this.rawText,
  });

  /// 结果页直接渲染的食物条目。
  ///
  /// 命中包内知识库时就是那条**原条目**（介绍、猫狗结论与详情页逐字一致）；没命中时
  /// 由智能体返回的字段临时构造一条（[fromKnowledgeBase] 为 false）。
  final PetFoodItem item;

  /// 本条结果是否来自包内知识库（不是智能体临时构造的）。
  final bool fromKnowledgeBase;

  /// 智能体返回的原始文本（联调排查用，不进 UI）。
  final String rawText;
}

/// 拍照识别时一起送给智能体的**宠物画像**。
///
/// 用户口径（2026-10-21）：「根据今天吃什么选中的宠物，把这个宠物和我拍摄的图片一起送去
/// 识别」——所以这里带的是「今天吃什么」/「能不能吃」页当前选中的那一只（账号宠物、
/// 品种档或物种通用档），不是账号下全部宠物。
///
/// 智能体的返回结构仍然只分猫 / 狗（`pet_statuses`），画像的作用是让它的
/// `description` 按品种与年龄写得更具体；缺哪个字段就不写哪个，不拿「未知」占位。
final class PetFoodScanPetProfile {
  const PetFoodScanPetProfile({
    required this.species,
    this.name,
    this.breed,
    this.ageYears,
    this.sex = PetSex.unknown,
  });

  final HomePetSpecies species;

  /// 宠物名；品种档 / 物种通用档没有名字。
  final String? name;

  /// 品种落库名（如「金毛巡回犬」）。
  final String? breed;

  /// 年龄（岁）；不到一岁传 0。
  final int? ageYears;

  final PetSex sex;

  String get speciesLabel => switch (species) {
    HomePetSpecies.cat => '猫',
    HomePetSpecies.dog => '狗',
    HomePetSpecies.unknown => '宠物',
  };

  /// 拼进 prompt 的一句画像（「品种：金毛巡回犬；年龄：3 岁；性别：公」）。
  String get promptLine {
    final parts = <String>[];
    final breedText = breed?.trim() ?? '';
    if (breedText.isNotEmpty) parts.add('品种：$breedText');
    final nameText = name?.trim() ?? '';
    if (nameText.isNotEmpty) parts.add('名字：$nameText');
    final age = ageYears;
    if (age != null) parts.add(age <= 0 ? '年龄：不足 1 岁' : '年龄：$age 岁');
    if (sex.isKnown) {
      parts.add('性别：${sex == PetSex.male ? '公' : '母'}');
    }
    return parts.join('；');
  }
}

/// 「能不能吃」拍照识别的**客户端直连**实现：调用阿里云百炼应用
/// `POST https://dashscope.aliyuncs.com/api/v1/apps/{APP_ID}/completion`。
///
/// ## 为什么在客户端直连
///
/// 用户当次口径：「先使用客户端直接调用」。网关目前没有食物识别接口，先用百炼应用
/// 把真实识别跑通；APP_ID 不是密钥，可以直接进包，**API Key 只从本地 `.env`
/// （`--dart-define-from-file=.env` 的 `PET_FOOD_SCAN_DASHSCOPE_API_KEY`）或
/// `--dart-define` 注入**，不写进仓库。
///
/// ## 图片怎么传
///
/// 百炼应用调用支持 `input.image_list`，元素可以是公网 URL 或 Data URL（Base64）。
/// 照片是相机刚拍的字节，没有公网地址，因此走
/// `data:image/jpeg;base64,{base64}`（见百炼「应用调用」文档的 image_list 一节）。
///
/// ## 结果怎么落成页面要的形状
///
/// 智能体按约定输出 JSON；本类解析出「食物名 + 猫狗结论 + 原因」，先到包内知识库
/// [petFoodSafetyCatalog] 里找同一条食物（命中就用原条目，介绍与详情页一致），
/// 命中不了才用返回字段临时构造一条。字段名做**容错**：常见写法（`name` /
/// `food_name` / `verdict` / `dog_verdict` / `reason` …）都认，避免智能体提示词
/// 微调一次就把客户端解析打挂。
final class PetFoodScanAgent {
  PetFoodScanAgent(
    this._client,
    this._appId,
    this._apiKey, {
    required this.fallbackNote,
    this.timeout = const Duration(seconds: 30),
  });

  final ApiClient _client;
  final String _appId;
  final String _apiKey;

  /// 智能体没给原因时，临时条目用这句兜底（按 App 语言取，由 Provider 注入）。
  final String fallbackNote;

  /// 识别读超时：比普通接口长得多（视觉模型 + 应用编排）。
  final Duration timeout;

  Future<PetFoodScanOutcome> recognize({
    required Uint8List photo,
    required PetFoodScanPetProfile pet,
  }) async {
    if (_apiKey.trim().isEmpty) {
      throw const PetFoodScanException(PetFoodScanFailureKind.notConfigured);
    }
    if (photo.isEmpty) {
      throw const PetFoodScanException(PetFoodScanFailureKind.badResponse);
    }

    final Map<String, Object?> response;
    try {
      response = await _client.postJson(
        'apps/$_appId/completion',
        <String, Object?>{
          'input': <String, Object?>{
            'prompt': _prompt(pet),
            'image_list': <String>[_dataUrl(photo)],
          },
          'parameters': const <String, Object?>{},
          'debug': const <String, Object?>{},
        },
        headers: <String, String>{'Authorization': 'Bearer $_apiKey'},
        timeout: timeout,
      );
    } on ApiException catch (error) {
      throw _mapFailure(error.failure);
    }

    final output = response['output'];
    if (output is! Map) {
      throw const PetFoodScanException(PetFoodScanFailureKind.badResponse);
    }
    final text = output['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const PetFoodScanException(PetFoodScanFailureKind.badResponse);
    }

    final decoded = _decodeJsonObject(text);
    if (decoded == null) {
      throw PetFoodScanException(
        PetFoodScanFailureKind.badResponse,
        detail: text,
      );
    }

    final name = _stringOf(decoded, const <String>[
      'name',
      'food',
      'food_name',
      'foodName',
      '食物',
      '食物名',
    ]);
    if (name == null || name.trim().isEmpty || _isUnknownFood(name)) {
      throw PetFoodScanException(
        PetFoodScanFailureKind.badResponse,
        detail: text,
      );
    }

    final englishName = _stringOf(decoded, const <String>[
      'english_name',
      'englishName',
      'en_name',
      '英文名',
    ]);

    // 结论优先取智能体的 `pet_statuses`。带宠物画像后，真实返回的形状是
    // `[{pet_breed: "金毛巡回犬", status: 3}]`——**只给这一只宠物**；不带画像时
    // 是 `[{pet_breed: "猫", ...}, {pet_breed: "狗", ...}]` 两档。两种都要认。
    // status 口径（用 6 种食物对照确认）：2 = 可以吃，3 = 不能吃，1 = 未定/需注意。
    PetFoodVerdict? dogVerdict;
    PetFoodVerdict? catVerdict;
    // 品种名里没有「猫/狗/犬」字样的（如「布偶」「柯基」）：它只能是本次识别那只
    // 宠物的结论，循环结束后按 [pet] 的物种归属。
    PetFoodVerdict? unclassifiedVerdict;
    final statuses =
        _valueOf(decoded, const <String>[
          'pet_statuses',
          'petStatuses',
          'pet_status',
          'petStatus',
        ]) ??
        _valueOf(decoded, const <String>['statuses', 'status_list']);
    if (statuses is List) {
      for (final entry in statuses) {
        if (entry is! Map) continue;
        final breed = _stringOf(
          Map<String, Object?>.from(entry),
          const <String>[
            'pet_breed',
            'petBreed',
            'breed',
            'species',
            'pet',
            '动物',
            '宠物',
          ],
        );
        final verdict = _verdictFromStatus(
          entry['status'] ?? entry['verdict'] ?? entry['value'],
        );
        if (breed == null || verdict == null) continue;
        final normalized = breed.trim().toLowerCase();
        final isCat = normalized.contains('猫') || normalized.contains('cat');
        final isDog =
            normalized.contains('狗') ||
            normalized.contains('犬') ||
            normalized.contains('dog');
        if (isCat) catVerdict = verdict;
        if (isDog) dogVerdict = verdict;
        if (!isCat && !isDog) unclassifiedVerdict ??= verdict;
      }
    }
    if (unclassifiedVerdict != null) {
      switch (pet.species) {
        case HomePetSpecies.cat:
          catVerdict ??= unclassifiedVerdict;
        case HomePetSpecies.dog:
          dogVerdict ??= unclassifiedVerdict;
        case HomePetSpecies.unknown:
          catVerdict ??= unclassifiedVerdict;
          dogVerdict ??= unclassifiedVerdict;
      }
    }

    final overall = _verdictOf(
      _valueOf(decoded, const <String>[
        'verdict',
        'conclusion',
        'result',
        'safe',
        'can_eat',
        'edible',
        '结论',
      ]),
    );
    dogVerdict ??=
        _verdictOf(
          _valueOf(decoded, const <String>[
            'dog_verdict',
            'dogVerdict',
            'dog',
            '狗',
            '狗狗',
          ]),
        ) ??
        overall;
    catVerdict ??=
        _verdictOf(
          _valueOf(decoded, const <String>[
            'cat_verdict',
            'catVerdict',
            'cat',
            '猫',
            '猫咪',
          ]),
        ) ??
        overall;
    if (dogVerdict == null && catVerdict == null) {
      throw PetFoodScanException(
        PetFoodScanFailureKind.badResponse,
        detail: text,
      );
    }

    // 真实返回里原因 + 怎么喂合成一段 `description`；旧式 `reason` / `how_to_feed`
    // 只在没有 description 时再用。
    final description = _stringOf(decoded, const <String>[
      'description',
      'desc',
      '原因',
      '说明',
    ]);
    final reason = _stringOf(decoded, const <String>[
      'reason',
      'note',
      'explanation',
      'why',
      '原因',
      '说明',
    ]);
    final howToFeed = _stringOf(decoded, const <String>[
      'how_to_feed',
      'howToFeed',
      'feeding',
      'tips',
      'advice',
      '怎么喂',
      '喂法',
      '建议',
    ]);
    final note = description != null && description.trim().isNotEmpty
        ? description.trim()
        : <String>[
            if (reason != null && reason.trim().isNotEmpty) reason.trim(),
            if (howToFeed != null && howToFeed.trim().isNotEmpty)
              howToFeed.trim(),
          ].join('\n');

    final matched = _matchCatalog(name.trim(), englishName?.trim());
    if (matched != null) {
      // 命中知识库：结论取「知识库与智能体里更保守的一档」——宠物食品的代价不对称：
      // 把不能吃的说成能吃，比反过来严重得多。牛油果就是真实例子：知识库给「注意」，
      // 智能体给「不能吃」（果皮/果核有毒），结果页应当落在更保守的「不能吃」。
      //
      // 智能体**只评估了本次识别那一只**（带画像后 `pet_statuses` 只有一条），所以
      // 另一个物种没有 AI 结论时直接用知识库原档，不拿这只的结论去覆盖别人。
      //
      // 介绍默认用知识库那条（与详情页逐字一致）；只有**结论被智能体抬高**时才改用
      // 智能体的 description——否则会出现「结论：不能吃 + 介绍：少量可以」的自相矛盾。
      final dog = dogVerdict == null
          ? matched.dogVerdict
          : _moreConservative(matched.dogVerdict, dogVerdict);
      final cat = catVerdict == null
          ? matched.catVerdict
          : _moreConservative(matched.catVerdict, catVerdict);
      final escalated = dog != matched.dogVerdict || cat != matched.catVerdict;
      final useAgentNote = escalated && note.isNotEmpty;
      return PetFoodScanOutcome(
        item: PetFoodItem(
          id: matched.id,
          name: matched.name,
          englishName: matched.englishName,
          category: matched.category,
          dogVerdict: dog,
          catVerdict: cat,
          note: useAgentNote ? note : matched.note,
          noteEnglish: useAgentNote ? note : matched.noteEnglish,
          aliases: matched.aliases,
        ),
        fromKnowledgeBase: true,
        rawText: text,
      );
    }

    // 没命中知识库：智能体只给了本次这只宠物的结论，另一个物种没有更可靠来源，
    // 沿用同一档（保守起见不凭空造出「另一个物种能吃」）。
    final resolvedDog = dogVerdict ?? catVerdict!;
    final resolvedCat = catVerdict ?? dogVerdict!;

    return PetFoodScanOutcome(
      item: PetFoodItem(
        id: 'scan-${_stableId(name.trim())}',
        name: name.trim(),
        englishName: englishName?.trim() ?? '',
        category: PetFoodCategory.other,
        dogVerdict: resolvedDog,
        catVerdict: resolvedCat,
        note: note.isEmpty ? fallbackNote : note,
        // 智能体目前只回中文；英文界面回落中文原因（[displayNote] 的既有口径）。
        noteEnglish: note.isEmpty ? fallbackNote : note,
      ),
      fromKnowledgeBase: false,
      rawText: text,
    );
  }

  /// 发给智能体的指令：图片 +「今天吃什么」选中的那只宠物的画像。
  ///
  /// prompt 只问这一只：真实返回据此把 `pet_statuses` 收成**一条**，`pet_breed`
  /// 写的是品种名（如「金毛巡回犬」）而不是「猫 / 狗」。画像让 `description` 按
  /// 品种、年龄、性别写得更具体；解析侧对两种形状都做了兼容。
  String _prompt(PetFoodScanPetProfile pet) {
    final profile = pet.promptLine;
    final profileSentence = profile.isEmpty
        ? ''
        : '这只宠物的信息：$profile。请结合它的品种、年龄和性别给建议。';
    return '请识别这张照片里的食物，并判断这只${pet.speciesLabel}能不能吃、要注意什么。'
        '$profileSentence'
        '只返回约定的 JSON，不要输出多余文字。';
  }

  /// 照片字节 → Data URL。相机输出 JPEG，固定用 image/jpeg。
  String _dataUrl(Uint8List photo) =>
      'data:image/jpeg;base64,${base64Encode(photo)}';

  PetFoodScanException _mapFailure(ApiFailure failure) {
    return switch (failure) {
      ApiCancelledFailure() => const PetFoodScanException(
        PetFoodScanFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => const PetFoodScanException(
        PetFoodScanFailureKind.timeout,
      ),
      ApiConnectionFailure() => const PetFoodScanException(
        PetFoodScanFailureKind.network,
      ),
      ApiUnsupportedFailure() => const PetFoodScanException(
        PetFoodScanFailureKind.network,
      ),
      ApiServerFailure(:final statusCode) => PetFoodScanException(
        statusCode == 401 || statusCode == 403
            ? PetFoodScanFailureKind.unauthorized
            : PetFoodScanFailureKind.server,
        statusCode: statusCode,
      ),
      ApiContractFailure() => const PetFoodScanException(
        PetFoodScanFailureKind.badResponse,
      ),
    };
  }

  /// 从智能体文本里抽出**第一个** JSON 对象。
  ///
  /// 允许模型把 JSON 包在 ```json 围栏里、或在前后多写一句解释；围栏之外的东西直接
  /// 丢掉。抽不出来返回 null（调用方按 badResponse 处理）。
  Map<String, Object?>? _decodeJsonObject(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    try {
      final decoded = jsonDecode(text.substring(start, end + 1));
      if (decoded is! Map) return null;
      return <String, Object?>{
        for (final entry in decoded.entries) entry.key.toString(): entry.value,
      };
    } on FormatException {
      return null;
    }
  }

  /// 按候选键名取字符串值（忽略大小写与下划线）。
  String? _stringOf(Map<String, Object?> source, List<String> keys) {
    final value = _valueOf(source, keys);
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    return null;
  }

  Object? _valueOf(Map<String, Object?> source, List<String> keys) {
    for (final key in keys) {
      if (source.containsKey(key)) return source[key];
    }
    final normalized = <String, Object?>{
      for (final entry in source.entries) _normalizeKey(entry.key): entry.value,
    };
    for (final key in keys) {
      final value = normalized[_normalizeKey(key)];
      if (value != null) return value;
    }
    return null;
  }

  String _normalizeKey(String key) =>
      key.toLowerCase().replaceAll(RegExp(r'[\s_\-]'), '');

  /// 两档结论取更保守的一档（`danger` > `caution` > `safe`）。
  PetFoodVerdict _moreConservative(PetFoodVerdict a, PetFoodVerdict b) {
    int rank(PetFoodVerdict verdict) => switch (verdict) {
      PetFoodVerdict.safe => 0,
      PetFoodVerdict.caution => 1,
      PetFoodVerdict.danger => 2,
    };
    return rank(a) >= rank(b) ? a : b;
  }

  /// `pet_statuses[].status` 的数字档位 → 页面三档。
  ///
  /// 用 6 种食物对照确认（苹果 / 香蕉 / 奶酪 / 鸡胸肉 / 水煮蛋 / 西瓜 = 2；
  /// 巧克力 / 葡萄 / 牛油果 = 3）：**2 = 可以吃，3 = 不能吃**，1 未在样本中出现，
  /// 按「未定/需注意」保守处理。数字同时兼容字符串形式的 `"2"`。
  PetFoodVerdict? _verdictFromStatus(Object? raw) {
    if (raw is num) {
      return switch (raw.toInt()) {
        1 => PetFoodVerdict.caution,
        2 => PetFoodVerdict.safe,
        3 => PetFoodVerdict.danger,
        _ => null,
      };
    }
    if (raw is String) {
      final value = raw.trim();
      final number = int.tryParse(value);
      if (number != null) {
        return switch (number) {
          1 => PetFoodVerdict.caution,
          2 => PetFoodVerdict.safe,
          3 => PetFoodVerdict.danger,
          _ => null,
        };
      }
      return _verdictOf(value);
    }
    return null;
  }

  /// 结论值解析：兼容英文机器码、中文档名与布尔。
  PetFoodVerdict? _verdictOf(Object? raw) {
    if (raw is bool) {
      return raw ? PetFoodVerdict.safe : PetFoodVerdict.danger;
    }
    if (raw is! String) return null;
    final value = raw.trim().toLowerCase();
    if (value.isEmpty) return null;
    if (value.contains('不能') ||
        value.contains('不可') ||
        value.contains('禁忌') ||
        value.contains('危险') ||
        value.contains('禁止') ||
        value.contains('有毒') ||
        value == 'danger' ||
        value == 'dangerous' ||
        value == 'unsafe' ||
        value == 'no' ||
        value == 'never') {
      return PetFoodVerdict.danger;
    }
    if (value.contains('谨慎') ||
        value.contains('注意') ||
        value.contains('限量') ||
        value.contains('少量') ||
        value.contains('适量') ||
        value == 'caution' ||
        value == 'careful' ||
        value == 'risky' ||
        value == 'warning') {
      return PetFoodVerdict.caution;
    }
    if (value.contains('能吃') ||
        value.contains('可以吃') ||
        value.contains('安全') ||
        value == 'safe' ||
        value == 'yes' ||
        value == 'ok') {
      return PetFoodVerdict.safe;
    }
    return null;
  }

  /// 智能体说「没认出食物」时不要进结果页。
  bool _isUnknownFood(String name) {
    final value = name.trim().toLowerCase();
    return value == 'unknown' ||
        value == 'none' ||
        value == 'null' ||
        value == 'n/a' ||
        value.contains('无法识别') ||
        value.contains('未识别') ||
        value.contains('没有食物') ||
        value.contains('不是食物');
  }

  /// 到包内知识库找同一条食物。
  ///
  /// 两层：**精确同名**（含英文名与别名）优先；否则用「AI 名称包含知识库名」兜一层，
  /// 取命中的最长名字（「红富士苹果」→「苹果」），避免「葡萄干」被短名「葡萄」抢走
  /// ——精确层已经能命中「葡萄干」，包含层只在没精确命中时才跑。
  PetFoodItem? _matchCatalog(String name, String? englishName) {
    final targets = <String>[
      name,
      if (englishName != null && englishName.isNotEmpty) englishName,
    ].map(_normalizeFoodName).where((value) => value.isNotEmpty).toList();
    if (targets.isEmpty) return null;

    for (final item in petFoodSafetyCatalog) {
      final names = <String>[
        item.name,
        item.englishName,
        ...item.aliases,
      ].map(_normalizeFoodName);
      for (final itemName in names) {
        if (itemName.isEmpty) continue;
        if (targets.contains(itemName)) return item;
      }
    }

    PetFoodItem? best;
    var bestLength = 1;
    for (final item in petFoodSafetyCatalog) {
      final names = <String>[
        item.name,
        item.englishName,
        ...item.aliases,
      ].map(_normalizeFoodName);
      for (final itemName in names) {
        if (itemName.isEmpty) continue;
        for (final target in targets) {
          if (target.contains(itemName) && itemName.length > bestLength) {
            best = item;
            bestLength = itemName.length;
          }
        }
      }
    }
    return best;
  }

  String _normalizeFoodName(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[\s·・,，。()（）]'), '');

  /// 临时条目的稳定 id：同一食物名每次都得到同一个 id（结果页 key 不跳）。
  String _stableId(String value) {
    var hash = 0x811C9DC5;
    for (final byte in utf8.encode(value)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}
