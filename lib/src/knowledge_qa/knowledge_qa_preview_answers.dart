import '../config/app_config.dart';
import 'knowledge_qa_models.dart';

/// Preview（mock）回答模板库。
///
/// 仅用于模拟后端未就绪阶段的演示与测试；正式回答由服务端对接 DeepSeek
/// 生成，服务端 system prompt 承担同样的红线约束（不诊断、不给剂量、
/// 不推荐人药、急诊强制就医引导）。
///
/// 国际化口径（SPEC §2.3「常量数据表」）：**中文模板表逐字保留**，英文内容
/// 走并列的 `*En` 表，由 [answerFor] / [emergency] 按 [AppLanguage] 选表。
/// 关键词（`keywords`）是**匹配用值不是文案**：中文表的关键词一个字都没动，
/// 中文提问的命中行为与改造前完全一致；英文表自带英文关键词，否则英文提问
/// 会永远落到兜底模板。
final class KnowledgeQaPreviewAnswers {
  const KnowledgeQaPreviewAnswers._();

  static const _emergencyAnswer =
      '请立即带宠物去最近的宠物医院，不要自行喂药或催吐。\n\n'
      '去医院的路上请保持宠物安静、避免剧烈搬动；如果和误食有关，带上食物/药品包装或样本给医生看。\n\n'
      '途中注意保暖（小型/幼宠）并保持通风，记录症状出现时间和频率，方便医生快速判断。';

  static const _emergencyFollowUps = <String>['去医院前需要准备什么？', '路上怎么安抚宠物更安全？'];

  /// 按问题关键词命中模板生成 mock 回答与追问题。
  ///
  /// [language] 缺省中文：缺省口径下模板、关键词与输出与改造前逐字一致。
  static ({String answer, List<String> followUps}) answerFor(
    String question,
    KnowledgeQaPetContext? pet, {
    AppLanguage language = AppLanguage.chinese,
  }) {
    final normalized = question.toLowerCase();
    final english = language == AppLanguage.english;
    final templates = english ? _templatesEn : _templates;
    final matched = templates.firstWhere(
      (template) => template.keywords.any(normalized.contains),
      orElse: () => english ? _fallbackTemplateEn : _fallbackTemplate,
    );
    final answer = matched.build(normalized, pet, language);
    return (answer: answer, followUps: matched.followUps);
  }

  /// 急诊红线固定模板（免费，不消费免费额度）。
  static ({String answer, List<String> followUps}) emergency({
    AppLanguage language = AppLanguage.chinese,
  }) {
    if (language == AppLanguage.english) {
      return (answer: _emergencyAnswerEn, followUps: _emergencyFollowUpsEn);
    }
    return (answer: _emergencyAnswer, followUps: _emergencyFollowUps);
  }

  static String _petName(KnowledgeQaPetContext? pet, AppLanguage language) {
    final name = pet?.name;
    if (name == null || name.trim().isEmpty) return '';
    return language == AppLanguage.english
        ? 'About your $name:\n\n'
        : '关于你家$name：\n\n';
  }
}

final class _AnswerTemplate {
  const _AnswerTemplate({
    required this.keywords,
    required this.sections,
    required this.followUps,
  });

  final List<String> keywords;
  final List<String> sections;
  final List<String> followUps;

  String build(
    String question,
    KnowledgeQaPetContext? pet,
    AppLanguage language,
  ) {
    final prefix = KnowledgeQaPreviewAnswers._petName(pet, language);
    return '$prefix${sections.join('\n\n')}';
  }
}

const _fallbackTemplate = _AnswerTemplate(
  keywords: <String>[],
  sections: <String>[
    '先别着急，这个问题可以从「发生了什么 → 怎么观察 → 什么情况要就医」三步来看。',
    '1. 先观察：宠物精神、食欲、排便/排尿是否正常，症状持续了多久，是否伴随其他异常。',
    '2. 日常处理：先保证干净饮水和舒适环境，暂停新食物/零食，避免自行用药，尤其是人用药物。',
    '3. 就医信号：如果出现精神萎靡、呕吐/腹泻不止、出血、呼吸困难或超过 24 小时不进食，请尽快就医。',
    '如果描述更多细节（品种、年龄、症状持续时间、最近吃过什么），我可以给出更具体的建议。',
  ],
  followUps: <String>['宠物日常护理有哪些要注意的？', '怎么让宠物的作息更规律？'],
);

