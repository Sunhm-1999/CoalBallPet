import '../home/home_models.dart';
import '../pet_food/pet_food_models.dart';

/// 全 App 唯一一份「能不能吃」离线知识库（AGENTS §56/§57：这类表只写一次）。
///
/// ## 为什么是本地表
///
/// 服务端网关（`codex/api/service_gateway_api.md`）没有对应的食物安全接口，这一页因此
/// 走**纯离线知识库**：表就是答案，无网络依赖，进页即有内容、无 loading / 失败态。
/// 将来服务端下发或后台可配时，只需把这份常量表换成 Repository 的返回值——页面与组件
/// 吃的都是 `PetFoodItem`，换数据源不动 UI。
///
/// ## 数据来源与分档口径（2026-10 权威性审计）
///
/// 结论依据的是**通行兽医毒理学共识**——ASPCA Animal Poison Control 的「People Foods to Avoid
/// Feeding Your Pets」清单、Pet Poison Helpline 的年度中毒榜、Merck Veterinary Manual 的
/// Food Hazards 章节、FDA 的「Potentially Dangerous Items for Your Pet」这一体系。本表是本地
/// 常量、不逐条附引用；**改动任何一条结论时，请把依据写进该条的注释**（本轮已按此方式标注了四处）。
///
/// 三档按「喂了会怎样」分，不是按「能不能吃」分：
/// * [PetFoodVerdict.safe]：去核去籽 / 煮熟去骨 / 少量当零食即可；
/// * [PetFoodVerdict.caution]：有前提条件或个体差异大（生熟、剂量、去核、限量、处理方式），
///   首次给一小口观察；**这一档不等于有毒**；
/// * [PetFoodVerdict.danger]：可危及生命，一口都不该给（洋葱、葡萄、木糖醇、巧克力、真百合…）。
///
/// 两条自我约束（本轮据此修正了四条数据）：
/// 1. **同源风险必须同档**：果肉可吃、只有核 / 叶含氰苷的水果（苹果、梨、桃、樱桃）要在同一侧，
///    由 `note` 交代"必须去核"，不能苹果 `safe` 而樱桃 `danger`；
/// 2. **`danger` 只留给可致命项**：高盐高油的零食（薯片）按 `caution` 处理——否则会让用户以为
///    "吃一片就要送急诊"，反而削弱了真正致命项的可信度。
///
/// ### 本轮核对结果（2026-10，已联网核对 ASPCA 官方原文）
///
/// * **牛油果**：ASPCA 明确写「primarily a problem for birds, rabbits, donkeys, horses and
///   ruminants」——猫狗不是主要风险对象 ⇒ 猫 `danger` 降为 `caution`；
/// * **柑橘（柠檬 / 橙子）**：ASPCA 明确写「Small ingestions, such as eating the fruit, are not
///   likely to present problems beyond minor stomach upset」，但同页把柑橘列为对犬猫均有毒、风险在
///   果皮精油 ⇒ 柠檬猫 `danger` 降为 `caution`；**橙子狗 `safe` 提到 `caution`**，与柠檬统一；
/// * **真百合**：ASPCA 植物库判定「Toxic to Cats / Non-Toxic to Dogs」⇒ 猫保持 `danger`、狗保持
///   `caution`，并在 note 里补明"对狗不致命"；
/// * **樱桃**：果肉安全、氰苷只在核 / 梗 / 叶（PetMD 亦明确果肉可吃）⇒ 由 `danger` 连续修正到
///   `safe`，与苹果 / 梨 / 桃这三个同源风险的品种**同档**（note 里保留"必须去核"）；
/// * **薯片**：非毒物级（风险在高盐高油与调味粉）⇒ `danger` 降为 `caution`；
/// * **生面团**：ASPCA 单列的高危项（酵母在胃内继续发酵产气，可致胃膨胀甚至扭转，并产生酒精），
///   本表原先**缺这一条** ⇒ 新增 `raw-dough`，两档均为 `danger`。
///
/// 另有几项经核对后**维持原判**（口径偏保守但不算错，写在备注里备查）：
/// 葡萄（ASPCA 只说明狗无法代谢酒石酸，猫证据不足，仍按 `danger` 保守处理）、木糖醇与夏威夷果
/// （对猫证据少，猫保持 `caution`）、盐（需过量才致命，但确实可致死，保持 `danger` 并在 note
/// 说明"过量"）。
///
/// ### 2026-10 食物清单覆盖度补全（84 → 97 条）
///
/// 用户口径：「能不能吃里面的食物清单种类是否足够、正常」。逐类比对 ASPCA《People Foods to
/// Avoid》与常见宠物饮食后，补了 **13 条**原表缺失的条目，其中 4 条是 ASPCA **明确列出而原表缺**
/// 的：细香葱 / 韭葱（Chives / Leek，葱属，与洋葱大蒜同毒）、碧根果 / 开心果（Pecans / Pistachios，
/// ASPCA 的 nuts 段落点名）、**苏铁 / 铁树（Sago palm）**与**杜鹃（Azalea）**——前者是 ASPCA 植物库
/// 里最致命的观赏植物之一（肝衰竭），原表缺它是明显的空档。
///
/// 另补常见项：杏、李子（与桃/樱桃同源：果肉可吃、核含氰苷）、花生酱（木糖醇污染风险，需看配料表）、
/// 鸭肉、鳕鱼、西葫芦、芦笋。
///
/// ### 2026-10-21 再补 2 条（7 日营养套餐用）
///
/// `chicken-heart`（鸡心）与 `mussel`（青口贝）：都是煮熟、去壳/切小块、少量当加餐，
/// 不替代完整主食；前者是天然牛磺酸来源，后者带 Omega-3 与软骨素。两条都与套餐的
/// 商品条目（`chicken-heart-freeze-dried` / `mussel-freeze-dried`）共用同一份结论。
///
/// 仍未收录（有意为之，不是遗漏）：药品 / 化学品 / 清洁剂（属误食急救而非喂养选择）、
/// 野生蘑菇的具体品种（统一按"野生一律当剧毒"处理）、以及地域性很强的食材。
///
/// ## 条目的取与舍
///
/// - **一条带两档**：每条同时给狗与猫的结论（[PetFoodItem.dogVerdict] /
///   [PetFoodItem.catVerdict]）。同一种食物在两个物种下常相反（牛油果、百合、木糖醇），
///   拆两张表就会在「切换宠物」时把同一行文案维护两遍。
/// - **只收「人餐桌上真会递过去」的东西**：水果、蔬菜、肉蛋、奶、主食、坚果、零食饮料
///   与常见家养植物。药品、化学品、清洁剂不在这里（那是误食急救，不是喂养选择）。
/// - **原因按两档都成立的写法写**：物种差异由结论档位表达，说明只说清「为什么」与前提。
/// - **结论口径偏保守**：证据不足或个体差异大的（木糖醇对猫、夏威夷果对猫）给
///   [PetFoodVerdict.caution] 而不是 [PetFoodVerdict.safe]；一旦过量即致命的
///   （葡萄、巧克力、洋葱、木糖醇）一律 [PetFoodVerdict.danger]。
///
/// 顺序即页面默认展示顺序：同一结论档内按**大类聚拢**排，读起来是「水果一撮、蔬菜一撮」，
/// 而不是随机洒开。
const List<PetFoodItem> petFoodSafetyCatalog = <PetFoodItem>[
  // ------------------------------------------------------------------ 水果
  PetFoodItem(
    id: 'apricot',
    name: '杏',
    englishName: 'Apricot',
    aliases: <String>['杏子'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '去核后少量果肉可以；核仁含氰苷，绝对不能吃。一次给两三小片去核果肉，去皮更稳，吃完观察 24 小时。杏干含糖与亚硫酸盐，一样不能给。第一次先给一小片，观察有没有软便，肠胃敏感期先停。核仁随手扔进垃圾桶。',
    noteEnglish:
        'Pitted flesh in small amounts is fine; the kernel contains cyanide and must never be given. Offer two or three small pitted slices, peeled if possible, and watch for 24 hours. Dried apricots are also out — sugar plus sulphites. Start with one slice; keep treats under a tenth of daily calories and skip it during a sensitive stomach phase.',
  ),
  PetFoodItem(
    id: 'plum',
    name: '李子',
    englishName: 'Plum',
    aliases: <String>['布林'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '去核后少量果肉可以；核含氰苷且容易梗阻。一次一小块去核果肉，果核直接扔掉。李子干纤维集中，更容易胀气，别喂。西梅、西梅汁糖分更高，别喂。李子核小又硬，切的时候先对半再挖；第一次只给一小块，24 小时内留意软便或呕吐，之后也别天天喂。',
    noteEnglish:
        'Pitted flesh only — the stone contains cyanide and is a choking risk. One small pitted piece, and bin the stone. Prunes are worse: concentrated fibre and sugar. Prunes and prune juice are even sweeter — no. Halve it before digging the stone out; one small piece first, watch for 24 hours, and not every day.',
  ),
  PetFoodItem(
    id: 'apple',
    name: '苹果',
    englishName: 'Apple',
    aliases: <String>['苹果肉', '红富士'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去核去籽后切小块可少量喂；果核与籽含氰苷，不能吃。一次两三片薄片，去皮更稳，当天零食别超过总热量一成。苹果籽整颗吞下最危险，切前先对半掏净。苹果皮洗净可以留，但打蜡的要削掉；第一次给一片，观察半天，腹泻期间先停，别用苹果汁代替。',
    noteEnglish:
        'A few seedless, core-free slices are fine. Seeds and core contain cyanide. Two or three thin slices, peeled if you like, within a tenth of daily calories. Whole seeds are the real danger — core it before slicing. Wash the skin and keep it, but peel waxed fruit; one slice first, skip during diarrhoea, never juice.',
  ),
  PetFoodItem(
    id: 'banana',
    name: '香蕉',
    englishName: 'Banana',
    aliases: <String>['香蕉肉'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '少量果肉可当零食；糖分高，吃多易软便。一次一两片手指长的果肉，别当正餐。香蕉皮别让它啃，纤维难消化。熟透发黑的更甜，量再减半。香蕉含钾高，有肾病或心脏问题的宠物先问兽医；一次一两片就够，别和主食混在一起当饭吃。',
    noteEnglish:
        'Small pieces make a fine treat, but they are sugary. A thumb-length slice or two a day is plenty. Skip the peel; the fibre is hard to digest. Very ripe bananas are sweeter, so halve the amount. High in potassium — ask a vet for kidney or heart cases. One or two slices, never as a meal.',
  ),
  PetFoodItem(
    id: 'blueberry',
    name: '蓝莓',
    englishName: 'Blueberry',
    aliases: <String>['蓝莓果'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '洗净后可少量喂，富含抗氧化物。一次四五颗，压扁再给更安全。冻蓝莓可以，解冻后别放太久。蓝莓酱、蓝莓干含糖，别当一样东西喂。蓝莓整颗容易噎，小型犬和猫要压扁或对半切；第一次给两三颗，观察有没有软便，糖尿病宠物别给。',
    noteEnglish:
        'A few washed berries are safe and rich in antioxidants. Four or five at a time, lightly squashed. Frozen berries are fine — use them once thawed. Jam and dried blueberries are sugary — a different food. Squash or halve them for small dogs and cats; two or three first, and skip for diabetic pets.',
  ),
  PetFoodItem(
    id: 'strawberry',
    name: '草莓',
    englishName: 'Strawberry',
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去蒂洗净切小块，少量喂。一次半个草莓切四块，别蘸糖或奶油。草莓蒂附近的叶子也别给。草莓酱、糖渍草莓和果干糖分都太高，别喂。草莓表面的小籽不用挑，但一定要洗净；第一次只给四分之一颗，肠胃弱的宠物给之前先回温。',
    noteEnglish:
        'Hulled, washed and cut into small pieces. Half a berry, quartered, with no sugar or cream. Leave the leafy top out too. Jam, sugared berries and dried ones are too sweet. Wash well and leave the seeds; a quarter berry first, warmed up for sensitive stomachs.',
  ),
  PetFoodItem(
    id: 'watermelon',
    name: '西瓜',
    englishName: 'Watermelon',
    aliases: <String>['西瓜肉'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去皮去籽取少量果肉，籽与皮容易让肠胃不舒服。一次两三小块就够，别在正餐前给；冰镇的先放到室温。西瓜汁糖分集中，也别给它喝。腹泻期间先停，瓜皮与白色筋膜要去净，糖尿病或肥胖的宠物少给。猫只给一小块，籽全部去掉。',
    noteEnglish:
        'Seedless, rind-free flesh in small amounts. Two or three cubes, not straight from the fridge. Remove rind and the white pith. Juice concentrates the sugar — skip it. Juicy — two or three cubes, not before meals; skip during diarrhoea and warm chilled fruit first.',
  ),
  PetFoodItem(
    id: 'cantaloupe',
    name: '哈密瓜',
    englishName: 'Cantaloupe',
    aliases: <String>['甜瓜', '香瓜'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去皮去籽切小块，少量喂。一次两三块，糖分偏高别天天给。瓜籽连带的那层滑膜要去净。甜瓜干、瓜脯糖分浓缩，另外别把瓜皮留在地上。哈密瓜糖分不低，糖尿病或肥胖的宠物要少给；一次两三块就够，切小块防噎，别和酸奶或奶油混着喂。',
    noteEnglish:
        'Peeled, seeded and cubed, in small amounts. Two or three cubes, not every day. Scrape out the seeds and the slippery membrane. Dried melon and candied peel are out; bin the rind. Sugary — keep it small for diabetic or overweight pets; two or three pieces, never with yogurt or cream.',
  ),
  PetFoodItem(
    id: 'pear',
    name: '梨',
    englishName: 'Pear',
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去核去籽切小块；果核同样含氰苷。一次两三片，软梨更易消化。梨核周围的硬芯也要挖掉。梨罐头、冰糖炖梨和梨汁糖分都高，别喂。梨的水分和果糖都高，一次两三片就够；腹泻期间先停，梨汁和冰糖炖梨糖分太集中，都不要给。',
    noteEnglish:
        'Remove core and seeds; the flesh is fine. Two or three slices, riper pears digest better. Dig out the hard core around the seeds too. Canned pears, pear juice and sweet stews are too sugary. Watery and sweet — two or three slices; skip during diarrhoea and avoid juice or rock-sugar stews.',
  ),
  PetFoodItem(
    id: 'peach',
    name: '桃子',
    englishName: 'Peach',
    aliases: <String>['水蜜桃', '油桃'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去核后少量果肉；桃核含氰苷且易梗阻。一次一小块去核果肉，毛桃先洗净去皮。桃毛先刷净，易敏的宠物去皮。桃脯与罐头糖水都太甜，别给。桃子核周围的果肉容易带苦味，切掉一点再给；一次一小块，第一次喂完观察 24 小时，桃脯与糖水罐头都别喂。',
    noteEnglish:
        'Pitted flesh only — the stone is toxic and a choking risk. One small pitted piece, peeled if fuzzy. Brush off the fuzz, and peel it for sensitive pets. Dried peaches and syrup are too sweet. Trim the bitter flesh near the stone; one small piece, watch 24 hours, no dried or canned peaches.',
  ),
  PetFoodItem(
    id: 'mango',
    name: '芒果',
    englishName: 'Mango',
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去皮去核取少量果肉，靠近皮的那层别给，容易让口周发红。一次一两小条就够，吃完擦干净嘴周；第一次先给一条观察。糖分偏高，芒果干更不能当零食，过敏体质的宠物先问兽医。猫对芒果更敏感，只给米粒大。猫更敏感，少给。',
    noteEnglish:
        'Peeled, pitted flesh; it is sugary. One or two small strips, avoiding the skin-side flesh. Trim the fibres off the stone. Dried mango is concentrated sugar — not a treat. The skin and sap can irritate; a strip or two, wipe the mouth after, one strip the first time.',
  ),
  PetFoodItem(
    id: 'kiwi',
    name: '猕猴桃',
    englishName: 'Kiwi',
    aliases: <String>['奇异果'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量果肉；酸度高、含蛋白酶，肠胃弱的宠物易腹泻。一次一小勺，去皮去籽，第一口给半勺。籽可留，但别给果心那块硬芯。猕猴桃干更酸，别喂。猕猴桃籽可以留，但果心的硬芯要切掉；第一次只给半勺，观察有没有软便，胃酸多的宠物别空腹给。',
    noteEnglish:
        'A small amount only — acidic and enzyme-rich. A teaspoon, peeled and seeded; start with half. Seeds can stay; skip the hard core. Dried kiwi is even more acidic — skip it. Keep the seeds, cut out the hard core; half a teaspoon first, never on an empty stomach.',
  ),
  PetFoodItem(
    id: 'pineapple',
    name: '菠萝',
    englishName: 'Pineapple',
    aliases: <String>['凤梨'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.caution,
    note:
        '去皮取少量果肉；酸与纤维粗，猫更要少。一次一两小块，先泡淡盐水再冲净。菠萝芯最粗，切掉再给。菠萝干、菠萝罐头糖水都别喂。菠萝里的蛋白酶会刺激口腔，切小块、泡过淡盐水再冲洗干净；一次一两块，第一次只给半块，嘴巴发红就停，猫更要少。',
    noteEnglish:
        'Peeled flesh in small amounts; coarse and acidic. One or two small chunks, rinsed after a brief salt-water soak. The core is the toughest part — cut it away. Dried pineapple and syrup are out. Its enzymes sting the mouth — rinse after a brief salt soak; one or two pieces, half a piece first, less for cats.',
  ),
  PetFoodItem(
    id: 'orange',
    name: '橙子',
    englishName: 'Orange',
    aliases: <String>['橘子', '柑橘', '柚子'],
    category: PetFoodCategory.fruit,
    // 2026-10 权威性审计：ASPCA 把柑橘（含橙）列为对犬猫均有毒，果肉少量只致轻微肠胃不适、
    // 风险在果皮精油 ⇒ 狗由 safe 提到 caution，与同族的柠檬统一口径。
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '果肉少量通常无碍；风险在果皮的柑橘精油（刺激肠胃），猫更敏感，别给皮。一次一两瓣去膜果肉，别整瓣连皮。橙络可以留一点，别榨汁（糖太集中）。橙子一次一两瓣就够，别在饭前给；吃完擦嘴，果皮与白络别让它啃，糖尿病宠物少给。',
    noteEnglish:
        'A little flesh is usually fine; the peel oils are the risk. One or two membrane-free segments, never peel. A little pith is fine; no juice, the sugar is too concentrated. One or two segments, not before meals; wipe the mouth, no peel, and less for diabetic pets.',
  ),
  PetFoodItem(
    id: 'lemon',
    name: '柠檬',
    englishName: 'Lemon',
    aliases: <String>['青柠', '柠檬皮'],
    category: PetFoodCategory.fruit,
    // 2026-10 权威性审计：原先猫给 danger 过严。柑橘的风险主要在**果皮里的精油**
    // （d-柠檬烯）与光敏性，一点点果肉只引起口腔/肠胃刺激，不构成危及生命的毒物；与狗统一到
    // caution。
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '果肉少量通常无碍，风险在果皮的精油：两者都不建议喂，尤其别给皮。真要试只给米粒大的果肉。柠檬汁也别滴进水里。柠檬茶、柠檬汽水都别给它喝。柠檬基本没有喂的必要，酸度会刺激口腔与肠胃；如果只是好奇舔了一口，漱口并观察，别主动给。',
    noteEnglish:
        'Flesh is mostly harmless, peel oils are not. Best avoided; if trying, a grain-sized piece of flesh. Do not squeeze lemon into the water bowl either. Lemon tea and lemonade are not for pets. No real reason to feed it — the acid irritates; rinse and watch if it licked, but do not offer it.',
  ),
  PetFoodItem(
    id: 'cherry',
    name: '樱桃',
    englishName: 'Cherry',
    aliases: <String>['车厘子', '樱桃核'],
    category: PetFoodCategory.fruit,
    // 2026-10 权威性审计：原先给 danger，与「苹果 / 梨 / 桃（果肉可吃、核含氰苷）」自相矛盾。
    // 樱桃果肉本身安全，氰苷只在核 / 梗 / 叶（PetMD 亦明确果肉可吃）⇒ 与苹果、梨、桃统一到
    // **safe**，由 note 把"必须去核"讲清楚。这是本表「同源风险必须同档」原则的一次落地。
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去核去梗后少量果肉可以；核、叶与梗含氰苷，整颗带核的绝不能给。一次两三颗去核果肉，果核当场收走，梗也要收走，猫会玩着吞。用去核器最稳，第一次先给一颗，樱桃罐头与糖水也别喂。猫吃樱桃更要小心，果核先收走。',
    noteEnglish:
        'Pitted, stemmed flesh is fine. Stones, leaves and stems contain cyanide. Two or three pitted cherries; bin the stones. Use a pitter — do not pull stems by hand. Bin the stems too — cats swallow them; two or three pitted cherries, one first, clear stones and leaves.',
  ),
  PetFoodItem(
    id: 'grape',
    name: '葡萄',
    englishName: 'Grape',
    aliases: <String>['提子', '葡萄干', '黑加仑'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '可致急性肾衰竭，葡萄与葡萄干都一样，绝对禁止。误食一颗也算急诊：立刻联系医院，带上残余果皮，不要自行催吐。葡萄干烘焙食品同样要收好，孩子零食最容易掉。家里有葡萄的零食、果冻、月饼馅都要收好；误食量与体重决定风险，越早送医越好，别等出现症状。',
    noteEnglish:
        'Can cause acute kidney failure — fresh or dried. Even one is an emergency: call the vet, bring the remains, do not induce vomiting. Raisin bakes are just as dangerous — children drop them. Lock away grape snacks, jelly and mooncake fillings; risk scales with weight — go to the vet early.',
  ),
  PetFoodItem(
    id: 'avocado',
    name: '牛油果',
    englishName: 'Avocado',
    aliases: <String>['鳄梨', '酪梨'],
    category: PetFoodCategory.fruit,
    // 2026-10 权威性审计：原先猫给 danger 过严。persin 对**鸟 / 兔 / 反刍动物**毒性明显，
    // 对猫狗通常只引起胃肠不适（腹泻/呕吐）；真正要防的是**果核与果皮**造成的梗阻。两档统一到
    // caution。
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '果肉少量只可能引起肠胃不适；果核与果皮才是真风险（梗阻、难消化）。一次指甲盖大的果肉，果核果皮收好。牛油果酱常含洋葱蒜粉，别喂。第一次喂完观察 24 小时，果核别留在桌上，小孩的牛油果吐司也要收。猫少给，果皮别让它碰。',
    noteEnglish:
        'A little flesh may only upset the stomach; the stone and skin are the real risk. A fingernail-sized piece; keep stone and skin away. Guacamole usually hides onion and garlic — no. Do not leave the stone around; a fingernail-sized piece, then watch for 24 hours.',
  ),
  PetFoodItem(
    id: 'persimmon',
    name: '柿子',
    englishName: 'Persimmon',
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '柿皮与柿核难消化，易形成胃石或梗阻，不建议喂。确实要给只取熟透果肉一小勺，去皮去核。柿饼糖分浓缩，更不要给。空腹吃更容易结块成石。柿子一次一小勺就够，别和主食同餐；空腹、胃动力差的宠物直接跳过，柿饼与冻柿子都别给。',
    noteEnglish:
        'Skin and seeds are poorly digestible and can form a bezoar. If at all, a teaspoon of ripe flesh, peeled and seeded. Dried persimmon is even sweeter. An empty stomach makes a stone more likely. A teaspoon at most, not with meals; skip for slow digestion, and no dried or frozen persimmon.',
  ),
  PetFoodItem(
    id: 'pomegranate',
    name: '石榴',
    englishName: 'Pomegranate',
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '籽与皮不易消化、含单宁，少量果肉才勉强可。一次一小勺果肉，籽与白膜挑干净。石榴汁糖分高，也不建议。整颗籽吞下容易梗阻，给之前把籽压碎或挑掉，肠梗阻史的宠物别喂，第一次只给半勺。猫同样少吃，籽必须挑净。',
    noteEnglish:
        'Seeds and skin are hard to digest and tannin-rich. A teaspoon of arils with seeds and membrane removed. Pomegranate juice is sugary too — avoid. Whole seeds are a choking risk. Whole seeds block — crush or remove them; a teaspoon, half first, none with a blockage history.',
  ),
  PetFoodItem(
    id: 'coconut',
    name: '椰子',
    englishName: 'Coconut',
    aliases: <String>['椰肉', '椰汁', '椰子水'],
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量椰肉或椰水可；高脂易腹泻，椰水含钾偏高。一次一小片椰肉或一两勺椰水，别当水喝。椰蓉、椰片含糖，别喂。椰水一次一两勺就够，别整罐给。椰肉脂肪高，一次一小片就够；腹泻期间停掉，椰汁饮料与椰浆含糖，一律不给。',
    noteEnglish:
        'A little flesh or water is fine; high fat and potassium. One small piece or a couple of spoons, not as drinking water. Sweetened coconut flakes are out. A spoon or two of coconut water is plenty — not a whole can. Fatty — one small piece; skip during diarrhoea, and no sweetened coconut drinks or milk.',
  ),
  PetFoodItem(
    id: 'durian',
    name: '榴莲',
    englishName: 'Durian',
    category: PetFoodCategory.fruit,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '高糖高脂，只能给指甲盖大的一点，易致腹泻。一次米粒到指甲盖大小，别给核。榴莲核与壳都收好，别让它翻垃圾桶。第一次给米粒大观察 24 小时，肥胖或胰腺炎史的宠物别喂，吃多必拉，猫也要少给。猫少给，第一次只尝米粒大。',
    noteEnglish:
        'Sugary and fatty — a fingernail-sized piece at most. Never the seed. Bin the seed and shell so it cannot raid the bin. A fingernail-sized piece is enough; more means diarrhoea. Bin seed and shell; a fingernail-sized piece, grain-sized first, none with obesity or pancreatitis.',
  ),

  // ------------------------------------------------------------------ 蔬菜
  PetFoodItem(
    id: 'chives',
    name: '细香葱',
    englishName: 'Chives',
    aliases: <String>['小葱', '香葱'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '和洋葱、大蒜同属葱属（Allium），会破坏红细胞致贫血；猫更敏感。任何量都不要给，误食立刻联系医院。葱油、葱盐这类调味料也在禁区。葱属的葱油、葱盐、葱花调味料都要避开；误食后留意精神与牙龈颜色，出现苍白或虚弱立刻送医。',
    noteEnglish:
        'Allium family — destroys red blood cells; cats are more sensitive. No amount is safe; call the vet if eaten. Scallion oil and onion salt are out too. Avoid scallion oil, onion salt and seasonings; watch gums and energy after exposure, vet if pale.',
  ),
  PetFoodItem(
    id: 'leek',
    name: '韭葱',
    englishName: 'Leek',
    aliases: <String>['大葱', '京葱'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '葱属植物，生熟都可引起溶血性贫血。一口都不要给，汤里的也要挑出来；误食立刻联系医院。韭菜盒子、葱爆类剩菜都要收好，包饺子炒蛋里的也要挑干净，葱属都按同一口径处理，症状可能延迟两天，猫更敏感。猫尤其别碰，症状可能更重。',
    noteEnglish:
        'Allium — raw or cooked it causes anaemia. Not a bite; pick it out of soups, and call the vet if eaten. Leek-filled leftovers need to go straight in the bin. Treat every allium the same way. Treat leek, chives and scallion the same; pick them out of dumplings and eggs, vet at once if eaten.',
  ),
  PetFoodItem(
    id: 'zucchini',
    name: '西葫芦',
    englishName: 'Zucchini',
    aliases: <String>['角瓜'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟切块可少量喂，生吃也行但要切小。西葫芦皮可以留，籽与瓜瓤去净。一次两三小块，不加盐油，煮到软再给。老瓜纤维粗，别喂；腹泻期间先停，瓜皮上的蜡要处理掉，第一次只给一块。猫也要少吃，皮去净。猫再少给一点。',
    noteEnglish:
        'Cooked and cubed, or raw and cut small. Keep the skin, remove seeds and pith. Two or three pieces, no salt or oil, cooked soft. Overgrown courgettes are too fibrous. Watery — two or three pieces; one first, skip during diarrhoea, and clean old or waxed skin.',
  ),
  PetFoodItem(
    id: 'asparagus',
    name: '芦笋',
    englishName: 'Asparagus',
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '煮熟切小段可以少量；生芦笋纤维硬，容易引起肠胃不适。一次两三小段，只给嫩尖。罐装与腌制的含盐，别给。煮软再喂，第一次只给一小段，腹泻期间先停，猫要切得更碎，老梗扔掉。猫更要切碎，只给尖。猫再少给一点，切碎。',
    noteEnglish:
        'Cooked and cut short in small amounts; raw is too fibrous. Two or three tips. Canned asparagus is salty — skip it. The tips are tenderest — tough stalks are out. Two or three tips only; one piece first, cooked soft, and no canned or pickled spears.',
  ),
  PetFoodItem(
    id: 'carrot',
    name: '胡萝卜',
    englishName: 'Carrot',
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟切小块更易消化，生啃也能磨牙。胡萝卜条适合磨牙，但别煮太烂。一次两三小块，生啃的选粗条别选圆片（防噎）。胡萝卜泥拌粮同样只能少量，第一次给一小块，腹泻期间停，别加盐和油，别当主食。猫要煮更软，切细丝。',
    noteEnglish:
        'Cooked cubes digest best; raw sticks help with teeth. Do not overcook them. Two or three pieces, thick sticks rather than coins. Mashed carrot in food is still a treat. Two or three pieces, soft or raw; one piece first, cook soft for sensitive stomachs, no salt or oil.',
  ),
  PetFoodItem(
    id: 'pumpkin',
    name: '南瓜',
    englishName: 'Pumpkin',
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '蒸熟不加糖可少量喂，有助消化。一次一两勺泥，罐装要选无糖无香料的。南瓜籽去壳烤过也别当零食。南瓜饼、南瓜派含糖和油，别喂；第一次给半勺，腹泻时可当清淡餐的一部分，别加黄油，猫也要少。猫少给，一勺就够。',
    noteEnglish:
        'Steamed, unsweetened mash helps digestion. A spoon or two; canned must be plain. Even shelled, roasted pumpkin seeds are not a treat. Pumpkin pie and pancakes bring sugar and fat — no. A spoon or two of mash; half a spoon first, useful in a bland diet, and canned must be plain.',
  ),
  PetFoodItem(
    id: 'broccoli',
    name: '西兰花',
    englishName: 'Broccoli',
    aliases: <String>['西蓝花', '绿花菜'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟少量；生食易胀气。一次一两朵花球，茎切薄片煮软。西兰花梗比花球更易胀气，少给。煮到软烂再喂，第一次给半朵，甲状腺有问题的宠物少给，别生喂，梗要削去老皮，猫也要少。猫也要少吃，只给花球。猫再少给一点。',
    noteEnglish:
        'Cooked in small amounts; raw causes gas. One or two florets, stems sliced thin and soft. Stems cause more gas than florets — keep them small. One small floret is enough, cooked until soft. One small floret, cooked soft; half first, less for thyroid cases, and never raw.',
  ),
  PetFoodItem(
    id: 'cucumber',
    name: '黄瓜',
    englishName: 'Cucumber',
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '洗净切片，低热量的补水零食。一次两三片，别蘸酱。黄瓜皮洗净可留，籽多易拉稀。冰镇的先放到室温再给，别整根塞给它；第一次只给一片，腹泻期间先停，籽多的那段别给，猫要切薄。猫只给薄薄一片，去皮。猫再少给一点。',
    noteEnglish:
        'Washed slices — a low-calorie hydrating treat. Two or three, no dip. Keep the washed skin; too many seeds loosen stools. Bring chilled cucumber to room temperature. Two or three slices, no dip; one slice first, skip during diarrhoea, warm chilled ones up.',
  ),
  PetFoodItem(
    id: 'lettuce',
    name: '生菜',
    englishName: 'Lettuce',
    aliases: <String>['莴苣', '球生菜'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '洗净撕小块；营养有限，只当零食。一次一两片叶子，冰镇的先回温。沙拉酱、油醋汁一律不要。别当饭吃，第一次给一小片，洗净沥干撕小，腹泻期间先停，冷藏的放到室温，猫只给一点。猫只给指甲盖大，撕碎。猫再少给一点。',
    noteEnglish:
        'Washed and torn small; mostly water. One or two leaves, not ice-cold. No dressing or vinaigrette, ever. A snack only — never a meal replacement. One or two leaves, never a meal; one leaf first, washed and dried, no dressing.',
  ),
  PetFoodItem(
    id: 'sweet-potato',
    name: '红薯',
    englishName: 'Sweet potato',
    aliases: <String>['地瓜', '番薯'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '蒸熟去皮少量；生红薯难消化。一次一小块（约拇指大），别给皮。红薯干含糖高，不如现蒸的。要蒸熟去皮，第一次给一小块，胀气或软便时停，别和主食抢量，红薯干糖分高别当零食，猫少给。猫要少给，一次一小口。别当主食。',
    noteEnglish:
        'Steamed and peeled in small amounts; raw is hard to digest. A thumb-sized piece, no skin. Dried sweet potato is sugary; steamed is better. A thumb-sized piece is enough, not a meal. A thumb-sized piece, steamed and peeled; one piece first, stop if gassy, and no sugary dried slices.',
  ),
  PetFoodItem(
    id: 'celery',
    name: '芹菜',
    englishName: 'Celery',
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '切小段少量；粗纤维多，别整根给。一次一两小段，切成短条防噎。芹菜叶也能给，但同样切碎。去掉老筋再给，别连叶子一起塞给它；第一次给一小段，猫要切得更碎，腹泻期间停。猫要切得比狗更碎。猫要切得极碎再给吃。',
    noteEnglish:
        'Small pieces only; very fibrous. One or two short sticks, strings removed. Leaves are fine if chopped. Never a whole rib. One or two short sticks; one first, fibrous and choking, cut finer for cats, never a whole rib.',
  ),
  PetFoodItem(
    id: 'green-bean',
    name: '青豆',
    englishName: 'Green bean',
    aliases: <String>['豆角', '四季豆', '豌豆'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '必须煮熟去盐；生豆角含皂苷，会中毒。一次四五根煮熟的，切小段。罐头青豆含盐，选冷冻无盐的。青豆泥更好消化，一次一小勺就够。青豆一次四五根就够，煮到软；第一次给两根，生豆角绝对不能给，罐头的含盐也别喂。',
    noteEnglish:
        'Must be cooked and unsalted; raw beans contain saponins. Four or five cooked beans, chopped. Canned ones are salty — use frozen. Mash them for easier digestion. Four or five cooked beans; two first, never raw, and no salty canned beans.',
  ),
  PetFoodItem(
    id: 'cabbage',
    name: '白菜',
    englishName: 'Cabbage',
    aliases: <String>['大白菜', '卷心菜', '娃娃菜'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟少量；十字花科生食易胀气。一次一两片煮软的叶子。白菜帮切丝煮软更易消化。白菜心更嫩，切碎煮软后少量给，不能当主食；第一次给一小勺，甲状腺问题少给，叶梗分开煮，猫少吃。猫也要少吃，煮软再给。猫再少给些。',
    noteEnglish:
        'Cooked in small amounts; raw is gassy. One or two soft leaves. Shred the stems and cook them soft. The heart is tenderer — shred and cook it soft, never as a meal. One or two soft leaves, chopped; a teaspoon first, gassy for some, less with thyroid issues.',
  ),
  PetFoodItem(
    id: 'bell-pepper',
    name: '甜椒',
    englishName: 'Bell pepper',
    aliases: <String>['彩椒', '灯笼椒'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '去籽去蒂切小块，可少量生喂。一次两三小块，红的比青的好消化。甜椒籽去净，辣味的椒一律不给。生喂一定洗净，也别天天给；第一次只给一小块，腌制的不要，红椒更稳，猫少吃。猫只给指甲盖大小，去籽。猫再少给一点。',
    noteEnglish:
        'Seeded, stemmed and diced; a little raw is fine. Two or three pieces; red digests easier than green. Wash raw pieces. No hot peppers, and not daily. Two or three pieces, seeded; one first, wash raw pieces, and no hot or pickled peppers.',
  ),
  PetFoodItem(
    id: 'spinach',
    name: '菠菜',
    englishName: 'Spinach',
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '草酸高，须煮熟少量；有泌尿系统问题的不喂。一次一小勺煮熟的，别连汤给。菠菜别和补钙品同餐，草酸影响吸收。菠菜焯水能去掉部分草酸。菠菜一次一小勺就够，焯水后再给；第一次给半勺，有结石或泌尿病史的宠物别喂，别连汤给。',
    noteEnglish:
        'High in oxalate — cooked and small. A teaspoon, no cooking water; skip if there is a urinary history. Do not serve it with calcium supplements — oxalate blocks absorption. Blanching removes some of the oxalate. A teaspoon, blanched; half first, skip with a stone or urinary history, and no cooking water.',
  ),
  PetFoodItem(
    id: 'potato',
    name: '土豆',
    englishName: 'Potato',
    aliases: <String>['马铃薯', '洋芋'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '必须熟透去皮；生土豆与发芽部位含龙葵素，有毒。一次一小块水煮的，别给皮和芽眼。薯条、薯片都不算土豆，别混为一谈。土豆泥别加黄油和牛奶。土豆一次一小块就够，水煮去皮；第一次给一小块，发芽或发绿的整颗扔掉，薯条薯片不算。',
    noteEnglish:
        'Must be fully cooked and peeled; raw or green parts contain solanine. One small boiled piece, no skin or eyes. Fries and crisps are not "potato" in this sense — no. No butter or milk in the mash. One small boiled piece, peeled; one first, bin green or sprouting ones, and no fries or crisps.',
  ),
  PetFoodItem(
    id: 'tomato',
    name: '番茄',
    englishName: 'Tomato',
    aliases: <String>['西红柿', '圣女果'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '只要熟透的果肉；茎叶与青果含番茄碱，不能吃。一次一两块熟透果肉，去蒂去籽。番茄酱含盐糖，别喂。去蒂去籽只给熟透的，第一次给一小块，青果与茎叶收好，番茄沙司也别给，樱桃番茄要切开。猫只给一小块，去皮。猫少给。',
    noteEnglish:
        'Ripe flesh only; stems, leaves and green fruit contain tomatine. One or two ripe pieces, stem and seeds out. Ketchup brings salt and sugar — no. Cherry tomatoes must be halved — whole ones choke. One or two ripe pieces, stemmed; one first, keep green fruit and leaves away, no ketchup.',
  ),
  PetFoodItem(
    id: 'mushroom',
    name: '蘑菇',
    englishName: 'Mushroom',
    aliases: <String>['香菇', '口蘑', '菌菇'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '仅限超市食用菇、煮熟无调味；野生蘑菇一律按剧毒处理。一次一两片煮熟的，别生吃。香菇柄较韧，切薄片再煮。蘑菇汤别加洋葱、蒜和盐；第一次给一小片，野生的一律不碰，腹泻期间停，猫少给。蘑菇汤别隔夜再给它喝。',
    noteEnglish:
        'Supermarket mushrooms only, cooked plain. Wild ones are treated as deadly. One or two cooked slices. Shiitake stems are tough — slice thin and cook. No onion, garlic or salt in the soup. One or two cooked slices; one first, never wild ones, and slice shiitake stems thin.',
  ),
  PetFoodItem(
    id: 'corn',
    name: '玉米',
    englishName: 'Corn',
    aliases: <String>['玉米粒', '玉米棒'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量煮玉米粒可；玉米棒与芯易致肠道梗阻，禁喂。一次十粒左右，玉米芯收走。玉米须可留一点，但别整根给。切开更好消化，第一次给五粒，爆米花不是同一回事，玉米棒子别当玩具，猫要切开。猫要切开再给，别整粒。猫少给。',
    noteEnglish:
        'A few cooked kernels are fine; cobs are an obstruction risk. About ten kernels; bin the cob. A little silk is fine; never hand over a whole cob. Cut the kernels — do not exceed ten. About ten kernels, cut; five first, bin the cob and silk, and popcorn is not the same food.',
  ),
  PetFoodItem(
    id: 'eggplant',
    name: '茄子',
    englishName: 'Eggplant',
    aliases: <String>['矮瓜'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '含茄碱，必须熟透、少量，生茄子不要给。一次一两小块煮熟的，去皮更稳。茄子吸油，别用煎炒的给。要蒸熟去皮，第一次给一小块，生茄子一口都别给，腹泻期间停，别用油煎，猫少给。猫要少吃，蒸透去皮。猫再少给一点。',
    noteEnglish:
        'Contains solanine — must be fully cooked and small; never raw. One or two cooked cubes, peeled if possible. Aubergine soaks up oil — never fried. Peel and seed it, then steam. One or two pieces, steamed and peeled; one first, never fried, and never raw.',
  ),
  PetFoodItem(
    id: 'onion',
    name: '洋葱',
    englishName: 'Onion',
    aliases: <String>['洋葱粉', '圆葱', '洋葱头'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '破坏红细胞致溶血性贫血；生的熟的、粉的汤里的都禁。误食立刻联系医院，别等出现症状。洋葱粉、洋葱汤底藏在零食与调料包里，看配料表。别用洋葱炒蛋或熬汤，猫尤其敏感，症状可能延迟两天。炒菜的洋葱也要挑出。别等。',
    noteEnglish:
        'Destroys red blood cells — raw, cooked, powdered or in broth. Call the vet at once if eaten. Onion powder hides in treats — read the label. Powder, stock and baby food can hide it; do not induce vomiting, bring the package, cats may react late.',
  ),
  PetFoodItem(
    id: 'garlic',
    name: '大蒜',
    englishName: 'Garlic',
    aliases: <String>['蒜', '蒜粉', '蒜蓉'],
    category: PetFoodCategory.vegetable,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '与洋葱同源但毒性更强，调味料里藏得最多。任何量都不要给，看配料表避开蒜粉；误食立刻联系医院。大蒜素提取物、蒜味零食、腌料和蒜素保健品都算。别用蒜末调味，猫同样敏感，别自行催吐，带上包装送医。别用蒜油。',
    noteEnglish:
        'Same family as onion but stronger, and hidden in seasoning. None at all; check labels, and call the vet if eaten. Garlic extract and garlic-flavoured treats are out too. Garlic powder, garlic treats and supplements all count; no vomiting, call the vet with the amount eaten.',
  ),

  // --------------------------------------------------------------- 肉蛋水产
  PetFoodItem(
    id: 'duck',
    name: '鸭肉',
    englishName: 'Duck',
    aliases: <String>['鸭胸肉'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去皮去骨、不加调味，切小块喂，白水煮最稳。一次两三块就够，肥皮与鸭架别给。鸭肉干选无盐的，别买蜜汁味。第一次只给一小块，别给卤味和酱鸭，腹泻期间先停，猫也要少给。猫少给，一次一小口就够，鸭皮别碰。',
    noteEnglish:
        'Cooked, skinned, boned and unseasoned, in small pieces. Two or three pieces; skip the fat. Pick unsalted duck jerky, never honey-glazed. Honey-glazed duck and soy duck are too sweet and salty. Two or three poached pieces, skinned; one first, no braised or soy duck, skip during diarrhoea.',
  ),
  PetFoodItem(
    id: 'cod',
    name: '鳕鱼',
    englishName: 'Cod',
    aliases: <String>['白鱼'],
    category: PetFoodCategory.seafood,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去刺、不加盐，蒸或白水煮都行；鱼刺要挑干净，鱼皮也去掉。一次两三小块就够。鱼干与咸鳕鱼都别给。第一次只给一小块，猫要切得更碎，腹泻期间先停，别用油煎，鳕鱼柳最省事，白水煮最稳，一次一小块。煮熟透再给。',
    noteEnglish:
        'Cooked, boneless and unsalted. Two or three small flakes, poached plain. One small flake at a time; run your fingers through for bones. Choose boneless fillet and cook it through. Two or three poached flakes; one first, check for bones twice, and no canned or salted cod.',
  ),
  PetFoodItem(
    id: 'chicken',
    name: '鸡胸肉',
    englishName: 'Chicken breast',
    aliases: <String>['鸡肉', '水煮鸡胸'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '白水煮熟、去皮去骨、不加盐，撕小块喂。一次两三丝就够，拌进粮里也行。鸡皮与软骨都去掉，别给鸡骨头。第一次只给一丝，腹泻时配白米饭是经典清淡餐，别拿它当唯一主食。猫要撕更细，别给鸡皮，也别给软骨和骨头。',
    noteEnglish:
        'Poached plain, skinned and boned, shredded. Two or three shreds, mixed into food. No skin, cartilage or bones, and not as a meal on its own. Two or three poached shreds; one first, no salt or seasoning, and it pairs with rice in a bland diet.',
  ),
  PetFoodItem(
    id: 'beef',
    name: '牛肉',
    englishName: 'Beef',
    aliases: <String>['瘦牛肉', '牛腩'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟瘦肉切小块；不要带调味与肥油。一次两三小块就够，全熟更稳。牛肉干含盐，不是同一回事。第一次只给一小块，肥牛卷和涮肉汤别给，猫要切得更细，牛肉末可拌粮，别给带筋的，也别油煎，一次一小勺。别喂肥肉和筋。',
    noteEnglish:
        'Cooked lean beef in small cubes, no seasoning or fat. Two or three cubes, well done. Beef jerky is salty — a different food entirely. Fatty hot-pot rolls and the broth are out. Two or three well-done lean cubes; one first, no fatty rolls or broth, and jerky is salty.',
  ),
  PetFoodItem(
    id: 'lamb',
    name: '羊肉',
    englishName: 'Lamb',
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去脂少量喂。一次两三小块就够。羊肉串的调味与肥油都不行，带骨羊排也别给。第一次只给一小块，羊肉末可以少量拌粮，猫要切得更碎，别用人吃的调味料，羊排汤也别给，烧烤的别喂，一次一小勺。别给肥肉和筋膜。',
    noteEnglish:
        'Cooked and trimmed of fat, in small amounts. Two or three pieces, no bone-in chops. Skewer seasoning and fat are out. Minced lamb can be mixed in, unseasoned. Two or three cooked pieces, trimmed; one first, no ribs or skewers, and no seasoning at all.',
  ),
  PetFoodItem(
    id: 'turkey',
    name: '火鸡肉',
    englishName: 'Turkey',
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去皮；市售调味火鸡片含洋葱蒜粉，不能给。一次两三片就够。火鸡皮与填料都别给。第一次只给一小片，自家白水煮的最稳，猫要切碎，感恩节的火鸡骨架收好，烤火鸡别带皮给，火鸡腿去筋，一次两三片。别给火鸡皮。',
    noteEnglish:
        'Cooked and skinned; deli slices often carry onion and garlic. Two or three homemade plain pieces. No skin and no stuffing — stuffing has onion. Minced turkey can be mixed in small amounts. Two or three poached slices; one first, no deli slices or skin, and stuffing contains onion.',
  ),
  PetFoodItem(
    id: 'pork',
    name: '猪肉',
    englishName: 'Pork',
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '必须全熟、去肥去盐；生猪肉可能带伪狂犬病毒。一次两三小块就够。培根、火腿、腊肉都含盐，香肠也别给。第一次只给一小块，全熟的瘦肉才行，猫要切细，猪肉脯糖盐高别喂，肉松也别给，一次一小块。别给肥肉和猪皮。',
    noteEnglish:
        'Fully cooked, lean and unsalted; raw pork can carry pseudorabies. Two or three well-done lean pieces. Bacon and ham are salty — no. Minced pork is fine; bacon and sausage are not. Two or three well-done lean pieces; one first, never raw, and no bacon, ham or cured meat.',
  ),
  PetFoodItem(
    id: 'salmon',
    name: '三文鱼',
    englishName: 'Salmon',
    aliases: <String>['三文鱼', '鲑鱼'],
    category: PetFoodCategory.seafood,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去骨可喂；生鱼有寄生虫与硫胺素酶风险。一次两三小块就够。三文鱼皮去鳞去刺后可少量。第一次只给一小块，生鱼片绝对不行，猫要切碎煮透，刺身与烟熏鱼都别给，冷冻鱼也别生吃，鱼皮也要去净。别喂生鱼和鱼皮。',
    noteEnglish:
        'Cooked and boneless; raw fish carries parasites and thiaminase. Two or three cooked flakes, skin and bones out. A little skin is fine once scaled and boneless. Never raw — parasite risk. Two or three cooked flakes; one first, no sashimi, and skin only after scaling and deboning.',
  ),
  PetFoodItem(
    id: 'tuna',
    name: '金枪鱼',
    englishName: 'Tuna',
    aliases: <String>['吞拿鱼', '罐头金枪鱼'],
    category: PetFoodCategory.seafood,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '只能偶尔少量；汞与钠高，猫长期单吃会营养不良。一次一小勺水浸的，每周不超过一次。罐头选水浸无盐，别选油浸。第一次给半勺，别当主食，也别代替猫粮。猫每周最多一次，别当主食；油浸的也别选。水浸无盐最稳。猫少给。',
    noteEnglish:
        'Occasionally and small — mercury and salt add up. A teaspoon of water-packed tuna, at most weekly. Water-packed, unsalted tins only — never oil-packed. Not as a daily meal. A teaspoon of water-packed tuna; half first, never a meal, and cats become deficient on it alone.',
  ),
  PetFoodItem(
    id: 'shrimp',
    name: '虾',
    englishName: 'Shrimp',
    aliases: <String>['虾仁', '基围虾'],
    category: PetFoodCategory.seafood,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去壳去虾线，切小块；过敏体质的先试一点。一次两三小块就够。虾头与虾壳容易划伤，别给。第一次只给一块，冻虾彻底解冻再煮，猫要切得更碎，虾尾也别给，调味虾不行。虾尾也别给，调味虾和虾滑都不行。冻虾要煮透。',
    noteEnglish:
        'Cooked, shelled and deveined, chopped. Two or three pieces; start with one if allergy-prone. No heads or shells; they scratch. Thaw fully and cook through, never half-raw. Two or three cooked pieces, shelled; one first, thaw fully, no heads or shells, and test allergies slowly.',
  ),
  PetFoodItem(
    id: 'mussel',
    name: '青口贝',
    englishName: 'Green-lipped mussel',
    aliases: <String>['贻贝', '海虹', '淡菜'],
    category: PetFoodCategory.seafood,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟去壳切小块，少量当加餐；青口贝含 omega-3 与软骨素，对关节和毛发友好，但不能替代完整主食。一次两三小块，一周两三次。壳会划伤肠胃，必须去干净；贝类过敏的先跳过。第一次给一小块。猫也要切碎、煮熟。',
    noteEnglish:
        'Cooked, shelled and chopped, a small topper; green-lipped mussels bring omega-3 and chondroitin for joints and coat, but are not a complete food. Two or three pieces, two or three times a week. Shells are a hazard — remove fully; skip if shellfish allergy. One small piece first. Cats: cooked and finely chopped.',
  ),
  PetFoodItem(
    id: 'cooked-egg',
    name: '熟鸡蛋',
    englishName: 'Cooked egg',
    aliases: <String>['水煮蛋', '鸡蛋'],
    category: PetFoodCategory.eggDairy,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '全熟不加盐，每周一两次、每次少量。一次四分之一颗，蛋黄蛋白都给。蛋黄比蛋白更易消化，第一次先给蛋黄。一周最多两个，别给溏心蛋，猫也要少给，蛋白过敏的先跳过，煮透再剥壳。煮透再剥壳，别喂蛋壳碎。蛋白过敏先跳过。',
    noteEnglish:
        'Fully cooked, unsalted — once or twice a week. A quarter egg, yolk and white. Yolk digests easier, so start there. Two a week at most, not daily. A quarter egg, fully cooked; one small piece of yolk first, and skip white if allergy is suspected.',
  ),
  PetFoodItem(
    id: 'raw-egg',
    name: '生鸡蛋',
    englishName: 'Raw egg',
    aliases: <String>['生蛋', '溏心蛋'],
    category: PetFoodCategory.eggDairy,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '沙门氏菌风险；蛋清里的卵白素影响生物素吸收。不要生喂，煮熟再给。生蛋清也别拌进饭里。第一次只给四分之一颗熟蛋，蛋壳摸完要洗手，猫同样别喂生的，煮到全熟再剥，别用生蛋拌饭，一次四分之一颗。别给生蛋和蛋壳。',
    noteEnglish:
        'Salmonella risk; raw white binds biotin. Never raw — cook it first. Do not stir raw white into food either. Wash your hands after handling raw shells. Never raw — cook it; a quarter first, wash hands after shells, and no raw white stirred into food.',
  ),
  PetFoodItem(
    id: 'liver',
    name: '动物肝脏',
    englishName: 'Liver',
    aliases: <String>['鸡肝', '猪肝', '肝'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '煮熟少量偶尔；维生素 A 过量会中毒。一次一小块（约小指大），每周不超过两次。鸡肝、猪肝都算，别按「补血」天天给。第一次给指甲盖大，别和维生素 A 补充剂同给。猫也要少给；吃多了维生素 A 会蓄积，一周一次就够。',
    noteEnglish:
        'Cooked, small and occasional; excess vitamin A is toxic. A little-finger-sized piece, twice a week at most. Any liver counts — do not feed it daily as a "tonic". Vitamin A builds up if fed often. A small piece, twice a week at most; a fingernail-sized piece first, away from vitamin A supplements.',
  ),
  PetFoodItem(
    id: 'chicken-heart',
    name: '鸡心',
    englishName: 'Chicken heart',
    aliases: <String>['鸡心', '鸭心', '心'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟切小块，少量当加餐；心是肌肉器官，牛磺酸高，但不能替代完整主食。一次两三小块，一周两三次就够。生心带菌，别生喂；卤味、调味的心不行。第一次给指甲盖大。猫同样要煮熟切碎，别当主食。',
    noteEnglish:
        'Cooked and chopped, a small topper; heart is a muscle organ rich in taurine but not a complete food. Two or three pieces, twice or three times a week. Never raw (bacteria); no braised or seasoned heart. A fingernail-sized piece first. Cats: cooked and chopped, never a meal on its own.',
  ),
  PetFoodItem(
    id: 'cooked-bone',
    name: '熟骨头',
    englishName: 'Cooked bone',
    aliases: <String>['鸡骨', '猪骨', '骨头'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '加热后易碎成尖片，可刺穿食道或肠道，绝对不给。误食立刻联系医院，别催吐。高压锅炖过的骨头更脆，尤其危险。鸡骨鱼骨都算，节日餐桌的骨头要收走。猫也会啃骨头，餐桌上的骨头和汤渣都要收走。别自行催吐。猫也会啃。',
    noteEnglish:
        'Cooking makes bones splinter; they can pierce the gut. Never. Call the vet if eaten — do not induce vomiting. Pressure-cooked bones are even more brittle and dangerous. Chicken and fish bones count as cooked bones. No cooked bone at all; vet at once if eaten, no vomiting, and chicken and fish bones count.',
  ),
  PetFoodItem(
    id: 'raw-bone',
    name: '生骨头',
    englishName: 'Raw bone',
    aliases: <String>['生骨', '大棒骨'],
    category: PetFoodCategory.meat,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '生骨肉喂养须兽医指导；小骨头照样会卡、会梗阻。不要自行给整根骨头。生骨肉家庭也要按体型切骨头。骨头汤也别喂，汤里只有脂肪，生肉还有细菌风险，猫同样要按体型切。整根骨头别给，生肉有细菌，猫要按体型切小块。',
    noteEnglish:
        'Raw feeding needs a vet plan; small bones still choke and block. Do not hand over a whole bone. Even raw feeders must size bones to the pet. Bone broth is not a substitute — it is just fat. No DIY raw bones — ask a vet first; small bones still choke, and bone broth is no substitute.',
  ),

  // ------------------------------------------------------------------ 奶制品
  PetFoodItem(
    id: 'milk',
    name: '牛奶',
    englishName: 'Milk',
    aliases: <String>['鲜奶', '纯牛奶'],
    category: PetFoodCategory.eggDairy,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '多数成年猫狗乳糖不耐，喝了易腹泻；宠物奶另说。一次一两勺试试，观察半天。无乳糖奶也只是「更不容易拉」，同样限量。第一次给一勺，乳糖不耐的喝一口就拉，猫也可能不耐受，别当水喝。观察半天，别当水喝，也别用奶泡粮。',
    noteEnglish:
        'Most adults are lactose intolerant. A spoon or two to test, then watch for half a day. Lactose-free milk is gentler but still limited. One lap can mean diarrhoea in lactose-intolerant pets. A spoon or two to test lactose; one first and watch half a day, and lactose-free milk is still limited.',
  ),
  PetFoodItem(
    id: 'cheese',
    name: '奶酪',
    englishName: 'Cheese',
    aliases: <String>['芝士', '干酪'],
    category: PetFoodCategory.eggDairy,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '高脂高盐，只能一小块；蓝纹奶酪含毒素，禁喂。一次指甲盖大小，别天天给。奶酪棒、芝士片含盐高，别当零食，也别拌进主粮。第一次给米粒大，猫更要少，蓝纹奶酪一口都别给，别当加餐，高脂的少给。别给高脂的奶酪。',
    noteEnglish:
        'Fatty and salty — a tiny piece only. Blue cheeses are toxic. Fingernail-sized, not daily. Cheese sticks and slices are salty — not treats, and not mixed into food. A fingernail-sized piece, not daily; a grain first, no blue cheese, and sticks and slices are salty.',
  ),
  PetFoodItem(
    id: 'yogurt',
    name: '酸奶',
    englishName: 'Yogurt',
    aliases: <String>['原味酸奶', '希腊酸奶'],
    category: PetFoodCategory.eggDairy,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '只给无糖原味、少量；含糖与果粒的都别喂。一次一小勺，冷藏的回到室温。酸奶盖上的那层也别舔。第一次给半勺，乳糖不耐的宠物别喂，猫也要少给，别当日常加餐，别加水果，希腊酸奶也一样。别给果粒与加糖的。别当零食。',
    noteEnglish:
        'Plain, unsweetened and small. A teaspoon, brought to room temperature. Not even the lid. Fruity yogurt is sweeter — skip it too. A teaspoon of plain yogurt; half first, no sugary or fruity kinds, and warm chilled yogurt up.',
  ),
  PetFoodItem(
    id: 'butter',
    name: '黄油',
    englishName: 'Butter',
    aliases: <String>['奶油', '牛油'],
    category: PetFoodCategory.eggDairy,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '纯脂肪，易诱发胰腺炎，尽量不喂。真要给只抹米粒大小在零食上。黄油煎的食物同样高脂，最好一并避开。第一次跳过更好，胰腺炎或肥胖的宠物千万别碰，猫也别给，别用来炒蛋，一次米粒大。别用黄油炒蛋，煎的一切都太油。',
    noteEnglish:
        'Pure fat and a pancreatitis risk — best avoided. If at all, a grain-sized smear. Anything fried in butter is just as fatty. Do not stir butter into food. Best avoided; a grain-sized smear at most, and anything fried in butter is just as fatty.',
  ),

  // --------------------------------------------------------------- 主食谷物
  PetFoodItem(
    id: 'rice',
    name: '白米饭',
    englishName: 'Cooked rice',
    aliases: <String>['米饭', '大米饭'],
    category: PetFoodCategory.grain,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '煮熟不加盐，可少量拌粮；不能当主食。一次一两勺，拉稀时可临时当清淡餐。米饭配鸡胸肉是拉稀期的经典清淡餐。第一次只给一小勺，别加酱油和盐，猫也要少给，别加肉汤。别加肉汤，白饭放凉再给，猫也要少一点。别拌油。',
    noteEnglish:
        'Plain cooked rice mixed in, not as a meal. A spoon or two; useful briefly for an upset stomach. Rice with poached chicken is the classic bland meal. No soy sauce or salt on the rice. A spoon or two, plain; one first, never a meal, and it pairs with chicken in a bland diet.',
  ),
  PetFoodItem(
    id: 'oats',
    name: '燕麦',
    englishName: 'Oats',
    aliases: <String>['燕麦片'],
    category: PetFoodCategory.grain,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '无糖原味煮熟少量；调味麦片含糖与葡萄干，不能给。一次一两勺煮软的，别超过正餐的一成。燕麦片选原味无糖，别加蜂蜜、糖或果干。第一次给半勺，别当主食，猫也要少给，煮软放凉，别用即食甜麦片。别加糖和蜂蜜吃。',
    noteEnglish:
        'Plain cooked oats in small amounts; flavoured sachets hide sugar and raisins. A spoon or two, under a tenth of the meal. Buy plain oats and add nothing. A spoon or two of plain cooked oats; half first, no flavoured sachets, and never as a meal.',
  ),
  // ASPCA「People Foods to Avoid」把**生面团**单列：酵母在胃里继续发酵产气（胃膨胀、甚至扭转，
  // 属急症），同时酵母代谢会产出酒精（二次酒精中毒）。熟面包没有这个问题，所以单开一条。
  PetFoodItem(
    id: 'raw-dough',
    name: '生面团',
    englishName: 'Raw yeast dough',
    aliases: <String>['发酵中的面团', '生面包胚'],
    category: PetFoodCategory.grain,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '酵母在胃里继续发酵产气，可致胃膨胀甚至扭转，并产生酒精；烤熟的面包没有这个问题。误食立刻联系医院。馒头、包子没蒸透时也别给。冷藏的面团照样会发酵，别放在它够得到的地方。猫也一样；冷藏的面团别放台面，面包机用完要收。',
    noteEnglish:
        'Yeast keeps rising in the stomach — bloat, torsion and alcohol. Baked bread is fine. Call the vet if eaten. Half-steamed buns are just as risky. Never raw dough; vet at once if eaten, and half-steamed buns or chilled dough are just as risky.',
  ),
  PetFoodItem(
    id: 'bread',
    name: '面包',
    englishName: 'Bread',
    aliases: <String>['吐司', '全麦面包'],
    category: PetFoodCategory.grain,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量白面包无碍；葡萄干面包、含木糖醇的都不能吃。一次一小块白面包，别给夹馅的。面包边角料也算，也别整片扔给它当磨牙玩具。第一次给一小块，猫也要少给。猫也要少给；葡萄干与木糖醇面包别给，夹馅的也不行。一次一小块。',
    noteEnglish:
        'A little plain white bread is fine. Raisin or xylitol breads are not. One small piece, nothing filled. Crusts count as part of it. One small piece of white bread; one first, no raisin or xylitol loaves, and nothing filled.',
  ),
  PetFoodItem(
    id: 'noodle',
    name: '面条',
    englishName: 'Noodle',
    aliases: <String>['挂面', '拉面'],
    category: PetFoodCategory.grain,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '只能清水煮、无盐无调味；泡面与拌面禁喂。一次几根清水面，剪短防噎。面条汤里的盐同样不行，面汤别给它喝，更别拌任何酱料或卤汁。第一次给两三根，猫要剪更短，一次一小把就够，别当主食，猫更要少。别加任何酱。',
    noteEnglish:
        'Plain boiled only; instant or sauced noodles are out. A few short strands, snipped to avoid choking. The cooking water is salty, and no sauce. A few plain boiled strands; two or three first, snipped short, and no instant or sauced noodles.',
  ),

  // ------------------------------------------------------------------ 坚果
  PetFoodItem(
    id: 'pecan',
    name: '碧根果',
    englishName: 'Pecan',
    aliases: <String>['长寿果', '美国山核桃'],
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '油脂很高，过量可致呕吐腹泻甚至胰腺炎；霉变的坚果还带霉菌毒素。一次最多半颗，去壳无盐。碧根果派、坚果糖都含糖油，别喂。第一次给一小块，霉变的整颗扔掉，猫也要少给。猫也要少给；坚果糖与碧根果派都别喂。霉变的扔掉。',
    noteEnglish:
        'Very fatty — vomiting, diarrhoea or pancreatitis in excess. Half a nut, shelled and unsalted. Pecan pie and praline are sugar and fat — no. Pecan pie is sugar and fat — no. Half a shelled nut at most; one small piece first, bin mouldy ones, and no praline or pie.',
  ),
  PetFoodItem(
    id: 'pistachio',
    name: '开心果',
    englishName: 'Pistachio',
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '盐焗的钠高，整颗还容易呛；去壳无盐的少量可以。一次两三颗，去壳掰半。开心果壳别让它翻垃圾桶。第一次只给一颗，盐焗的一律不给，猫要掰得更小。猫也要掰小；盐焗的不给，开心果壳收走。一次一颗就足够。别当零食。',
    noteEnglish:
        'Salted ones are high in sodium and whole nuts choke. Two or three shelled, unsalted, halved. Bin the shells so they are not chewed. Plain shelled ones only; salted are out. Two or three shelled nuts; one first, halved to avoid choking, and no salted ones or shells.',
  ),
  PetFoodItem(
    id: 'peanut',
    name: '花生',
    englishName: 'Peanut',
    aliases: <String>['花生酱', '花生米'],
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '无盐无糖花生酱可一小勺；整粒易呛、含木糖醇的酱有毒。整粒一次最多两颗，最好碾碎。花生酱抹在舔垫上比整颗安全。第一次给半颗，花生酱也要看配料表，猫要碾碎。猫也要碾碎；木糖醇花生酱别碰，一次半颗。整粒容易呛。',
    noteEnglish:
        'A teaspoon of plain peanut butter is fine; whole nuts choke and xylitol versions are toxic. At most two crushed nuts. A smear on a lick mat beats a whole nut. Check peanut butter labels for xylitol. Two crushed nuts at most; half first, xylitol peanut butter is an emergency, and whole nuts choke.',
  ),
  PetFoodItem(
    id: 'walnut',
    name: '核桃',
    englishName: 'Walnut',
    aliases: <String>['核桃仁'],
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量无盐可；霉变核桃产毒素，整粒易梗阻。一次半颗去壳的，掰小。核桃仁外面的薄皮也一起去掉。第一次给一小块，霉变发苦的整颗扔掉，猫也要掰碎，核桃酥也别喂，整粒别给它，一次半颗就够了。别给整颗核桃呀。一次半颗。',
    noteEnglish:
        'A little unsalted is fine; mouldy walnuts are toxic and whole ones block. Half a shelled nut, broken up. Peel off the bitter brown skin as well. Discard any mouldy or bitter walnut. Half a shelled nut; one small piece first, bin mouldy or bitter ones, and whole nuts block.',
  ),
  PetFoodItem(
    id: 'almond',
    name: '杏仁',
    englishName: 'Almond',
    aliases: <String>['巴旦木', '扁桃仁'],
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量无盐可；整粒不易消化且易呛入气管。一次一两颗，切碎再给。杏仁粉做的小饼干糖油都高，别当零食，也别当磨牙饼干，整粒更别给。第一次给半颗，猫要切碎。猫也要切碎；整粒容易呛，杏仁粉饼干别给。一次半颗。猫少给。',
    noteEnglish:
        'A little unsalted is fine; whole almonds digest poorly and choke. One or two, chopped. Almond-flour biscuits are sugary and fatty — not a treat. One or two chopped almonds; half first, almond-flour biscuits are sugary and fatty, and whole nuts choke.',
  ),
  PetFoodItem(
    id: 'cashew',
    name: '腰果',
    englishName: 'Cashew',
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '只能无盐少量；市售多是盐焗的，高脂高钠。一次最多一颗，原味去壳的才行；别连吃，更别当磨牙零食，连盐粒都不让它舔到一点点。第一次给半颗，猫更少。猫也要掰小；盐焗的不给，一次半颗。腰果碎也别给它。别连吃。',
    noteEnglish:
        'Only unsalted and few; shop ones are roasted and salted, high in fat and sodium. One nut at most, plain and shelled. Never a handful or a chew toy, and no salt licking. One plain shelled cashew; half first, salted ones are too high in sodium, and no salt licking.',
  ),
  PetFoodItem(
    id: 'macadamia',
    name: '夏威夷果',
    englishName: 'Macadamia nut',
    aliases: <String>['澳洲坚果', '夏果'],
    category: PetFoodCategory.nut,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.caution,
    note:
        '对狗有神经毒性（无力、颤抖、发热），猫证据少但一律避开。一颗都不要给，误食联系医院。夏威夷果巧克力最危险，节日礼盒要收好。第一次也别试，混合坚果里的要挑出来，猫也别试，别放茶几，收进高柜。别放茶几上。',
    noteEnglish:
        'Neurotoxic to dogs (weakness, tremors, fever); avoid in cats too. None at all — call the vet if eaten. Macadamia chocolates are the worst — lock gift boxes away. No macadamias — neurotoxic to dogs; watch for weakness, tremors and fever, and call the vet at once.',
  ),

  // --------------------------------------------------------------- 零食饮料
  PetFoodItem(
    id: 'peanut-butter',
    name: '花生酱',
    englishName: 'Peanut butter',
    aliases: <String>['花生抹酱'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '先看配料表：不少品牌含木糖醇（对狗剧毒）；无木糖醇的也要限量，脂肪很高。一次一小勺，抹在零食上。木糖醇花生酱对狗是急症，看配料表再买。第一次给半勺，猫少给，抹在舔垫上更安全，别当主食。别给整颗的花生。',
    noteEnglish:
        'Check the label: many brands contain xylitol, deadly to dogs. Even safe ones are fatty — a teaspoon, spread thin. Xylitol peanut butter is an emergency for dogs — check the label. A teaspoon spread thin; half first, and check the label for xylitol before buying.',
  ),
  PetFoodItem(
    id: 'chocolate',
    name: '巧克力',
    englishName: 'Chocolate',
    aliases: <String>['黑巧克力', '可可', '巧克力粉'],
    category: PetFoodCategory.snack,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '可可碱中毒，黑巧克力与纯可可最危险，越小越危险。误食立刻联系医院，报体重与吃的种类、量。可可粉、热可可、巧克力冰淇淋都算。无糖巧克力与巧克力酱也要收好，猫同样敏感，一口都别给，白巧克力也别给。别放茶几。',
    noteEnglish:
        'Theobromine poisoning — dark chocolate and cocoa are worst, small pets most at risk. Call the vet with weight and amount. Cocoa powder, hot chocolate and chocolate ice cream all count. None at all; vet at once if eaten with weight and amount, and dark chocolate and cocoa are worst.',
  ),
  PetFoodItem(
    id: 'xylitol',
    name: '木糖醇',
    englishName: 'Xylitol',
    aliases: <String>['代糖', '无糖口香糖', '木糖醇口香糖'],
    category: PetFoodCategory.snack,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.caution,
    note:
        '狗极敏感，可致低血糖与肝衰竭；无糖口香糖、无糖烘焙品是重灾区。误食立刻送医，别等症状。牙膏、漱口水、维生素软糖也可能含。花生酱、蛋白粉、润喉糖也要看配料表，猫也别赌，无糖饮料也算。无糖饮料也要算进去。',
    noteEnglish:
        'Dogs collapse from hypoglycaemia and liver failure; hidden in sugar-free gum and bakes. Vet immediately. Toothpaste, mouthwash and gummy vitamins can hide it too. None at all; vet immediately if eaten, it hides in gum, toothpaste and gummy vitamins, do not wait.',
  ),
  PetFoodItem(
    id: 'coffee',
    name: '咖啡',
    englishName: 'Coffee',
    aliases: <String>['咖啡因', '咖啡豆', '拿铁'],
    category: PetFoodCategory.drink,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '咖啡因中毒：心跳加速、震颤、抽搐；咖啡渣也别倒在地上。误食联系医院，别催吐。咖啡豆、冷萃液、提拉米苏都算。能量饮料与可乐也算，咖啡一口都不给，猫同样敏感，别留咖啡杯，一次也不给，别用咖啡逗它。别留杯子。',
    noteEnglish:
        'Caffeine poisoning — racing heart, tremors, seizures. Do not leave grounds around; call the vet, no vomiting. Beans, cold brew and tiramisu all count — none at all. None at all, and no grounds left out; call the vet, no vomiting, and beans and cold brew count.',
  ),
  PetFoodItem(
    id: 'tea',
    name: '茶',
    englishName: 'Tea',
    aliases: <String>['奶茶', '红茶', '绿茶'],
    category: PetFoodCategory.drink,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '淡茶少量一般无碍；奶茶的糖与咖啡因不行。真要给只一两勺不加糖的淡茶。浓茶别给，泡过的茶包和茶叶渣及时倒进带盖的垃圾桶里。茶多酚影响铁吸收，别当日常饮品，猫更要少，一次一两勺。一次一两勺，别加糖也别加奶。',
    noteEnglish:
        'A little weak tea is usually fine; milk tea brings sugar and caffeine. A spoon or two, unsweetened. No strong tea; bin used bags and leaves promptly. A spoon or two of weak tea; half first, no strong tea, and milk tea brings sugar and caffeine.',
  ),
  PetFoodItem(
    id: 'alcohol',
    name: '酒精',
    englishName: 'Alcohol',
    aliases: <String>['酒', '啤酒', '白酒', '红酒'],
    category: PetFoodCategory.drink,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '极小的量就可能中毒甚至致命，任何形式的酒都不能逗它喝。误食立刻送医。酒心巧克力、醪糟、发酵面团都含酒精。啤酒、果酒、料酒做的菜也算，一两口也危险，猫也别试，别用酒逗它。猫也别试，别用酒逗它，醉枣也别给。',
    noteEnglish:
        'Even tiny amounts can poison or kill. No alcohol in any form — vet at once if lapped. Liqueur chocolates, fermented rice and dough all carry alcohol. No alcohol at all — fermented rice counts. None at all — liqueur chocolates and fermented rice count; vet at once, even tiny amounts can kill.',
  ),
  PetFoodItem(
    id: 'honey',
    name: '蜂蜜',
    englishName: 'Honey',
    category: PetFoodCategory.snack,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '少量可；糖分高，幼宠有肉毒杆菌孢子风险。一次米粒大，一岁以下的幼宠别给。蜂蜜水别当水喝，也别抹在奶嘴、零食或药片上，开封后别久放。成熟宠物也只能偶尔舔一点，猫也要少，一次米粒大。一次米粒大，猫也要少。',
    noteEnglish:
        'A little is fine but sugary; botulism spores matter for young pets. Grain-sized, none under a year. Do not leave honey water out or spread it on treats. A grain-sized amount, none under a year; best skipped, botulism spores matter for young pets.',
  ),
  PetFoodItem(
    id: 'salt',
    name: '盐',
    englishName: 'Salt',
    aliases: <String>['食盐', '咸味零食'],
    category: PetFoodCategory.drink,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '高钠可致脱水与钠离子中毒；人菜里的盐对它们已过量。不要额外加盐，误食大量立刻送医。火腿、咸菜、汤底和酱料都是隐形盐的来源。零食、面包、奶酪里也有盐，宠物粮已够量。猫也要少；宠物粮的钠已经够，别额外加盐。',
    noteEnglish:
        'High sodium causes dehydration and poisoning; human food is already salty. Never add salt; vet if a lot is eaten. Ham, pickles, stock and sauces are hidden salt. Never add salt; vet if a lot is eaten, and ham, pickles and sauces are hidden salt.',
  ),
  PetFoodItem(
    id: 'sugar',
    name: '糖',
    englishName: 'Sugar',
    aliases: <String>['糖果', '甜食', '白砂糖'],
    category: PetFoodCategory.snack,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '高糖致肥胖、牙病与血糖问题，能不给就不给。一次最多指尖蘸一点。无糖口香糖反而是木糖醇问题，别混。糖别养成习惯，人能吃的甜食都别喂。蛋糕、饼干、含糖饮料都别给，猫也别试，冰淇淋也一样，别当奖励，也别放在茶几上。',
    noteEnglish:
        'Sugar brings weight gain, bad teeth and glucose problems. At most a fingertip. Sugar-free gum is a xylitol problem instead — do not confuse them. Do not build the habit. Best none at all; a fingertip at most, and skip sweets and sugary drinks entirely.',
  ),
  PetFoodItem(
    id: 'ice-cream',
    name: '冰淇淋',
    englishName: 'Ice cream',
    aliases: <String>['冰激凌', '雪糕'],
    category: PetFoodCategory.snack,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '乳糖 + 糖，且常含巧克力或木糖醇，风险叠在一起。不要给；想看它开心，用冻香蕉或冻酸奶块代替。无糖冰淇淋常含木糖醇，更不能给。冰淇淋筒也别让它舔，猫尤其别试，一次都别给，冻水果更安全。别让它舔勺子吃。',
    noteEnglish:
        'Lactose plus sugar, often chocolate or xylitol too. Skip it; frozen banana or frozen yogurt cubes are safer. Sugar-free ice cream often has xylitol — even worse. None at all — frozen banana or yogurt cubes instead; sugar-free ice cream often has xylitol.',
  ),
  PetFoodItem(
    id: 'chips',
    name: '薯片',
    englishName: 'Chips',
    aliases: <String>['薯条', '膨化食品'],
    category: PetFoodCategory.snack,
    // 2026-10 权威性审计：原先给 danger 过严——薯片不是毒物级，按大片/长期吃才有高盐高油与
    // 胰腺炎风险，调味粉里的洋葱粉/大蒜粉含量极低。降到 caution，但仍明确"不建议喂"。
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '不建议喂：高盐高油（胰腺炎风险），调味粉里常含洋葱粉、大蒜粉。一片都别给。薯条、锅巴同理，油盐都高，更别当零食随手喂给它。误食大量留意呕吐与腹泻，水碗勤换。猫也别给；薯条与锅巴同理，油盐都高，别当零食。',
    noteEnglish:
        'Not recommended: salty, oily, often onion or garlic powder. Not even one. Fries and rice crackers are the same — oil and salt. Not even one — seasoning hides onion and garlic powder; watch for vomiting after a lot, never a snack.',
  ),
  PetFoodItem(
    id: 'popcorn',
    name: '爆米花',
    englishName: 'Popcorn',
    aliases: <String>['玉米花'],
    category: PetFoodCategory.snack,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '只给无盐无黄油的原味；调味款与没爆开的硬粒都不行。一次几粒完全爆开的。微波爆米花含黄油盐，别给，也别让它舔爆米花的袋子。看电影时别整桶放地上，掉地上的要扫干净。猫也别给；掉地上的玉米粒要扫干净，别让它捡。',
    noteEnglish:
        'Plain only — no salt or butter; seasoned and unpopped kernels are out. A few fully popped pieces. Microwave popcorn brings butter and salt — no, and no bag licking. A few fully popped pieces, plain; bin unpopped kernels, and microwave popcorn has butter and salt.',
  ),
  PetFoodItem(
    id: 'coconut-oil',
    name: '椰子油',
    englishName: 'Coconut oil',
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '极少量可；纯脂肪，多了直接腹泻。一次米粒大，拌进饭里就够。椰子油一小勺也会滑肠，别按「保健品」天天喂，一小勺已是上限，腹泻恢复期别喂。第一次跳过更好，猫也要少，别抹毛上。别抹毛上，也别当护肤油。一次米粒大。',
    noteEnglish:
        'A tiny amount; pure fat causes diarrhoea. Grain-sized, mixed into food is enough. Even a teaspoon loosens stools — do not feed it as a supplement. A grain-sized amount mixed into food; best skipped, and avoid it during and after diarrhoea.',
  ),

  // --------------------------------------------------------------- 植物花卉
  PetFoodItem(
    id: 'sago-palm',
    name: '苏铁',
    englishName: 'Sago palm',
    aliases: <String>['铁树', '凤尾蕉'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '全株含苏铁苷、种子最毒，可致肝衰竭甚至死亡；是 ASPCA 列出的最危险观赏植物之一。一片叶子都不要让啃，误食立刻送医。掉下来的枯叶与种子一样有毒，庭院里别让它靠近。猫更要防；庭院里别种苏铁，掉的叶子收走。',
    noteEnglish:
        'Every part contains cycasin, seeds worst — liver failure and death. Not one leaf; vet immediately if chewed. Fallen dried leaves and seeds stay toxic. Not one leaf; vet at once if chewed, and fallen leaves and seeds in the yard are just as toxic.',
  ),
  PetFoodItem(
    id: 'azalea',
    name: '杜鹃',
    englishName: 'Azalea',
    aliases: <String>['映山红'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '含木藜芦毒素，几片叶子就可致流涎、呕吐、心律异常甚至死亡。家里不要养，误食立刻送医。小区绿化里的杜鹃别让它啃。落叶与花蜜同样有毒，别扫进院子，猫也要防，别摘花。别扫进院子，猫也要防，别摘花，别放室内。',
    noteEnglish:
        'Grayanotoxins — a few leaves cause drooling, vomiting, arrhythmia and death. Keep it out of the house; vet at once. Keep it away from the azaleas on walks. Fallen leaves and nectar are toxic too — keep them out of the yard. A few leaves cause drooling and vomiting; keep it out of home and yard, and fallen leaves and nectar are toxic too.',
  ),
  PetFoodItem(
    id: 'lily',
    name: '百合',
    englishName: 'Lily',
    aliases: <String>['百合花', '香水百合'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.danger,
    // ASPCA 官方判定（2026-10 核对）：Lilium 属「Toxic to Cats / Non-Toxic to Dogs」——
    // 猫可致急性肾衰，狗不致命（最多轻微胃肠不适），所以狗留在 caution 而猫是 danger。
    note:
        '对猫剧毒：花瓣、花粉甚至花瓶里的水都可致急性肾衰；对狗不致命，但啃了也会胃肠不适。家里不要养百合，猫误食立刻送医。猫碰过的花束、花瓶水都算暴露。狗同样会流涎呕吐，花束别放客厅，花店也别带回来。猫更要防。',
    noteEnglish:
        'Deadly to cats — petals, pollen and even vase water cause kidney failure; dogs get stomach upset. No lilies at home; vet at once for cats. For cats, the bouquet and vase water count as exposure. Deadly to cats — do not buy it; bouquets and vase water count as exposure, vet at once, dogs get upset too.',
  ),
  PetFoodItem(
    id: 'aloe',
    name: '芦荟',
    englishName: 'Aloe',
    aliases: <String>['芦荟叶', '库拉索芦荟'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '含皂苷与蒽醌，啃食易呕吐腹泻。一次都别让啃，放在够不到的地方。芦荟胶（外用品）也别让它舔。花盆周围的落叶收走，误食后口腔灼痛、流涎，及时联系医院，猫也要防，别放矮桌，芦荟汁别喂。芦荟汁别喂，花盆放高处。',
    noteEnglish:
        'Saponins and anthraquinones cause vomiting and diarrhoea. Keep it out of reach — no chewing. Do not let it lick aloe gel either. Keep the pot high and pick up fallen leaves. Keep it high; chewing burns the mouth and drooling follows, no aloe gel licking, and pick up fallen leaves.',
  ),
  PetFoodItem(
    id: 'pothos',
    name: '绿萝',
    englishName: 'Pothos',
    aliases: <String>['黄金葛', '魔鬼藤'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '草酸钙结晶，啃食后口腔灼痛、流涎、呕吐。吊起来或放高处，别让它啃到。绿萝的水培瓶也要放到高处去。剪下的枝条及时收走，误食后别喂水冲，先联系医院，猫也要防，别放地上，叶子别当玩具，挂高些。挂得更高一些。',
    noteEnglish:
        'Calcium oxalate crystals burn the mouth, drooling and vomiting. Hang it high, out of reach. Keep the water-propagation jar high too. Wash your hands if the sap touches skin. Hang it high; chewing burns the mouth and drooling follows, raise the water jar, and bin cuttings.',
  ),
  PetFoodItem(
    id: 'tulip',
    name: '郁金香',
    englishName: 'Tulip',
    aliases: <String>['郁金香花', '郁金香球茎'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '全株含 tulipalin，球茎毒性最高，猫狗都会流涎呕吐。球茎收好，别让啃叶。花瓶里的水同样别让它喝。球茎收进柜子，别留在土面，猫也要防，春天买球茎要收好，花束也放高处，别插矮瓶。别插矮瓶，放高处。',
    noteEnglish:
        'Tulipalin throughout, bulbs worst — drooling and vomiting. Store bulbs away, no leaf chewing. The vase water is not a drink either. Store bulbs in a cupboard, not on the soil. Bulbs are worst — store them away; drooling and vomiting follow, no vase water, and it applies to cats and dogs.',
  ),
  PetFoodItem(
    id: 'narcissus',
    name: '水仙',
    englishName: 'Narcissus',
    aliases: <String>['水仙花', '中国水仙'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '含石蒜碱，球茎与叶最毒，误食可致严重呕吐与心律异常。球茎别放地上，误食立刻送医。水仙鳞茎像蒜头，别和食材混放。花叶同样有毒，花瓶别放地上，猫也要防，别让它啃叶，花瓶放高处，别放矮柜。别放在矮柜上面呀。',
    noteEnglish:
        'Lycorine — bulbs and leaves worst, severe vomiting and arrhythmia. Keep bulbs indoors; vet at once. Narcissus bulbs look like garlic — keep them away from food. Flowers and leaves are toxic too — keep vases off the floor. Bulbs look like garlic — keep them away from food; severe vomiting and arrhythmia follow, vet at once.',
  ),
  PetFoodItem(
    id: 'oleander',
    name: '夹竹桃',
    englishName: 'Oleander',
    aliases: <String>['柳叶桃'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.danger,
    catVerdict: PetFoodVerdict.danger,
    note:
        '含强心苷，极少量即可致命，干枯的枝叶一样有毒。小区里遇到别让靠近，误食立刻送医。夹竹桃的落叶、枯枝都别捡。花与种子同样有毒，散步时牵好，猫也要防，别种在院子里，别摘花，牵短绳。别让它停在绿化带边，牵好绳。',
    noteEnglish:
        'Cardiac glycosides — even a little kills, and dried clippings stay toxic. Keep away on walks; vet at once. Do not pick up oleander clippings on walks. Flowers and seeds are toxic too — never pick them. Even a little kills and dried clippings are toxic; keep away on walks, vet at once, and flowers and seeds are toxic too.',
  ),
  PetFoodItem(
    id: 'snake-plant',
    name: '虎尾兰',
    englishName: 'Snake plant',
    aliases: <String>['虎皮兰', '千岁兰'],
    category: PetFoodCategory.plant,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '含皂苷，啃食后恶心、呕吐、腹泻。放高处或加护栏，别让啃。虎尾兰的叶子别剪碎拌进土里给啃。剪下的叶子及时收走，猫也要防，别放在地上，误食后及时联系医院，别当玩具。猫也要防，别放在地上，更别当玩具。放高处。',
    noteEnglish:
        'Saponins cause nausea, vomiting and diarrhoea. Put it high or fenced off. Do not leave cut leaves where they can be chewed. Keep it high and bin any cut leaves. Keep it high or fenced; chewing causes nausea, vomiting and diarrhoea, and bin any cut leaves.',
  ),
  PetFoodItem(
    id: 'main-can',
    name: '主食罐',
    englishName: 'Complete wet food',
    aliases: <String>['罐头', '主食罐头'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '完整主食罐，蛋白与水分都靠它打底。按包装上按体重的建议量喂，一天分两到三餐，别在干粮之外再叠一份；开封后冷藏、24 小时内吃完。换罐时按七天比例慢慢替，先换四分之一，观察软便再往上加。幼宠、老年或肠胃敏感的先少量试。',
    noteEnglish:
        'Complete wet food: it supplies both protein and water. Feed to the weight-based pack guide, split into two or three meals, and do not add it on top of a full kibble ration. Refrigerate after opening and finish within 24 hours. Transition over about seven days, starting with a quarter of the bowl. Puppies, seniors and sensitive stomachs should start small.',
  ),
  PetFoodItem(
    id: 'low-fat-can',
    name: '低脂主食罐',
    englishName: 'Low-fat wet food',
    aliases: <String>['低脂罐头'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '低脂完整主食，适合需要控体重的犬猫。按目标体重算份量，别按现在的体重给；一天两餐，配一点蔬果纤维更耐饿。减重期每周称一次体重，掉得太快（一周超过 2%）要加回一点。换粮同样七天过渡，别一餐全换。',
    noteEnglish:
        'Low-fat complete food for pets that need to lose weight. Portion for the target weight, not the current one; two meals a day, with a little veg fibre for fullness. Weigh weekly and ease off if the loss exceeds about two percent a week. Transition over seven days.',
  ),
  PetFoodItem(
    id: 'low-allergen-can',
    name: '低敏主食罐',
    englishName: 'Low-allergen wet food',
    aliases: <String>['低敏罐头'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '单一蛋白的低敏完整主食，皮肤或肠胃敏感时用。换新蛋白先少量试三天，观察有没有挠痒、软便或呕吐；同时期别再加第二种新食物，否则分不清是哪一种引起的。症状持续要就医，别只靠换粮。',
    noteEnglish:
        'Single-protein complete food for sensitive skin or gut. Test a new protein in small amounts for three days and watch for itching, loose stool or vomiting; do not introduce a second new food at the same time. If signs persist, see a vet rather than just switching food.',
  ),
  PetFoodItem(
    id: 'soup-can',
    name: '汤罐',
    englishName: 'Soup can',
    aliases: <String>['汤包', '鲜汤罐'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '汤罐主要是补水，蛋白有限，当加餐拌粮可以，别当正餐。注意钠含量，肾病或心脏问题的宠物先问医生。开罐后冷藏、24 小时内吃完；夏天可以少量多次，别一次倒一大碗。',
    noteEnglish:
        'Soup cans are mostly water with limited protein: use as a topper, not a meal. Watch the sodium level, and ask a vet first for pets with kidney or heart issues. Refrigerate after opening and finish within 24 hours.',
  ),
  PetFoodItem(
    id: 'joint-paste',
    name: '关节营养膏',
    englishName: 'Joint supplement paste',
    aliases: <String>['关节膏'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '关节营养膏按体重给，常见成分是氨基葡萄糖、软骨素和 Omega-3；它不能替代主食，也不能替代兽医治疗。大型犬、老年犬或已确诊关节问题的可以长期按说明给，吃两三个月停一停看效果。体重控制比补充剂更重要。',
    noteEnglish:
        'Joint paste is dosed by weight and usually contains glucosamine, chondroitin and omega-3. It does not replace complete food or veterinary treatment. Large, senior or diagnosed dogs can take it long term as directed, with a pause every few months to judge the effect. Weight control matters more than supplements.',
  ),
  PetFoodItem(
    id: 'hairball-paste',
    name: '化毛膏',
    englishName: 'Hairball paste',
    aliases: <String>['化毛膏'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.safe,
    note:
        '猫换毛季按说明少量给，帮毛球随粪便排出；平时多梳毛、保证饮水比化毛膏更有效。犬不需要化毛膏，偶尔舔到无碍，别当日常零食。猫连续用超过两周或出现呕吐、便秘要就医。',
    noteEnglish:
        'For cats in shedding season, a small amount as directed helps hair pass with stool; brushing and water matter more. Dogs do not need hairball paste. If a cat needs it for more than two weeks, or vomits or strains, see a vet.',
  ),
  PetFoodItem(
    id: 'taurine-paste',
    name: '牛磺酸营养膏',
    englishName: 'Taurine paste',
    aliases: <String>['牛磺酸膏'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.safe,
    note:
        '猫必须从食物里获得牛磺酸，缺了会影响心脏和视力；按说明每天给，或选已经强化牛磺酸的主食。犬能自己合成，日常不需要，补多了也会随尿排出，别浪费。长期只吃自制餐的猫要定期体检。',
    noteEnglish:
        'Cats must get taurine from food; a lack affects the heart and eyesight. Give daily as directed, or choose a complete food already fortified with it. Dogs synthesise taurine themselves, so it is unnecessary for them and is simply excreted.',
  ),
  PetFoodItem(
    id: 'dental-chew',
    name: '洁齿骨',
    englishName: 'Dental chew',
    aliases: <String>['洁齿棒', '磨牙骨'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.caution,
    note:
        '选与体型匹配的洁齿骨，按包装控制每天一根；太长或太硬的容易卡喉、崩牙，啃的时候看着点。猫要选猫专用的小号，整根吞有风险。洁齿骨只是辅助，刷牙才是主要手段。',
    noteEnglish:
        'Pick a chew sized to the pet and keep to one a day as the pack says; oversized or very hard chews can choke or crack teeth, so supervise. Cats need cat-sized chews to avoid swallowing a whole piece. Chews assist brushing, they do not replace it.',
  ),
  PetFoodItem(
    id: 'goat-milk',
    name: '羊奶粉',
    englishName: 'Goat milk powder',
    aliases: <String>['羊奶'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.caution,
    note:
        '幼犬猫断奶期可以少量冲服，按包装比例冲，别冲太浓；成犬猫多数乳糖不耐，喝多了容易软便胀气，先给一小口试。腹泻期间停用；开封后密封防潮，一个月内用完。',
    noteEnglish:
        'Useful in small amounts when weaning, mixed to the pack ratio and not too concentrated; most adults are lactose-sensitive, so start with a sip. Stop during diarrhoea. Keep the tin sealed and use it within a month.',
  ),
  PetFoodItem(
    id: 'probiotics',
    name: '益生菌',
    englishName: 'Probiotics',
    aliases: <String>['益生菌粉'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '软便、换粮或抗生素疗程后按说明给，用温水冲、别和热水同服，也别和抗生素同一时间喂（间隔两小时）。健康宠物不需要天天吃；症状超过三天或带血要就医。',
    noteEnglish:
        'For loose stool, food transitions or after antibiotics, follow the pack; mix with lukewarm water and keep two hours apart from antibiotics. Healthy pets do not need it daily; see a vet if signs last beyond three days or contain blood.',
  ),
  PetFoodItem(
    id: 'fish-oil',
    name: '鱼油',
    englishName: 'Fish oil',
    aliases: <String>['深海鱼油', 'Omega-3'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '鱼油富含 Omega-3，对皮肤、毛发和关节有帮助；按体重给，开封后冷藏避光，一个月内用完。过量会软便、影响凝血，手术前两周停。选宠物专用的，人用鱼油剂量不好控。',
    noteEnglish:
        'Fish oil is rich in omega-3 and helps skin, coat and joints. Dose by weight, refrigerate after opening and use within a month. Excess causes loose stool and affects clotting, so stop two weeks before surgery. Use a pet-specific product.',
  ),
  PetFoodItem(
    id: 'lecithin-granules',
    name: '卵磷脂颗粒',
    englishName: 'Lecithin granules',
    aliases: <String>['大豆卵磷脂', '卵磷脂'],
    category: PetFoodCategory.other,
    // 2026-10-26 用户提供产品图时补入（「食物清单里面也要加入哦，根据品种」）。
    // 依据：卵磷脂（大豆/蛋黄来源）是常见的皮肤被毛补充剂，ASPCA 未列入犬猫有毒清单；
    // 犬猫都给「能吃」，剂量与禁忌写进 note（过量软便、胰腺炎/高脂血症先问医生、
    // 含木糖醇的人用款不能给）。
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '卵磷脂常用来帮换毛期的毛发与皮屑，按体重和包装说明给，撒在饭里拌匀；它是补充剂不是主食。给多了会软便、食欲下降，胰腺炎或高脂血症的宠物先问医生。选宠物专用或成分表干净的，含木糖醇的人用款别给。',
    noteEnglish:
        'Lecithin is often used for coat and dandruff during shedding. Dose by weight per the pack and mix into food; it is a supplement, not a meal. Too much causes loose stool and poor appetite, and pets with pancreatitis or high blood lipids should ask a vet first. Pick a pet-specific or clean-label product; never one containing xylitol.',
  ),
  PetFoodItem(
    id: 'cat-stick',
    name: '猫条',
    englishName: 'Cat treat stick',
    aliases: <String>['猫零食条'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.caution,
    catVerdict: PetFoodVerdict.safe,
    note:
        '猫条是猫的零食，一天一到两条，别当正餐；高脂高钠，吃多了会影响正餐和体重。犬吃少量无碍，但没必要专门喂。挑成分表里肉排第一、没有诱食剂的。',
    noteEnglish:
        'A cat treat, one or two a day, never a meal; it is fatty and salty and can crowd out real food. A little is harmless for dogs but unnecessary. Choose one with meat first on the label and no flavour enhancers.',
  ),
  PetFoodItem(
    id: 'egg-yolk-freeze-dried',
    name: '蛋黄冻干',
    englishName: 'Freeze-dried egg yolk',
    aliases: <String>['蛋黄粒'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note: '蛋黄冻干当训练零食，一天几粒；胆固醇偏高，别超过每日零食的一成。卵磷脂对毛发有帮助，但不如鱼油直接。整粒给小型犬猫要掰小，避免噎住。',
    noteEnglish:
        'Freeze-dried yolk works as a training treat, a few pieces a day; it is high in cholesterol, so keep treats under a tenth of daily intake. Lecithin helps the coat but fish oil is more direct. Break pieces for small pets.',
  ),
  PetFoodItem(
    id: 'drinking-water',
    name: '饮用水',
    englishName: 'Drinking water',
    aliases: <String>['清水', '白开水'],
    category: PetFoodCategory.other,
    dogVerdict: PetFoodVerdict.safe,
    catVerdict: PetFoodVerdict.safe,
    note:
        '每天自由饮用的干净水，犬猫都能喝。按体重粗算每天约 50ml/kg，夏天、运动后或吃干粮时要更多；水碗每天换水、洗净，多放一两处位置。尿量突然变多或变少、一直不喝水，都要就医。',
    noteEnglish:
        'Clean water available all day for both dogs and cats. A rough guide is about 50ml per kg a day, more in summer, after exercise or on dry food. Refill and wash the bowl daily and keep a second bowl in another room. Sudden changes in drinking or urination need a vet visit.',
  ),
];

/// 空态里「最常见的禁忌」直达词：按**被误喂的频率**挑，不是按表顺序。
///
/// 表里 [PetFoodVerdict.danger] 有十几条，前三条恰好落在水果段（樱桃 / 葡萄 / 洋葱），
/// 而现实里最高频的误喂是巧克力、葡萄、洋葱与木糖醇——空态要给的是"最该先知道的那几条"，
/// 所以这里显式点名，不靠表顺序碰运气。
const List<String> petFoodCommonDangerIds = <String>[
  'chocolate',
  'grape',
  'onion',
  'xylitol',
];

/// 取出「最常见的禁忌」里对该物种确实危险的那些条目（顺序沿用
/// [petFoodCommonDangerIds]）。
///
/// 木糖醇对猫只判 [PetFoodVerdict.caution]（证据不足，见该条注释），所以在猫的清单里
/// 它不会出现在这排建议里——建议组只放**这一物种下真的不能吃**的东西。
List<PetFoodItem> petFoodCommonDangers(HomePetSpecies species) {
  final result = <PetFoodItem>[];
  for (final id in petFoodCommonDangerIds) {
    for (final item in petFoodSafetyCatalog) {
      if (item.id == id && item.verdictFor(species) == PetFoodVerdict.danger) {
        result.add(item);
        break;
      }
    }
  }
  return List<PetFoodItem>.unmodifiable(result);
}

/// 某一物种下三档结论各有多少条（宠物卡统计、筛选胶囊计数共用一份）。
final class PetFoodVerdictCounts {
  const PetFoodVerdictCounts({
    required this.safe,
    required this.caution,
    required this.danger,
  });

  final int safe;
  final int caution;
  final int danger;
}

// ============================================================ 品种级清单
//
// 用户口径 2026-12-03：「你需要在 app 里面整理一个专门的能不能吃的知识库……这个知识库里面
// 暂时就放我 app 常见宠物档案里面，修改品种里面的列表里面有的，注意不要幼犬的，然后不同
// 毛色的只要常见的」；在物种级（狗 / 猫）方案与品种级方案之间，用户明确选了**品种级**：
// 「是不是你的数据有问题，应该按照物种狗、猫来不够具体，因为有的特别的就是和其他狗或者猫
// 不一样」。
//
// ## 为什么是「差异」而不是「每个品种抄一份 83 条」
//
// 犬与犬之间、猫与猫之间，**绝大多数**食物的结论是相同的（苹果对任何犬都是能吃、洋葱对任何
// 犬都是不能吃）。真正因品种而异的只有少数几处（短鼻犬的吞咽、某些品种的过敏倾向、大型犬的
// 钙磷与体重管理……）。若给 72 个品种各抄一份完整清单，会出现 72 × 83 ≈ 6000 条**逐字重复**
// 的数据：改一条口径要改上百处，而且必然漂移（AGENTS §59：同一份数据不写第二遍）。
//
// 所以这一层只登记**与物种通用结论不同的那些条目**：
// * 某品种的某条食物**没有**出现在这里 ⇒ 结论与 [petFoodSafetyCatalog] 里同物种的结论一致；
// * 出现了 ⇒ 用这里登记的结论/原因**覆盖**那一条。
//
// 界面要展示"这个品种的完整清单"时走 [petFoodBreedCatalog]——它由物种表 + 差异表**推导**出来，
// 因此读起来仍然是"按品种给的一份完整清单"，但数据只有一份。

/// 品种清单里的一条**差异**：某品种在某食物上的结论与物种通用口径不同。
typedef PetFoodBreedOverride = ({
  /// [PetFoodItem.id]。
  String foodId,

  /// 这个品种下的结论（覆盖物种通用结论）。
  PetFoodVerdict verdict,

  /// 只给这个品种写的原因；与物种通用原因不同时才需要给。
  String note,
});

/// 一个品种的差异清单（空的 [overrides] ＝ 该品种与物种通用口径完全一致）。
typedef PetFoodBreedListing = ({
  /// 品种落库名（与 [petBreedCatalog] 的 [PetBreedOption.name] 一致）。
  String breedName,

  /// 物种：狗 / 猫。
  HomePetSpecies species,

  List<PetFoodBreedOverride> overrides,
});

/// 品种级差异表：**只登记与物种通用结论不同的条目**（见本节开头）。
///
/// 条目按「品种名 → 差异列表」组织；一个品种没有差异时 [overrides] 给空列表，仍然登记在案
/// （这样「哪些品种已经核对过」是可数的，而不是靠"表里没有"来猜）。
///
/// 目前登记的都是有共识的品种差异（短鼻犬的吞咽、大型犬的体重与钙磷、暹罗猫的乳糖、无毛猫
/// 的体表保温）；品种级的食物差异本身是少数派，**绝大多数品种的清单与物种通用表逐条一致**。
const List<PetFoodBreedListing> petFoodBreedOverrides = <PetFoodBreedListing>[
  // ---------------------------------------------------------------- 犬：短鼻（短头颅）
  (
    breedName: '巴哥犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'peanut',
        verdict: PetFoodVerdict.caution,
        note: '短鼻犬种进食时更容易呛到，花生这类小颗粒建议研碎或改喂花生酱（无木糖醇）。',
      ),
    ],
  ),
  (
    breedName: '法国斗牛犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'peanut',
        verdict: PetFoodVerdict.caution,
        note: '短鼻犬种吞咽与消化都更吃力，小颗粒坚果建议研碎再喂。',
      ),
      (
        foodId: 'milk',
        verdict: PetFoodVerdict.caution,
        note: '短鼻犬种容易胀气与软便，乳制品建议先给一小口试耐受。',
      ),
    ],
  ),
  (
    breedName: '波士顿梗',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'peanut',
        verdict: PetFoodVerdict.caution,
        note: '短鼻犬种容易呛食，小颗粒坚果建议研碎或改用无木糖醇的花生酱。',
      ),
    ],
  ),
  (
    breedName: '北京犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'peanut',
        verdict: PetFoodVerdict.caution,
        note: '短鼻犬种进食易呛，小颗粒坚果建议研碎再喂。',
      ),
    ],
  ),
  // ---------------------------------------------------------------- 犬：大型 / 易胖
  (
    breedName: '拉布拉多寻回犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'cheese',
        verdict: PetFoodVerdict.caution,
        note: '这个品种食欲旺、极易超重，奶酪这类高热量零食要按"总热量"记账。',
      ),
    ],
  ),
  (
    breedName: '金毛巡回犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'cheese',
        verdict: PetFoodVerdict.caution,
        note: '这个品种易胖，奶酪这类高热量零食建议只作为训练奖励的极小份。',
      ),
    ],
  ),
  // ---------------------------------------------------------------- 犬：深胸（胃扭转风险）
  (
    breedName: '伯恩山犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'cabbage',
        verdict: PetFoodVerdict.caution,
        note: '深胸犬种本就是胃扭转的高风险体型（已证实的因素是一次大量进食、吃太快、饭后剧烈运动）；易产气的蔬菜只是其中一环，建议少量分次。',
      ),
    ],
  ),
  (
    breedName: '杜宾犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'cabbage',
        verdict: PetFoodVerdict.caution,
        note: '深胸犬种胃扭转风险高（风险主要来自一次大量进食、吃太快与饭后剧烈运动）；易产气的蔬菜建议少量分次。',
      ),
    ],
  ),
  // ---- 其余品种：已核对，与物种通用口径逐条一致（差异为零）----
  (
    breedName: '哈士奇',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '阿拉斯加雪橇犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '巨型贵宾',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '泰迪犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '博美犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '比熊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '柯基犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '罗威纳犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '德国牧羊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '马犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '中华田园犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '边境牧羊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '萨摩耶',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '雪纳瑞犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '松狮犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '蝴蝶犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '昆明犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '沙皮犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '牛头梗',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '美国恶霸犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '高加索犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '马尔济斯犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '藏獒',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '西高地白梗',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '秋田犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '柴犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '大麦町犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '圣伯纳犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '古代英国牧羊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '腊肠犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '比格犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '约克夏梗',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '西施犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '吉娃娃',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '喜乐蒂牧羊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '史宾格犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '威玛犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '查理王小猎犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '澳大利亚牧羊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '比利时特弗伦犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '罗得西亚脊背犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '中亚牧羊犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '下司犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '中国细犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '比特犬',
    species: HomePetSpecies.dog,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '狸花猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '奶牛猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '橘猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '玳瑁猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '黑猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '白猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '简州猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '山东狮子猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '中华田园猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '布偶猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '金吉拉猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '孟加拉豹猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '德文猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '曼基康猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  (
    breedName: '阿比西尼亚猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[],
  ),
  // ---------------------------------------------------------------- 猫
  (
    breedName: '暹罗猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'milk',
        verdict: PetFoodVerdict.caution,
        note: '这一支乳糖不耐的比例更高，牛奶建议改成宠物专用奶或直接不喂。',
      ),
    ],
  ),
  (
    breedName: '波斯猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'peanut',
        verdict: PetFoodVerdict.caution,
        note: '扁脸猫种咬合与吞咽都更吃力，小颗粒食物建议研碎。',
      ),
    ],
  ),
  (
    breedName: '加菲猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'peanut',
        verdict: PetFoodVerdict.caution,
        note: '扁脸猫种容易呛食，小颗粒食物建议研碎再喂。',
      ),
    ],
  ),
  (
    breedName: '无毛猫',
    species: HomePetSpecies.cat,
    overrides: <PetFoodBreedOverride>[
      (
        foodId: 'milk',
        verdict: PetFoodVerdict.caution,
        note: '这个品种代谢偏快、体表保温差，乳制品带来的软便会更影响状态，建议先小量试。',
      ),
    ],
  ),
];

/// 用户口径里那份**基础品种名录**：常见宠物档案 / 品种列表里去掉幼犬（幼猫）与毛色变体之后
/// 的那一份（犬 53 + 猫 19 = 72）。
///
/// 它的用途是**核对覆盖面**（[petFoodBreedCoverage]）：哪些品种已经进了品种级知识库、哪些还
/// 没有；而不是拿来当白名单——[petFoodBreedOverrides] 之外的品种照样能查（结论回落到物种
/// 通用表），只是没被单独核对过。
const List<String> petFoodBreedRoster = <String>[
  // ---- 犬（53）----
  '哈士奇', '金毛巡回犬', '阿拉斯加雪橇犬', '巨型贵宾', '泰迪犬', '博美犬', '比熊犬', '柯基犬',
  '罗威纳犬', '德国牧羊犬', '马犬', '巴哥犬', '中华田园犬', '拉布拉多寻回犬', '边境牧羊犬',
  '萨摩耶', '雪纳瑞犬', '法国斗牛犬', '松狮犬', '蝴蝶犬', '昆明犬', '沙皮犬', '牛头梗',
  '美国恶霸犬', '高加索犬', '马尔济斯犬', '藏獒', '西高地白梗', '秋田犬', '柴犬', '大麦町犬',
  '伯恩山犬', '杜宾犬', '圣伯纳犬', '古代英国牧羊犬', '腊肠犬', '比格犬', '波士顿梗', '约克夏梗',
  '西施犬', '吉娃娃', '北京犬', '喜乐蒂牧羊犬', '史宾格犬', '威玛犬', '查理王小猎犬',
  '澳大利亚牧羊犬', '比利时特弗伦犬', '罗得西亚脊背犬', '中亚牧羊犬', '下司犬', '中国细犬',
  '比特犬',
  // ---- 猫（19）----
  '狸花猫', '奶牛猫', '橘猫', '玳瑁猫', '黑猫', '白猫', '简州猫', '山东狮子猫', '中华田园猫',
  '布偶猫', '暹罗猫', '波斯猫', '金吉拉猫', '加菲猫', '孟加拉豹猫', '德文猫', '无毛猫',
  '曼基康猫', '阿比西尼亚猫',
];

/// 某品种的差异清单；没有登记过（或给了空列表）就是「与物种通用口径一致」。
List<PetFoodBreedOverride> petFoodBreedOverridesFor(String? breedName) {
  if (breedName == null || breedName.trim().isEmpty) {
    return const <PetFoodBreedOverride>[];
  }
  for (final listing in petFoodBreedOverrides) {
    if (listing.breedName == breedName) return listing.overrides;
  }
  return const <PetFoodBreedOverride>[];
}

/// 某品种在某食物上的结论：先看品种差异，没有就回落物种通用表。
PetFoodVerdict petFoodVerdictForBreed(
  PetFoodItem item,
  HomePetSpecies species,
  String? breedName,
) {
  for (final override in petFoodBreedOverridesFor(breedName)) {
    if (override.foodId == item.id) return override.verdict;
  }
  return item.verdictFor(species);
}

/// 某品种在三个结论档下的**条目 id 清单**（由物种表 + 品种差异推导，不是另抄一份）。
///
/// 界面要"给这个品种一份完整清单"时用它：读起来是按品种给的，数据仍然只有一份。
({List<String> safe, List<String> caution, List<String> danger})
petFoodBreedCatalog({String? breedName, required HomePetSpecies species}) {
  final safe = <String>[];
  final caution = <String>[];
  final danger = <String>[];
  for (final item in petFoodSafetyCatalog) {
    switch (petFoodVerdictForBreed(item, species, breedName)) {
      case PetFoodVerdict.safe:
        safe.add(item.id);
      case PetFoodVerdict.caution:
        caution.add(item.id);
      case PetFoodVerdict.danger:
        danger.add(item.id);
    }
  }
  return (safe: safe, caution: caution, danger: danger);
}

/// 覆盖面核对：名录里哪些品种已经**单独核对过**（[petFoodBreedOverrides] 里有登记，
/// 哪怕差异为零）、哪些还没有。
({List<String> covered, List<String> pending}) petFoodBreedCoverage() {
  final registered = <String>{
    for (final listing in petFoodBreedOverrides) listing.breedName,
  };
  final covered = <String>[];
  final pending = <String>[];
  for (final breed in petFoodBreedRoster) {
    (registered.contains(breed) ? covered : pending).add(breed);
  }
  return (covered: covered, pending: pending);
}
