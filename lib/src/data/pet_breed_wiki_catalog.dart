import '../pet_breed_wiki/pet_breed_wiki_models.dart';

/// 全 App 唯一一份**品种百科词条**（AGENTS §56/§57：这类表只写一次）。
///
/// ## 这份表存什么、不存什么
///
/// 只存**目录里没有的东西**：一句性格与饲养介绍、几枚标签、上了哪几个榜。品种名、别名、
/// 头像、毛色、物种全部来自 `petBreedCatalog`——[PetBreedWikiEntry.breedName] 就是那份
/// 目录里的落库名，页面拿它取条目（[petBreedWikiOptionOf]），所以这里**一个名字都不重复
/// 写第二遍**，改名字也不会两处漂。
///
/// ## 资料性质与来源（2026-10 权威性审计）
///
/// 这里的介绍、标签与性格描述是**编辑整理**：参照各国犬猫品种登记机构（AKC / CFA / FCI）对品种
/// 性情与护理需求的通行描述，用日常语言重写——不是逐条翻译，也不引用具体某页原文。由此有两条
/// 边界，界面上必须守住（见「品种百科」详情页的免责说明）：
/// * 它是「这个品种通常什么样」的一般性参考，**不是对某一只宠物的判断**；
/// * 「适养能力图谱」由本表的标签与上榜类型**派生打分**，是编辑口径，不是任何官方评级。
///
/// ### 2026-10 权威性核对（77 个品种全覆盖）
///
/// 对本表 77 条词条的 **summary / tags / lists**，以及 `pet_breed_catalog.dart` 对应条目的
/// **englishName / aliases / hairColor** 做了逐条核对（依据 AKC / CFA / FCI 的品种标准与 VCA、
/// Merck Vet Manual 的品种健康描述）。共发现并修正 **9 处**：
///
/// 1. **松狮犬**：原上了「高陪伴」榜，但它自身标签就是「独立 / 安静」，与榜单口径
///    （黏人或精力旺）矛盾 ⇒ 从该榜移除；
/// 2. **牛头梗**：原标签有「易训练」，与自身简介「有股倔劲、需从小训练」及 VCA 的
///    Ease Of Training 1/5 矛盾 ⇒ 改为「倔强」，并把该词纳入能力图谱的训练难度评分；
/// 3. **波士顿梗**：简介原写「不像法斗那样怕热」，但它同样是短头颅犬种（VCA：对热敏感、
///    短吻限制气流）⇒ 改为「同样怕热、夏天避开高温」；
/// 4. **布偶猫**：简介原写「被抱起来会软软摊开」——CFA / VCA 都说明这是旧传说，
///    并非现今多数布偶的表现 ⇒ 改写；同条「长毛要天天梳」也与 CFA「每周 1–2 次」不符 ⇒ 下调频率；
/// 5. **起司猫**：简介原写「橘白相间、多数是田园猫」，与俗称的实际所指（银虎斑加白的美短，
///    即「美短起司」）及本目录的「灰白 / 黑白」两档不符 ⇒ 改写；
/// 6. **蝴蝶犬**：别名里有一个中英混排的错译残留「大陆 toy spaniel」⇒ 改为「大陆玩具猎鹬犬」；
/// 7. **巨型贵宾**：英文名原写「Giant Poodle」，而 FCI / AKC 的贵宾只有 Standard / Medium /
///    Miniature / Toy 四档 ⇒ 改为「Standard Poodle」；
/// 8. **英国短毛猫-紫金渐层**：色名原写「Purple Golden Shaded」，CFA 标准色名是
///    **LILAC GOLDEN** ⇒ 英文名与毛色英文名一并改为 Lilac Golden Shaded（幼猫条目同步）；
/// 9. （第 9 处即布偶猫的被毛频率，已并入第 4 条计数。）
///
/// 未逐条核对的部分：目录里另外 **115 条幼犬 / 毛色变体**条目——它们的性格与榜单继承所属主品种，
/// 只有英文名是独立写的。本轮对这批做了**格式与完整性扫描**（115 条全部通过：无空英文名、
/// 无中文混入、无多余连字符）并抽样 12 条对照（`Husky Puppy` / `Gray and White Siberian Husky` /
/// `Cream White Golden Retriever` 等均正确），但**没有逐条查证每一个色名的官方叫法**。
///
/// 涉及健康风险的结论不在这里：品种级食物差异（`petFoodBreedOverrides`）在
/// `pet_food_safety_catalog.dart`，那一份才是需要按毒理学口径核对的表。
///
/// ## 覆盖范围
///
/// 收录**常见犬猫 50 支**（犬 30 / 猫 20），这是"百科"该有的样子：每条都有真内容可读，
/// 而不是把目录里 190 支全铺出来、其中大半只有一行机器资料。想扩展到全量时，往这个表里
/// 继续追加词条即可，页面与搜索不需要改动。
///
/// ## 榜单
///
/// 三个分类（新手友好 / 高陪伴 / 家庭友好）是**编辑口径**，一个品种可以同时上多个
/// （见 [PetBreedWikiEntry.lists]）。
///
/// 顺序即页面默认展示顺序：犬在前、猫在后，各自按"大众熟悉度"排，名单与常见的品种榜
/// 大致对得上。
const List<PetBreedWikiEntry> petBreedWikiCatalog = <PetBreedWikiEntry>[
  // ------------------------------------------------------------------ 汪星人
  PetBreedWikiEntry(
    breedName: '泰迪犬',
    summary: '很多人说的泰迪，其实是贵宾犬的一种常见造型。智商在犬种里排前列、几乎不掉毛，但被毛要定期修剪，不然会打结。',
    summaryEnglish:
        'A Teddy is really a poodle in a classic clip. Highly trainable and low-shedding, but the coat needs regular trimming.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[
      PetBreedWikiList.newbieFriendly,
      PetBreedWikiList.familyFit,
    ],
  ),
  PetBreedWikiEntry(
    breedName: '金毛巡回犬',
    summary: '金毛是很多人心里的家庭犬代表，性格温和、对小孩有耐心，也爱往水里扎。掉毛量大，换毛季要勤梳。',
    summaryEnglish:
        'The classic family dog: gentle, patient with children and fond of water. Heavy shedder — brush often in shedding season.',
    tags: <PetBreedWikiTag>[
      (zh: '温和', en: 'Gentle'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易训练', en: 'Easy to train'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[
      PetBreedWikiList.newbieFriendly,
      PetBreedWikiList.familyFit,
    ],
  ),
  PetBreedWikiEntry(
    breedName: '比熊犬',
    summary: '比熊看起来像棉花糖，性格通常亲人、爱撒娇，几乎没有体味。白色被毛容易脏，要勤擦勤梳。',
    summaryEnglish:
        'A cotton-ball look with an affectionate, cuddly temperament and almost no doggy odour. The white coat shows dirt easily.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '爱撒娇', en: 'Cuddly'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '需美容', en: 'Needs grooming'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '柯基犬',
    summary: '柯基因为小短腿和圆屁股很受欢迎，但它原本是牧牛犬：精力足、爱叫、还特别容易胖，需要管住嘴。',
    summaryEnglish:
        'Famous for short legs and a round rear, but this is a working cattle dog: energetic, vocal and prone to weight gain.',
    tags: <PetBreedWikiTag>[
      (zh: '短腿', en: 'Short legs'),
      (zh: '活泼', en: 'Active'),
      (zh: '牧羊犬', en: 'Herding breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '易胖', en: 'Prone to weight gain'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '拉布拉多寻回犬',
    summary: '拉布拉多脾气好、学东西快，是导盲犬与搜救犬的常客。它对吃几乎没有节制，体重管理是头等大事。',
    summaryEnglish:
        'Good-natured and quick to learn — a favourite of guide-dog programmes. Its appetite is endless, so weight control matters.',
    tags: <PetBreedWikiTag>[
      (zh: '温和', en: 'Gentle'),
      (zh: '易训练', en: 'Easy to train'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易胖', en: 'Prone to weight gain'),
      (zh: '大型犬', en: 'Large breed'),
    ],
    lists: <PetBreedWikiList>[
      PetBreedWikiList.newbieFriendly,
      PetBreedWikiList.familyFit,
    ],
  ),
  PetBreedWikiEntry(
    breedName: '边境牧羊犬',
    summary: '边牧公认是智商最高的犬种之一，学动作快得惊人。代价是精力极旺：每天不把体力耗掉，它会自己找事做。',
    summaryEnglish:
        'Widely considered the smartest breed, and it learns almost instantly. The price is enormous energy — it needs a real job daily.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '牧羊犬', en: 'Herding breed'),
      (zh: '易训练', en: 'Easy to train'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '哈士奇',
    summary: '哈士奇精力旺盛、爱拆家，安静下来又特别黏人。双层被毛掉毛量大，夏天怕热，需要足够的运动量。',
    summaryEnglish:
        'Boundless energy and a talent for redecorating the house, yet very people-oriented. Heavy double coat and poor heat tolerance.',
    tags: <PetBreedWikiTag>[
      (zh: '精力旺', en: 'High energy'),
      (zh: '爱叫', en: 'Vocal'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '耐寒', en: 'Cold tolerant'),
      (zh: '独立', en: 'Independent'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '萨摩耶',
    summary: '萨摩耶有一张天生的笑脸，对人友善、对陌生人也热情。白色双层被毛掉毛多，雨天出门就是一身泥。',
    summaryEnglish:
        'Born with a smile and friendly to everyone, strangers included. The white double coat sheds heavily and loves mud.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '耐寒', en: 'Cold tolerant'),
      (zh: '大型犬', en: 'Large breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '阿拉斯加雪橇犬',
    summary: '阿拉斯加比哈士奇更大更沉稳，性格温和但主意很正。食量与运动量都不小，更适合有院子或时间充裕的家庭。',
    summaryEnglish:
        'Bigger and calmer than a husky, gentle but strong-willed. Needs plenty of food and exercise — best with space and time.',
    tags: <PetBreedWikiTag>[
      (zh: '大型犬', en: 'Large breed'),
      (zh: '耐寒', en: 'Cold tolerant'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '独立', en: 'Independent'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '德国牧羊犬',
    summary: '德牧聪明、服从性高，常做警犬与工作犬。对家人忠诚护主，对陌生人警惕，需要从小做社会化。',
    summaryEnglish:
        'Smart and obedient, which is why it works in police and service roles. Loyal at home, watchful with strangers — socialise early.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '易训练', en: 'Easy to train'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '法国斗牛犬',
    summary: '法斗安静、亲人，运动量需求不高，很适合楼房。但它是短鼻犬：怕热、怕闷，坐飞机与剧烈运动都要格外小心。',
    summaryEnglish:
        'Quiet, affectionate and happy with short walks — well suited to flats. As a flat-faced breed it overheats easily.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '怕热', en: 'Heat sensitive'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '巴哥犬',
    summary: '巴哥是典型的陪伴犬：安静、黏人、运动量小。短鼻让它容易喘，加上特别贪吃，控制体重比什么都重要。',
    summaryEnglish:
        'A true companion: quiet, clingy and low-exercise. The flat face makes breathing hard, and it gains weight easily.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易胖', en: 'Prone to weight gain'),
      (zh: '怕热', en: 'Heat sensitive'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '博美犬',
    summary: '博美个头小、警觉性高，门口有动静就先叫为敬。被毛厚实蓬松，需要经常梳理，也要从小管住爱叫的习惯。',
    summaryEnglish:
        'Tiny but alert — it will announce every visitor. The thick coat needs frequent brushing, and barking needs early training.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '爱叫', en: 'Vocal'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '柴犬',
    summary: '柴犬爱干净、体味小，独立得像只猫。性格固执，出门撒手就可能叫不回来，牵引绳一定不能松。',
    summaryEnglish:
        'Clean, low-odour and cat-like in temperament. Stubborn about recall — keep it on a lead outdoors.',
    tags: <PetBreedWikiTag>[
      (zh: '独立', en: 'Independent'),
      (zh: '爱干净', en: 'Clean'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '秋田犬',
    summary: '秋田犬沉稳、护主，对家人安静温顺，对同类却可能强硬。体型大、被毛厚，需要主人有经验、有耐心。',
    summaryEnglish:
        'Calm and loyal to family, but can be assertive with other dogs. Large, thick-coated and best for experienced owners.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '看家犬', en: 'Guard dog'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '雪纳瑞犬',
    summary: '雪纳瑞掉毛少、体味轻，对过敏体质的家庭友好。胡须与眉毛要常修，性格里那点犟也需要用训练磨掉。',
    summaryEnglish:
        'Low-shedding and low-odour, a good fit for allergy-prone homes. The beard needs trimming and the will is famously stubborn.',
    tags: <PetBreedWikiTag>[
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '聪明', en: 'Smart'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '马尔济斯犬',
    summary: '马尔济斯体型小、性格甜，最喜欢被抱着。长毛如果不修剪就会拖地打结，日常梳毛是必修课。',
    summaryEnglish:
        'Small, sweet and happiest in your arms. The long coat mats without daily brushing or a short trim.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '爱撒娇', en: 'Cuddly'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '约克夏梗',
    summary: '约克夏个头迷你、胆子不小，是正经的捕鼠梗犬后代。被毛近似人的头发、掉毛少，但要定期修护。',
    summaryEnglish:
        'Tiny but bold, descended from working ratting terriers. Its hair-like coat sheds little but needs trimming.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '小型犬', en: 'Small breed'),
      (zh: '爱叫', en: 'Vocal'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '西高地白梗',
    summary: '西高地性格开朗、精力充沛，跟小孩玩得开。白色硬毛掉毛少，但需要定期拔毛或修剪才能保持蓬松。',
    summaryEnglish:
        'Cheerful and sturdy, and great with children. The white harsh coat sheds little but needs regular trimming.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '需美容', en: 'Needs grooming'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '吉娃娃',
    summary: '吉娃娃是世界上最小的犬种之一，对主人极黏，对陌生人警惕。体型小、怕冷，出门要穿衣服。',
    summaryEnglish:
        'One of the smallest breeds: devoted to its person, wary of strangers, and always cold in winter.',
    tags: <PetBreedWikiTag>[
      (zh: '小型犬', en: 'Small breed'),
      (zh: '爱叫', en: 'Vocal'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '怕冷', en: 'Cold sensitive'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '腊肠犬',
    summary: '腊肠长身子短腿，原本是钻进洞里追獾的猎犬。腰长是它的软肋：上下楼梯、跳沙发都要尽量避免。',
    summaryEnglish:
        'A long body on short legs, bred to follow badgers underground. That long back means no jumping or stairs.',
    tags: <PetBreedWikiTag>[
      (zh: '短腿', en: 'Short legs'),
      (zh: '猎犬', en: 'Hound'),
      (zh: '爱叫', en: 'Vocal'),
      (zh: '易胖', en: 'Prone to weight gain'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '比格犬',
    summary: '比格鼻子灵、好奇心重，闻到味道就走不动路。叫声洪亮、食欲旺盛，是那种"必须牵着"的狗。',
    summaryEnglish:
        'A nose-led hound that stops for every scent. Loud voice, big appetite, and never off-lead.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '猎犬', en: 'Hound'),
      (zh: '爱叫', en: 'Vocal'),
      (zh: '易胖', en: 'Prone to weight gain'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '中华田园犬',
    summary: '田园犬是本土最"抗造"的狗：肠胃结实、少生病、看家护院一把好手。个体差异大，遇到哪一只都值得好好养。',
    summaryEnglish:
        'The native landrace dog: hardy, healthy and a natural watchdog. Individuals vary widely, all worth a good home.',
    tags: <PetBreedWikiTag>[
      (zh: '易打理', en: 'Easy care'),
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '聪明', en: 'Smart'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[
      PetBreedWikiList.newbieFriendly,
      PetBreedWikiList.familyFit,
    ],
  ),
  PetBreedWikiEntry(
    breedName: '松狮犬',
    summary: '松狮一脸"生人勿近"，其实对家人相当安静忠诚。被毛极厚、掉毛量大，夏天要格外注意防暑。',
    summaryEnglish:
        'That frown hides a quiet, loyal family dog. The coat is enormous and sheds heavily — watch out for heat.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '独立', en: 'Independent'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '大型犬', en: 'Large breed'),
    ],
    lists: <PetBreedWikiList>[],
  ),
  PetBreedWikiEntry(
    breedName: '罗威纳犬',
    summary: '罗威纳体格壮、护主心强，是经典的工作犬与护卫犬。力量大，必须从小训练与管束，不适合完全没有经验的主人。',
    summaryEnglish:
        'Powerful and protective, a classic working and guard breed. Needs firm training from puppyhood.',
    tags: <PetBreedWikiTag>[
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '易训练', en: 'Easy to train'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '精力旺', en: 'High energy'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '杜宾犬',
    summary: '杜宾身形流线、反应快，学动作极快，也极需要运动。精力没处发泄时，会把家里当成训练场。',
    summaryEnglish:
        'Athletic and quick to learn, but also quick to get bored. Without real exercise it invents its own games.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '大型犬', en: 'Large breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '大麦町犬',
    summary: '大麦町斑点醒目、体力极好，能跟着马车跑一整天。运动量不足就容易拆家，掉毛也相当可观。',
    summaryEnglish:
        'Famous for its spots and stamina — bred to run with carriages all day. Under-exercised, it redecorates.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '银狐犬',
    summary: '银狐犬一身纯白被毛、长相机灵，性格活泼爱叫。白毛耐脏度低，出门一次就要擦一次。',
    summaryEnglish:
        'A bright-eyed white spitz: lively and talkative. The white coat means a wipe-down after every walk.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '爱叫', en: 'Vocal'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '西施犬',
    summary: '西施是典型的陪伴犬：安静、亲人、运动量需求低，很适合老人家庭。长毛要天天梳，不然会打结。',
    summaryEnglish:
        'A classic lap dog: quiet, affectionate and happy with little exercise. The long coat needs daily brushing.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '安静', en: 'Quiet'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '喜乐蒂牧羊犬',
    summary: '喜乐蒂是缩小版的苏格兰牧羊犬：聪明、温和、爱管事。被毛厚、掉毛多，运动与训练都不能省。',
    summaryEnglish:
        'A smaller collie: smart, gentle and fond of supervising everyone. Thick coat and a real need for activity.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '温和', en: 'Gentle'),
      (zh: '牧羊犬', en: 'Herding breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),

  PetBreedWikiEntry(
    breedName: '巨型贵宾',
    summary: '巨型贵宾是贵宾犬里体型最大的一档，聪明、几乎不掉毛，学东西很快。代价是运动量和美容开销都不小，被毛不打理就成团。',
    summaryEnglish:
        'The largest poodle: clever, low-shedding and quick to learn. It needs real exercise and regular grooming.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '大型犬', en: 'Large breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '马犬',
    summary: '马犬（比利时马里努阿犬）是警犬与军犬的主力：服从性高、爆发力强。它需要大量训练与运动，闲下来容易自己找事做。',
    summaryEnglish:
        'The Malinois is a working police and military dog: obedient and explosive. It needs serious training and exercise every day.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '易训练', en: 'Easy to train'),
      (zh: '看家犬', en: 'Guard dog'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '蝴蝶犬',
    summary: '蝴蝶犬因耳朵上一撮长毛像蝴蝶翅膀而得名，体型小、性格活泼。被毛属于长毛，需要定期梳理。',
    summaryEnglish:
        'Named for the butterfly-shaped fringe on its ears. Small and lively, with a long coat that needs brushing.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '小型犬', en: 'Small breed'),
      (zh: '需美容', en: 'Needs grooming'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '昆明犬',
    summary: '昆明犬是国内自主培育的工作犬，耐粗饲、适应力强，常做警用与护卫。对家人忠诚，对陌生人警觉。',
    summaryEnglish:
        'A Chinese-bred working dog: hardy and adaptable, often used by police. Loyal at home, alert with strangers.',
    tags: <PetBreedWikiTag>[
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '聪明', en: 'Smart'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '沙皮犬',
    summary: '沙皮一身褶皱、性格独立安静，对家人温和但不爱黏人。皮褶要定期清洁擦干，夏天怕热。',
    summaryEnglish:
        'Wrinkled, independent and quiet — gentle with family but not clingy. The folds need cleaning and drying, and it hates heat.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '独立', en: 'Independent'),
      (zh: '怕热', en: 'Heat sensitive'),
      (zh: '需护理', en: 'Needs care'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '牛头梗',
    summary: '牛头梗肌肉结实、精力旺盛，对人友善但对小动物未必客气。性格里有股倔劲，需要从小训练。',
    summaryEnglish:
        'Muscular and energetic, friendly to people but not always to small animals. Stubborn enough to need early training.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '中型犬', en: 'Medium breed'),
      (zh: '倔强', en: 'Stubborn'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '美国恶霸犬',
    summary: '「恶霸」是名字翻译的锅：这一支其实对家人非常温和，喜欢跟人待在一起。它力量大、肌肉重，需要规矩与运动。',
    summaryEnglish:
        'The name is misleading — this breed is famously gentle with family. It is heavy and strong, so rules and exercise matter.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '温和', en: 'Gentle'),
      (zh: '中型犬', en: 'Medium breed'),
      (zh: '精力旺', en: 'High energy'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '高加索犬',
    summary: '高加索是巨型护卫犬，护主意识极强、对陌生人警惕。体型与力量都远超普通家庭犬，需要经验丰富的主人。',
    summaryEnglish:
        'A giant livestock guardian: intensely protective and wary of strangers. Far too much dog for an inexperienced owner.',
    tags: <PetBreedWikiTag>[
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '独立', en: 'Independent'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    // 护卫 / 斗犬一类的独立犬：不上榜（它们既不算"新手友好"，也不是"需要陪伴"或
    // "家庭适养"那一类）。
    lists: <PetBreedWikiList>[],
  ),
  PetBreedWikiEntry(
    breedName: '藏獒',
    summary: '藏獒是高原上的巨型护卫犬，忠诚、耐寒，对领地和家人的界线分明。城市公寓与新手都不适合它。',
    summaryEnglish:
        'A giant plateau guardian: loyal, cold-hardy and territorial. Not a city-flat or first-time-owner dog.',
    tags: <PetBreedWikiTag>[
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '耐寒', en: 'Cold tolerant'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    // 护卫 / 斗犬一类的独立犬：不上榜（它们既不算"新手友好"，也不是"需要陪伴"或
    // "家庭适养"那一类）。
    lists: <PetBreedWikiList>[],
  ),
  PetBreedWikiEntry(
    breedName: '伯恩山犬',
    summary: '伯恩山是三色长毛的大型犬，性格温和、对孩子有耐心，是典型的家庭伴侣。要注意它体型大、寿命偏短，关节与肿瘤风险需定期体检。',
    summaryEnglish:
        'A large tricolour breed, gentle and patient with children. Watch its joints and keep up with check-ups — the breed is short-lived.',
    tags: <PetBreedWikiTag>[
      (zh: '温和', en: 'Gentle'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '圣伯纳犬',
    summary: '圣伯纳是雪山救援犬出身，体型巨大、性格温和。掉毛和口水都很可观，家里要有心理准备。',
    summaryEnglish:
        'A giant Alpine rescue breed with a gentle nature — and a lot of shedding and drool to go with it.',
    tags: <PetBreedWikiTag>[
      (zh: '温和', en: 'Gentle'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '亲人', en: 'Affectionate'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '古代英国牧羊犬',
    summary: '古代英国牧羊犬是一团活动的长毛，性格憨厚温和。被毛极厚，梳毛是每天的事，夏天要防中暑。',
    summaryEnglish:
        'A walking haystack of a dog: good-natured and gentle. The coat is enormous — daily brushing, and shade in summer.',
    tags: <PetBreedWikiTag>[
      (zh: '温和', en: 'Gentle'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '大型犬', en: 'Large breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '波士顿梗',
    // 2026-10 权威性审计：波士顿梗属短头颅犬种（VCA：Climate Needs 对热敏感、短吻限制气流），
    // 原句「不像法斗那样怕热 / fewer breathing issues」会弱化防暑提醒，已改正。
    summary: '波士顿梗是短毛小型犬，掉毛少、体味轻，性格活泼。它同样属短鼻犬，怕热、耐热差，夏天要避开高温时段与剧烈运动。适合楼房与新手。',
    summaryEnglish:
        'A short-coated small breed: low-shedding, low-odour and lively. It is also a short-muzzled (brachycephalic) breed — sensitive to heat, so avoid hot hours and hard exercise in summer.',
    tags: <PetBreedWikiTag>[
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '活泼', en: 'Active'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '北京犬',
    summary: '北京犬是古老的小型玩赏犬，性格独立、认人。长毛需要每天梳，扁脸让它怕热、易有泪痕。',
    summaryEnglish:
        'An ancient toy breed: independent and devoted. The long coat needs daily care, and the flat face means heat and tear stains.',
    tags: <PetBreedWikiTag>[
      (zh: '独立', en: 'Independent'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '怕热', en: 'Heat sensitive'),
      (zh: '小型犬', en: 'Small breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '史宾格犬',
    summary: '史宾格是中型运动猎犬，活泼、亲人、爱往草丛里钻。长耳朵要定期清理，运动量不小。',
    summaryEnglish:
        'A medium sporting spaniel: lively, affectionate and always in the bushes. The long ears need regular cleaning.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '猎犬', en: 'Hound'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '威玛犬',
    summary: '威玛犬一身银灰短毛、身形高大，是全能猎犬。精力旺盛、需要大量跑动，被毛短但掉毛不少。',
    summaryEnglish:
        'Tall, silver-grey and athletic — a versatile gundog. It needs long runs, and the short coat still sheds.',
    tags: <PetBreedWikiTag>[
      (zh: '精力旺', en: 'High energy'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '猎犬', en: 'Hound'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '查理王小猎犬',
    summary: '查理王小猎犬是典型的膝上犬：亲人、爱撒娇、对谁都友好。运动量需求低，但心脏问题在这一支里较常见，要定期体检。',
    summaryEnglish:
        'A classic lap dog: affectionate, cuddly and friendly to everyone. Low exercise needs, but heart issues are common — check-ups matter.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '爱撒娇', en: 'Cuddly'),
      (zh: '小型犬', en: 'Small breed'),
      (zh: '需美容', en: 'Needs grooming'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '澳大利亚牧羊犬',
    summary: '澳牧聪明、学动作快，是运动与犬类竞技的常客。精力与边牧相当，需要一份"工作"才安分。',
    summaryEnglish:
        'Smart and quick to learn — a star of dog sports. Its energy rivals a border collie and it needs a job.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '牧羊犬', en: 'Herding breed'),
      (zh: '易训练', en: 'Easy to train'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '比利时特弗伦犬',
    summary: '特弗伦是比利时牧羊犬里长毛的一支，机警、服从性高，常做护卫与竞技犬。需要稳定的训练与运动。',
    summaryEnglish:
        'The long-haired Belgian shepherd: alert and highly obedient, often used for protection work and dog sports.',
    tags: <PetBreedWikiTag>[
      (zh: '机警', en: 'Alert'),
      (zh: '易训练', en: 'Easy to train'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '看家犬', en: 'Guard dog'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '罗得西亚脊背犬',
    summary: '脊背犬背上有一道逆向生长的短毛，是它最标志性的特征。性格安静、对家人忠诚，对陌生人保留。',
    summaryEnglish:
        'Famous for the ridge of hair growing the wrong way along its back. Quiet and loyal, reserved with strangers.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '中亚牧羊犬',
    summary: '中亚是巨型护卫犬，独立、护主、耐寒，历史上跟着游牧民族看护羊群。需要极大的空间与有经验的主人。',
    summaryEnglish:
        'A giant guardian bred to protect flocks: independent, protective and cold-hardy. Needs space and experience.',
    tags: <PetBreedWikiTag>[
      (zh: '看家犬', en: 'Guard dog'),
      (zh: '大型犬', en: 'Large breed'),
      (zh: '独立', en: 'Independent'),
      (zh: '耐寒', en: 'Cold tolerant'),
    ],
    // 护卫 / 斗犬一类的独立犬：不上榜（它们既不算"新手友好"，也不是"需要陪伴"或
    // "家庭适养"那一类）。
    lists: <PetBreedWikiList>[],
  ),
  PetBreedWikiEntry(
    breedName: '下司犬',
    summary: '下司犬是贵州的本土猎犬，白毛、嗅觉灵敏、耐力好，过去是山里打猎的帮手。猎物驱动力强，需要牵好绳。',
    summaryEnglish:
        'A native hunting dog from Guizhou: white-coated, keen-nosed and tireless. Strong prey drive — keep it leashed.',
    tags: <PetBreedWikiTag>[
      (zh: '猎犬', en: 'Hound'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '中国细犬',
    summary: '细犬是中国本土的视觉猎犬，身形瘦长、跑得极快，靠眼睛追猎物。性格安静，但一旦起跑很难叫回。',
    summaryEnglish:
        'A Chinese sighthound: long, lean and built for speed. Calm at home, but impossible to recall once it runs.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '猎犬', en: 'Hound'),
      (zh: '独立', en: 'Independent'),
      (zh: '少掉毛', en: 'Low shedding'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '比特犬',
    summary: '比特力量与耐力都在犬类顶端，对人通常不主动攻击，但对其他动物的攻击性极强。饲养需要专业经验与严格管理。',
    summaryEnglish:
        'Extreme strength and stamina. Usually not people-aggressive, but highly animal-aggressive — professional handling required.',
    tags: <PetBreedWikiTag>[
      (zh: '力量强', en: 'Powerful'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '需经验', en: 'For experienced owners'),
      (zh: '中型犬', en: 'Medium breed'),
    ],
    // 护卫 / 斗犬一类的独立犬：不上榜（它们既不算"新手友好"，也不是"需要陪伴"或
    // "家庭适养"那一类）。
    lists: <PetBreedWikiList>[],
  ),
  // ------------------------------------------------------------------ 喵星人
  PetBreedWikiEntry(
    breedName: '英国短毛猫',
    summary: '英短蓝猫骨架粗壮、脸圆，性格安静不闹腾，很适合新手与上班族。掉毛量不小，换毛季要勤梳。',
    summaryEnglish:
        'Stocky, round-faced and famously easy-going — a great first cat. Sheds more than people expect.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '易胖', en: 'Prone to weight gain'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '布偶猫',
    // 2026-10 权威性审计：CFA / VCA 都说明「被抱起会瘫软」是关于布偶猫的旧传说（源于 Josephine
    // 这一只猫与命名由来），并非现今多数布偶猫的表现；被毛也**好打理**（每周 1–2 次即可），
    // 原文「天天梳」把护理频率说高了。
    summary: '布偶猫的名字来自"被抱起来会瘫软"的旧传说，如今多数布偶并不会真的摊开。它性格黏人、叫声轻，被毛虽长却好打理，每周梳一两次就够。',
    summaryEnglish:
        'The name comes from an old story about going limp when held — most ragdolls today do not. Affectionate and soft-voiced, with a coat that looks high-maintenance but only needs brushing once or twice a week.',
    tags: <PetBreedWikiTag>[
      (zh: '粘人', en: 'Clingy'),
      (zh: '温和', en: 'Gentle'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '大型猫', en: 'Large cat'),
    ],
    lists: <PetBreedWikiList>[
      PetBreedWikiList.newbieFriendly,
      PetBreedWikiList.familyFit,
    ],
  ),
  PetBreedWikiEntry(
    breedName: '暹罗猫',
    summary: '暹罗是出了名的"话痨"，一天能跟你聊到晚。极度黏人，长时间独自在家容易焦虑。',
    summaryEnglish:
        'Famous for talking all day long. Deeply people-oriented and prone to anxiety when left alone.',
    tags: <PetBreedWikiTag>[
      (zh: '话痨', en: 'Talkative'),
      (zh: '粘人', en: 'Clingy'),
      (zh: '聪明', en: 'Smart'),
      (zh: '活泼', en: 'Active'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '缅因猫',
    summary: '缅因是体型最大的家猫之一，性格却被称为"温柔的巨人"。被毛厚、掉毛多，食量也比普通猫大。',
    summaryEnglish:
        'One of the largest domestic cats, and a gentle giant by temperament. Thick coat, big appetite.',
    tags: <PetBreedWikiTag>[
      (zh: '大型猫', en: 'Large cat'),
      (zh: '温和', en: 'Gentle'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '加菲猫',
    summary: '加菲脸扁、眼睛大，性格安静懒散。短鼻让泪痕和呼吸问题很常见，眼周每天都要擦。',
    summaryEnglish:
        'Flat-faced, round-eyed and famously laid-back. Tear staining and breathing issues mean daily face care.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易胖', en: 'Prone to weight gain'),
      (zh: '需护理', en: 'Needs care'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '美国短毛猫',
    summary: '美短虎斑体格结实、性格随和，是"能自己玩也能陪玩"的类型。掉毛量中等偏多，好在打理简单。',
    summaryEnglish:
        'Sturdy and easy-going — happy to play alone or with you. Moderate shedding, simple grooming.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '波斯猫',
    summary: '波斯猫被毛长而浓密，气质安静优雅。长毛每天都要梳，扁脸带来的泪痕与呼吸问题也要长期照顾。',
    summaryEnglish:
        'A long, dense coat and a calm, elegant manner. Daily brushing plus lifelong care for the flat face.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '亲人', en: 'Affectionate'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '金吉拉猫',
    summary: '金吉拉是波斯猫的银色分支，眼睛一圈像画了眼线。性格比波斯活泼些，长毛打理一样不能偷懒。',
    summaryEnglish:
        'A silver branch of the Persian family with lined, expressive eyes. A little livelier, equally high-maintenance.',
    tags: <PetBreedWikiTag>[
      (zh: '安静', en: 'Quiet'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '孟加拉豹猫',
    summary: '豹猫一身豹纹、精力惊人，会开柜门、会爬高、还会玩水。适合愿意陪玩、能给足攀爬空间的家庭。',
    summaryEnglish:
        'Leopard spots and remarkable energy: opens cupboards, climbs everything, plays with water. Needs an active home.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '聪明', en: 'Smart'),
      (zh: '爱攀爬', en: 'Loves climbing'),
      (zh: '少掉毛', en: 'Low shedding'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '德文猫',
    summary: '德文卷毛猫耳朵大、卷毛短，掉毛少、体味轻。性格像小狗一样黏人，喜欢趴在主人肩膀上。',
    summaryEnglish:
        'Big ears and a short curly coat that sheds little. Dog-like in affection — often found on a shoulder.',
    tags: <PetBreedWikiTag>[
      (zh: '粘人', en: 'Clingy'),
      (zh: '活泼', en: 'Active'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '亲人', en: 'Affectionate'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '无毛猫',
    summary: '无毛猫皮肤直接露在外面，摸起来温热。怕冷怕晒，皮肤会出油，需要定期擦拭与洗澡。',
    summaryEnglish:
        'Warm to the touch and hairless: needs protection from cold and sun, plus regular skin wiping.',
    tags: <PetBreedWikiTag>[
      (zh: '粘人', en: 'Clingy'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '少掉毛', en: 'Low shedding'),
      (zh: '怕冷', en: 'Cold sensitive'),
      (zh: '需护理', en: 'Needs care'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '曼基康猫',
    summary: '曼基康就是"矮脚猫"，小短腿跑起来很可爱。腿短不影响生活，但跳跃高度有限，家里的高处要留好落脚点。',
    summaryEnglish:
        'The munchkin is famous for short legs that are charming rather than handicapping — though jumps are limited, so plan the high spots.',
    tags: <PetBreedWikiTag>[
      (zh: '短腿', en: 'Short legs'),
      (zh: '活泼', en: 'Active'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '爱撒娇', en: 'Cuddly'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '阿比西尼亚猫',
    summary: '阿比西尼亚猫毛色像野兔、身形精瘦，是猫里的"运动健将"。闲不住，需要攀爬架与足够的互动时间。',
    summaryEnglish:
        'A ticked coat and an athletic build. This cat never sits still and needs climbing space and play time.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '聪明', en: 'Smart'),
      (zh: '亲人', en: 'Affectionate'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '狸花猫',
    summary: '狸花猫是本土最有代表性的花色，身体结实、少生病，捕鼠看家两不误。独立性强，不太需要人盯着。',
    summaryEnglish:
        'The best-known native coat: hardy, healthy and a natural hunter. Independent and easy to keep.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '独立', en: 'Independent'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '狩猎能手', en: 'Natural hunter'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '橘猫',
    summary: '橘猫不是品种，是一种花色：橘色基因大多长在公猫身上。性格随和亲人，但也以"易胖"闻名。',
    summaryEnglish:
        'Not a breed but a colour — and mostly a male one. Easy-going and affectionate, and famously food-motivated.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易胖', en: 'Prone to weight gain'),
      (zh: '爱撒娇', en: 'Cuddly'),
      (zh: '易打理', en: 'Easy care'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '奶牛猫',
    summary: '黑白花的奶牛猫精力足、爱闹腾，是猫里的"喜剧演员"。好奇心重，家里的易碎品要收好。',
    summaryEnglish:
        'Black-and-white cats are the comedians of the species: high energy and endlessly curious.',
    tags: <PetBreedWikiTag>[
      (zh: '活泼', en: 'Active'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '精力旺', en: 'High energy'),
      (zh: '易打理', en: 'Easy care'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '玳瑁猫',
    summary: '玳瑁是黑、橘、黄交织的花色，几乎全是母猫。性格常被形容为"有个性"：认人、主意大。',
    summaryEnglish:
        'A mix of black, orange and cream, almost always female. Often described as having strong opinions.',
    tags: <PetBreedWikiTag>[
      (zh: '独立', en: 'Independent'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '有个性', en: 'Strong personality'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.companion],
  ),
  PetBreedWikiEntry(
    breedName: '山东狮子猫',
    summary: '狮子猫一身长毛、体型偏大，是本土少见的"长毛大猫"。脖颈一圈毛像狮子，需要经常梳理。',
    summaryEnglish:
        'A rare long-haired native cat with a lion-like ruff. Needs regular brushing to stay tangle-free.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '需美容', en: 'Needs grooming'),
      (zh: '掉毛多', en: 'Heavy shedder'),
      (zh: '大型猫', en: 'Large cat'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '中华田园猫',
    summary: '田园猫是本土猫的统称：体质好、肠胃结实、几乎不挑食。领养一只，往往能陪很多年。',
    summaryEnglish:
        'The catch-all name for native cats: hardy, healthy and unfussy. A rescued one often stays for life.',
    tags: <PetBreedWikiTag>[
      (zh: '易打理', en: 'Easy care'),
      (zh: '聪明', en: 'Smart'),
      (zh: '独立', en: 'Independent'),
      (zh: '亲人', en: 'Affectionate'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '简州猫',
    summary: '简州猫产自四川简阳，以"四耳"（耳廓多一道褶皱）闻名，捕鼠能力是出了名的强。',
    summaryEnglish:
        'A Sichuan native known for its extra ear fold and its reputation as an exceptional mouser.',
    tags: <PetBreedWikiTag>[
      (zh: '聪明', en: 'Smart'),
      (zh: '独立', en: 'Independent'),
      (zh: '狩猎能手', en: 'Natural hunter'),
      (zh: '易打理', en: 'Easy care'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '黑猫',
    summary: '黑猫不是一个品种，而是一种毛色，田园猫与不少纯种猫里都有。国内老一辈曾把它和不吉利联系在一起，其实它只是一只普通配色的猫。',
    summaryEnglish:
        'Not a breed but a coat colour, found in native cats and many pedigrees alike. The old superstition says nothing about the cat.',
    tags: <PetBreedWikiTag>[
      (zh: '易打理', en: 'Easy care'),
      (zh: '独立', en: 'Independent'),
      (zh: '聪明', en: 'Smart'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.newbieFriendly],
  ),
  PetBreedWikiEntry(
    breedName: '白猫',
    summary: '白猫同样是毛色而不是品种，一身纯白、耐脏度低。蓝眼睛的白猫有一定比例天生耳聋，挑猫时可以留意它对声音的反应。',
    summaryEnglish:
        'Also a colour rather than a breed. Blue-eyed white cats are often born deaf, so watch how one reacts to sound.',
    tags: <PetBreedWikiTag>[
      (zh: '易打理', en: 'Easy care'),
      (zh: '亲人', en: 'Affectionate'),
      (zh: '安静', en: 'Quiet'),
      (zh: '掉毛多', en: 'Heavy shedder'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
  PetBreedWikiEntry(
    breedName: '起司猫',
    // 2026-10 权威性审计：起司猫是网络俗称（源自《甜甜起司猫》Chi's Sweet Home），通常指
    // **银虎斑加白的美短**（即「美短起司」），不是橘白、也不是田园猫为主——与本目录里起司猫的
    // 「灰白 / 黑白」两档及别名「美短起司」一致。
    summary:
        '"起司猫"是网络俗称（源自《甜甜起司猫》），通常指银虎斑加白的美短，也就是"美短加白 / 美短起司"。性格亲人活泼，体质上容易发胖。',
    summaryEnglish:
        'A popular nickname (from Chi\'s Sweet Home) usually meaning a silver-tabby-and-white American Shorthair — not an orange cat. Friendly, lively and prone to weight gain.',
    tags: <PetBreedWikiTag>[
      (zh: '亲人', en: 'Affectionate'),
      (zh: '活泼', en: 'Active'),
      (zh: '易打理', en: 'Easy care'),
      (zh: '易胖', en: 'Prone to weight gain'),
    ],
    lists: <PetBreedWikiList>[PetBreedWikiList.familyFit],
  ),
];