const _templates = <_AnswerTemplate>[
  _AnswerTemplate(
    keywords: <String>['拉肚子', '腹泻', '软便', '拉稀'],
    sections: <String>[
      '拉肚子先别慌，按这四步排查：',
      '1. 可能原因：换粮/喂食变化、着凉、应激（环境变化）、寄生虫、吃得太多或太杂。',
      '2. 家庭护理：先暂停零食和难消化的食物，给易消化的清淡食物（如兽医推荐的处方粮/白粥），保证充足饮水防止脱水。',
      '3. 用药红线：不要擅自喂人用止泻药；宠物专用益生菌可在医生指导下使用，但也不建议自行判断剂量。',
      '4. 就医信号：便血/拉血、呕吐不止、精神明显变差、幼宠或老年宠物腹泻超过 24 小时，请尽快就医。',
    ],
    followUps: <String>['平时怎么帮宠物调理肠胃？', '换粮时怎么平稳过渡？', '宠物每天喝多少水合适？'],
  ),
  _AnswerTemplate(
    keywords: <String>['呕吐', '吐了', '吐黄水', '干呕', '吐白沫'],
    sections: <String>[
      '呕吐要先分清是「偶尔一次」还是「反复吐」，处理方式完全不同：',
      '1. 偶尔一次且精神正常：可能是吃太快、空腹吐黄水或轻微肠胃不适，先观察 6-12 小时，暂停零食、少量多次喂水。',
      '2. 反复呕吐：先考虑异物、饮食不当、寄生虫或肠胃疾病，不要喂食喂药，避免刺激。',
      '3. 特别提醒：呕吐物带血、呕吐不止、伴随精神萎靡或肚子明显鼓胀，可能存在异物梗阻等急症，请尽快就医。',
      '4. 幼宠呕吐更要警惕：幼犬猫抵抗力弱，呕吐加精神差请尽早去医院。',
    ],
    followUps: <String>['宠物吃饭太快怎么纠正？', '一天喂几顿比较合适？', '怎么挑选合适的粮碗和水碗？'],
  ),
  _AnswerTemplate(
    keywords: <String>['叫声', '叫是什么', '汪汪', '喵喵', '咕噜', '叫代表'],
    sections: <String>[
      '宠物的叫声要和肢体语言一起看，单听声音容易误会：',
      '1. 狗狗：短促连续的「汪汪」多半是兴奋/邀请玩耍；长嚎多与孤独或分离有关；低吼是警告信号，先别伸手。',
      '2. 猫咪：「喵喵」是猫和人类沟通的方式，饿了、想玩、不舒服都会喵；咕噜咕噜一般代表舒适满足，但也可能在紧张或疼痛时出现。',
      '3. 怎么判断：结合尾巴、耳朵、身体姿态一起看——炸毛/夹尾/飞机耳往往说明害怕或紧张。',
      '4. 需要留意：如果叫声突然变得频繁、嘶哑或伴随躲藏、食欲下降，可能有身体不适，建议就医排查。',
    ],
    followUps: <String>['猫咕噜咕噜一定是开心吗？', '狗狗晚上一直叫怎么办？'],
  ),
  _AnswerTemplate(
    keywords: <String>['牛奶', '喝奶', '羊奶', '酸奶'],
    sections: <String>[
      '不建议给猫狗喂普通牛奶：',
      '1. 大部分猫狗有乳糖不耐受，喝牛奶容易引起腹泻、软便和肠胃不适。',
      '2. 如果确实想补充，选择宠物专用的羊奶粉或零乳糖宠物奶，并先少量试喂观察肠胃反应。',
      '3. 不要用牛奶代替水，日常饮水还是以干净的凉白开为主。',
      '4. 已经喝了牛奶出现拉肚子：先停喂、观察精神，一般 1-2 天会自行恢复；持续腹泻或精神差请就医。',
    ],
    followUps: <String>['宠物可以喝酸奶吗？', '幼猫可以喝羊奶粉吗？'],
  ),
  _AnswerTemplate(
    keywords: <String>['新手', '准备什么', '养猫', '养狗', '第一次'],
    sections: <String>[
      '新手接宠物回家，先把这五样备齐：',
      '1. 吃喝：靠谱的幼宠粮/全价粮、两个水碗（或宠物饮水机）、粮碗。',
      '2. 排泄：猫砂盆+猫砂（猫），尿垫/定点排便用品（狗）。',
      '3. 舒适与安全：笼/航空箱或独立小房间作为适应期空间，收起电线、易碎品和有毒植物（百合对猫有毒）。',
      '4. 玩具与安抚：猫抓板/逗猫棒，狗玩具/磨牙棒；初次到家先给宠物安静适应 1-3 天，别急着抱。',
      '5. 健康准备：到家后尽快约体检、按年龄安排疫苗和驱虫，并保存就近宠物医院的联系方式。',
    ],
    followUps: <String>['新猫到家第一天怎么适应？', '怎么给新宠物布置舒适的小窝？'],
  ),
  _AnswerTemplate(
    keywords: <String>['绝育', '阉割', '节育'],
    sections: <String>[
      '绝育时机和准备：',
      '1. 常见建议：猫一般 6-8 月龄左右，狗按体型和品种通常在 6-12 月龄；具体以医生评估为准，发情期一般建议结束后再做。',
      '2. 术前：提前体检（血常规/生化）、禁食禁水 6-8 小时，和医生确认麻醉方案。',
      '3. 术后：佩戴伊丽莎白圈防止舔伤口，伤口保持干燥，限制跑跳 7-10 天，按时拆线/复查。',
      '4. 绝育能降低某些生殖系统疾病和发情期走失风险，但不会改变性格；术后注意控制饮食防止发胖。',
    ],
    followUps: <String>['怎么帮绝育后的宠物控制体重？', '平时怎么带宠物多运动？'],
  ),
  _AnswerTemplate(
    keywords: <String>['驱虫', '虫'],
    sections: <String>[
      '驱虫频率建议（以产品说明和医生建议为准）：',
      '1. 体外驱虫：常见频率是每月 1 次（尤其夏季虫多）；纯室内猫可视情况遵医嘱延长。',
      '2. 体内驱虫：常见频率是每 3 个月 1 次；幼宠一般 2 周龄起按医生方案首驱。',
      '3. 注意：驱虫药按体重选择剂量，不要混用人用驱虫药；怀孕/哺乳期宠物需选安全产品。',
      '4. 如果发现大便里有虫或频繁挠耳蹭地，先带去化验确定虫种再对症用药。',
    ],
    followUps: <String>['怎么预防家里滋生跳蚤？', '宠物外出回家后怎么清洁？'],
  ),
  _AnswerTemplate(
    keywords: <String>['疫苗', '打针', '狂犬'],
    sections: <String>[
      '疫苗常见安排：',
      '1. 幼犬猫首免一般从 6-8 周龄开始，每 2-4 周 1 针，最后一针不早于 16 周龄；1 岁左右加强 1 针。之后核心疫苗每 3 年加强一次，狂犬按当地规定每年 1 针。',
      '2. 猫白血病、犬窝咳、钩端螺旋体等，要不要打按生活风险和医生建议评估。',
      '3. 狂犬疫苗按当地规定接种，猫狗都建议按时打。',
      '4. 打针前提：宠物要健康（无发热/腹泻/精神差），打完后观察 30 分钟，当天避免洗澡和剧烈运动。',
      '5. 疫苗不是 100% 保护，接种后仍然要注意环境卫生和避免接触不明来源的宠物。',
    ],
    followUps: <String>['怎么让宠物不害怕去医院？', '宠物多久洗一次澡合适？'],
  ),
  _AnswerTemplate(
    keywords: <String>['掉毛', '脱毛', '皮肤病', '皮屑', '结痂', '红疹', '瘙痒'],
    sections: <String>[
      '掉毛先分清「正常换毛」还是「异常掉毛」：',
      '1. 正常换毛：季节性大面积均匀掉毛，皮肤没有异常，精神食欲正常。',
      '2. 异常信号：局部秃斑、红肿、结痂、皮屑增多、频繁抓挠或舔咬，可能是真菌/寄生虫/过敏。',
      '3. 处理：先别乱涂药，去医院做皮肤刮片/灯检确定原因；日常勤梳毛、保持环境干燥。',
      '4. 营养角度：长期掉毛严重且毛质干枯，可和医生确认是否需要补充必需脂肪酸。',
    ],
    followUps: <String>['换毛季怎么打理毛发？', '怎么让宠物乖乖配合梳毛？'],
  ),
  _AnswerTemplate(
    keywords: <String>['拆家', '乱叫', '咬东西', '分离焦虑'],
    sections: <String>[
      '拆家和乱叫大多是「精力没消耗完」或「安全感不足」：',
      '1. 先满足运动量：狗每天按体型保证 30-60 分钟散步/游戏，猫每天安排 2-3 次逗猫棒互动。',
      '2. 环境丰容：给磨牙/嗅闻玩具、漏食球、猫爬架，把「该咬的东西」准备好，减少破坏冲动。',
      '3. 出门前：避免夸张告别，留安抚玩具；短时间离家可从几分钟开始练习适应。',
      '4. 如果拆家伴随剧烈哭叫、自伤或攻击，建议咨询行为医生，不要打骂。',
    ],
    followUps: <String>['狗狗分离焦虑怎么训练？', '猫总是半夜叫怎么办？'],
  ),
  _AnswerTemplate(
    keywords: <String>['踩奶', '咕噜咕噜'],
    sections: <String>[
      '踩奶是猫咪的「幸福小动作」：',
      '1. 幼猫吃奶时会踩踏母猫乳房促进泌乳，长大后踩奶通常代表放松、安全感和满足。',
      '2. 常见场景：在柔软的毯子、主人腿上踩，伴随咕噜咕噜，说明它把你当成了信赖的家人。',
      '3. 无需干预，把指甲定期剪短避免抓伤即可；如果踩奶时伴随频繁叫唤或躲藏，再留意是否有不适。',
    ],
    followUps: <String>['猫踩奶的时候可以摸它吗？', '咕噜咕噜一定是舒服吗？'],
  ),
  _AnswerTemplate(
    keywords: <String>['不吃', '没食欲', '不吃饭', '挑食'],
    sections: <String>[
      '突然不吃东西，先按顺序排查：',
      '1. 环境与食物：是否换了粮/碗/位置，食物是否变质，天气过热也会影响食欲。',
      '2. 身体状态：观察精神、体温、呕吐腹泻情况；猫超过 24 小时不吃容易脂肪肝，需要更早干预。',
      '3. 口腔问题：流口水、口臭、咀嚼困难可能是牙病或口炎。',
      '4. 就医信号：不吃超过 24 小时、伴随呕吐/精神差/疼痛表现，或幼宠/老年宠物，请尽快就医。',
    ],
    followUps: <String>['怎么提高宠物的吃饭兴趣？', '宠物挑食怎么温和纠正？'],
  ),
];

// -----------------------------------------------------------------------------
// 英文模板库（仅英文界面取用）。
//
// 与中文表**一一对应**：同一顺序、同一条数（12 条症状/主题模板 + 1 条兜底），
// 每条的分段数与追问题数量也与中文表一致，方便逐条对照维护。
// -----------------------------------------------------------------------------

const _emergencyAnswerEn =
    'Take your pet to the nearest vet clinic right away. Do not medicate or try to make them vomit on your own.\n\n'
    'Keep your pet calm on the way and avoid rough handling. If this involves something swallowed, bring the food or medicine packaging (or a sample) for the vet.\n\n'
    'Keep them warm (small or young pets) and the air moving, and note when symptoms started and how often they happen so the vet can judge quickly.';

const _emergencyFollowUpsEn = <String>[
  'What should I prepare before we go?',
  'How do I keep my pet calm on the way?',
];

const _fallbackTemplateEn = _AnswerTemplate(
  keywords: <String>[],
  sections: <String>[
    'No need to panic. Look at this in three steps: what happened, what to watch for, and when to see a vet.',
    '1. Watch first: energy, appetite, stool and urine, how long it has lasted, and whether anything else looks off.',
    '2. At home: keep clean water and a comfortable space, pause new foods and treats, and avoid medication on your own — especially human medicine.',
    '3. See a vet if you notice low energy, ongoing vomiting or diarrhea, bleeding, trouble breathing, or no eating for over 24 hours.',
    'Share a few more details (breed, age, how long it has lasted, what they recently ate) and I can be more specific.',
  ],
  followUps: <String>[
    'What daily care should I watch for?',
    'How can I keep my pet on a steadier routine?',
  ],
);

const _templatesEn = <_AnswerTemplate>[
  _AnswerTemplate(
    keywords: <String>['diarrhea', 'loose stool', 'soft stool', 'runny stool'],
    sections: <String>[
      'Loose stool? Stay calm and work through these four steps:',
      '1. Likely causes: a food switch or feeding change, getting cold, stress (environment changes), parasites, or eating too much or too many different things.',
      '2. Home care: pause treats and hard-to-digest food, offer something bland and easy to digest (a vet-recommended prescription diet or plain rice porridge), and keep water available to prevent dehydration.',
      "3. Medication line: don't reach for human anti-diarrheal drugs. Pet probiotics can be used under a vet's guidance, but don't guess the dose yourself.",
      '4. See a vet if: there is blood in the stool, vomiting will not stop, energy drops clearly, or a puppy, kitten or senior pet has had diarrhea for over 24 hours.',
    ],
    followUps: <String>[
      "How do I help my pet's digestion day to day?",
      'How do I switch food without upsetting them?',
      'How much water should my pet drink daily?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>[
      'vomit',
      'vomiting',
      'threw up',
      'throwing up',
      'yellow bile',
      'white foam',
    ],
    sections: <String>[
      'With vomiting, first tell a one-off apart from repeated vomiting — the response is completely different:',
      '1. One-off with normal energy: often eating too fast, an empty stomach bringing up bile, or mild stomach upset. Watch for 6-12 hours, pause treats, and offer small sips of water often.',
      '2. Repeated vomiting: think foreign object, bad food, parasites or a stomach condition first. Do not feed or medicate, and avoid anything that irritates the stomach.',
      '3. Important: vomit with blood, vomiting that will not stop, low energy or a clearly bloated belly can mean an emergency such as an obstruction. See a vet right away.',
      '4. Be extra careful with young pets: puppies and kittens have weaker defenses, so vomiting plus low energy means go to the clinic early.',
    ],
    followUps: <String>[
      'How do I slow down a pet that eats too fast?',
      'How many meals a day is right?',
      'How do I pick the right food and water bowls?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>['bark', 'meow', 'purr', 'howl', 'whine', 'noise'],
    sections: <String>[
      'Read the sound together with body language — the voice alone is easy to misread:',
      '1. Dogs: short repeated barks usually mean excitement or an invitation to play; long howls often point to loneliness or separation; a low growl is a warning, so keep your hands back.',
      '2. Cats: meowing is how cats talk to people — hungry, playful or uncomfortable all sound like a meow. Purring usually means content and relaxed, but it can also show up when a cat is tense or in pain.',
      '3. How to tell: read the tail, ears and posture together — puffed fur, a tucked tail or flattened ears usually mean fear or stress.',
      '4. Worth checking: if the sound suddenly becomes frequent or hoarse, or comes with hiding and a drop in appetite, something physical may be wrong. Have a vet take a look.',
    ],
    followUps: <String>[
      'Does purring always mean a cat is happy?',
      'What if my dog barks all night?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>['milk', 'goat milk', 'yogurt', 'dairy'],
    sections: <String>[
      "It's best not to give cats and dogs regular cow's milk:",
      "1. Most cats and dogs are lactose intolerant, so cow's milk easily causes diarrhea, soft stool and stomach upset.",
      '2. If you do want to add milk, choose pet-specific goat milk powder or lactose-free pet milk, and start with a small amount to watch how the stomach reacts.',
      '3. Do not use milk instead of water. Clean, plain water should stay the main drink.',
      '4. If diarrhea shows up after milk: stop the milk and watch their energy. It usually settles in 1-2 days. Ongoing diarrhea or low energy means see a vet.',
    ],
    followUps: <String>[
      'Can my pet have yogurt?',
      'Can a kitten have goat milk powder?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>[
      'new pet',
      'first cat',
      'first dog',
      'first time',
      'getting a cat',
      'getting a dog',
    ],
    sections: <String>[
      'Bringing home your first pet? Have these five things ready:',
      '1. Food and water: a reliable growth or complete diet, two water bowls (or a pet fountain) and a food bowl.',
      '2. Bathroom: a litter box plus litter (cats); pee pads or a set toilet spot (dogs).',
      '3. Comfort and safety: a crate, carrier or small separate room for the settling-in period, and put away cables, breakables and toxic plants (lilies are toxic to cats).',
      '4. Play and comfort: a scratching post and wand toy for cats, chew and fetch toys for dogs. Give a new pet 1-3 quiet days to settle — do not rush to pick them up.',
      '5. Health: book a checkup soon after arrival, schedule vaccines and deworming by age, and save the number of the nearest vet clinic.',
    ],
    followUps: <String>[
      'How do I help a new cat settle on day one?',
      'How do I set up a cozy spot for a new pet?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>['spay', 'neuter', 'steriliz', 'sterilis'],
    sections: <String>[
      'Timing and preparation for spay/neuter:',
      '1. Common guidance: cats around 6-8 months, dogs usually 6-12 months depending on size and breed. Your vet assessment decides; if she is in heat, it is usually best to wait until it ends.',
      '2. Before surgery: get bloodwork and a chemistry panel ahead of time, fast food and water for 6-8 hours, and confirm the anesthesia plan with the vet.',
      '3. After surgery: use an Elizabethan collar to stop licking, keep the incision dry, limit running and jumping for 7-10 days, and keep the stitch-removal or recheck appointment.',
      '4. Spay/neuter lowers the risk of some reproductive diseases and of a pet going missing while in heat, but it does not change personality. Watch food intake afterwards to avoid weight gain.',
    ],
    followUps: <String>[
      'How do I keep weight off after spay/neuter?',
      'How do I get my pet moving more?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>['deworm', 'worm', 'parasite', 'flea', 'tick'],
    sections: <String>[
      'Suggested deworming schedule (follow the product label and your vet):',
      '1. External parasites: commonly once a month, especially in summer when bugs are everywhere. For indoor-only cats, a vet may say you can stretch the interval.',
      "2. Internal parasites: commonly once every 3 months. Young pets usually start their first deworming from about 2 weeks of age, on the vet's plan.",
      '3. Note: dose by body weight, and never mix in dewormers made for people. Pregnant or nursing pets need a product that is safe for them.',
      '4. If you see worms in the stool, or your pet keeps scratching its ears or scooting, get a stool test first to identify the worm before treating.',
    ],
    followUps: <String>[
      'How do I keep fleas out of the house?',
      'How do I clean my pet after a walk outside?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>['vaccine', 'vaccination', 'shot', 'rabies', 'jab'],
    sections: <String>[
      'Common vaccine schedule:',
      '1. Puppies and kittens usually start at 6-8 weeks, one dose every 2-4 weeks, with the last at 16 weeks or older; a booster at around 1 year. After that, core vaccines every 3 years, and rabies yearly as local rules require.',
      '2. Risk-based vaccines such as FeLV, kennel cough and leptospirosis depend on lifestyle and advice from your vet.',
      '3. Rabies is given per local rules, and both cats and dogs should stay on schedule.',
      '4. Before the shot: your pet should be healthy (no fever, diarrhea or low energy). Watch for 30 minutes afterwards, and skip bathing and hard exercise that day.',
      '5. Vaccines are not 100% protection. Keep the environment clean and avoid contact with pets of unknown origin afterwards.',
    ],
    followUps: <String>[
      'How do I make vet visits less scary?',
      'How often should I bathe my pet?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>[
      'shed',
      'hair loss',
      'dandruff',
      'scab',
      'rash',
      'itch',
      'skin',
    ],
    sections: <String>[
      'First tell normal shedding apart from abnormal hair loss:',
      '1. Normal shedding: seasonal, even hair loss over a large area, with normal skin, energy and appetite.',
      '2. Warning signs: bald patches, redness, scabs, more dandruff, or constant scratching and licking — possibly fungus, parasites or allergies.',
      '3. What to do: do not smear on random ointments. Have a vet do a skin scrape or lamp exam to find the cause, and brush regularly while keeping the environment dry.',
      '4. Nutrition: if heavy shedding and a dry, dull coat last a long time, ask your vet whether essential fatty acids are needed.',
    ],
    followUps: <String>[
      'How do I handle coat care in shedding season?',
      'How do I get my pet to accept brushing?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>[
      'destructive',
      'chew',
      'tear up',
      'separation anxiety',
      'barking',
    ],
    sections: <String>[
      'Destroying things and constant barking usually come down to unused energy or not feeling secure:',
      '1. Meet the exercise need first: dogs need 30-60 minutes of walking and play a day depending on size; cats need 2-3 wand-toy sessions a day.',
      '2. Enrich the space: chew and sniff toys, puzzle feeders, cat trees. Give them the right things to bite and the urge to destroy drops.',
      '3. Before you leave: skip dramatic goodbyes and leave a comfort toy. For short absences, practise starting with just a few minutes.',
      '4. If destruction comes with intense crying, self-injury or aggression, talk to a behavior vet. Never hit or shout.',
    ],
    followUps: <String>[
      'How do I train a dog with separation anxiety?',
      'What if my cat yowls at night?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>['knead', 'kneading', 'making biscuits', 'purr'],
    sections: <String>[
      "Kneading is a cat's little happy habit:",
      '1. Kittens knead their mother to help milk flow. In adult cats it usually means relaxed, safe and content.',
      '2. Common moments: kneading a soft blanket or your lap while purring — a sign they see you as trusted family.',
      '3. Nothing needs to be done; just keep the claws trimmed to avoid scratches. If kneading comes with frequent crying or hiding, check whether something is uncomfortable.',
    ],
    followUps: <String>[
      'Can I pet my cat while it kneads?',
      'Does purring always mean comfort?',
    ],
  ),
  _AnswerTemplate(
    keywords: <String>[
      'not eating',
      "won't eat",
      'no appetite',
      'picky',
      'refus',
    ],
    sections: <String>[
      'If your pet suddenly stops eating, work through this in order:',
      '1. Environment and food: did the food, bowl or feeding spot change? Is the food spoiled? Very hot weather can also cut appetite.',
      '2. Body check: look at energy, temperature, vomiting and diarrhea. A cat that stops eating for over 24 hours can develop fatty liver, so step in earlier.',
      '3. Mouth problems: drooling, bad breath or trouble chewing can point to dental disease or stomatitis.',
      '4. See a vet if: no eating for over 24 hours, vomiting, low energy or signs of pain, or if it is a young or senior pet.',
    ],
    followUps: <String>[
      'How do I make food more appealing?',
      'How do I gently fix picky eating?',
    ],
  ),
];
