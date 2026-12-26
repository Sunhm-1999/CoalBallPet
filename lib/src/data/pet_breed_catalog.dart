// 建档页「修改物种与品种」用的**品种目录**（狗 / 猫 + 常见标准品种）。
//
// 为什么单独一份而不是散在页面里：品种列表既要给**手动选择页**渲染，又要给搜索做
// 别名匹配，还可能被别的入口复用；此前它躺在 `pages/new_user_picker_widgets.dart`
// 的私有常量里，页面一多就会各存一份、慢慢漂移（AGENTS §56）。
//
// 与「品种专属帧动画」的关系（用户口径 2026-09-24）：**有专属素材的品种用专属素材，
// 没有的落通用狗 / 通用猫**。判定不在这里做——这里只提供目录，命中与否交给
// `petIdleAnimationFor(breed, species:)`（`home/pet_idle_animations.dart` 的品种
// 关键词表 + 物种兜底），所以本文件的 `name` / `aliases` 必须能命中注册表的
// 关键词，否则会把有素材的品种漏成通用素材。
//
// 排序口径：**先列已有专属素材的品种**（哈士奇 / 哈士奇-幼犬 … 法国斗牛犬 / 法国斗牛犬-虎斑 /
// 松狮犬 / 银狐犬 /
// 蝴蝶犬 / 蝴蝶犬-棕白（「蝴蝶犬-黑白」作为重复项已删，见下面那一项的注释）/
// 巨型贵宾 / 巨型贵宾-黑色 / 泰迪犬-灰色 / 泰迪犬-幼犬-灰色 /
// 泰迪犬-幼犬-黑色 / 泰迪犬-幼犬-棕色 / 泰迪犬-黑色 /
// 泰迪犬-白色 /
// 柯基犬-三色黑棕 /
// 边境牧羊犬-三色 /
// 边境牧羊犬-陨石 / 边境牧羊犬-咖啡/红棕 / 边境牧羊犬-黄白 /
// 边境牧羊犬-幼犬-陨石 / 边境牧羊犬-幼犬-黄白/棕白 / 拉布拉多寻回犬-幼犬 /
// 萨摩耶-幼犬 / 巴哥犬-幼犬 / 德国牧羊犬-幼犬 / 阿拉斯加雪橇犬-幼犬 /
// 高加索犬-幼犬 / 高加索犬 / 马尔济斯犬 / 藏獒犬-幼犬 / 藏獒），再列其它
// 常见犬种（牛头梗已按 2026-10-09 交付的白色形象挪进上面那一组、高加索犬同批挪进来、
// 马尔济斯犬按 2026-10-10 交付的白色形象挪进来，藏獒按 2026-10-09 交付的
// 黑背 + 金爪铁包金形象一并列在上面那一组里，藏獒的**幼犬档**按 2026-10-19 交付的
// 幼犬批次形象排在同犬种成年条目前），最后是猫
// （2026-10-13 起**猫也有品种专属形象**了：紫金渐层 / 银渐层两支，其余猫照旧落通用猫
// ——目录顺序只给人看，「某支猫有没有专属素材」不在这里判定）。现网注册表
// `petIdleAnimations` 里共有 **136 支**
// 品种专属形象（另有通用犬 / 通用猫两个物种兜底，见 `allPetIdleAnimations`；
// 支数 2026-10-14 按注册表真实条数（逐行数 `petIdleAnimations` 的两空格条目）重数过 = 136；
// 此前 2026-10-13 那次数到 81、2026-10-12 那次数到 73（此前写的 68 漏更了
// 马尔济斯与藏獒-幼犬两支，之后又新增哈士奇-灰白、比格犬与西高地白梗），本轮再补
// 猫的紫金渐层与银渐层两支、英国短毛猫蓝白一支，以及后续入包的猫；目录顺序本身不参与
// 素材命中，只决定列表里的先后（西高地白梗 2026-10-13 补品种头像时一并挪进上面那一组））；
// 29 支犬种：
// 巨型贵宾
// 给了裸名 + 黄色 + 黑色三支（裸名与黄色共用同一批素材，黑色独立一套；**目录里只列裸名 +
// 黑色两项**——黄色与裸名同一张头像、同一批素材，在列表里是重复项，2026-10-20 按用户口径
// 去掉），泰迪按毛色
// 给了红棕 + 灰色 + 黑色 + 白色四套、另加**幼犬（灰色 / 黑色 / 棕色）**三套（毛色
// 「灰」/「黑」/「棕」+ 年龄档「幼」两个条件同时成立的同品种形象，2026-10-16 补灰色、
// 2026-10-17 补黑色、2026-10-18 补棕色），边牧给了黑白双色 + 黑棕／三色 +
// 陨石 + 红棕／咖啡 +
// 黄白五套成年形象，另加**幼犬 · 陨石 / 幼犬 · 黄白／棕白**两套（年龄档「幼」+ 毛色
// 两个条件同时成立的同品种形象），柯基给了
// 红白 + 黑棕／三色两套，加**幼犬 · 黄白**与**幼犬 · 黑棕／三色**两套（同样是年龄档 +
// 毛色档两个条件同时成立），柴犬给了赤柴 + 黑色 + 白色三套 + 幼犬（黄色）一套，哈士奇 / 拉布拉多寻回犬 /
// 萨摩耶 / 巴哥犬 / 德国牧羊犬 / 松狮 / 阿拉斯加雪橇犬 / 高加索犬 / 藏獒各给了成年 + 幼犬两套
// （高加索犬的成年档是 2026-10-10 补的，此前只有幼犬那一套；藏獒的幼犬档是
// 2026-10-19 补的，此前只有成年那一套 —— 所以那之前两支的立绘一模一样））——
// 另外 4 支（柴犬 / 杜宾犬 / 吉娃娃 / 腊肠犬）排在下面那组里；**命中只看关键词、与目录
// 顺序无关**，所以顺序纯粹是给人看的。同一个物种内不自造分类层级，保持扁平——搜索是
// 主要入口。
//
// 2026-11-02 用户口径：下面那组「其它常见犬种」里 **18 支没有专属素材、也没有独立头像**的
// 犬种从品种列表里删掉——大丹犬 / 大白熊犬 / 纽芬兰犬 / 巴吉度猎犬 / 英国斗牛犬 /
// 杰克罗素梗 / 中国冠毛犬 / 灵缇 / 意大利灵缇 / 阿富汗猎犬 / 萨路基猎犬 / 史宾格犬 /
// 威玛犬 / 美国恶霸犬 / 查理王小猎犬 / 澳大利亚牧羊犬 / 比利时特弗伦犬 / 罗得西亚脊背犬
// （上一轮删掉的「泰迪犬-咖啡色」与更早的「阿拉斯加雪橇犬-红棕色」见各自条目的注释；
// 2026-10-14 删掉的重复项「蝴蝶犬-黑白」同见其条目注释与 [petBreedOptionFor] 的归一说明）。
// 这 18 支此前选出来也只会落**通用犬**兜底素材，删掉后：目录认不出的老落库值照旧**原样
// 展示**（不翻译、不回退成别的品种）、帧动画照旧落通用犬（注册表里本来就没有它们的关键词），
// `orders/pet_daily_plan.dart` 里按犬种关键词分运动量的那张表**不受影响**（它按落库文案
// 匹配，不查目录）。素材侧没有需要清理的文件：这些条目都没有 `avatar`。
//
// ⚠ 2026-10-14 更新：这 18 支里的**「美国恶霸犬」已经补回**——它按同一天交付的品种专属
// 帧动画（`americanBullyIdleAnimation`）重新进列表，头像用它自己的
// `breeds/american-bully.png`。所以「被删掉」的名单在那时是 17 支（见上面那一条）。
// ⚠ 2026-10-17 修正：上一轮补回时在「有专属素材」那组又加了一条同名条目（漏填 `avatar`、
// 落通用犬头像），品种选择页里因此出现**两条「美国恶霸犬」**——按用户当次口径
// （「把那个头像不是美国恶霸犬头像的删掉」）删掉不会画头像的那条，只留原条目。
// ⚠ 2026-10-17 另一条用户口径：品种选择界面**删掉「秋田犬」**（它一直没有专属素材、
// 也没有专属头像，选出来只落通用犬；连同 2026-11-02 那批「其它常见犬种」同一条理由），
// 并把 `柴犬` 那一行的**中文展示**改成「柴犬/秋田犬」——只改中文描述
// （[PetBreedOption.chineseDisplayName]），落库值 `柴犬`、英文名 `Shiba Inu`、别名、头像与
// 帧动画命中一律不动，见柴犬那一项的注释。
// 2026-12-02 用户口径（逐字）：「秋田犬就是柴犬」——`秋田犬` / `秋田` 进柴犬的
// `aliases` / `legacyNames`，识别与老数据都归一到 `柴犬`，不再原样透出。
//
// 2026-10-17 **再一轮**用户口径（逐字：「把这几个品种删掉，彻底不要了，如果有关联的依赖也
// 直接一并删掉」）：品种选择界面删 **9 支**——波士顿梗 / 约克夏梗 / 史宾格犬 / 威玛犬
// （用户笔误写作「威码犬」）/ 查理王小猎犬 / 澳大利亚牧羊犬 / 比利时特弗伦犬 /
// 罗得西亚脊背犬 / 下司犬。其中 6 支也列在上面 2026-11-02 那批的名单里（那轮记录称已删，
// 但目录里仍留着条目——应是后续合并分支时被带回），本轮一并删干净。这 9 支**都没有品种
// 专属帧动画**，删掉后「选出来只落通用犬」的无素材犬种里不再有它们。
// 约克夏梗 / 下司犬带专属头像，头像文件 `breeds/yorkshire-terrier.png` /
// `breeds/xiasi-dog.png` 随条目一并从包内删除（目录里没有别的条目引用这两张图）。
// 存量数据不受影响：`petBreed` 落库值照旧**原样展示**（目录认不出就回退通用犬头像）、帧动画
// 照旧落通用犬；`orders/pet_daily_plan.dart` 的犬种关键词表**刻意不动**——它按落库文案匹配、
// 不查目录，老宠物的遛弯 / 嗅闻 / 玩耍目标不会因为这次删条目而变化。
//
// 品种头像口径（2026-10-10）：选择页每行左侧的图标用**该品种自己的头像**——美术按
// `<品种>[-<颜色>]-200x200-透明` 交付、统一落 `assets/pet_app/breeds/`
// （[PetAssets.breedAvatarDir]），条目用 [PetBreedOption.avatar] 指过去；取用一律走
// [PetBreedOption.avatarAsset]：**有专属图用专属图；同品种缺某个色号的图落该品种主图；
// 整支品种没图的犬种落通用犬；猫不分品种落猫头**。
//
// 与上面的毛色匹配体系的关系：`name` / `aliases` / `englishName` 既参与分段毛色匹配，
// 也是头像的归属依据——**补条目时必须同时确认 `avatar`**，否则新条目会退回通用犬。
//
// 匹配口径（用户口径 2026-11-02）：**物种 → 颜色**。品种选择页先按物种收窄，再在子集里做
// 搜索（[PetBreedOption.matches] 的整串 / 分段 / 全字三层，见该方法的注释）；**年龄档条目
// 一律不进品种选项**（[petBreedIsYoungStage]）——同一品种只出现成年那一条，老落库值里的
// `-幼犬 / -幼猫` 写法由 [petBreedCanonicalName] 归一到成年条目。年龄是**独立维度**：
// 建档页按识别 / 手选给年龄档、宠物卡按宠物年龄推导档位，帧动画再按档位取幼年变体
// （见 `home/pet_idle_animations.dart` 的 `petIdleAnimationFor(..., lifeStage:)` 与
// `petLifeStageForAge`）。
//
// 国际化口径（2026-10-08）：**`name` 是落库值与关键词匹配值，任何语言下都不翻译**
// （服务端 `petBreed`、`petIdleAnimationFor` 关键词表都按它匹配）；英文展示走
// [PetBreedOption.englishName]，由 [PetBreedOption.displayName] 取。物种同理：
// [PetBreedSpeciesLabel.label] 是接口入参 / 逻辑判定值（`'狗狗' / '猫咪'`），
// 展示用 [PetBreedSpeciesLabel.displayLabel]。

import '../config/app_config.dart';
import '../first_use/first_use_messages.dart';
import '../home/pet_idle_animations.dart';
import '../theme/pet_tokens.dart';

/// 宠物物种。与建档链路里的 `'狗狗' / '猫咪'` 文案一一对应（见 [label]）。
enum PetBreedSpecies { dog, cat }

extension PetBreedSpeciesLabel on PetBreedSpecies {
  /// 建档链路自始至终用的物种文案（`PetCreationFlowState.petType`、接口入参的判定）。
  ///
  /// **这是值不是文案**：切换语言不得改变它，否则接口入参与
  /// [petBreedSpeciesOf] 的判定都会失配。展示请用 [displayLabel]。
  String get label => switch (this) {
    PetBreedSpecies.dog => '狗狗',
    PetBreedSpecies.cat => '猫咪',
  };

  /// 物种的**展示名**：按当前语言取，英文缺失时回落 [label]。
  String displayLabel(AppLanguage language) => switch (this) {
    PetBreedSpecies.dog => language == AppLanguage.english ? 'Dog' : '狗狗',
    PetBreedSpecies.cat => language == AppLanguage.english ? 'Cat' : '猫咪',
  };
}

/// 品种目录里的一项：物种 + 品种名 + 搜索别名。
final class PetBreedOption {
  const PetBreedOption(
    this.species,
    this.name, {
    this.englishName = '',
    this.chineseDisplayName = '',
    this.aliases = const <String>[],
    this.avatar = '',
    this.legacyNames = const <String>[],
    this.hairColor = '',
    this.hairColorEnglish = '',
    this.adultBreed = '',
  });

  final PetBreedSpecies species;

  /// 列表上展示、并**作为 `petBreed` 落库**的品种名。必须能命中注册表关键词。
  ///
  /// **值不是文案**：不随语言改变。英文展示名见 [englishName]。
  final String name;

  /// 该品种的英文展示名（`name` 的英文对应名，如 `哈士奇` → `Siberian Husky`）。
  ///
  /// 只用于**英文界面展示**，不落库、不参与关键词匹配；留空表示暂无英文名，
  /// 展示时回落 [name]。
  final String englishName;

  /// **中文界面的展示名覆盖**（留空 = 直接展示 [name]）。
  ///
  /// 用于「只改中文描述、不动落库值」的口径（2026-10-17 用户口径：品种选择界面把
  /// `秋田犬` 删掉，在 `柴犬` 后面补成「柴犬/秋田犬」）：[name] 仍是 `petBreed` 落库值、
  /// 仍是注册表关键词的命中依据，[englishName] / [aliases] / [avatar] 也一律不动，
  /// 只有中文界面展示出来的那一句换成本字段。
  final String chineseDisplayName;

  /// 搜索别名（俗称 / 英文 / 同义词），不出现在列表上。
  ///
  /// 除了搜索，还用于把**整串**别名归一到本项（见 [petBreedOptionFor]）：识别清单里的
  /// 「灰色泰迪」、服务端文案里的「黑色泰迪」这类写法与 [name] 指同一支，展示 / 头像 /
  /// 落库值都该落 [name]，不能把别名原样当成一个目录里不存在的品种。
  final List<String> aliases;

  /// 该品种的**专属头像**资产路径（`assets/pet_app/breeds/…`）。
  ///
  /// 留空表示没有专属图，展示时按 [avatarAsset] 兜底（同物种内：犬种 → 该品种主图已由
  /// 调用方给全，若这里仍为空则落 [PetAssets.breedDogGeneric]；猫落
  /// [PetAssets.petSpeciesCatHead]）。
  final String avatar;

  /// 本项**改名前的旧落库值 / 旧识别写法**（与 [name] 指同一支形象），大小写不敏感。
  ///
  /// 只用于把**结果归一**到 [name]，不参与搜索（搜索走 [aliases]）：[petBreedOptionFor] /
  /// [petBreedDisplayName] / [petBreedCanonicalName] 与品种选择器打勾都按它把旧值当成
  /// 本项，于是「目录项改名」不会让老数据 / 识别文案变成认不出的品种。
  final List<String> legacyNames;

  /// 该品种**自带的毛色**（只有目录里的毛色 / 花纹变体有值，如「灰色」「三色黑棕」
  /// 「咖啡/红棕」）：建档页「毛色」行在用户**手动改过物种 / 品种**后显示它（用户口径
  /// 2026-10-19：毛色是固定值、不允许手改，品种一换就同步该品种的颜色）。
  ///
  /// 值与 [name] 里的颜色词**逐字一致**（就是用户刚在品种列表里选中的那一句），
  /// 英文界面展示名见 [hairColorEnglish]；空串表示该品种**没有声明毛色**（裸名品种，
  /// 如「哈士奇」「萨摩耶」）→ 建档页**整行不显示**毛色。
  ///
  /// ⚠ 这不是识别响应里的 `hairColorCode`：双色 / 花纹的中文拼装规则由后端维护
  /// （见 `data/pet_hair_color.dart`），手动选品种这条路**没有服务端文案**，所以颜色由
  /// 目录**就地声明**——客户端不自己拼一遍、也不重排颜色顺序。
  final String hairColor;

  /// [hairColor] 的英文展示名（如 `灰色` → `Gray`）；留空表示暂无英文名，展示回落中文。
  final String hairColorEnglish;

  /// 该条目若是**幼年档**，这里是它对应的成年品种条目名（如 `哈士奇-幼犬` →
  /// `哈士奇`）；不是幼年档时为空。用于「年龄阶段 ↔ 品种」联动与回切
  /// （见 `petBreedPuppyNameFor` / `petBreedAdultNameFor`）。
  final String adultBreed;

  /// 列表 / 回显用的展示名：按语言取，英文缺失时回落 [chineseDisplayName] / [name]；
  /// 中文界面优先 [chineseDisplayName]（留空则用 [name]）。
  String displayName(AppLanguage language) {
    if (language == AppLanguage.english && englishName.isNotEmpty) {
      return englishName;
    }
    return chineseDisplayName.isNotEmpty ? chineseDisplayName : name;
  }

  /// 选择页行前展示的头像：**专属图优先，其次按物种兜底**
  /// （犬种 → [PetAssets.breedDogGeneric]「通用犬」；猫 → [PetAssets.breedCatGeneric]「通用猫」）。
  ///
  /// 展示方一律用这个 getter，不要自己判 `avatar.isEmpty`，否则新增兜底口径时会漏改。
  String get avatarAsset => avatar.isNotEmpty
      ? avatar
      : switch (species) {
          PetBreedSpecies.dog => PetAssets.breedDogGeneric,
          PetBreedSpecies.cat => PetAssets.breedCatGeneric,
        };

  /// 该品种自带毛色的展示名：按语言取，英文缺失时回落 [hairColor]（可能是空串 =
  /// 这个品种没有毛色）。
  String hairColorDisplayName(AppLanguage language) =>
      language == AppLanguage.english && hairColorEnglish.isNotEmpty
      ? hairColorEnglish
      : hairColor;

  /// 该品种是否匹配 [query]（大小写不敏感）。
  ///
  /// 命中分三层：
  /// 1. **整串**命中（原有口径）：品种名 / 英文名 / 任一别名 / 毛色 contains 查询串；
  /// 2. 整串落空时按「**品种词 + 毛色词**」**分段 / 单字**命中（2026-10-10 用户口径）：
  ///    查询按空白与常见分隔符切段，**每一段**都要被本项吃得下——
  ///    · 段在本项的品种名 / 英文名 / 别名 / 毛色里出现（品种词；单字查询也走这条），或
  ///    · 段满足本项**专属形象自己的毛色条件**（与宠物卡同一份注册表条件：
  ///      [PetIdleAnimation.requiredKeywordGroups] 每组命中一个词、
  ///      [PetIdleAnimation.colorKeywordGroups] 有一组全中），且命中的毛色词要覆盖
  ///      该段里**品种词之外一半以上**的汉字。
  /// 3. 前两层都落空时按**全字**命中（2026-11-02 用户口径「模糊搜索」，见
  ///    [_matchesLooseCharacters]）：查询里每个字符都在本项可搜文本里出现过，顺序不限。
  ///
  /// 于是「黑棕白」「黑白棕」「棕白黑」「柯基犬 黑棕白」「柯基犬黑棕白」都能把
  /// 「柯基犬-三色黑棕」捞出来（黑 + 棕都出现即满足它的毛色条件），而只沾一个「白」
  /// 字的「泰迪犬-白色」不会被同一个查询带出来（覆盖度不过半）；「银」列出所有带银的
  /// 品种、「银猫」「英短银」这类记不全的写法由第三层兜住。
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    if (_containsWholeNeedle(needle)) return true;
    if (_matchesSegmentedNeedle(needle)) return true;
    return _matchesLooseCharacters(needle);
  }

  /// 本项的**全部可搜文本**（小写）：整串命中、分段命中与全字命中都按它判定。
  ///
  /// 毛色（[hairColor] / [hairColorEnglish]）也算可搜文本（2026-11-02）：裸名条目声明的
  /// 毛色本来就是"识别匹配用的关键词"，用户按毛色搜（`红棕色` → `泰迪犬`、
  /// `Silver` → 银渐层/银白各支）理应能捞到它。
  List<String> get _searchHaystacks => <String>[
    name.toLowerCase(),
    if (chineseDisplayName.isNotEmpty) chineseDisplayName.toLowerCase(),
    englishName.toLowerCase(),
    for (final alias in aliases) alias.toLowerCase(),
    if (hairColor.isNotEmpty) hairColor.toLowerCase(),
    if (hairColorEnglish.isNotEmpty) hairColorEnglish.toLowerCase(),
  ];

  /// 整串命中：查询串在本项任一可搜文本里出现（原有口径）。
  bool _containsWholeNeedle(String needle) =>
      _searchHaystacks.any((haystack) => haystack.contains(needle));

  /// 「品种词 + 毛色词」分段命中；规则见 [matches] 的注释。
  bool _matchesSegmentedNeedle(String needle) {
    final segments = needle
        .split(_searchSegmentSeparators)
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) return false;
    final haystacks = _searchHaystacks;
    PetIdleAnimation? colorRule;
    var colorRuleResolved = false;
    for (final segment in segments) {
      if (haystacks.any((haystack) => haystack.contains(segment))) continue;
      // 毛色条件只在真的需要时查一次注册表（整串命中的热路径不受影响）。
      if (!colorRuleResolved) {
        colorRule = petIdleAnimationFor(name);
        colorRuleResolved = true;
      }
      final animation = colorRule;
      if (animation == null || !_satisfiesColorWords(animation, segment)) {
        return false;
      }
    }
    return true;
  }

  /// **全字**命中（模糊搜索的第三层，2026-11-02 用户口径）：查询里**每一个字符**都在本项
  /// 的可搜文本里出现过，顺序不限——「银猫」能捞到「英国短毛猫-银渐层」（银、猫 都在），
  /// 「英短银」也能（英 / 短 / 银 都在它的名字与别名里）。
  ///
  /// 只对**两个字符及以上**的查询生效：单字查询上一层「整串包含」已经覆盖（单个「银」本来
  /// 就能命中所有带银的品种），再放宽没有意义，反而会把只沾一个「白」字的「泰迪犬-白色」
  /// 带进「黑白棕」这类查询里。每个字符都必须在文本里出现过，所以「黑棕白」依旧带不出它
  /// （缺「黑」「棕」）。
  ///
  /// 空白不计入（用户可能敲「银 渐层」，那是上一层分段命中的事，这里不因空格判失败）。
  bool _matchesLooseCharacters(String needle) {
    final compact = needle.replaceAll(_searchWhitespace, '');
    if (compact.runes.length < 2) return false;
    final haystack = _searchHaystacks.join();
    for (final rune in compact.runes) {
      if (!haystack.contains(String.fromCharCode(rune))) return false;
    }
    return true;
  }

  /// 段 [segment] 是否满足 [animation] 这条专属形象的**毛色条件**。
  ///
  /// 条件是注册表里已经声明好的词组：必备词组（每组命中一个词）与毛色词组（有一组
  /// 全部命中）。另外要求命中的毛色词覆盖段里**品种词之外**一半以上的汉字，这样
  /// 「黑棕白」既能命中黑三色柯基（黑 + 棕），又不会把只沾一个「白」字的白色泰迪
  /// 一起带出来。
  bool _satisfiesColorWords(PetIdleAnimation animation, String segment) {
    if (animation.requiredKeywordGroups.isEmpty &&
        animation.colorKeywordGroups.isEmpty) {
      return false;
    }
    final matchedWords = <String>{};
    for (final group in animation.requiredKeywordGroups) {
      final hits = [
        for (final word in group)
          if (segment.contains(word.toLowerCase())) word,
      ];
      if (hits.isEmpty) return false;
      matchedWords.addAll(hits);
    }
    var colorSatisfied = animation.colorKeywordGroups.isEmpty;
    for (final group in animation.colorKeywordGroups) {
      if (group.isEmpty) continue;
      if (group.every((word) => segment.contains(word.toLowerCase()))) {
        colorSatisfied = true;
        matchedWords.addAll(group);
      }
    }
    if (!colorSatisfied) return false;
    final breedCharacters = <String>{
      for (final keyword in animation.keywords)
        ..._cjkCharacters(keyword.toLowerCase()),
    };
    final remaining = <String>{
      for (final character in _cjkCharacters(segment))
        if (!breedCharacters.contains(character)) character,
    };
    // 纯英文 / 纯数字的段（`white` / `tricolor`）：条件命中即算命中，不做覆盖度折算。
    if (remaining.isEmpty) return true;
    final covered = _cjkCharacters(matchedWords.join().toLowerCase()).toSet();
    final hit = remaining.where(covered.contains).length;
    return hit * 2 >= remaining.length;
  }
}

/// 搜索串的**分段分隔符**：空白、连字符与中英文常见顿号 / 逗号 / 分号 / 竖线 / 间隔点。
///
/// 「柯基犬-三色黑棕」「柯基犬 黑棕白」「柯基 黑/棕/白」都按它切成品种词 + 毛色词
/// 若干段（见 [PetBreedOption.matches]）。
final _searchSegmentSeparators = RegExp(r'[\s\-_/、,，;；|·]+');

/// 查询串里的**空白**：全字命中（[PetBreedOption._matchesLooseCharacters]）折算字符时
/// 先把它们去掉——「银 渐层」的空白不该被当成一个"必须出现"的字符。
final _searchWhitespace = RegExp(r'\s+');

/// 字符串里的**汉字**（CJK 统一表意文字 A + 基本区）；其余字符（拉丁 / 数字 / 标点）
/// 一律不计，用于毛色词的覆盖度折算（纯英文段直接跳过折算）。
Iterable<String> _cjkCharacters(String text) sync* {
  for (final rune in text.runes) {
    if ((rune >= 0x3400 && rune <= 0x4DBF) ||
        (rune >= 0x4E00 && rune <= 0x9FFF)) {
      yield String.fromCharCode(rune);
    }
  }
}

/// 品种目录项名字里的**品种基名**：去掉「-毛色」后缀（`柯基犬-三色黑棕` → `柯基犬`）。
///
/// 用来判断两个目录项是不是**同一品种**（毛色变体与裸名同族），见 [breedWithHairColor]。
String _breedBaseName(String name) {
  final separator = name.indexOf('-');
  return separator < 0 ? name : name.substring(0, separator);
}

/// 物种文案 → 物种；无法识别（未知 / 空）时返回 null。
PetBreedSpecies? petBreedSpeciesOf(String? petType) {
  return switch (petType?.trim()) {
    '狗狗' || '狗' || 'dog' || 'Dog' || 'Doggo' => PetBreedSpecies.dog,
    '猫咪' || '猫' || 'cat' || 'Cat' => PetBreedSpecies.cat,
    _ => null,
  };
}

/// 按**已落库的品种值**取目录项；目录里没有这一项（服务端值 / 用户自己输入的品种）时
/// 返回 `null`——调用方按「不认识的品种」处理，不要断言、不要兜底成别的品种。
///
/// 除了逐字命中 [PetBreedOption.name]，还会命中本项的 [PetBreedOption.legacyNames]
/// （**改名前的旧值 / 旧识别写法**，大小写不敏感）与 [PetBreedOption.aliases] 的**整串**
/// 写法：老数据与照片识别文案（如「灰色泰迪」「黑色泰迪」「巨型贵宾犬」）仍能对上同一项。
/// 别名只做整串命中、不做 contains——别名里多的是「泰迪」「贵宾」这类短词，包含匹配会把
/// 服务端自由文本也吞进来；目录守护保证别名整串唯一，命中结果确定。
///
/// 末了还有两条**特征词**特例：
/// 1. （用户口径 2026-11-02）**带「银」的雪纳瑞写法**（识别 / 旧落库 / 服务端文案里的
///    `雪纳瑞犬-黑银色`、`黑银雪纳瑞`、`Black and Silver Schnauzer`…）一律归到裸名
///    「雪纳瑞犬」——目录里的「雪纳瑞犬-黑银色」已删（见 [petBreedCatalog] 里雪纳瑞那
///    一段的注释），而「-黑色」那一项要保留，所以不能写成"带颜色词就落裸名"这种更宽的
///    规则，只能认「银 / `silver`」这个特征词；`legacyNames` 那种逐字表也兜不住识别
///    自由文案（`雪纳瑞-银色` 之类）。
/// 2. （用户口径 2026-10-17）**带「斑点」二字的写法**（识别清单里那一条是「斑点狗」，
///    识别 / 服务端自由文案还可能给「斑点犬」「黑白斑点犬」「斑点」…）一律归到
///    「大麦町犬」——它们指的都是同一只白底黑斑的犬，目录里只有「大麦町犬」这一项；
///    `aliases` 里的「斑点狗」只参与搜索，`legacyNames` 又是逐字表，都兜不住这些写法，
///    所以同样按特征词认（见 [petBreedCatalog] 里大麦町犬那一段的注释）。
PetBreedOption? petBreedOptionFor(String? breed) {
  final trimmed = breed?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  for (final option in petBreedCatalog) {
    if (option.name == trimmed) return option;
  }
  final lowered = trimmed.toLowerCase();
  for (final option in petBreedCatalog) {
    for (final legacy in option.legacyNames) {
      if (legacy.toLowerCase() == lowered) return option;
    }
  }
  // 目录别名也按**整串**归一到本项（识别 / 服务端文案里的「灰色泰迪」「黑色泰迪」
  // 「巨型贵宾犬」…）。不放在 [PetBreedOption.aliases] 的搜索匹配里做：那边是
  // 「这一段文字有没有提到它」的 contains 语义，会把服务端自由文本也吸进来；这里要的是
  // 「这一整串就是那一项的另一种写法」。别名整串在目录内唯一（见目录守护用例）。
  for (final option in petBreedCatalog) {
    for (final alias in option.aliases) {
      if (alias.toLowerCase() == lowered) return option;
    }
  }
  final silverSchnauzer =
      (lowered.contains('雪纳瑞') || lowered.contains('schnauzer')) &&
      (lowered.contains('银') || lowered.contains('silver'));
  if (silverSchnauzer) {
    for (final option in petBreedCatalog) {
      if (option.name == '雪纳瑞犬') return option;
    }
  }
  if (lowered.contains('斑点')) {
    for (final option in petBreedCatalog) {
      if (option.name == '大麦町犬') return option;
    }
  }
  return null;
}

/// 把**已落库 / 识别出来的**品种值归一到目录里的**规范落库名**。
///
/// 命中目录（含 [PetBreedOption.legacyNames] 旧值与 [PetBreedOption.aliases] 整串别名）
/// 时返回那一项的 [PetBreedOption.name]，命中不了（服务端自由文本 / 用户自己输入的品种）时
/// **原样返回**（只 trim）——不硬造名字、也不做语言翻译。展示点用它，目录项改名后老数据
/// 仍显示成规范名，识别文案里的「灰色泰迪」也会落成「泰迪犬-灰色」。
///
/// **年龄档条目归一到它的成年条目**（用户口径 2026-11-02：品种里不带年龄）：老数据 / 老识别
/// 文案里的 `泰迪犬-幼犬-棕色`、`英国短毛猫-银渐层-幼猫` 一律显示成 `泰迪犬-棕色` /
/// `英国短毛猫-银渐层`。那几个名字仍留在目录里只为了**认得出它们是哪个品种**（外加它们自己
/// 的帧动画素材照旧可用），不再是可选的品种项；幼年 / 成年由宠物年龄单独决定
/// （见 `home/pet_idle_animations.dart` 的 [petLifeStageForAge]）。
String petBreedCanonicalName(String breed) {
  final trimmed = breed.trim();
  if (trimmed.isEmpty) return trimmed;
  final option = petBreedOptionFor(trimmed);
  if (option == null) return trimmed;
  if (option.adultBreed.isNotEmpty) {
    return petBreedOptionFor(option.adultBreed)?.name ?? option.adultBreed;
  }
  return option.name;
}

/// 把**已落库的品种值**转成展示名。
///
/// 命中目录时按语言给出对应名字；命中不了（服务端值 / 用户自己输入的品种）时
/// **原样返回**——用户数据与业务内容不做客户端翻译（AGENTS 国际化边界）。
/// 命中判定含 [PetBreedOption.legacyNames]：目录项改名后，旧落库值展示的是规范名。
/// 年龄档条目同样归一到成年条目的展示名（与 [petBreedCanonicalName] 同一口径）。
String petBreedDisplayName(String breed, AppLanguage language) {
  final trimmed = breed.trim();
  if (trimmed.isEmpty) return trimmed;
  final option = petBreedOptionFor(trimmed);
  if (option == null) return trimmed;
  if (option.adultBreed.isNotEmpty) {
    final adult = petBreedOptionFor(option.adultBreed);
    if (adult != null) return adult.displayName(language);
  }
  return option.displayName(language);
}

/// 立绘身份块「物种与品种」前面那枚图标取哪张图（**与「修改」列表页同一份口径**）。
///
/// 先按**落库的品种值**命中目录（含 [PetBreedOption.legacyNames] 旧值 / 已去掉的重复项名，
/// 与 [petBreedDisplayName] 同一份判定），命中就用该条目的 [PetBreedOption.avatarAsset]
/// （专属图 → 同品种主图 → 犬种通用犬）；命中不了（服务端下发的品种 / 用户自己输入的
/// 品种）时按物种兜底（犬种 → 通用犬「通用犬」，猫 → 猫头）；物种也识别不出时返回
/// `null`，调用方照旧不显示图标（信息不丢：值里还有品种名）。
String? petBreedAvatarAssetFor(String breed, String? petType) {
  final trimmed = breed.trim();
  if (trimmed.isNotEmpty) {
    final option = petBreedOptionFor(trimmed);
    if (option != null) return option.avatarAsset;
  }
  return switch (petBreedSpeciesOf(petType)) {
    PetBreedSpecies.dog => PetAssets.breedDogGeneric,
    PetBreedSpecies.cat => PetAssets.breedCatGeneric,
    null => null,
  };
}

/// 该品种的**幼年档**条目名（目录里没有就返回 `null`）。
///
/// 例：`哈士奇` → `哈士奇-幼犬`；`泰迪犬-灰色` → `泰迪犬-幼犬-灰色`。
/// 走 [PetBreedOption.adultBreed] **显式配对**，不靠命名规则推——目录里的幼年档命名并不
/// 统一（`柯基-幼犬-三色黑棕` 对 `柯基犬-三色黑棕`、`泰迪犬-幼犬-棕色` 对 `泰迪犬`）。
String? petBreedPuppyNameFor(String breed) {
  final trimmed = breed.trim();
  if (trimmed.isEmpty) return null;
  for (final option in petBreedCatalog) {
    if (option.adultBreed == trimmed) return option.name;
  }
  return null;
}

/// 该条目若是**幼年档**，返回它对应的成年品种名；否则原样返回。
///
/// 例：`哈士奇-幼犬` → `哈士奇`；`柯基-幼犬-三色黑棕` → `柯基犬-三色黑棕`；
/// `哈士奇` → `哈士奇`（不是幼年档，原样返回）。用于「年龄阶段切回成年」时把品种切回去。
String petBreedAdultNameFor(String breed) {
  final trimmed = breed.trim();
  for (final option in petBreedCatalog) {
    if (option.name == trimmed) {
      return option.adultBreed.isEmpty ? trimmed : option.adultBreed;
    }
  }
  return trimmed;
}

/// 该目录项是否**年龄档条目**（幼犬 / 幼猫那一支；目录里靠 [PetBreedOption.adultBreed] 显式
/// 配对的那几十支）。
///
/// 用户口径 2026-11-02：**年龄不再是品种里的一部分**——这些条目**不进品种选择列表**
/// （见 `pet_breed_picker_page.dart` 的 `_visibleOptions`），展示与落库值归一走
/// [petBreedCanonicalName]（落到成年条目）。它们留在目录里只为了两件事：认得旧落库值 /
/// 老识别文案是哪个品种，以及各自的**帧动画素材**（云端与包内）照旧按这一支取用。
bool petBreedIsYoungStage(PetBreedOption option) =>
    option.adultBreed.isNotEmpty;

/// [breed] 所属**品种族**在目标年龄档下的目录条目（按目录顺序；该犬种这一档没有形象时为空表）。
///
/// 「同族」走注册表的品种关键词（与 [breedWithHairColor] 同一份判定）：把条目名字去掉
/// 「-毛色 / -年龄档」后缀后命中的专属形象与 [breed] 是同一支，才算同一犬种。不按名字前缀判
/// 是因为族基名在目录里并不统一——`柯基-幼犬-黄白` 的基名是「柯基」、`柯基犬-三色黑棕` 是
/// 「柯基犬」、`藏獒犬-幼犬` 的成年条目叫「藏獒」。
///
/// ⚠ 品种关键词一个都没命中的犬种（落到通用犬 / 通用猫兜底的，如「博美犬」）直接返回空表：
/// 否则所有没有专属素材的犬种会因为共用同一支兜底形象而被判成「同族」。
List<PetBreedOption> petBreedOptionsInAgeStage(
  String breed, {
  required bool young,
}) {
  final trimmed = breed.trim();
  if (trimmed.isEmpty) return const <PetBreedOption>[];
  final current = petBreedOptionFor(trimmed) ?? _petBreedStringOption(trimmed);
  if (current == null) return const <PetBreedOption>[];
  // 猫：族判定走**目录的显式配对**（[PetBreedOption.adultBreed]），不走注册表关键词——
  // 猫的一族就是「成年条目 + 与它配对的那条 `-幼猫`」两支；按注册表关键词认族会把英短
  // 整族（`英国短毛猫-蓝猫` / `-蓝白` / `-金渐层` …）混成一个族，换档会落到别的毛色上。
  // 用户口径 2026-10-13：猫每个品种都有 `-幼猫` 条目，年龄档换档就在这两条之间走。
  if (current.species == PetBreedSpecies.cat) {
    final anchor = current.adultBreed.isNotEmpty
        ? current.adultBreed
        : current.name;
    return <PetBreedOption>[
      for (final option in petBreedCatalog)
        if (option.species == PetBreedSpecies.cat &&
            petBreedIsYoungStage(option) == young &&
            (option.name == anchor || option.adultBreed == anchor))
          option,
    ];
  }
  final family = _petBreedFamilyAnimation(trimmed);
  if (family == null ||
      identical(family, dogDefaultIdleAnimation) ||
      identical(family, catDefaultIdleAnimation)) {
    return const <PetBreedOption>[];
  }
  return <PetBreedOption>[
    for (final option in petBreedCatalog)
      if (option.species == current.species &&
          petBreedIsYoungStage(option) == young &&
          identical(petIdleAnimationFor(_breedBaseName(option.name)), family))
        option,
  ];
}

/// 「年龄阶段 ↔ 品种」换档后的落库名（用户口径 2026-10-26）：**先由年龄档定子集、再在子集里
/// 继续匹配颜色**——[young] 为真只在幼年档条目里找，为假只在非幼年（成年）档条目里找。
///
/// 匹配顺序：
/// 1. **同色**：当前条目声明的毛色（[PetBreedOption.hairColor]）在子集里有同一颜色 → 取那一支
///    （`泰迪犬-灰色` ↔ `泰迪犬-幼犬-灰色`、`柯基犬-三色黑棕` ↔ `柯基-幼犬-三色黑棕`）；
/// 2. **显式配对**：[PetBreedOption.adultBreed] 指过来的那一支（两侧颜色写法不同的配对，
///    如 `边境牧羊犬-幼犬-黄白/棕白` ↔ `边境牧羊犬-黄白`）；
/// 3. **该档默认条目**：幼年档 = 与**裸名**成年品种配对的那一支、成年档 = 裸名成年条目本身
///    ——所以「泰迪犬-白色」切到年幼会退到「泰迪犬-幼犬-棕色」，而不是留在没有幼犬形象的
///    白色成年条目上（用户口径：同档里没有该颜色就退到该犬种这一档的默认条目）。
///
/// 该犬种在目标档**一支都没有**（比格犬 / 博美犬没有幼犬形象）时**原样返回** [breed]：
/// 不硬造「比格犬-幼犬」这种没有素材的名字。
/// ⚠ **2026-11-02 起 lib 侧不再调用本函数**（用户口径：年龄不再写进品种文案，品种里不带
/// 年龄）。保留它是为了不让既有调用口径 / 用例突然消失——年龄档与品种的联动已从建档链路
/// 摘掉：建档页选「年幼」只改年龄档那一栏，立绘按年龄档换素材（见 `pet_idle_animations.dart`
/// 的 `petIdleAnimationFor(..., lifeStage:)`），品种文案始终是成年那一条。
String petBreedInAgeStage(String breed, {required bool young}) {
  final trimmed = breed.trim();
  if (trimmed.isEmpty) return breed;
  final pool = petBreedOptionsInAgeStage(trimmed, young: young);
  if (pool.isEmpty) return trimmed;
  final current = petBreedOptionFor(trimmed) ?? _petBreedStringOption(trimmed);
  final currentColor = current?.hairColor.trim() ?? '';
  if (currentColor.isNotEmpty) {
    for (final option in pool) {
      if (_hairColorMatches(option.hairColor, currentColor)) return option.name;
    }
  }
  if (current != null) {
    for (final option in pool) {
      if (young
          ? option.adultBreed == current.name
          : option.name == current.adultBreed) {
        return option.name;
      }
    }
  }
  for (final option in pool) {
    if (_isDefaultOptionInAgeStage(option, young: young)) return option.name;
  }
  return pool.first.name;
}

/// 目标档里的**默认条目**：幼年档 = 与**裸名**成年品种配对的那一支（`泰迪犬-幼犬-棕色` /
/// `柯基-幼犬-黄白` / `边境牧羊犬-幼犬-黑白`），成年档 = 裸名成年条目本身（`泰迪犬`）。
///
/// 目录里的毛色 / 年龄档变体名字一定带「-」，所以「裸名」用名字里没有「-」判定
/// （幼年档看它配对的 `adultBreed`）。
bool _isDefaultOptionInAgeStage(PetBreedOption option, {required bool young}) =>
    young ? !option.adultBreed.contains('-') : !option.name.contains('-');

/// 条目在**品种选择列表**行尾要显示的毛色标签（用户口径 2026-11-02：物种选择卡 + 单列
/// 品种行，行为品种名、行尾补一枚色号）。
///
/// 与 [PetBreedOption.hairColorDisplayName] 的差别只在**什么时候返回空串**：
/// * 条目自己没声明毛色（[PetBreedOption.hairColor] 为空，如「比格犬」「博美犬」）→ 空串，
///   这一行只有品种名；
/// * **裸名条目**（`adultBreed` 为空、名字里不带 `-`，如「泰迪犬」「哈士奇」「柯基犬」）：
///   它声明的毛色（「红棕色」）是**识别匹配用的关键词**（[breedWithHairColor] 靠它合成
///   `泰迪犬-红棕色`），在行尾贴着「泰迪犬」重复一遍会读成两个并列色号 → 也返回空串；
/// * 其余（毛色变体 / 年龄档变体）一律给展示名：`哈士奇-灰白` → 「灰白」、
///   `英国短毛猫-蓝金渐层` → 「蓝金渐层」——这些条目的名字里已经带了色号，展示方按
///   「名字里已经写了就不重复」过滤（见 `pet_breed_picker_page.dart` 的 `_colorLabel`）。
///
/// 判定顺序不能反：先判裸名、再判空毛色——裸名的 `hairColor` 可能是空串（「金毛巡回犬」
/// 裸名的一条就没有色号），那种情况本来就该返回空串。
String petBreedHairColorLabel(PetBreedOption option) {
  if (option.adultBreed.isEmpty && !option.name.contains('-')) return '';
  return option.hairColor.trim();
}

/// 两个毛色写法是否指同一个颜色：逐字相同，或按分隔符切出来的**色块词**有交集
/// （`黄白/棕白` ↔ `黄白`、`三色黑棕` ↔ `三色黑棕`）。
///
/// 只比词、不比单字：`黑色` 与 `黑银色`、`白色` 与 `黄白` 都不算同色——只沾一个字就串色，
/// 切档会落到别的颜色上。
bool _hairColorMatches(String candidate, String current) {
  final a = candidate.trim().toLowerCase();
  final b = current.trim().toLowerCase();
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  final words = b.split(_searchSegmentSeparators).where((w) => w.isNotEmpty);
  final currentWords = words.toSet();
  if (currentWords.isEmpty) return false;
  return a
      .split(_searchSegmentSeparators)
      .where((w) => w.isNotEmpty)
      .any(currentWords.contains);
}

/// 「识别出的**品种** + 识别出的**毛色**」→ 目录里那一支**毛色变体**的落库名
/// （如 `柯基犬` + `黑棕白色` → `柯基犬-三色黑棕`）。
///
/// 为什么需要它（用户口径 2026-10-10）：照片识别把毛色放在**单独一个字段**里回来
/// （`hairColor`，见 `first_use/first_use_models.dart` 的 `PetPhotoRecognition.hairColor`：
/// 「黑棕白色」「黑白色」…），品种字段只给「柯基犬」这种**裸名**；而宠物卡选专属形象、
/// 品种选择器高亮读的都是**落库的品种文案**（`petIdleAnimationFor(pet.breed)`，
/// contains 语义）——只看品种是分不出「柯基犬」与「柯基犬-三色黑棕」的，毛色那一栏
/// 又只用于展示与表单预填、不回写服务端。所以建档前先把两者合起来对一次，
/// **让落库的品种名本身就带上毛色**，宠物卡 / 选择器 / 详情页三处就都对得上了。
///
/// ⚠ 与**年龄档**是同一条链路上的两步：先本函数（品种 + 毛色），再把结果交给
/// [breedWithAgeStage]（+ 年龄档）——建档预填链路走 [breedWithRecognition] **一次调完**
/// 这两步（并在两步都改不动时补一次三个 token 的一次性匹配，见该函数）。两个单步函数都
/// 只改「品种文案」这一个字段、都用「合成后命中的专属形象是否真的换了」做闸门，所以都
/// 改不动时会原样返回 [breed]。
///
/// 规则（只在**毛色真的改变形象**时才改，避免把「金毛 + 金色」这类也写花）：
/// 1. [hairColor] 为空、或合成后命中的**还是同一支**专属形象 → 原样返回 [breed]；
/// 2. 合成后命中的是**同品种的另一支**（毛色变体）→ 先按**品种**找到同族目录项
///    （名字去掉「-毛色」后缀后命中的形象与 [breed] 是同一支），再在族里按**毛色**
///    取「合成后命中的正是这一支」的那一项，返回它的 [PetBreedOption.name]；
/// 3. 目录里没有对应项（服务端文案是目录里没有的写法）→ 退回 [breed]，不硬造名字。
///
/// ⚠ 「同族」不要求目录项名字本身 contains [breed]：服务端可能给「柯基」「威尔士柯基犬」
/// `Pembroke Welsh Corgi` 这类别名 / 英文写法，旧口径（要求目录项匹配识别原文）会把
/// 它们漏成裸名，现在按注册表关键词先认品种、再认毛色，与宠物卡的分流口径一致。
///
/// ⚠ 只做「品种文案」这一件事：**不校验毛色词表**（服务端文案是开放文本），
/// 毛色不改变形象时也不改写用户填过的品种。
String breedWithHairColor(String breed, {String? hairColor}) {
  final base = breed.trim();
  if (base.isEmpty) return breed;
  final color = hairColor?.trim() ?? '';
  if (color.isEmpty) return base;
  final bare = petIdleAnimationFor(base);
  final combined = petIdleAnimationFor('$base $color');
  if (combined == null || identical(combined, bare)) return base;
  for (final option in petBreedCatalog) {
    // 同族：这一项的品种基名解析出来的形象与裸名同一支。
    if (!identical(petIdleAnimationFor(_breedBaseName(option.name)), bare)) {
      continue;
    }
    // 同支：这一项自己解析出来的形象就是「品种 + 毛色」合成后那一支。
    if (identical(petIdleAnimationFor(option.name), combined)) {
      return option.name;
    }
  }
  return base;
}

/// 「识别出的**年龄阶段**」按同一条思路作用到品种文案上（[breedWithHairColor] 是毛色那
/// 一步，这里是年龄档那一步）：[ageStage] 为**年幼**
/// （[FirstUseMessageCatalog.petAgeStageYoungWire]）且该品种在目录里**真的有一支幼犬形象**
/// 时，返回那一支的落库名（`哈士奇` → `哈士奇-幼犬`、`柴犬` → `柴犬-幼犬-黄色`、
/// `柯基犬` + `三色黑棕` → `柯基-幼犬-三色黑棕`）。
///
/// 为什么需要它（用户口径 2026-10-20）：照片识别把年龄阶段放在**单独一个字段**里回来
/// （`ageStage`，见 `first_use/first_use_models.dart` 的 `PetPhotoRecognition.ageStage`：
/// `年幼` / `成年`），品种字段只给「哈士奇」这种**裸名**；而宠物卡选专属形象、品种选择器
/// 高亮读的都是**落库的品种文案**（`petIdleAnimationFor(pet.breed)`，contains 语义）——
/// 只预填年龄那一栏（它只用于展示、不落库）时，识别成幼犬的宠物在宠物卡上照旧播**成年**
/// 那一套。所以建档前先把两者合起来对一次，**让落库的品种名本身就带上年龄档**。
///
/// 规则（与毛色那一步同构，只在**年龄档真的改变形象**时才改）：
/// 1. [ageStage] 不是「年幼」（`成年` / 未知 / 缺失）→ **原样返回** [breed]：成年是该犬种
///    的默认形象，落裸名即可，不改写用户可见的品种；
/// 2. 该品种**没有**幼犬形象（合成「品种文案 + [ageStageYoungToken]」命中的还是成年那一支，
///    如 `比格犬`）→ 原样返回 [breed]，**不硬造**「比格犬-幼犬」这种没有素材的名字
///    （否则宠物卡会按一段认不出的文案匹配，反而更容易漂移）；
/// 3. 合成后命中**同品种的幼犬那一支** → 返回目录里那一支的 [PetBreedOption.name]
///    （落库名与别名写法都归一到同一个；传进来的已经是那一支时幂等）。
///
/// ⚠ 「真的有一支幼犬形象」以**目录**为准：目录项与注册表的品种专属形象是一一对应的
/// 落库名（见文件头与 `pet_breed_catalog_test.dart` 的逐条断言），所以命中目录就等于
/// 宠物卡上确实换得动那张立绘。
///
/// ⚠ 猫在 2026-10-13 起**也有年龄档**：美术补了 34 套幼猫素材后，目录里每个猫品种都配了
/// 一条 `xx-幼猫`（[PetBreedOption.adultBreed] 指回成年条目），所以「年幼」的猫会落到
/// `缅因猫` → `缅因猫-幼猫`。猫的判定不看注册表关键词（猫不分品种、全部落通用猫动画，
/// 认不出族），只认目录里的显式配对。
/// ⚠ **2026-11-02 起 lib 侧不再调用本函数**：建档预填只合成**毛色**（[breedWithHairColor]），
/// 年龄档不再并进品种文案（见 [petBreedInAgeStage] 的注释）。保留下来的原因同它。
String breedWithAgeStage(String breed, {String? ageStage}) {
  final base = breed.trim();
  if (base.isEmpty) return breed;
  if (ageStage?.trim() != FirstUseMessageCatalog.petAgeStageYoungWire) {
    return base;
  }
  // 猫：只认目录的 `adultBreed` 配对（见上面那条注释）。
  final recognized = petBreedOptionFor(base) ?? _petBreedStringOption(base);
  if (recognized?.species == PetBreedSpecies.cat) {
    return petBreedPuppyNameFor(recognized!.name) ?? base;
  }
  final combined = petIdleAnimationFor('$base $ageStageYoungToken');
  if (combined == null) return base;
  // 该品种的**幼犬那一支**（落库名，如「哈士奇-幼犬」）：原样返回，不做二次改写。
  // 这一步也让别名写法顺手归一（「哈士奇幼犬」不是目录项名字，靠下面的族判断再落回它）。
  for (final option in petBreedCatalog) {
    if (option.name.contains(ageStageYoungToken) &&
        identical(petIdleAnimationFor(option.name), combined)) {
      return option.name;
    }
  }
  // 该品种没有幼犬形象（整族只有成年那一支，如「比格犬」）：不硬造名字。
  if (identical(_petBreedFamilyAnimation(base), combined)) return base;
  for (final option in petBreedCatalog) {
    if (identical(petIdleAnimationFor(option.name), combined)) {
      return option.name;
    }
  }
  return base;
}

/// 「识别出的**品种** + **毛色** + **年龄阶段**」三个字段**一次性**合成目录里的落库名：
/// 建档预填链路（`new_user_pet_creation_controller_notifier.dart`）的**唯一入口**。
///
/// 与 [breedWithHairColor] / [breedWithAgeStage] 两步串联的关系（用户口径 2026-10-10）：
/// 那两步各自只加一个 token，中间**要有跳板目录项才能接力**——边牧能落到
/// 「边境牧羊犬-幼犬-黄白/棕白」是因为先有成年人「边境牧羊犬-黄白」这一支：第一步把毛色
/// 写进品种文案、第二步再叠年龄档。柯基**本批只交付了「幼犬 · 黄白」这一套**（没有成年
/// 黄白柯基，缺跳板）：`breedWithHairColor('柯基犬', hairColor: '黄白')` 的合成串
/// 「柯基犬 黄白」里没有年龄词、命中的还是裸名柯基 → 原样返回；
/// `breedWithAgeStage('柯基犬', ageStage: '年幼')` 的合成串「柯基犬 幼犬」里没有毛色词
/// → 也原样返回。所以两步都**没改写**时，这里再把「品种 + 毛色 + [ageStageYoungToken]」
/// 拼成一串试一次命中（三个 token 一次性匹配），命中同品种的另一支就回填它的目录名。
///
/// 规则（**只在真的换了形象时才改写**这条闸门与两步完全一致）：
/// 1. 先按老口径走两步（[breedWithHairColor] → [breedWithAgeStage]）：任一步真的换了形象
///    就直接返回——有跳板的链路（边牧 / 柴犬 / 泰迪 / 柯基三色幼犬…）的结果与单独调那
///    两个函数**逐字相同**；
/// 2. 两步都没改写、且**毛色与「年幼」两档同时给了值**时，才拼第三个 token 再试一次：
///    命中不了、或命中的还是 [breed] 自己那一支 → 原样返回 [breed]，**不硬造**名字；
/// 3. 命中的是**同品种的另一支**（多条件交集那一支）→ 在目录里按「族基名命中的形象与
///    [breed] 同一支、自己命中的正是合成后那一支」把它捞出来，返回它的
///    [PetBreedOption.name]。
///
/// ⚠ 与两步串联**唯一**的差别就是第 2 步的兜底：它只在两步都没改写时才生效，所以既有
/// 链路不会因为多了一层合成而漂移；猫没有毛色档形象（毛色那一步原样返回），但**年龄档**
/// 自 2026-10-13 起对猫同样生效（见 [breedWithAgeStage]）。
/// ⚠ **2026-11-02 起 lib 侧不再调用本函数**：建档预填改走 [breedWithHairColor]（只合成毛色），
/// 年龄档留在「年龄阶段」那一栏、并驱动立绘素材的档位（见 [breedWithAgeStage] 的注释）。
/// 保留下来的原因同 [petBreedInAgeStage]。
String breedWithRecognition(
  String breed, {
  String? hairColor,
  String? ageStage,
}) {
  final base = breed.trim();
  if (base.isEmpty) return breed;
  final viaStages = breedWithAgeStage(
    breedWithHairColor(base, hairColor: hairColor),
    ageStage: ageStage,
  );
  if (viaStages != base) return viaStages;
  // 第三个 token（幼犬）只有「年龄档 = 年幼」时才有值：成年 / 缺失那两档不生成幼犬形象，
  // 也不该把毛色单独一步的结果再改一次。
  if (ageStage?.trim() != FirstUseMessageCatalog.petAgeStageYoungWire) {
    return base;
  }
  final color = hairColor?.trim() ?? '';
  if (color.isEmpty) return base;
  final bare = petIdleAnimationFor(base);
  final combined = petIdleAnimationFor('$base $color $ageStageYoungToken');
  if (combined == null || identical(combined, bare)) return base;
  for (final option in petBreedCatalog) {
    // 同族：这一项的品种基名解析出来的形象与裸名同一支（与 [breedWithHairColor] 同口径）。
    if (!identical(petIdleAnimationFor(_breedBaseName(option.name)), bare)) {
      continue;
    }
    // 同支：这一项自己解析出来的形象就是「品种 + 毛色 + 年龄档」合成后那一支。
    if (identical(petIdleAnimationFor(option.name), combined)) {
      return option.name;
    }
  }
  return base;
}

/// [breed] 所属**品种族**（把年龄档 / 毛色档后缀去掉后的裸名）解析出来的专属形象：
/// `哈士奇-幼犬` / `哈士奇幼犬` → `哈士奇` 那一支，`比格犬-幼犬`（不存在）→ `比格犬`
/// 那一支。
///
/// 用来判断「合成出来的那一支是**同一支**还是**另一支**」——只看字符串化的 [breed] 本身
/// 判断不出来：它可能已经带年龄档 / 毛色档（自己解析出来就是变体那一支），也可能是目录
/// 里的别名写法。所以先按目录项定位族基名（目录项名字去掉「-xxx」后缀），再解析。
PetIdleAnimation? _petBreedFamilyAnimation(String breed) {
  final option = petBreedOptionFor(breed) ?? _petBreedStringOption(breed);
  final familyName = option == null ? breed : _breedBaseName(option.name);
  return petIdleAnimationFor(familyName);
}

/// 按**可搜文本**（名字 / 英文名 / 别名，与搜索同一份口径）定位目录项；命中不了返回
/// `null`（服务端自由文本 / 用户自己输入的品种）。
///
/// ⚠ 只做 `contains`（不走 [PetBreedOption.matches] 的毛色词分段命中）：品种族判定要的是
/// 「这一串文案指的是哪一个目录项」，分段那套会把毛色查询也算命中，反而污染族基名。
PetBreedOption? _petBreedStringOption(String breed) {
  final needle = breed.trim().toLowerCase();
  if (needle.isEmpty) return null;
  for (final option in petBreedCatalog) {
    final haystacks = <String>[
      option.name.toLowerCase(),
      option.englishName.toLowerCase(),
      for (final alias in option.aliases) alias.toLowerCase(),
    ];
    if (haystacks.any((haystack) => haystack.contains(needle))) return option;
  }
  return null;
}

/// 年龄档变体在**注册表关键词**里的那个词（`幼犬`）：拼「品种文案 + 年龄档」去试命中时用
/// 它，而不是服务端下发的 `年幼`——两个词是同义不同形，注册表的必备词表是
/// `幼犬 / 幼 / puppy / pup`（见 `home/pet_idle_animations.dart` 各支幼犬形象），
/// `年幼` 一个都不 contains，拼进去只会永远命中不到。
///
/// 目录里所有年龄档变体的落库名都带这个后缀（`哈士奇-幼犬`、`柴犬-幼犬-黄色`、
/// `柯基-幼犬-三色黑棕`…），所以它同时也是落库名的组成部分。
const ageStageYoungToken = '幼犬';

/// 全部可选品种：**先狗后猫**；狗里**先列有专属素材的那些**，再列其它常见犬种。
const petBreedCatalog = <PetBreedOption>[
  // —— 已有品种专属帧动画的 24 支（点名的优先；柴犬 / 杜宾犬 / 吉娃娃 / 腊肠犬
  // 也有专属素材，只是排在下面那组里。巨型贵宾 + 巨型贵宾-黑色 是**同一犬种的目录项两套**
  // （裸名那一套素材就是黄色那一套，黑色独立一套）；注册表里另有 `giant_poodle_yellow`
  // 一支，只服务服务端 / 历史文案——裸名与黄色同一张头像、同一批素材，在列表里是重复项，
  // 2026-10-20 按用户口径**去掉「巨型贵宾-黄色」目录项**，旧落库值归一到「巨型贵宾」
  // （见裸名那一项的 `legacyNames`）；
  // 泰迪犬 + 泰迪犬-灰色 + 泰迪犬-黑色 + 泰迪犬-白色
  // 是**同一犬种的四套毛色形象**，边境牧羊犬 + 边境牧羊犬-三色 + 边境牧羊犬-陨石 +
  // 边境牧羊犬-咖啡/红棕 + 边境牧羊犬-黄白
  // 是**同一犬种的五套**；另有**幼犬 · 陨石**一套（2026-10-15 入包，年龄档「幼」+ 毛色
  // 「陨石」两个条件同时成立））——
  // 2026-10-09 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「哈士奇 / husky / siberian husky」+ 必备词
  // 「幼犬 / 幼 / puppy」命中（见 `pet_idle_animations.dart` 的
  // `huskyPuppyIdleAnimation`），别名只参与搜索；不带「幼」的「哈士奇」照旧走成年
  // 那一套（`hashiqi`）。
  // ⚠ 注册表里这一支排在裸名哈士奇之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  // ⚠ 别名 / 英文展示名里**不能出现「siberian husky」整串**：英文搜索是 `contains`
  // 口径，而目录守护用例要求 `find('Siberian Husky')` **唯一命中成年哈士奇那一项**，
  // 所以幼犬这一项用 `Husky Puppy` 与「哈士奇幼犬」这类带后缀的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '哈士奇-幼犬',
    englishName: 'Husky Puppy',
    aliases: [
      '哈士奇幼犬',
      '幼犬哈士奇',
      '幼年哈士奇',
      '小哈士奇',
      '哈士奇_幼犬',
      'husky puppy',
      'puppy husky',
    ],
    avatar: '${PetAssets.breedAvatarDir}husky-puppy.png',
    adultBreed: '哈士奇',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '哈士奇',
    englishName: 'Siberian Husky',
    aliases: ['西伯利亚雪橇犬', 'husky', 'siberian husky'],
    avatar: '${PetAssets.breedAvatarDir}husky.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '哈士奇-灰白',
    englishName: 'Gray and White Siberian Husky',
    hairColor: '灰白',
    hairColorEnglish: 'Gray and white',
    // 2026-10-20 交付的**同犬种毛色形象「灰白」**：目录名靠「哈士奇 / husky /
    // siberian husky」+ 必备词「灰白 / `gray` / `grey`」命中 `husky_gray_white`
    // （不带毛色的「哈士奇」仍走成年黑白那一支 `hashiqi`、带「幼」的仍走
    // `husky_puppy`；两支的必备词组互不重叠，注册表里排在裸名之前，见
    // `huskyGrayWhiteIdleAnimation`）。别名只参与搜索、不参与命中。
    aliases: [
      '灰白哈士奇',
      '灰白哈士奇犬',
      '哈士奇_灰白',
      'gray husky',
      'grey husky',
      'gray and white husky',
      'grey and white husky',
    ],
    avatar: '${PetAssets.breedAvatarDir}husky-gray-white.png',
  ),
  // 2026-10-18 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「金毛 / 金毛巡回犬 / 金毛寻回犬 / `golden retriever`」
  // + 必备词「幼犬 / 幼 / puppy / pup」命中（见 `pet_idle_animations.dart` 的
  // `goldenRetrieverPuppyIdleAnimation`），别名只参与搜索；不带「幼」的「金毛巡回犬」
  // 照旧走成年那一套（`golden_retriever`）。
  // ⚠ 注册表里这一支排在裸名金毛之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  // ⚠ 别名 / 英文展示名里**不能出现「golden retriever」整串**：英文搜索是 `contains`
  // 口径，而目录守护用例要求 `find('Golden Retriever')` **唯一命中成年金毛那一项**，
  // 所以幼犬这一项用 `Golden Retriever Puppy` 与「金毛幼犬」这类带后缀的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '金毛巡回犬-幼犬',
    englishName: 'Golden Retriever Puppy',
    aliases: [
      '金毛幼犬',
      '幼年金毛',
      '幼犬金毛',
      '小金毛',
      '金毛寻回犬-幼犬',
      '金毛巡回犬_幼犬',
      'golden retriever puppy',
      'puppy golden retriever',
    ],
    avatar: '${PetAssets.breedAvatarDir}golden-retriever-puppy.png',
    adultBreed: '金毛巡回犬',
  ),
  // 2026-10-09 交付的**同犬种的毛色形象「奶白色」**：名字里的「-奶白色」既是落库值也是
  // 命中依据——注册表那一支靠「金毛 / 金毛巡回犬 / 金毛寻回犬 / `golden retriever`」
  // + 毛色必备词「奶油 / 奶白 / `cream`」命中（见 `pet_idle_animations.dart` 的
  // `goldenRetrieverCreamIdleAnimation`），别名只参与搜索；**不带奶色词**的
  // 「金毛巡回犬」照旧走成年那一套（`golden_retriever`），带「幼」的走幼犬那一套。
  // ⚠ 注册表里这一支排在裸名金毛之前——带奶色词的文案两支都命中，列表顺序就是匹配优先级
  // （与泰迪灰 / 巨型贵宾黑 / 边牧各毛色同型）。
  // ⚠ 本项原名「金毛巡回犬-奶油色」；目录里原来另有一条**与它同一支形象**的
  // 「金毛巡回犬-奶白」（头像同为下面这张 `golden-retriever-cream-white.png`），
  // 2026-11-02 按用户口径把那一项删掉、头像并到本项，两项的旧落库值 / 旧识别写法由
  // [PetBreedOption.legacyNames] 一律归一到本项（老数据仍落在这一行，头像与素材不丢）；
  // 旧写法同时留在 [aliases] 里，搜索「奶油色金毛」「奶白金毛」照样唯一命中本项。
  PetBreedOption(
    PetBreedSpecies.dog,
    '金毛巡回犬-奶白色',
    englishName: 'Cream White Golden Retriever',
    hairColor: '奶白色',
    hairColorEnglish: 'Cream white',
    aliases: [
      '奶白色金毛',
      '奶白金毛',
      '金毛寻回犬-奶白色',
      '金毛巡回犬_奶白色',
      '奶油色金毛',
      '奶油金毛',
      '金毛寻回犬-奶油色',
      '金毛巡回犬_奶油色',
      'cream white golden retriever',
      'cream golden retriever',
      'cream retriever',
    ],
    legacyNames: [
      '金毛巡回犬-奶油色',
      '金毛巡回犬_奶油色',
      '金毛巡回犬-奶白',
      '金毛巡回犬_奶白',
      'Cream Golden Retriever',
    ],
    avatar: '${PetAssets.breedAvatarDir}golden-retriever-cream-white.png',
  ),

  PetBreedOption(
    PetBreedSpecies.dog,
    '金毛巡回犬',
    englishName: 'Golden Retriever',
    aliases: ['金毛寻回犬', '金毛', 'golden retriever'],
    avatar: '${PetAssets.breedAvatarDir}golden-retriever.png',
  ),
  // 2026-10-18 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「阿拉斯加雪橇犬 / 阿拉斯加 / `alaskan malamute` /
  // `malamute`」+ 必备词「幼犬 / 幼 / puppy / pup」命中（见 `pet_idle_animations.dart`
  // 的 `alaskanMalamutePuppyIdleAnimation`），别名只参与搜索；不带「幼」的
  // 「阿拉斯加雪橇犬」照旧走成年那一套（`alaskan_malamute`）。
  // ⚠ 注册表里这一支排在裸名阿拉斯加雪橇犬之前——带「幼」的文案两支都命中，列表顺序
  // 就是匹配优先级（与哈士奇 / 德牧 / 萨摩耶 / 巴哥犬的幼犬分支同型）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '阿拉斯加雪橇犬-幼犬',
    englishName: 'Alaskan Malamute Puppy',
    aliases: [
      '阿拉斯加雪橇犬幼犬',
      '幼年阿拉斯加雪橇犬',
      '幼犬阿拉斯加雪橇犬',
      '阿拉斯加幼犬',
      '小阿拉斯加',
      'alaskan malamute puppy',
      'puppy alaskan malamute',
    ],
    avatar: '${PetAssets.breedAvatarDir}alaskan-malamute-puppy.png',
    adultBreed: '阿拉斯加雪橇犬',
  ),
  // 2026-11-02 用户口径：品种列表里的「阿拉斯加雪橇犬-红棕色」**删掉**（与上面「巨型贵宾-黄色」
  // 同型的重复项——注册表里阿拉斯加只有成年 / 幼犬两支专属形象，不看毛色，红棕色那一项既不换
  // 立绘、也没有独立素材）。
  // 旧落库值 / 识别 / 服务端文案里的红棕色写法由这一项的 [PetBreedOption.legacyNames] 归一到
  // 「阿拉斯加雪橇犬」：老宠物照旧显示成阿拉斯加、头像与立绘也照旧（若把那一项直接删干净，
  // 老数据会掉回「通用犬」兜底）。`assets/pet_app/breeds/alaskan-malamute-red-brown.png`
  // 因此暂时没有目录项引用（素材未删，等确认后再单独清理）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '阿拉斯加雪橇犬',
    englishName: 'Alaskan Malamute',
    aliases: ['阿拉斯加', 'alaskan malamute', 'malamute'],
    legacyNames: ['阿拉斯加雪橇犬-红棕色', '阿拉斯加雪橇犬_红棕色', 'Red Brown Alaskan Malamute'],
    avatar: '${PetAssets.breedAvatarDir}alaskan-malamute.png',
  ),
  // 2026-10-20 用户口径：「巨型贵宾」与「巨型贵宾-黄色」在列表里是**重复项**（裸名用的就是
  // 黄色那一套素材，头像也是同一张 `standard-poodle.png`），只留裸名这一项。旧落库值 /
  // 识别 / 服务端文案里的黄色写法由这一项的 [PetBreedOption.legacyNames] 归一到「巨型贵宾」
  // （注册表里的 `giant_poodle_yellow` 照旧服务带毛色的服务端文案，见
  // `home/pet_idle_animations.dart`）；「黄色巨型贵宾」「黄巨贵」这类写法仍留在
  // [PetBreedOption.aliases] 里，搜索照样能把这一项捞出来。
  PetBreedOption(
    PetBreedSpecies.dog,
    '巨型贵宾',
    // 2026-10 权威性审计：FCI / AKC 的贵宾只有 Standard / Medium / Miniature / Toy 四档，
    // 没有「Giant」这一档；「巨型贵宾」在国内口语里对应的就是 Standard Poodle（头像也正是
    // standard-poodle.png）。搜索词 'giant poodle' 保留在 aliases 里，不影响命中。
    englishName: 'Standard Poodle',
    aliases: [
      '巨贵',
      '巨型贵宾犬',
      'giant poodle',
      '黄色巨型贵宾',
      '黄巨贵',
      '巨贵-黄色',
      '巨贵_黄色',
      'yellow giant poodle',
    ],
    legacyNames: ['巨型贵宾-黄色', '黄色巨型贵宾', '巨贵-黄色', '巨贵_黄色', 'Yellow Giant Poodle'],
    avatar: '${PetAssets.breedAvatarDir}standard-poodle.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '巨型贵宾-黑色',
    englishName: 'Black Standard Poodle',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    aliases: ['黑色巨型贵宾', '黑巨贵', '巨贵-黑色', '巨贵_黑色', 'black giant poodle'],
    avatar: '${PetAssets.breedAvatarDir}standard-poodle-black.png',
  ),
  // 2026-11-02 用户口径：「泰迪犬-咖啡色」从品种列表里**删掉**，识别出来的泰迪只要是
  // **咖啡色 / 棕色**就落**默认的「泰迪犬」**——裸名那一套素材本来就是红棕色（咖啡 / 棕色
  // 同一色系），注册表里泰迪的成年毛色变体只有灰 / 黑 / 白三支 + 裸名红棕，没有独立的
  // 咖啡色形象，这一项既不换立绘也没有专属素材。
  // 旧落库值 / 识别 / 服务端文案里的咖啡 / 棕色写法由这一项的
  // [PetBreedOption.legacyNames] 归一到「泰迪犬」：不补这一步 `petBreedOptionFor` 认不出
  // 旧值，立绘身份块头像会退回**通用犬**兜底。带「咖啡 / 棕」的俗称留在
  // [PetBreedOption.aliases] 里，搜索（「咖啡色泰迪」「棕色泰迪」）照样能把这一项捞出来。
  // `assets/pet_app/breeds/toy-poodle-coffee.png` 因此暂时没有目录项引用（素材未删）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬',
    englishName: 'Poodle',
    aliases: [
      '泰迪',
      '贵宾犬',
      '贵宾',
      'poodle',
      'teddy',
      '咖啡色泰迪',
      '咖啡泰迪',
      '棕色泰迪',
      '棕泰迪',
      '咖啡色贵宾',
      '棕色贵宾',
      'coffee poodle',
      'brown poodle',
    ],
    legacyNames: [
      '泰迪犬-咖啡色',
      '泰迪犬_咖啡色',
      'Coffee Poodle',
      '泰迪犬-棕色',
      '泰迪犬_棕色',
      'Brown Poodle',
    ],
    avatar: '${PetAssets.breedAvatarDir}toy-poodle.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-香槟色',
    englishName: 'Champagne Poodle',
    hairColor: '香槟色',
    hairColorEnglish: 'Champagne',
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-champagne.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-灰色',
    englishName: 'Grey Poodle',
    hairColor: '灰色',
    hairColorEnglish: 'Gray',
    aliases: [
      '灰色泰迪',
      '灰泰迪',
      '泰迪-灰色',
      '泰迪_灰色',
      '灰色贵宾',
      '灰色贵宾犬',
      'grey poodle',
      'gray poodle',
    ],
    // 2026-10-13（用户口径）：灰色泰迪原来落该品种的**主图** `toy-poodle.png`（与
    // 「泰迪犬」共用），头像与毛色对不上 —— 补齐专属素材后单独指向它。
    // 注意只作用于这一条：「泰迪犬」（裸名）与「泰迪犬-幼犬-灰色」各自的素材不受影响。
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-gray.png',
  ),
  // 2026-10-16 交付的**同品种「幼犬 · 灰色」形象**：名字里的「-幼犬-灰色」既是落库值
  // 也是命中依据——注册表那一支靠「泰迪 / 贵宾 / `poodle` / `teddy`」+ **两组必备词**
  // （年龄档「幼犬 / 幼 / puppy / pup」**且** 毛色「灰 / grey / gray」）命中（见
  // `pet_idle_animations.dart` 的 `teddyPuppyGrayIdleAnimation`），别名只参与搜索；
  // 不带「幼」的「泰迪犬-灰色」照旧走灰色那一支，不带毛色的「泰迪犬-幼犬」走红棕那一支。
  // ⚠ 注册表里这一支排在泰迪所有成年形象之前——带「幼 + 灰」的文案连灰色泰迪与裸名泰迪
  // 的品种词条件一起满足，列表顺序就是匹配优先级。
  // ⚠ 英文展示名必须与成年那几支**不同**（目录守护用例断言英文名唯一），所以用
  // `Grey Poodle Puppy`；别名只补带「幼犬 / puppy」的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-幼犬-灰色',
    englishName: 'Grey Poodle Puppy',
    hairColor: '灰色',
    hairColorEnglish: 'Gray',
    aliases: [
      '灰色泰迪幼犬',
      '灰泰迪幼犬',
      '幼犬灰泰迪',
      '泰迪幼犬灰色',
      '泰迪-幼犬-灰色',
      '泰迪_幼犬_灰色',
      'grey poodle puppy',
      'gray poodle puppy',
      'grey teddy puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-puppy-gray.png',
    adultBreed: '泰迪犬-灰色',
  ),
  // 2026-10-17 交付的**同品种「幼犬 · 黑色」形象**：与灰色幼犬同型，名字里的
  // 「-幼犬-黑色」既是落库值也是命中依据——注册表那一支靠「泰迪 / 贵宾 / `poodle` /
  // `teddy`」+ **两组必备词**（年龄档「幼犬 / 幼 / puppy / pup」**且** 毛色
  // 「黑 / black」）命中（见 `pet_idle_animations.dart` 的
  // `teddyPuppyBlackIdleAnimation`），别名只参与搜索；不带「幼」的「泰迪犬-黑色」
  // 照旧走黑色那一支，带「幼」不带毛色的「泰迪犬-幼犬」走红棕那一支。
  // ⚠ 注册表里这一支排在灰色幼犬之后、泰迪所有成年形象之前（两支幼犬靠各自的毛色词
  // 分开，先后没有语义，但都必须在成年之前）。
  // ⚠ 英文展示名必须与成年那几支**不同**（目录守护用例断言英文名唯一），所以用
  // `Black Poodle Puppy`；别名只补带「幼犬 / puppy」的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-幼犬-黑色',
    englishName: 'Black Poodle Puppy',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    aliases: [
      '黑色泰迪幼犬',
      '黑泰迪幼犬',
      '幼犬黑泰迪',
      '泰迪幼犬黑色',
      '泰迪-幼犬-黑色',
      '泰迪_幼犬_黑色',
      'black poodle puppy',
      'black teddy puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-puppy-black.png',
    adultBreed: '泰迪犬-黑色',
  ),
  // 2026-10-18 交付的**同品种「幼犬 · 棕色」形象**：与灰色幼犬（2026-10-16）/ 黑色幼犬
  // （2026-10-17）同型，名字里的「-幼犬-棕色」既是落库值也是命中依据——注册表那一支靠
  // 「泰迪 / 贵宾 / `poodle` / `teddy`」+ **两组必备词**（年龄档「幼犬 / 幼 / puppy / pup」
  // **且** 毛色「棕 / brown」）命中（见 `pet_idle_animations.dart` 的
  // `teddyPuppyBrownIdleAnimation`），别名只参与搜索；不带「幼」的「泰迪犬-棕色」这种
  // 写法目前没有专属成年形象（成年红棕那一支的素材就是棕色的），不带毛色的「泰迪犬-幼犬」
  // 走红棕那一支。
  // ⚠ 注册表里这一支排在灰 / 黑幼犬之后、泰迪所有成年形象之前（三支幼犬靠各自的毛色词
  // 分开，先后没有语义，但都必须在成年之前）。
  // ⚠ 英文展示名必须与成年那几支**不同**（目录守护用例断言英文名唯一），所以用
  // `Brown Poodle Puppy`；别名只补带「幼犬 / puppy」的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-幼犬-棕色',
    englishName: 'Brown Poodle Puppy',
    hairColor: '棕色',
    hairColorEnglish: 'Brown',
    aliases: [
      '棕色泰迪幼犬',
      '棕泰迪幼犬',
      '幼犬棕泰迪',
      '泰迪幼犬棕色',
      '泰迪-幼犬-棕色',
      '泰迪_幼犬_棕色',
      'brown poodle puppy',
      'brown teddy puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-puppy-brown.png',
    adultBreed: '泰迪犬',
  ),
  // 同一条链路交付的**第二支毛色变体**（注册表那一支靠「泰迪 / 贵宾」+ 必备词
  // 「黑 / black」命中，见 `pet_idle_animations.dart` 的 `teddyBlackIdleAnimation`）：
  // 名字里的「-黑色」既是落库值也是命中依据，别名只参与搜索。
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-黑色',
    englishName: 'Black Poodle',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    aliases: ['黑色泰迪', '黑泰迪', '泰迪-黑色', '泰迪_黑色', '黑色贵宾', '黑色贵宾犬', 'black poodle'],
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-black.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '泰迪犬-白色',
    englishName: 'White Poodle',
    hairColor: '白色',
    hairColorEnglish: 'White',
    aliases: ['白色泰迪', '白泰迪', '泰迪-白色', '泰迪_白色', '白色贵宾', '白色贵宾犬', 'white poodle'],
    avatar: '${PetAssets.breedAvatarDir}toy-poodle-white.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '博美犬',
    englishName: 'Pomeranian',
    aliases: ['博美', 'pomeranian'],
    avatar: '${PetAssets.breedAvatarDir}pomeranian.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '比熊犬',
    englishName: 'Bichon Frise',
    aliases: ['比熊', 'bichon'],
    avatar: '${PetAssets.breedAvatarDir}bichon-frise.png',
  ),
  // 2026-10-10 交付的**同犬种的「幼犬 · 黄白」形象**（与「柯基-幼犬-三色黑棕」同型：
  // 年龄档 + 毛色档两个条件同时成立）：名字里的「-幼犬-黄白」既是落库值也是命中依据——
  // 注册表那一支靠「柯基 / 柯基犬 / 威尔士柯基 / `corgi` / `pembroke`」+ 必备词
  // 「幼犬 / 幼 / `puppy` / `pup`」+ 毛色档「黄白 / 黄 / `yellow` / `gold and white`」命中
  // （见 `pet_idle_animations.dart` 的 `corgiPuppyIdleAnimation`）。
  // ⚠ 与三色那支的**区别**：本批只交付了**黄白幼犬**这一套，没有「成年黄白柯基」当跳板，
  // 所以 `breedWithHairColor` / `breedWithAgeStage` **各自单独一步都合不出它**（一步缺年龄词、
  // 另一步缺毛色词，命中的都还是裸名柯基）——建档预填走 `breedWithRecognition` 把
  // 「品种 + 毛色 + 年龄档」三个 token **一次性**拼起来命中。服务端 `pet_breed.aliases`
  // 已按这个名字配好（逐字一致才下得发素材）。
  // ⚠ 排在同品种基础条目「柯基犬」**之前**：与「哈士奇-幼犬」的既有排布一致。
  // ⚠ 别名里**不收**「柯基幼犬」「幼犬柯基」这类**不带毛色**的写法：那是本支与裸名柯基共用
  // 的搜索词，收进来会让搜索多命中一项（口径与三色那支一致）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '柯基-幼犬-黄白',
    englishName: 'Yellow and White Corgi Puppy',
    aliases: [
      '幼年黄白柯基',
      '黄白柯基幼犬',
      '黄白柯基',
      '幼犬黄白柯基',
      '柯基-幼犬-黄白',
      '柯基犬-幼犬-黄白',
      '柯基-幼犬-黄白色',
      '柯基_幼犬_黄白',
      'yellow and white corgi puppy',
      'gold and white corgi puppy',
      'corgi puppy yellow and white',
      'yellow corgi puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}corgi-puppy-yellow-white.png',
    hairColor: '黄白',
    hairColorEnglish: 'Yellow & White',
    adultBreed: '柯基犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '柯基犬',
    englishName: 'Pembroke Welsh Corgi',
    aliases: ['柯基', '威尔士柯基犬', 'corgi', 'pembroke'],
    avatar: '${PetAssets.breedAvatarDir}corgi.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '柯基犬-三色黑棕',
    englishName: 'Tricolor Corgi',
    hairColor: '三色黑棕',
    hairColorEnglish: 'Tricolor (black & brown)',
    aliases: [
      '三色柯基',
      '黑棕柯基',
      '三色黑棕柯基',
      '黑棕三色柯基',
      '柯基-三色',
      '柯基_三色',
      '柯基犬-三色',
      '柯基犬-黑棕',
      '柯基-黑棕',
      '威尔士柯基-三色',
      '威尔士柯基-黑棕',
      '黑三色柯基',
      'tricolor corgi',
      'tricolour corgi',
    ],
    avatar: '${PetAssets.breedAvatarDir}corgi-tricolor.png',
  ),
  // 2026-10-10 交付的**同犬种的「幼犬 · 黑棕／三色」形象**（与三色柯基同一条链路，
  // 额外要求**年龄档**）：名字里的「-幼犬-三色黑棕」既是落库值也是命中依据——注册表
  // 那一支靠「柯基 / 柯基犬 / 威尔士柯基 / `corgi` / `pembroke`」+ 必备词「幼犬 / 幼 /
  // `puppy` / `pup`」+ 毛色档「黑+棕 / 三色 / `tricolor`」命中（见
  // `pet_idle_animations.dart` 的 `corgiPuppyTricolorIdleAnimation`），别名只参与搜索；
  // 不带「幼」的「柯基犬-三色黑棕」照旧走成年那一套（`corgi_tricolor`），
  // 带「幼」但毛色是黄白的走「柯基-幼犬-黄白」（`corgi_puppy`）。
  // ⚠ 注册表里这一支排在**整个柯基家族最前面**——带「幼」的文案成年那两支也命中，
  // 列表顺序就是匹配优先级。
  // ⚠ 别名里**不收**「柯基幼犬」「幼犬柯基」这类**不带毛色**的写法：那是「黄白」
  // 那一支与裸名柯基共用的搜索词，收进来会让搜索命中多一项（用户口径：本批只交付
  // 「幼犬 · 黄白」与「幼犬 · 黑棕／三色」两套幼犬形象，靠毛色区分）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '柯基-幼犬-三色黑棕',
    englishName: 'Tricolor Corgi Puppy',
    hairColor: '三色黑棕',
    hairColorEnglish: 'Tricolor (black & brown)',
    aliases: [
      '幼年三色柯基',
      '三色柯基幼犬',
      '黑棕柯基幼犬',
      '三色黑棕柯基幼犬',
      '柯基-幼犬-黑棕',
      '柯基-幼犬-三色',
      '柯基犬-幼犬-三色黑棕',
      '柯基犬-幼犬-黑棕',
      'tricolor corgi puppy',
      'tricolour corgi puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}corgi-puppy-tricolor.png',
    adultBreed: '柯基犬-三色黑棕',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '罗威纳犬',
    englishName: 'Rottweiler',
    aliases: ['罗威纳', 'rottweiler'],
    avatar: '${PetAssets.breedAvatarDir}rottweiler.png',
  ),
  // 2026-10-14 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「德牧 / 德国牧羊犬 / 德国黑背 / 黑背 / german shepherd /
  // alsatian / gsd」+ 必备词「幼犬 / 幼 / puppy / pup」命中（见
  // `pet_idle_animations.dart` 的 `germanShepherdPuppyIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「德国牧羊犬」照旧走成年那一套（`german_shepherd`）。
  // ⚠ 注册表里这一支排在裸名德国牧羊犬之前——带「幼」的文案两支都命中，列表顺序就是
  // 匹配优先级。
  // ⚠ 别名 / 英文展示名里**不能出现「德牧」、也不能出现 `German Shepherd` 整串**：
  // 搜索是 `contains` 口径，而目录守护用例要求 `find('德牧')` 与
  // `find('German Shepherd')` **唯一命中成年德国牧羊犬那一项**，所以幼犬这一项用
  // `German Shepherd Puppy` 与「幼年德国牧羊犬」这类带后缀的写法（同样因此不收
  // 「德牧幼犬 / 幼犬德牧 / 幼年德牧 / 小德牧」这类含「德牧」的别名）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '德国牧羊犬-幼犬',
    englishName: 'German Shepherd Puppy',
    aliases: [
      '幼年德国牧羊犬',
      '幼犬德国牧羊犬',
      '德国牧羊犬幼犬',
      'german shepherd puppy',
      'puppy german shepherd',
    ],
    avatar: '${PetAssets.breedAvatarDir}german-shepherd-puppy.png',
    adultBreed: '德国牧羊犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '德国牧羊犬',
    englishName: 'German Shepherd',
    aliases: ['德牧', '黑背', 'german shepherd'],
    avatar: '${PetAssets.breedAvatarDir}german-shepherd.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '德国牧羊犬-黑色',
    englishName: 'Black German Shepherd',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    avatar: '${PetAssets.breedAvatarDir}german-shepherd-black.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '德国牧羊犬-狼灰',
    englishName: 'Wolf Gray German Shepherd',
    hairColor: '狼灰',
    hairColorEnglish: 'Wolf gray',
    avatar: '${PetAssets.breedAvatarDir}german-shepherd-wolf-gray.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '马犬',
    englishName: 'Belgian Malinois',
    aliases: ['比利时马林诺斯犬', '马林诺斯犬', 'malinois'],
    avatar: '${PetAssets.breedAvatarDir}belgian-malinois.png',
  ),
  // 2026-10-13 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「巴哥 / 哈巴 / pug」+ 必备词「幼犬 / 幼 / puppy」
  // 命中（见 `pet_idle_animations.dart` 的 `pugPuppyIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「巴哥犬」照旧走成年那一套（`pug`）。
  // ⚠ 注册表里这一支排在裸名巴哥犬之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  // ⚠ 别名里**不能出现「哈巴狗」这三个字**：搜索是 `contains` 口径，带上它会让用户
  // 搜「哈巴狗」时同时列出成年与幼犬两项（目录守护用例要求唯一命中），所以幼犬的
  // 别名只用「巴哥幼犬 / 哈巴幼犬」这类带后缀的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '巴哥犬-幼犬',
    englishName: 'Pug Puppy',
    aliases: [
      '巴哥幼犬',
      '哈巴幼犬',
      '幼年巴哥犬',
      '幼年巴哥',
      '小巴哥',
      '巴哥犬_幼犬',
      'pug puppy',
      'puppy pug',
    ],
    avatar: '${PetAssets.breedAvatarDir}pug-puppy.png',
    adultBreed: '巴哥犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '巴哥犬',
    englishName: 'Pug',
    aliases: ['哈巴狗', '巴哥', 'pug'],
    avatar: '${PetAssets.breedAvatarDir}pug.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '巴哥犬-黑色',
    englishName: 'Black Pug',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    avatar: '${PetAssets.breedAvatarDir}pug-black.png',
  ),
  // 2026-10-19 交付的**同品种毛色形象「白色」**：名字里的「-白色」既是落库值也是命中
  // 依据——注册表那一支靠「中华田园犬 / 田园犬 / `tugou`」+ 必备词「白 / `white`」命中
  // （见 `pet_idle_animations.dart` 的 `tugouWhiteIdleAnimation`），别名只参与搜索；
  // 不带毛色的「中华田园犬」照旧走 [tugouIdleAnimation]（黄褐 = 该品种当前的默认毛色）。
  // ⚠ 注册表里这一支排在裸名中华田园犬之前——带毛色的文案两支都命中，列表顺序就是
  // 匹配优先级。
  PetBreedOption(
    PetBreedSpecies.dog,
    '中华田园犬-白色',
    englishName: 'White Chinese Rural Dog',
    hairColor: '白色',
    hairColorEnglish: 'White',
    aliases: [
      '白色田园犬',
      '白田园犬',
      '中华田园犬-白',
      '中华田园犬_白色',
      'white tugou',
      'white chinese rural dog',
    ],
    avatar: '${PetAssets.breedAvatarDir}chinese-rural-dog-white.png',
  ),
  // 2026-10-10 交付的**同品种毛色形象「黑色」**：名字里的「-黑色」既是落库值也是命中
  // 依据——注册表那一支靠「中华田园犬 / 田园犬 / `tugou`」+ 必备词「黑 / `black`」命中
  // （见 `pet_idle_animations.dart` 的 `tugouBlackIdleAnimation`），别名只参与搜索；
  // 不带毛色的「中华田园犬」照旧走 [tugouIdleAnimation]（黄褐 = 该品种当前的默认毛色），
  // 带「白」的照旧走「中华田园犬-白色」。
  // ⚠ 注册表里这一支排在裸名中华田园犬之前——带毛色的文案两支都命中，列表顺序就是
  // 匹配优先级；与白色那一支的毛色词组互不重叠（「黑」/`black` 与「白」/`white`），
  // 两者先后无语义。
  PetBreedOption(
    PetBreedSpecies.dog,
    '中华田园犬-黑色',
    englishName: 'Black Chinese Rural Dog',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    aliases: [
      '黑色田园犬',
      '黑田园犬',
      '中华田园犬-黑',
      '中华田园犬_黑色',
      'black tugou',
      'black chinese rural dog',
    ],
    avatar: '${PetAssets.breedAvatarDir}chinese-rural-dog-black.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '中华田园犬',
    englishName: 'Chinese Rural Dog',
    aliases: ['田园犬', '土狗', 'tugou'],
    avatar: '${PetAssets.breedAvatarDir}chinese-rural-dog.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '中华田园犬-四眼',
    englishName: 'Four-eyed Chinese Rural Dog',
    hairColor: '四眼',
    hairColorEnglish: 'Four-eyed',
    avatar: '${PetAssets.breedAvatarDir}chinese-rural-dog-four-eyed.png',
  ),
  // 2026-10-14 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「拉布拉多 / labrador」+ 必备词「幼犬 / 幼 / puppy」命
  // 中（见 `pet_idle_animations.dart` 的 `labradorPuppyIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「拉布拉多寻回犬」照旧走成年那一套（`labrador`）。
  // ⚠ 注册表里这一支排在裸名拉布拉多之前——带「幼」的文案两支都命中，列表顺序就是匹
  // 配优先级。
  // 搜「拉布拉多」时同时列出成年与幼犬两项（目录守护用例要求唯一命中），所以幼犬的
  // 别名只用「拉布拉多幼犬 / 幼年拉布拉多」这类带后缀的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '拉布拉多寻回犬-幼犬',
    englishName: 'Labrador Retriever Puppy',
    aliases: [
      '拉布拉多幼犬',
      '幼犬拉布拉多',
      '幼年拉布拉多',
      '拉布拉多寻回犬幼犬',
      '小拉布拉多',
      '拉布拉多寻回犬_幼犬',
      'labrador puppy',
      'labrador retriever puppy',
      'puppy labrador',
    ],
    avatar: '${PetAssets.breedAvatarDir}labrador-retriever-puppy.png',
    adultBreed: '拉布拉多寻回犬',
  ),
  // 2026-11-02 用户口径：「拉布拉多寻回犬-巧克力色」「拉布拉多寻回犬-黑色」从品种列表里
  // **删掉**——拉布拉多只有**一套**专属形象（成年 / 幼犬两档，不分毛色，见
  // `pet_idle_animations.dart` 的 `labradorIdleAnimation`），这两项既不换立绘也没有专属
  // 素材。旧落库值 / 识别 / 服务端文案里的这两个写法由这一项的
  // [PetBreedOption.legacyNames] 归一到「拉布拉多寻回犬」：不补这一步 `petBreedOptionFor`
  // 认不出旧值，立绘身份块头像会退回**通用犬**兜底。
  // `assets/pet_app/breeds/labrador-retriever-chocolate.png` / `-black.png` 因此暂时没有
  // 目录项引用（素材未删，等确认后再单独清理）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '拉布拉多寻回犬',
    englishName: 'Labrador Retriever',
    aliases: ['拉布拉多', 'labrador'],
    legacyNames: [
      '拉布拉多寻回犬-巧克力色',
      '拉布拉多寻回犬_巧克力色',
      'Chocolate Labrador Retriever',
      '拉布拉多寻回犬-黑色',
      '拉布拉多寻回犬_黑色',
      'Black Labrador Retriever',
    ],
    avatar: '${PetAssets.breedAvatarDir}labrador-retriever.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬',
    englishName: 'Border Collie',
    aliases: ['边牧', 'border collie', 'collie'],
    avatar: '${PetAssets.breedAvatarDir}border-collie.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-三色',
    englishName: 'Tricolor Border Collie',
    hairColor: '三色',
    hairColorEnglish: 'Tricolor',
    aliases: [
      '三色边牧',
      '黑棕边牧',
      '边境牧羊犬-黑棕',
      '边境牧羊犬_三色',
      'border collie tricolor',
      'tricolor border collie',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-tricolor.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-陨石',
    englishName: 'Merle Border Collie',
    hairColor: '陨石色',
    hairColorEnglish: 'Merle',
    aliases: [
      '陨石边牧',
      '云石边牧',
      '蓝陨石边牧',
      '边境牧羊犬-云石',
      '边境牧羊犬_陨石',
      'merle border collie',
      'blue merle border collie',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-merle.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-咖啡/红棕',
    englishName: 'Coffee / Red Border Collie',
    hairColor: '咖啡/红棕',
    hairColorEnglish: 'Coffee / red-brown',
    aliases: [
      '咖啡边牧',
      '咖啡色边牧',
      '红棕边牧',
      '红白边牧',
      '棕边牧',
      '棕色边牧',
      '红边牧',
      '红色边牧',
      '巧克力色边牧',
      '边境牧羊犬-咖啡',
      '边境牧羊犬-红棕',
      '边境牧羊犬_咖啡',
      'coffee border collie',
      'red border collie',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-coffee.png',
  ),
  // 2026-10-15 交付的**同犬种的年龄档形象「幼犬 · 陨石」**：名字里的「-幼犬-陨石」既是
  // 落库值也是命中依据——注册表那一支靠「边境牧羊犬 / 边牧 / border collie / collie」+
  // **两组必备词同时命中**（年龄档「幼犬 / 幼 / puppy / pup」AND 毛色「陨石 / 云石 /
  // merle」）命中（见 `pet_idle_animations.dart` 的
  // `borderCollieMerlePuppyIdleAnimation`），别名只参与搜索；不带「幼」的照旧走成年那五套
  // （裸名 / 三色 / 咖啡 / 陨石 / 黄白），带「幼」而不带「陨石」的边牧目前仍落到成年素材。
  // ⚠ 注册表里这一支排在成年边牧那五支之前——带「幼」+「陨石」的文案两支都命中，
  // 列表顺序就是匹配优先级。
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-幼犬-陨石',
    englishName: 'Merle Border Collie Puppy',
    hairColor: '陨石色',
    hairColorEnglish: 'Merle',
    aliases: [
      '幼犬陨石边牧',
      '陨石边牧幼犬',
      '陨石色边牧幼犬',
      '幼年陨石边牧',
      '边境牧羊犬_幼犬_陨石',
      'merle border collie puppy',
      'blue merle border collie puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-puppy-merle.png',
    adultBreed: '边境牧羊犬-陨石',
  ),
  // 2026-10-10 交付的**黄白毛色变体**（同品种的第五套形象）：名字里的「-黄白」既是落库值
  // 也是命中依据——注册表那一支靠「边境牧羊犬 / 边牧 / border collie / collie」+ 必备词
  // 「黄白 / 黄 / yellow / gold and white」命中（见
  // `pet_idle_animations.dart` 的 `borderCollieYellowIdleAnimation`），别名只参与搜索；
  // 不带毛色的「边境牧羊犬」照旧走黑白双色，带「三色 / 黑棕」「咖啡 / 红棕」「陨石 / 云石」
  // 的走各自那一支。
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-黄白',
    englishName: 'Yellow and White Border Collie',
    hairColor: '黄白',
    hairColorEnglish: 'Yellow and white',
    aliases: [
      '黄白边牧',
      '黄色边牧',
      '黄白边境牧羊犬',
      '边境牧羊犬_黄白',
      'yellow border collie',
      'yellow and white border collie',
      'gold and white border collie',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-yellow-white.png',
  ),
  // 2026-10-09 交付的**同犬种的年龄档形象「幼犬 · 黄白／棕白」**：名字里的「-幼犬-黄白/棕白」
  // 既是落库值也是命中依据——注册表那一支靠「边境牧羊犬 / 边牧 / border collie / collie」+
  // **两组必备词同时命中**（年龄档「幼犬 / 幼 / puppy / pup」AND 毛色
  // 「黄白 / 棕白 / 黄 / yellow / gold and white」）命中（见
  // `pet_idle_animations.dart` 的 `borderCollieYellowPuppyIdleAnimation`），别名只参与搜索；
  // 不带「幼」的照旧走成年那五套（裸名 / 三色 / 咖啡 / 陨石 / 黄白），带「幼」而不带这两个
  // 毛色的边牧目前仍落到成年素材。
  // ⚠ 注册表里这一支排在成年边牧那五支之前——带「幼」+ 毛色的文案两支都命中，
  // 列表顺序就是匹配优先级；毛色词组**不带裸「棕」**，所以同品种的成年「三色 / 黑棕」
  // 不会被它抢走。
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-幼犬-黄白/棕白',
    englishName: 'Yellow and White Border Collie Puppy',
    hairColor: '黄白/棕白',
    hairColorEnglish: 'Yellow and white / brown and white',
    aliases: [
      '黄白边牧幼犬',
      '幼犬黄白边牧',
      '幼年黄白边牧',
      '棕白边牧幼犬',
      '棕白色边牧幼犬',
      '幼犬棕白边牧',
      '边境牧羊犬_幼犬_黄白',
      '边境牧羊犬_幼犬_棕白',
      'yellow border collie puppy',
      'yellow and white border collie puppy',
      'border collie puppy yellow',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-puppy-yellow-white.png',
    adultBreed: '边境牧羊犬-黄白',
  ),
  // 2026-10-16 交付的**同犬种的年龄档 + 毛色档形象「幼犬 · 黑白」**：名字里的
  // 「-幼犬-黑白」既是落库值也是命中依据——注册表那一支靠「边境牧羊犬 / 边牧 /
  // border collie / collie」+ **两组必备词同时命中**（年龄档「幼犬 / 幼 / puppy / pup」
  // AND 毛色「黑白 / `black and white` / `black & white`」）命中（见
  // `pet_idle_animations.dart` 的 `borderColliePuppyBlackWhiteIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「边境牧羊犬」照旧走成年黑白双色那一套（`border_collie`），带「幼」
  // 而不带「黑白」的走另外两支幼犬（黄白／棕白、陨石）或成年素材。
  // ⚠ 注册表里这一支排在成年边牧那一族之前——带「幼」+「黑白」的文案两支都命中，
  // 列表顺序就是匹配优先级；毛色词组**不带裸「黑」/ 裸「白」**，所以同品种的成年
  // 「三色 / 黑棕」「陨石 / 云石」以及不带毛色的裸名都不会被它抢走。
  PetBreedOption(
    PetBreedSpecies.dog,
    '边境牧羊犬-幼犬-黑白',
    englishName: 'Black and White Border Collie Puppy',
    hairColor: '黑白',
    hairColorEnglish: 'Black and white',
    aliases: [
      '黑白边牧幼犬',
      '幼犬黑白边牧',
      '幼年黑白边牧',
      '黑白花边牧幼犬',
      '黑白双色边牧幼犬',
      '边境牧羊犬_幼犬_黑白',
      'black and white border collie puppy',
      'border collie puppy black and white',
    ],
    avatar: '${PetAssets.breedAvatarDir}border-collie-puppy-black-white.png',
    adultBreed: '边境牧羊犬',
  ),
  // 2026-10-13 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「萨摩耶 / 萨摩 / samoyed」+ 必备词「幼犬 / 幼 / puppy」
  // 命中（见 `pet_idle_animations.dart` 的 `samoyedPuppyIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「萨摩耶」照旧走成年那一套（`samoyed`）。
  // ⚠ 注册表里这一支排在裸名萨摩耶之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  PetBreedOption(
    PetBreedSpecies.dog,
    '萨摩耶-幼犬',
    englishName: 'Samoyed Puppy',
    aliases: [
      '萨摩耶幼犬',
      '幼犬萨摩耶',
      '幼年萨摩耶',
      '萨摩幼犬',
      '小萨摩耶',
      '萨摩耶_幼犬',
      'samoyed puppy',
      'puppy samoyed',
    ],
    avatar: '${PetAssets.breedAvatarDir}samoyed-puppy.png',
    adultBreed: '萨摩耶',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '萨摩耶',
    englishName: 'Samoyed',
    aliases: ['萨摩耶犬', '萨摩', 'samoyed'],
    avatar: '${PetAssets.breedAvatarDir}samoyed.png',
  ),
  // 2026-11-02 用户口径：「雪纳瑞犬-黑银色」从品种列表里**删掉**，并且**识别出来的雪纳瑞
  // 只要带「银」字就落裸名「雪纳瑞犬」**。雪纳瑞同样只有**一套**专属形象（不分毛色，
  // 见 `pet_idle_animations.dart` 的 `schnauzerIdleAnimation`），这一项既不换立绘也没有
  // 专属素材；「-黑色」那一项按用户口径**保留**（所以不能用"带颜色词就落裸名"这种更宽的
  // 规则，只能在 [petBreedOptionFor] 里认「银」这个特征词，见那里的特例）。
  // `assets/pet_app/breeds/schnauzer-black-silver.png` 因此暂时没有目录项引用（素材未删）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '雪纳瑞犬',
    englishName: 'Schnauzer',
    aliases: ['雪纳瑞', 'schnauzer'],
    avatar: '${PetAssets.breedAvatarDir}schnauzer.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '雪纳瑞犬-黑色',
    englishName: 'Black Schnauzer',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    avatar: '${PetAssets.breedAvatarDir}schnauzer-black.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '法国斗牛犬-幼犬',
    englishName: 'French Bulldog Puppy',
    aliases: [
      '法国斗牛犬幼犬',
      '幼犬法国斗牛犬',
      '幼年法斗',
      '小法斗',
      '法斗幼犬',
      'french bulldog puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}french-bulldog-puppy.png',
    adultBreed: '法国斗牛犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '法国斗牛犬',
    englishName: 'French Bulldog',
    aliases: ['法斗'],
    avatar: '${PetAssets.breedAvatarDir}french-bulldog.png',
  ),
  // 「法国斗牛犬-虎斑」2026-10-14 起**有专属帧动画素材**（此前只在本目录里站着、命中落到
  // 裸名奶油色那一套）：注册表按「品种词 + 必备词组 `['虎斑', '虎纹', 'brindle']`」命中
  // `home/pet_idle_animations.dart` 的 `frenchBulldogBrindleIdleAnimation`，落在目录里
  // 裸名「法国斗牛犬」与「法国斗牛犬-黑白花」之间（三支的必备词组互不重叠）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '法国斗牛犬-虎斑',
    englishName: 'Brindle French Bulldog',
    hairColor: '虎斑',
    hairColorEnglish: 'Brindle',
    avatar: '${PetAssets.breedAvatarDir}french-bulldog-brindle.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '法国斗牛犬-黑白花',
    englishName: 'Black and White French Bulldog',
    hairColor: '黑白花',
    hairColorEnglish: 'Black and white pied',
    aliases: [
      '黑白花法斗',
      '黑白法斗',
      '黑法斗',
      '法国斗牛犬-黑白',
      '法国斗牛犬_黑白花',
      'black and white french bulldog',
      'black white french bulldog',
      'pied french bulldog',
    ],
    avatar: '${PetAssets.breedAvatarDir}french-bulldog-black-white.png',
  ),
  // 2026-10-13 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「松狮 / chow chow / chow」+ 必备词「幼犬 / 幼 / puppy / pup」
  // 命中（见 `pet_idle_animations.dart` 的 `chowChowPuppyIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「松狮犬」照旧走成年那一套（`chow_chow`）。
  // ⚠ 注册表里这一支排在裸名松狮之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  // ⚠ 英文展示名用 `Chow Chow Puppy`：搜索是 `contains` 口径，打整串
  // 「Chow Chow Puppy」只会命中这一项，打「Chow Chow」命中的是成年那一项（裸名条目
  // 的 `englishName` 逐字就是它），两项互不抢。
  PetBreedOption(
    PetBreedSpecies.dog,
    '松狮犬-幼犬',
    englishName: 'Chow Chow Puppy',
    aliases: [
      '松狮幼犬',
      '幼犬松狮',
      '幼年松狮',
      '幼年松狮犬',
      '小松狮',
      '松狮犬_幼犬',
      'chow chow puppy',
      'puppy chow chow',
    ],
    avatar: '${PetAssets.breedAvatarDir}chow-chow-puppy.png',
    adultBreed: '松狮犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '松狮犬',
    englishName: 'Chow Chow',
    aliases: ['松狮', 'chow chow', 'chow'],
    avatar: '${PetAssets.breedAvatarDir}chow-chow.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '松狮犬-奶油色',
    englishName: 'Cream Chow Chow',
    hairColor: '奶油色',
    hairColorEnglish: 'Cream',
    avatar: '${PetAssets.breedAvatarDir}chow-chow-cream.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '松狮犬-红棕',
    englishName: 'Red Brown Chow Chow',
    hairColor: '红棕',
    hairColorEnglish: 'Red brown',
    avatar: '${PetAssets.breedAvatarDir}chow-chow-red-brown.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '银狐犬',
    englishName: 'Japanese Spitz',
    aliases: ['日本银狐犬', '银狐', 'japanese spitz', 'spitz'],
    avatar: '${PetAssets.breedAvatarDir}japanese-spitz.png',
  ),
  // 2026-10-14 用户口径：目录里的「蝴蝶犬-黑白」**删掉**（与「巨型贵宾-黄色」「泰迪犬-咖啡色」
  // 「阿拉斯加雪橇犬-红棕色」同型的**重复项**——裸名「蝴蝶犬」用的本来就是**黑白**那一套素材，
  // 头像也是同一张 `papillon.png`，「蝴蝶犬-黑白」既不换立绘、在品种选择界面里也只是多出重复的
  // 一行）。旧落库值 / 识别 / 服务端文案里的黑色写法由这一项的 [PetBreedOption.legacyNames]
  // 归一到「蝴蝶犬」（不补这一步 `petBreedOptionFor` 认不出旧值，立绘身份块头像会退回
  // **通用犬**兜底）；带「黑」的俗称留在 [PetBreedOption.aliases] 里，搜索（「黑白蝴蝶犬」
  // 「黑色蝴蝶犬」…）照样能把这一项捞出来。毛色合成那一步同理落到裸名：
  // `breedWithHairColor('蝴蝶犬', hairColor: '黑色')` 现在返回「蝴蝶犬」——注册表里的
  // `papillon_black_white` 照旧服务带毛色的服务端文案（见 `home/pet_idle_animations.dart`）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '蝴蝶犬',
    englishName: 'Papillon',
    aliases: [
      '蝴蝶',
      // 2026-10 权威性审计：原先写「大陆 toy spaniel」——Continental 被译成「大陆」、后半截又留英文，
      // 是明显的错译/拼接残留，且会出现在品种详情页的「别名」一行。FCI 正式名见下方 aliases。
      '大陆玩具猎鹬犬',
      'papillon',
      'continental toy spaniel',
      '黑白蝴蝶犬',
      '黑色蝴蝶犬',
      '黑白花蝴蝶犬',
      '蝴蝶犬-黑色',
      '蝴蝶犬_黑白',
      'black papillon',
      'black and white papillon',
    ],
    legacyNames: [
      '蝴蝶犬-黑白',
      '黑白蝴蝶犬',
      '黑色蝴蝶犬',
      '黑白花蝴蝶犬',
      '蝴蝶犬-黑色',
      '蝴蝶犬_黑白',
      'Black and White Papillon',
    ],
    avatar: '${PetAssets.breedAvatarDir}papillon.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '蝴蝶犬-棕白',
    englishName: 'Brown Papillon',
    hairColor: '棕白',
    hairColorEnglish: 'Brown and white',
    aliases: ['棕白蝴蝶犬', '棕色蝴蝶犬', '蝴蝶犬-棕色', '蝴蝶犬_棕白', 'brown papillon'],
    avatar: '${PetAssets.breedAvatarDir}papillon-brown-white.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '昆明犬',
    englishName: 'Kunming Dog',
    aliases: [
      '昆明',
      '狼青',
      '狼青犬',
      '狼青昆明犬',
      '昆明犬-狼青',
      'kunming',
      'kunming dog',
      'yunnan wolfdog',
    ],
    avatar: '${PetAssets.breedAvatarDir}kunming-dog.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '沙皮犬-幼犬',
    englishName: 'Shar Pei Puppy',
    aliases: ['沙皮犬幼犬', '幼犬沙皮犬', '幼年沙皮犬', '小沙皮犬', '沙皮幼犬', 'shar pei puppy'],
    avatar: '${PetAssets.breedAvatarDir}shar-pei-puppy.png',
    adultBreed: '沙皮犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '沙皮犬',
    englishName: 'Shar Pei',
    aliases: [
      '沙皮',
      '沙皮狗',
      '中国沙皮犬',
      'shar pei',
      'shar-pei',
      'sharpei',
      'chinese shar pei',
    ],
    avatar: '${PetAssets.breedAvatarDir}shar-pei.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '牛头梗',
    englishName: 'Bull Terrier',
    aliases: ['牛头', '牛头梗犬', 'bull terrier', 'bullterrier'],
    avatar: '${PetAssets.breedAvatarDir}bull-terrier.png',
  ),
  // 2026-10-17：「美国恶霸犬」这一条**不在这里**（本轮删掉了 2026-10-14 补专属帧动画时
  // 顺手加在这一组的同名重复条目），只留下面那一项原始条目——它带着
  // `breeds/american-bully.png` 头像，见那一项的注释。

  // 2026-10-09 交付的**同犬种的年龄档变体「幼犬」**（源片
  // `~/moren/assest/dog/幼犬/高加索/*.mp4`，8 支源片 → 10 份素材）：名字里的「-幼犬」
  // 既是落库值也是命中依据——注册表那一支靠「高加索 / caucasian / caucasian shepherd /
  // ovcharka」+ 必备词「幼犬 / 幼 / `puppy` / `pup`」命中
  // （`pet_idle_animations.dart` 的 `caucasianShepherdPuppyIdleAnimation`，`breedId`
  // 2026-10-10 由 `caucasian_shepherd` 改成 `caucasian_shepherd_puppy`），别名只参与搜索；
  // 不带「幼」的「高加索犬」走成年那一套（下一条）。
  // ⚠ 注册表里这一支排在裸名（成年）之前——带「幼」的文案两支都命中，列表顺序就是匹配
  // 优先级（与哈士奇-幼犬 / 萨摩耶-幼犬同型）。
  // ⚠ 裸名写法**不再**挂在本项上：成年档 2026-10-10 到位后，'高加索犬' 已经是它自己的
  // 目录名，老数据 / 识别给出的「高加索 / 高加索牧羊犬 / 高加索山犬」也在成年那一项上
  // 归一（见下一条的 `legacyNames`）。本项只留带「幼」的写法。
  PetBreedOption(
    PetBreedSpecies.dog,
    '高加索犬-幼犬',
    englishName: 'Caucasian Shepherd Puppy',
    aliases: [
      '高加索犬幼犬',
      '高加索幼犬',
      '幼年高加索',
      '幼犬高加索',
      '小高加索',
      'caucasian shepherd puppy',
      'caucasian puppy',
      'puppy caucasian',
    ],
    avatar: '${PetAssets.breedAvatarDir}caucasian-shepherd-puppy.png',
    adultBreed: '高加索犬',
  ),
  // 2026-10-10 交付的**成年档 = 该犬种的默认形象**（源片 `~/moren/assest/dog/高加索/*.mp4`，
  // 8 支源片 → 10 份素材）：裸名「高加索犬」走注册表 `caucasianShepherdIdleAnimation`
  // （`breedId = caucasian_shepherd`，**不带**年龄档必备词），带「幼」的走上面那条幼犬项。
  // 目录项从「其它常见犬种」一组挪到这里，名字与注册表关键词对齐（这是本文件唯一的硬约束，
  // 见文件头）。
  //
  // ⚠ `legacyNames` 放的是**改名前 / 识别给出的裸名写法**：此前高加索犬只交付过幼犬档，
  // 「高加索犬 / 高加索 / 高加索牧羊犬 / 高加索山犬」都被归一成幼犬那一项；成年档到位后
  // 这些写法一律归到**成年**（默认形象）。「高加索犬」现在是本项自己的 `name`，所以不必
  // 重复列进 legacyNames。
  PetBreedOption(
    PetBreedSpecies.dog,
    '高加索犬',
    englishName: 'Caucasian Shepherd Dog',
    aliases: [
      '高加索',
      '高加索牧羊犬',
      '高加索山犬',
      'caucasian shepherd',
      'caucasian shepherd dog',
      'caucasian ovcharka',
      'ovcharka',
    ],
    legacyNames: ['高加索', '高加索牧羊犬', '高加索山犬'],
    avatar: '${PetAssets.breedAvatarDir}caucasian-shepherd.png',
  ),

  // 2026-10-10 交付的**新品种「马尔济斯」**（白色，源片 `~/moren/assest/dog/马尔济斯/*.mp4`，
  // 8 支源片 → 10 份素材）。该犬种在现实标准里只有**白色**一套形象，本批交付的也是该犬种
  // 当前**唯一**一套，所以品种词直接进注册表 `keywords`
  // （[petIdleAnimations] 的 `malteseIdleAnimation`），**不带毛色 / 年龄档必备词**——
  // 识别 / 建档文案写成「马尔济斯」「马尔济斯犬」「Maltese」都命中同一套素材
  // （与沙皮犬 / 牛头梗 / 昆明犬 / 高加索犬同型）。目录项从「其它常见犬种」一组挪到这里，
  // 名字与注册表关键词对齐（这是本文件唯一的硬约束，见文件头）；将来补毛色 / 年龄变体时
  // 要另起目录项 + 注册表规格，并把那些变体排在本支之前。
  PetBreedOption(
    PetBreedSpecies.dog,
    '马尔济斯犬',
    englishName: 'Maltese',
    aliases: ['马尔济斯', 'maltese', 'maltese dog'],
    avatar: '${PetAssets.breedAvatarDir}maltese.png',
  ),

  // 「藏獒犬-幼犬」＝**藏獒的年龄档变体**（`adultBreed: '藏獒'`）：条目与幼年头像
  // 2026-10-10 随 23 张幼犬头像入包，**品种专属形象 2026-10-19 补齐**（来源是幼犬批次
  // `~/moren/assest/dog/幼犬/藏獒/*.mp4`，注册表 `tibetanMastiffPuppyIdleAnimation`，
  // `breedId` = `tibetan_mastiff_puppy`，靠年龄档必备词「幼犬 / 幼 / puppy / pup」与
  // 成年那一支分流）。在此之前该犬种只有成年一套形象，两支的立绘一模一样（用户口径
  // 报的就是这一条）；注册表里幼犬这一支**排在成年之前**（列表顺序即匹配优先级）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '藏獒犬-幼犬',
    englishName: 'Tibetan Mastiff Puppy',
    aliases: ['藏獒犬幼犬', '幼犬藏獒犬', '幼年藏獒', '小藏獒', '藏獒幼犬', 'tibetan mastiff puppy'],
    avatar: '${PetAssets.breedAvatarDir}tibetan-mastiff-puppy.png',
    adultBreed: '藏獒',
  ),

  // 2026-10-09 交付的**新品种「藏獒」**（源片 `~/moren/assest/dog/藏獒/*.mp4`，
  // 8 支源片 → 10 份素材）。该犬种在现实标准里有狮头 / 虎头两种被毛与黑 / 铁包金 /
  // 红棕等多套毛色，本批交付的是**黑背 + 金爪的铁包金**这一套（= 该犬种的**成年档
  // 默认形象**，`tibetanMastiffIdleAnimation`）。本犬种此前**不在品种目录里**（只能在
  // 识别文案里出现、落通用狗），本次随专属素材一并补上这条目录项，名字与注册表关键词
  // 对齐（这是本文件唯一的硬约束，见文件头）。
  //
  // ⚠ 2026-10-19 起该犬种有**成年 + 幼犬两套形象**：带年龄档的写法（「藏獒犬-幼犬」
  // 「幼年藏獒」…）命中上一项，本项只接不带「幼」的写法——注册表里幼犬那一支带了
  // 年龄档必备词组并排在成年之前，两支是 AND 条件分流。将来补狮头 / 其它毛色素材时
  // 要另起目录项 + 注册表规格，并把那些变体排在本支之前。
  PetBreedOption(
    PetBreedSpecies.dog,
    '藏獒',
    englishName: 'Tibetan Mastiff',
    aliases: [
      '藏獒犬',
      '西藏獒犬',
      '西藏藏獒',
      'tibetan mastiff',
      'tibetan',
      'mastiff',
      'do-khyi',
    ],
    // 远程目录把这一项叫「藏獒犬」：落库名按接口契约固定为「藏獒」（见
    // `docs/后端接口契约修改.md`），旧写法归一到本项。
    legacyNames: ['藏獒犬'],
    avatar: '${PetAssets.breedAvatarDir}tibetan-mastiff.png',
  ),
  // 西高地白梗：品种专属待机形象 2026-10-12 已入包（注册表关键词覆盖「西高地白梗 /
  // 西高地 / West Highland White Terrier」），头像 2026-10-13 按同批美术口径补进
  // `breeds/`；目录项按本文件的排序口径挪进「有专属素材」这一组（此前它挂在下面的
  // 「其它常见犬种」里，虽然素材早就到位）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '西高地白梗',
    englishName: 'West Highland White Terrier',
    aliases: ['西高地'],
    avatar: '${PetAssets.breedAvatarDir}west-highland-white-terrier.png',
  ),
  // 大麦町犬（斑点狗）：品种专属待机形象 2026-10-15 交付（注册表关键词覆盖
  // 「大麦町 / 大麦町犬 / 斑点狗 / `dalmatian`」，见 `pet_idle_animations.dart` 的
  // `dalmatianIdleAnimation`；素材只走云端，本地文件在
  // `assets/pet_cloud_only/dalmatian/`），头像早就按同批美术口径在 `breeds/` 里；
  // 目录项按本文件的排序口径挪进「有专属素材」这一组（此前它挂在下面的
  // 「其它常见犬种」里，虽然素材已到位）。
  // 识别 / 旧落库写法：`legacyNames` 这里**不填**——识别清单里那份叫法「斑点狗」与
  // 「斑点犬」「黑白斑点犬」「斑点」等自由文案统一由 [petBreedOptionFor] 的**「斑点」
  // 特征词特例**收口（用户口径 2026-10-17：看到「斑点」两字就落到大麦町犬），
  // 逐字表列不全这些写法；[aliases] 里的「斑点狗 / dalmatian」只参与搜索。
  PetBreedOption(
    PetBreedSpecies.dog,
    '大麦町犬',
    englishName: 'Dalmatian',
    aliases: ['斑点狗', 'dalmatian'],
    avatar: '${PetAssets.breedAvatarDir}dalmatian.png',
  ),
  // 喜乐蒂牧羊犬-三色（黑白棕）：品种专属待机形象 **2026-10-16 交付**（注册表关键词覆盖
  // 「喜乐蒂 / 喜乐蒂犬 / 喜乐蒂牧羊犬 / `shetland` / `shetland sheepdog` / `sheltie`」+
  // 毛色必备词组「黑+棕 / 三色 / `tricolor`」，见 `pet_idle_animations.dart` 的
  // `shetlandSheepdogTricolorIdleAnimation`；素材只走云端，本地文件在
  // `assets/pet_cloud_only/shetland_sheepdog_tricolor/`），头像早就在 `breeds/` 里；
  // 目录项按本文件的排序口径挪进「有专属素材」这一组（此前它挂在下面的
  // 「其它常见犬种」里，虽然素材已到位）。⚠ 同犬种的**裸名「喜乐蒂牧羊犬」与「-陨石」
  // 两档仍在下面那一组**（它们各自的素材不在本轮交付范围）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '喜乐蒂牧羊犬-三色',
    englishName: 'Tricolor Shetland Sheepdog',
    hairColor: '三色',
    hairColorEnglish: 'Tricolor',
    avatar: '${PetAssets.breedAvatarDir}shetland-sheepdog-tricolor.png',
  ),
  // 中国细犬（2026-10-29 交付专属帧动画后，按本文件的排序口径挪进「有专属素材」这一组；
  // 字段 / 头像 / 落库名一字未改 —— 注册表那一支的关键词就是「中国细犬 / 细犬 /
  // chinese xigou / xigou」，与本项的 `name` / `aliases` 对齐）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '中国细犬',
    englishName: 'Chinese Xigou',
    aliases: ['细犬', 'xigou', 'chinese xigou'],
    avatar: '${PetAssets.breedAvatarDir}chinese-xigou.png',
  ),
  // 京巴（北京犬，2026-10-29 交付专属帧动画后，按本文件的排序口径挪进「有专属素材」
  // 这一组；字段 / 头像 / 落库名一字未改 —— 注册表那一支的关键词就是「京巴 / 北京犬 /
  // pekingese」，与本项的 `name` / `aliases` 对齐）。别名「京巴」与英文名
  // `Pekingese` 都靠注册表的 `contains` 覆盖。
  PetBreedOption(
    PetBreedSpecies.dog,
    '北京犬',
    englishName: 'Pekingese',
    aliases: ['京巴', '京巴犬', 'pekingese'],
    avatar: '${PetAssets.breedAvatarDir}pekingese.png',
  ),

  // —— 其它常见犬种（没有专属素材，落通用狗）——
  // 2026-10-17 用户口径：「选择品种界面把**秋田犬**删掉，然后在**柴犬**后面加一个中文描述，
  // 变成『柴犬/秋田犬』，只改变中文描述」。所以这一组里的 `秋田犬` 条目**不在了**（它没有
  // 专属素材、也没有专属头像，一直落通用犬），改由下一项柴犬的
  // [PetBreedOption.chineseDisplayName] 在中文界面里写成「柴犬/秋田犬」——**只改中文展示**：
  // 落库值仍是 `柴犬`、英文名仍是 `Shiba Inu`、别名 / 头像 / 帧动画命中全都不动。
  // 2026-12-02 用户口径（逐字）：「秋田犬就是柴犬」——`秋田犬` / `秋田` 已进本项的
  // `aliases` / `legacyNames`，识别与老数据都归一到 `柴犬`，不再原样透出。
  PetBreedOption(
    PetBreedSpecies.dog,
    '柴犬',
    englishName: 'Shiba Inu',
    // 中文界面这一行读成「柴犬/秋田犬」——秋田犬已经没有独立条目，这一句是它唯一还能被
    // 用户认出来的地方。展示名同时进了搜索文本（`_searchHaystacks`），所以敲「秋田」也能
    // 搜到这一行；落库值仍是 `柴犬`。
    chineseDisplayName: '柴犬/秋田犬',
    // 用户口径 2026-12-02：「秋田犬就是柴犬」——识别 / 服务端 / 老数据里的「秋田犬」「秋田」
    // 都归一到本项；`秋田犬` 同时进 legacyNames，老落库值也能被 `petBreedOptionFor` 认出。
    aliases: ['柴', 'shiba', '秋田犬', '秋田'],
    legacyNames: ['秋田犬'],
    avatar: '${PetAssets.breedAvatarDir}shiba-inu.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '柴犬-胡麻',
    englishName: 'Sesame Shiba Inu',
    hairColor: '胡麻',
    hairColorEnglish: 'Sesame',
    avatar: '${PetAssets.breedAvatarDir}shiba-inu-sesame.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '柴犬-黑色',
    englishName: 'Black Shiba Inu',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    aliases: ['黑色柴犬', '黑柴', '柴犬-黑', '柴犬_黑色', 'black shiba', 'black shiba inu'],
    avatar: '${PetAssets.breedAvatarDir}shiba-inu-black.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '柴犬-白色',
    englishName: 'White Shiba Inu',
    hairColor: '白色',
    hairColorEnglish: 'White',
    aliases: ['白色柴犬', '白柴', '柴犬-白', '柴犬_白色', 'white shiba', 'white shiba inu'],
    avatar: '${PetAssets.breedAvatarDir}shiba-inu-white.png',
  ),
  // 2026-10-15 交付的**同犬种的年龄档形象「幼犬 · 黄色」**：柴犬这一族已经有赤柴（裸名）/
  // 黑色 / 白色三套毛色形象，这一支补的是**幼犬**（同一只柴犬幼犬，黄色 = 该犬种当前的
  // 默认毛色），分流的那个词是**年龄档**而不是毛色。名字里的「-幼犬-黄色」既是落库值
  // 也是命中依据——注册表那一支靠「柴犬 / 日本柴犬 / 柴 / `shiba`（`shiba inu`）」+
  // 必备词「幼犬 / 幼 / puppy / pup」命中（见 `pet_idle_animations.dart` 的
  // `shibaPuppyYellowIdleAnimation`），别名只参与搜索；不带「幼」的「柴犬」照旧走赤柴
  // 那一支，带「黑」/「白」的走黑色 / 白色那两支。
  // ⚠ 注册表里这一支排在柴犬那三支之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  // ⚠ 英文展示名必须与成年那三支**不同**（目录守护用例断言英文名唯一），所以用
  // `Shiba Inu Puppy` 与「柴犬幼犬」这类带后缀的写法，不收「柴犬-幼犬」这种会与
  // 裸名柴犬同名的别名写法之外的短名。
  PetBreedOption(
    PetBreedSpecies.dog,
    '柴犬-幼犬-黄色',
    englishName: 'Shiba Inu Puppy',
    hairColor: '黄色',
    hairColorEnglish: 'Yellow',
    aliases: [
      '柴犬幼犬',
      '幼犬柴犬',
      '幼年柴犬',
      '小柴犬',
      '柴犬_幼犬',
      '柴犬_幼犬_黄色',
      'shiba puppy',
      'shiba inu puppy',
      'yellow shiba inu puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}shiba-inu-puppy-yellow.png',
    adultBreed: '柴犬',
  ),
  // 2026-10-16 交付的**同犬种的「年龄档 + 毛色档」双条件形象「幼犬 · 黑色」**：柴犬这一族
  // 已经有赤柴（裸名）/ 黑色 / 白色三套毛色形象与「幼犬 · 黄色」一套年龄档形象，这一支是
  // 两条链路的交集（同一只黑毛柴犬幼犬）。名字里的「-幼犬-黑色」既是落库值也是命中依据
  // ——注册表那一支靠「柴犬 / 日本柴犬 / 柴 / `shiba`（`shiba inu`）」+ 必备词
  // 「幼犬 / 幼 / puppy / pup」（年龄档）+ 毛色词组「黑 / `black`」（`colorKeywordGroups`）
  // 命中（见 `pet_idle_animations.dart` 的 `shibaPuppyBlackIdleAnimation`），别名只参与
  // 搜索；不带「幼」的「柴犬」照旧走赤柴那一支，只带「幼」的走「幼犬 · 黄色」那一支。
  // ⚠ 注册表里这一支排在**整个柴犬家族最前面**（黄色那一支只认年龄档，「柴犬-幼犬-黑色」
  // 会同时命中它，列表顺序就是匹配优先级）。
  // ⚠ 英文展示名必须与本族其它项**不同**（目录守护用例断言英文名唯一）。
  PetBreedOption(
    PetBreedSpecies.dog,
    '柴犬-幼犬-黑色',
    englishName: 'Black Shiba Inu Puppy',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    aliases: [
      '黑色柴犬幼犬',
      '幼年黑柴',
      '黑柴幼犬',
      '柴犬_幼犬_黑色',
      'black shiba puppy',
      'black shiba inu puppy',
    ],
    avatar: '${PetAssets.breedAvatarDir}shiba-inu-puppy-black.png',
    adultBreed: '柴犬-黑色',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '伯恩山犬',
    englishName: 'Bernese Mountain Dog',
    aliases: ['伯恩山'],
    avatar: '${PetAssets.breedAvatarDir}bernese-mountain-dog.png',
  ),
  // 2026-10-14 交付的**同犬种的第二套形象「幼犬」**：名字里的「-幼犬」既是落库值也是
  // 命中依据——注册表那一支靠「杜宾 / 杜宾犬 / 多伯曼 / doberman」+ 必备词
  // 「幼犬 / 幼 / puppy / pup」命中（见 `pet_idle_animations.dart` 的
  // `dobermanPuppyIdleAnimation`），别名只参与搜索；不带「幼」的「杜宾犬」照旧走成年
  // 那一套（`doberman`）。
  // ⚠ 注册表里这一支排在裸名杜宾犬之前——带「幼」的文案两支都命中，列表顺序就是匹配优先级。
  // ⚠ 英文展示名必须与成年那一项**不同**（`pet_breed_catalog_test.dart` 断言目录内
  // 英文名唯一），所以这里是 `Doberman Pinscher Puppy`；别名只补带后缀的写法
  // （「杜宾幼犬 / 小杜宾」），裸词「杜宾 / doberman」仍由成年那一项承担。
  PetBreedOption(
    PetBreedSpecies.dog,
    '杜宾犬-幼犬',
    englishName: 'Doberman Pinscher Puppy',
    aliases: [
      '杜宾幼犬',
      '幼年杜宾',
      '幼年杜宾犬',
      '小杜宾',
      '杜宾犬_幼犬',
      'doberman puppy',
      'puppy doberman',
    ],
    avatar: '${PetAssets.breedAvatarDir}doberman-puppy.png',
    adultBreed: '杜宾犬',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '杜宾犬',
    englishName: 'Doberman Pinscher',
    aliases: ['杜宾', 'doberman'],
    avatar: '${PetAssets.breedAvatarDir}doberman.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '圣伯纳犬',
    englishName: 'St. Bernard',
    aliases: ['圣伯纳'],
    avatar: '${PetAssets.breedAvatarDir}saint-bernard.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '古代英国牧羊犬',
    englishName: 'Old English Sheepdog',
    aliases: ['古牧', '古代牧羊犬'],
    avatar: '${PetAssets.breedAvatarDir}old-english-sheepdog.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '腊肠犬',
    englishName: 'Dachshund',
    aliases: ['腊肠'],
    avatar: '${PetAssets.breedAvatarDir}dachshund.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '腊肠犬-巧克力色',
    englishName: 'Chocolate Dachshund',
    hairColor: '巧克力色',
    hairColorEnglish: 'Chocolate',
    avatar: '${PetAssets.breedAvatarDir}dachshund-chocolate.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '腊肠犬-黑红色',
    englishName: 'Black and Red Dachshund',
    hairColor: '黑红色',
    hairColorEnglish: 'Black and red',
    avatar: '${PetAssets.breedAvatarDir}dachshund-black-red.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '比格犬',
    englishName: 'Beagle',
    aliases: ['米格鲁', 'beagle'],
    avatar: '${PetAssets.breedAvatarDir}beagle.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '西施犬',
    englishName: 'Shih Tzu',
    aliases: ['西施'],
    avatar: '${PetAssets.breedAvatarDir}shih-tzu.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '吉娃娃',
    englishName: 'Chihuahua',
    aliases: ['奇娃娃'],
    avatar: '${PetAssets.breedAvatarDir}chihuahua.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '吉娃娃-白色',
    englishName: 'White Chihuahua',
    hairColor: '白色',
    hairColorEnglish: 'White',
    avatar: '${PetAssets.breedAvatarDir}chihuahua-white.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '吉娃娃-黑白花',
    englishName: 'Black and White Chihuahua',
    hairColor: '黑白花',
    hairColorEnglish: 'Black and white pied',
    avatar: '${PetAssets.breedAvatarDir}chihuahua-black-white.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '喜乐蒂牧羊犬',
    englishName: 'Shetland Sheepdog',
    aliases: ['喜乐蒂', 'shetland'],
    avatar: '${PetAssets.breedAvatarDir}shetland-sheepdog.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '喜乐蒂牧羊犬-陨石',
    englishName: 'Merle Shetland Sheepdog',
    hairColor: '陨石色',
    hairColorEnglish: 'Merle',
    avatar: '${PetAssets.breedAvatarDir}shetland-sheepdog-merle.png',
  ),
  // 2026-10-17 用户口径：「美国恶霸犬」在品种选择界面里出现**两条**，把**头像不是美国恶霸犬
  // 头像**的那条删掉。删的是 2026-10-14 补品种专属帧动画（`americanBullyIdleAnimation`）时
  // 在同一份目录里另加的一条同名条目：它没有 `avatar`，[PetBreedOption.avatarAsset] 回退到
  // 通用犬 `pet-species-dog.png`，所以两行里只有它画的是别的狗。
  // 保留本条目：它一直是目录里的原始项，`avatar` 就是 2026-10-14 交付的
  // `breeds/american-bully.png`；被删条目的英文别名（`american bully` / `americanbully`）
  // 并到这里，搜索口径不变。
  // ⚠ 别名刻意**不含裸 `bull`**（注册表那边同样不收）：`contains` 语义下裸 `bull` 会把
  // 「牛头梗 / bull terrier」「法国斗牛犬 / french bulldog」一起捞出来。
  // 帧动画按名字命中 `american_bully`（`home/pet_idle_animations.dart` 的关键词表），
  // 与目录顺序、头像无关，删掉那条重复项不影响它播自己的素材。
  PetBreedOption(
    PetBreedSpecies.dog,
    '美国恶霸犬',
    englishName: 'American Bully',
    aliases: ['恶霸犬', 'american bully', 'americanbully'],
    avatar: '${PetAssets.breedAvatarDir}american-bully.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '高加索犬-奶白',
    englishName: 'Cream White Caucasian Shepherd Dog',
    hairColor: '奶白',
    hairColorEnglish: 'Cream white',
    avatar: '${PetAssets.breedAvatarDir}caucasian-shepherd-cream-white.png',
  ),
  PetBreedOption(
    PetBreedSpecies.dog,
    '中亚牧羊犬',
    englishName: 'Central Asian Shepherd Dog',
    aliases: ['中亚'],
    avatar: '${PetAssets.breedAvatarDir}central-asian-shepherd-dog.png',
  ),

  // —— 狗：2026-10-10 随头像目录新增的犬种（原来目录里没有、美术交了图）——
  PetBreedOption(
    PetBreedSpecies.dog,
    '比特犬',
    englishName: 'American Pit Bull Terrier',
    aliases: ['比特', 'pit bull', 'pitbull'],
    avatar: '${PetAssets.breedAvatarDir}pit-bull.png',
  ),

  // ---------- 猫（2026-10-12 重建；2026-10-13 每个品种补「幼猫」档） ----------
  //
  // 用户 2026-10-12 口径：旧的 18 条猫品种整体删除、旧的默认猫头像
  // （`assets/pet_app/pet-species-cat.png`）也从包内删掉；改为按美术这一批
  // **200×200 透明底**素材逐张建条目（文件名 → 品种名，「通用猫」只作兜底头像、
  // **不作为品种**）。中国常见的**裸名**品种（狸花猫 / 英国短毛猫 / 缅因猫 等）素材里
  // 没有对应图，按用户口径用**通用猫头像**（`cat-generic.png`）补上。
  //
  // 用户 2026-10-13 口径：按美术新交付的**幼猫**素材（35 张 200×200 透明底 = 34 个品种
  // + 通用猫）给猫补年龄档——**每个品种后面都会有一条「-幼猫」**，与成年条目**成对**出现
  // （`adultBreed` 双向指认，见 `petBreedPuppyNameFor` / `petBreedAdultNameFor`）：
  //   · 有专属幼猫素材的品种 → `xx-kitten.png`；
  //   · 没有专属图的裸名品种（中华田园猫 / 金吉拉猫 / 阿比西尼亚猫 / 狸花猫）→
  //     与「补充的品种统一使用通用猫头像」同一口径，落**幼年档的通用猫**
  //     `cat-generic-kitten.png`（成年档仍落 `cat-generic.png`）。
  //
  // 用户 2026-11-01 口径：**删掉 8 组「与别的条目共用同一张头像」的重复项**——每组的裸名
  // 与它的「-幼猫」成对删（`adultBreed` 不留半支）：原先补的「苏格兰折耳猫 / 俄罗斯蓝猫 /
  // 挪威森林猫 / 土耳其安哥拉猫」与两个毛色俗称「三花猫 / 橘白猫」（头像都落通用猫，
  // 后两者的名字还与「狸花猫-三花 / 狸花猫-橘白」的别名撞车），以及「美国短毛猫 /
  // 英国短毛猫」（头像分别与「美国短毛猫-虎斑猫」「英国短毛猫-银渐层」同图）。毛色变体
  // 照旧保留；「认不出毛色」的英短兜底从裸名改成**默认猫品种「英国短毛猫-银渐层」**
  // （见 `new_user_pet_creation_controller_notifier.dart`）。
  // 用户 2026-11-01 **第二轮**：再把「美国短毛猫-黄色」+ 它的「-幼猫」删掉——删前先把这两张
  // 头像**同步给「美国短毛猫-金虎斑」两支**（用户口径逐字：「黄色的头像同步给金虎斑，
  // 同步后把黄色删掉」），所以 `american-shorthair-yellow*.png` 仍留在包内、由金虎斑在用。
  //
  // 用户 2026-11-24 口径：**裸名「缅因猫」从品种列表里删掉**（与它的「-幼猫」成对删，
  // `adultBreed` 不留半支），缅因猫一族的**默认条目改成「缅因猫-银白」**；旧落库值 / 识别 /
  // 服务端文案里的裸名写法由那一支的 [PetBreedOption.legacyNames] 归一到它（头像与素材不丢）。
  // 详见目录里删掉那一处（「金吉拉猫-幼猫」之后的注释）。
  //
  // 「通用猫」只作**兜底头像**，**不作为品种**（用户口径 2026-10-12 / 2026-10-13 重申）。
  // 年龄档联动：品种选择页按当前年龄阶段收窄**只对猫生效**（狗保持全量目录，用户口径
  // 2026-10-13）——幼年只列 `-幼猫` 条目、成年只列非幼年条目；识别到「年幼」的猫也会把
  // 品种改写成 `xx-幼猫`（见 [breedWithAgeStage]）。
  //
  // 动画：**没有专属素材的猫一律走 [catDefaultIdleAnimation]**（通用猫素材，见
  // `home/pet_idle_animations.dart` 的物种兜底）；2026-10-13 起猫也可以逐个品种交付
  // 专属形象（英国短毛猫各毛色档 / 虎斑 / 金虎斑 / 黑猫 / 奶牛猫 / 布偶猫 / 无毛猫 /
  // 孟加拉豹猫 / **德文猫** …），有专属素材的那几条品种名必须能命中注册表关键词
  // （`petIdleAnimationFor` 的 `contains` 语义），否则会把有素材的品种漏成通用素材。
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫',
    englishName: 'Dragon Li',
    aliases: ['中华狸花猫', 'dragon li', 'lihua'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-幼猫',
    englishName: 'Dragon Li Kitten',
    aliases: ['狸花猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cat-generic-kitten.png',
    adultBreed: '狸花猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-三花',
    englishName: 'Tricolor Dragon Li',
    aliases: ['三花猫', '三花狸花猫', 'tricolor dragon li'],
    avatar: '${PetAssets.breedAvatarDir}dragon-li-tricolor.png',
    hairColor: '三花',
    hairColorEnglish: 'Tricolor',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-三花-幼猫',
    englishName: 'Tricolor Dragon Li Kitten',
    aliases: ['狸花猫三花幼猫'],
    avatar: '${PetAssets.breedAvatarDir}dragon-li-tricolor-kitten.png',
    hairColor: '三花',
    hairColorEnglish: 'Tricolor',
    adultBreed: '狸花猫-三花',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-橘白',
    englishName: 'Orange and White Dragon Li',
    aliases: ['橘白猫', '橘白狸花猫'],
    avatar: '${PetAssets.breedAvatarDir}dragon-li-orange-white.png',
    hairColor: '橘白',
    hairColorEnglish: 'Orange and White',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-橘白-幼猫',
    englishName: 'Orange and White Dragon Li Kitten',
    aliases: ['狸花猫橘白幼猫'],
    avatar: '${PetAssets.breedAvatarDir}dragon-li-orange-white-kitten.png',
    hairColor: '橘白',
    hairColorEnglish: 'Orange and White',
    adultBreed: '狸花猫-橘白',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-白脚',
    englishName: 'White-Pawed Dragon Li',
    aliases: ['白脚猫', '踏雪寻梅'],
    avatar: '${PetAssets.breedAvatarDir}dragon-li-white-paws.png',
    hairColor: '白脚',
    hairColorEnglish: 'White Paws',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '狸花猫-白脚-幼猫',
    englishName: 'White-Pawed Dragon Li Kitten',
    aliases: ['狸花猫白脚幼猫'],
    avatar: '${PetAssets.breedAvatarDir}dragon-li-white-paws-kitten.png',
    hairColor: '白脚',
    hairColorEnglish: 'White Paws',
    adultBreed: '狸花猫-白脚',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '奶牛猫',
    englishName: 'Tuxedo Cat',
    aliases: ['黑白花猫', '奶牛', 'tuxedo cat', 'cow cat'],
    avatar: '${PetAssets.breedAvatarDir}cow-cat.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '奶牛猫-幼猫',
    englishName: 'Tuxedo Cat Kitten',
    aliases: ['奶牛猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cow-cat-kitten.png',
    adultBreed: '奶牛猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '橘猫',
    englishName: 'Orange Tabby',
    aliases: ['橘子猫', '橘座', 'orange tabby', 'ginger cat'],
    avatar: '${PetAssets.breedAvatarDir}orange-cat.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '橘猫-幼猫',
    englishName: 'Orange Tabby Kitten',
    aliases: ['橘猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}orange-cat-kitten.png',
    adultBreed: '橘猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '玳瑁猫',
    englishName: 'Tortoiseshell Cat',
    aliases: ['玳瑁', 'tortoiseshell'],
    avatar: '${PetAssets.breedAvatarDir}tortoiseshell-cat.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '玳瑁猫-幼猫',
    englishName: 'Tortoiseshell Cat Kitten',
    aliases: ['玳瑁猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}tortoiseshell-cat-kitten.png',
    adultBreed: '玳瑁猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '黑猫',
    englishName: 'Black Cat',
    aliases: ['玄猫', 'black cat'],
    avatar: '${PetAssets.breedAvatarDir}black-cat.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '黑猫-幼猫',
    englishName: 'Black Cat Kitten',
    aliases: ['黑猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}black-cat-kitten.png',
    adultBreed: '黑猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '白猫',
    englishName: 'White Cat',
    aliases: ['white cat'],
    avatar: '${PetAssets.breedAvatarDir}white-cat.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '白猫-幼猫',
    englishName: 'White Cat Kitten',
    aliases: ['白猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}white-cat-kitten.png',
    adultBreed: '白猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '简州猫',
    englishName: 'Jianzhou Cat',
    aliases: ['四川简州猫', 'jianzhou cat'],
    avatar: '${PetAssets.breedAvatarDir}jianzhou-cat.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '简州猫-幼猫',
    englishName: 'Jianzhou Cat Kitten',
    aliases: ['简州猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}jianzhou-cat-kitten.png',
    adultBreed: '简州猫',
  ),
  // 2026-10-29 用户口径：**整支删除「山东狮子猫」**（成年 + 幼猫）——头像与选择项都不再
  // 提供，两枚头像文件也已从 `assets/pet_app/breeds/` 删除。老档案里若仍写着这个品种值，
  // 展示照旧显示品种名、头像回落通用猫；喂养 / 百科 / 品种指南按品种名登记的数据保留，
  // 避免已有宠物突然失去资料。
  PetBreedOption(
    PetBreedSpecies.cat,
    '中华田园猫',
    englishName: 'Chinese Domestic Cat',
    aliases: ['田园猫', '土猫', 'chinese domestic cat'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '中华田园猫-幼猫',
    englishName: 'Chinese Domestic Cat Kitten',
    aliases: ['中华田园猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cat-generic-kitten.png',
    adultBreed: '中华田园猫',
  ),
  // 英国短毛猫（用户口径 2026-10-13）：毛色变体的落库名统一成「英国短毛猫-<毛色>」，
  // 与「狸花猫-三花」「美国短毛猫-虎斑猫」同型——一眼看出是同猫种的毛色档，
  // 与列表里其它猫品种（加菲猫 / 布偶猫…）也不再混在一起。
  // ⚠ **裸名「英国短毛猫」与它的「-幼猫」已于 2026-11-01 按用户口径删除**：头像
  // `british-shorthair-silver.png` / `-kitten.png` 与下面的「-银渐层」两支**逐像素同图**，
  // 在列表里是重复项。原来裸名承担的「认不出毛色时的兜底」改由建档页的**默认猫品种**
  // 「英国短毛猫-银渐层」承担（`new_user_pet_creation_controller_notifier.dart` 的
  // `_defaultCatBreed`），落库后在选择器里也有对应那一行可打勾。
  // 旧写法（蓝猫 / 蓝白猫 / 金渐层 / 银渐层 / 银点猫…）一律进各支自己的
  // [PetBreedOption.legacyNames]，老数据仍能归一 / 打勾。
  // ⚠ 幼年档跟着成年档改名（`adultBreed` 双向配对）：是「英国短毛猫-蓝猫-幼猫」这种写法，
  // 不再是「蓝猫-幼猫」。
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-蓝猫',
    englishName: 'British Shorthair - Blue',
    aliases: ['英短蓝猫', '蓝猫', '蓝胖子', 'british blue', 'blue british shorthair'],
    legacyNames: ['英国蓝猫', '蓝猫'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-blue.png',
    hairColor: '蓝猫',
    hairColorEnglish: 'Blue',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-蓝猫-幼猫',
    englishName: 'British Shorthair - Blue Kitten',
    aliases: ['英国短毛猫蓝猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-blue-kitten.png',
    hairColor: '蓝猫',
    hairColorEnglish: 'Blue',
    adultBreed: '英国短毛猫-蓝猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-蓝白',
    englishName: 'British Shorthair - Blue and White',
    aliases: [
      '英短蓝白',
      '蓝白',
      '蓝白猫',
      'blue and white',
      'blue and white british shorthair',
    ],
    legacyNames: ['蓝白猫', '蓝白'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-blue-white.png',
    hairColor: '蓝白',
    hairColorEnglish: 'Blue and White',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-蓝白-幼猫',
    englishName: 'British Shorthair - Blue and White Kitten',
    aliases: ['英国短毛猫蓝白幼猫'],
    avatar:
        '${PetAssets.breedAvatarDir}british-shorthair-blue-white-kitten.png',
    hairColor: '蓝白',
    hairColorEnglish: 'Blue and White',
    adultBreed: '英国短毛猫-蓝白',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-金渐层',
    englishName: 'British Shorthair - Golden Shaded',
    aliases: [
      '英短金渐层',
      '金渐层',
      '金渐层猫',
      'golden shaded',
      'golden shaded british shorthair',
    ],
    legacyNames: ['金渐层', '英短金渐层'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-golden.png',
    hairColor: '金渐层',
    hairColorEnglish: 'Golden Shaded',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-金渐层-幼猫',
    englishName: 'British Shorthair - Golden Shaded Kitten',
    aliases: ['英国短毛猫金渐层幼猫'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-golden-kitten.png',
    hairColor: '金渐层',
    hairColorEnglish: 'Golden Shaded',
    adultBreed: '英国短毛猫-金渐层',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-银渐层',
    englishName: 'British Shorthair - Silver Shaded',
    aliases: [
      '英国短毛猫',
      '英短银渐层',
      '银渐层',
      '银渐层猫',
      'silver shaded',
      'silver shaded british shorthair',
    ],
    legacyNames: ['银渐层', '英短银渐层'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-silver.png',
    hairColor: '银渐层',
    hairColorEnglish: 'Silver Shaded',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-银渐层-幼猫',
    englishName: 'British Shorthair - Silver Shaded Kitten',
    aliases: ['英国短毛猫银渐层幼猫'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-silver-kitten.png',
    hairColor: '银渐层',
    hairColorEnglish: 'Silver Shaded',
    adultBreed: '英国短毛猫-银渐层',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-蓝金渐层',
    englishName: 'British Shorthair - Blue Golden Shaded',
    aliases: [
      '英短蓝金渐层',
      '蓝金渐层',
      '蓝金渐层猫',
      'blue golden shaded',
      'blue golden shaded british shorthair',
    ],
    legacyNames: ['蓝金渐层', '英短蓝金渐层'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-blue-golden.png',
    hairColor: '蓝金渐层',
    hairColorEnglish: 'Blue Golden Shaded',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-蓝金渐层-幼猫',
    englishName: 'British Shorthair - Blue Golden Shaded Kitten',
    aliases: ['英国短毛猫蓝金渐层幼猫'],
    avatar:
        '${PetAssets.breedAvatarDir}british-shorthair-blue-golden-kitten.png',
    hairColor: '蓝金渐层',
    hairColorEnglish: 'Blue Golden Shaded',
    adultBreed: '英国短毛猫-蓝金渐层',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-紫金渐层',
    // 2026-10 权威性审计：CFA 英短标准里该色名是 LILAC GOLDEN（淡紫金），没有 Purple 这一色名。
    englishName: 'British Shorthair - Lilac Golden Shaded',
    aliases: [
      '英短紫金渐层',
      '紫金渐层',
      '紫金渐层猫',
      'purple golden shaded',
      'purple golden shaded british shorthair',
    ],
    legacyNames: ['紫金渐层', '英短紫金渐层'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-purple-golden.png',
    hairColor: '紫金渐层',
    hairColorEnglish: 'Lilac Golden Shaded',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-紫金渐层-幼猫',
    englishName: 'British Shorthair - Lilac Golden Shaded Kitten',
    aliases: ['英国短毛猫紫金渐层幼猫'],
    avatar:
        '${PetAssets.breedAvatarDir}british-shorthair-purple-golden-kitten.png',
    hairColor: '紫金渐层',
    hairColorEnglish: 'Lilac Golden Shaded',
    adultBreed: '英国短毛猫-紫金渐层',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-银点',
    englishName: 'British Shorthair - Silver Point',
    aliases: [
      '英短银点',
      '银点',
      '银点猫',
      'silver point',
      'silver point british shorthair',
    ],
    legacyNames: ['银点猫', '银点', '英短银点'],
    avatar: '${PetAssets.breedAvatarDir}british-shorthair-silver-point.png',
    hairColor: '银点',
    hairColorEnglish: 'Silver Point',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '英国短毛猫-银点-幼猫',
    englishName: 'British Shorthair - Silver Point Kitten',
    aliases: ['英国短毛猫银点幼猫'],
    avatar:
        '${PetAssets.breedAvatarDir}british-shorthair-silver-point-kitten.png',
    hairColor: '银点',
    hairColorEnglish: 'Silver Point',
    adultBreed: '英国短毛猫-银点',
  ),
  // ⚠ 2026-11-01 用户口径：这一族删掉两组**重复项**——
  //   · 裸名「美国短毛猫」+ 它的「-幼猫」：头像 `american-shorthair.png` /
  //     `american-shorthair-kitten.png` 与下面的「-虎斑猫」两支**逐像素同图**；
  //   · 「美国短毛猫-黄色」+ 它的「-幼猫」：头像**先同步给「-金虎斑」两支、再删这一档**
  //     （用户口径 2026-11-01 第二轮）。
  // 所以 `american-shorthair-yellow.png` / `american-shorthair-yellow-kitten.png` **仍留在
  // 包内**、由「-金虎斑」两支在用（**沿用别的档那张图**是本目录的既有处置：毛色档没有专属
  // 美术头像时就复用现成的那张，文件名保持美术交付时的原样）；「-虎斑猫」两支照旧用猫种
  // 主图 `american-shorthair.png` / `american-shorthair-kitten.png`。
  // 2026-10-13 交付**虎斑**这一套毛色形象（源片 `~/moren/assest/cat/虎斑猫/`）：
  // 落库名与「美国短毛猫-金虎斑」「狸花猫-三花」同型（猫种前缀 + 毛色段），宠物卡靠
  // `americanShorthairTabbyIdleAnimation` 的关键词命中；头像用猫种主图
  // `american-shorthair.png`（银虎斑那张，裸名删后只剩本档在用）。
  PetBreedOption(
    PetBreedSpecies.cat,
    '美国短毛猫-虎斑猫',
    englishName: 'Tabby American Shorthair',
    aliases: ['美国短毛猫', '美短虎斑', '虎斑美短', 'tabby american shorthair'],
    hairColor: '虎斑猫',
    hairColorEnglish: 'Tabby',
    avatar: '${PetAssets.breedAvatarDir}american-shorthair.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '美国短毛猫-虎斑猫-幼猫',
    englishName: 'Tabby American Shorthair Kitten',
    aliases: ['美国短毛猫虎斑猫幼猫', '美短虎斑幼猫'],
    avatar: '${PetAssets.breedAvatarDir}american-shorthair-kitten.png',
    hairColor: '虎斑猫',
    hairColorEnglish: 'Tabby',
    adultBreed: '美国短毛猫-虎斑猫',
  ),
  // 2026-10-13 交付**金虎斑**这一套毛色形象（源片 `~/moren/assest/cat/虎斑猫-金虎斑/`）：
  // 落库名与「美国短毛猫-虎斑猫」「狸花猫-三花」同型（猫种前缀 + 毛色段），宠物卡靠
  // `americanShorthairGoldenTabbyIdleAnimation` 的关键词命中；头像是 2026-11-01 按用户口径
  // **从「美国短毛猫-黄色」同步过来的** `american-shorthair-yellow.png` /
  // `american-shorthair-yellow-kitten.png`（那一档同步完即删，见上面那段删除说明）。
  PetBreedOption(
    PetBreedSpecies.cat,
    '美国短毛猫-金虎斑',
    englishName: 'Golden Tabby American Shorthair',
    aliases: ['美国短毛猫-黄色', '美短金虎斑', '金虎斑', 'golden tabby american shorthair'],
    hairColor: '金虎斑',
    hairColorEnglish: 'Golden Tabby',
    avatar: '${PetAssets.breedAvatarDir}american-shorthair-yellow.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '美国短毛猫-金虎斑-幼猫',
    englishName: 'Golden Tabby American Shorthair Kitten',
    aliases: ['美国短毛猫金虎斑幼猫'],
    avatar: '${PetAssets.breedAvatarDir}american-shorthair-yellow-kitten.png',
    hairColor: '金虎斑',
    hairColorEnglish: 'Golden Tabby',
    adultBreed: '美国短毛猫-金虎斑',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '起司猫-灰白',
    englishName: 'Gray and White Cheese Cat',
    aliases: ['起司猫', '美短起司', '灰白起司'],
    avatar: '${PetAssets.breedAvatarDir}cheese-cat-gray-white.png',
    hairColor: '灰白',
    hairColorEnglish: 'Gray and White',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '起司猫-灰白-幼猫',
    englishName: 'Gray and White Cheese Cat Kitten',
    aliases: ['起司猫灰白幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cheese-cat-gray-white-kitten.png',
    hairColor: '灰白',
    hairColorEnglish: 'Gray and White',
    adultBreed: '起司猫-灰白',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '起司猫-黑白',
    englishName: 'Black and White Cheese Cat',
    aliases: ['黑白起司'],
    avatar: '${PetAssets.breedAvatarDir}cheese-cat-black-white.png',
    hairColor: '黑白',
    hairColorEnglish: 'Black and White',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '起司猫-黑白-幼猫',
    englishName: 'Black and White Cheese Cat Kitten',
    aliases: ['起司猫黑白幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cheese-cat-black-white-kitten.png',
    hairColor: '黑白',
    hairColorEnglish: 'Black and White',
    adultBreed: '起司猫-黑白',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '布偶猫',
    englishName: 'Ragdoll',
    aliases: ['布偶', 'ragdoll'],
    avatar: '${PetAssets.breedAvatarDir}ragdoll.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '布偶猫-幼猫',
    englishName: 'Ragdoll Kitten',
    aliases: ['布偶猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}ragdoll-kitten.png',
    adultBreed: '布偶猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '暹罗猫',
    englishName: 'Siamese',
    aliases: ['暹罗', 'siamese'],
    avatar: '${PetAssets.breedAvatarDir}siamese.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '暹罗猫-幼猫',
    englishName: 'Siamese Kitten',
    aliases: ['暹罗猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}siamese-kitten.png',
    adultBreed: '暹罗猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '波斯猫',
    englishName: 'Persian',
    aliases: ['波斯', 'persian'],
    avatar: '${PetAssets.breedAvatarDir}persian.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '波斯猫-幼猫',
    englishName: 'Persian Kitten',
    aliases: ['波斯猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}persian-kitten.png',
    adultBreed: '波斯猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '金吉拉猫',
    englishName: 'Chinchilla',
    aliases: ['金吉拉', 'chinchilla'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '金吉拉猫-幼猫',
    englishName: 'Chinchilla Kitten',
    aliases: ['金吉拉猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cat-generic-kitten.png',
    adultBreed: '金吉拉猫',
  ),
  // 2026-11-24 用户口径：**裸名「缅因猫」从品种列表里删掉**（与它的「-幼猫」成对删，
  // `adultBreed` 不留半支），缅因猫一族的**默认条目改成「缅因猫-银白」**——裸名那一支既没有
  // 专属头像（落通用猫）也没有专属素材（注册表里缅因猫的关键词只认带毛色的写法，裸名照旧落
  // 通用猫），删掉后「缅因猫」这一写法不再作为可选项。
  // 旧落库值 / 识别 / 服务端文案里的裸名写法（「缅因猫」「缅因」「mainecoon」「Maine Coon」）
  // 由「缅因猫-银白」那一支的 [PetBreedOption.legacyNames] 归一到它，`缅因猫-幼猫` 同理归一到
  // 「缅因猫-银白-幼猫」（再由 [petBreedCanonicalName] 归到成年那一条，与其它猫的年龄档口径
  // 一致）：不补这一步 `petBreedOptionFor` 认不出旧值，立绘身份块头像会退回**通用猫**兜底。
  // 旧写法同时留在那一支的 [aliases] 里，搜索「缅因」「mainecoon」照样把这一族列全。
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-三花',
    englishName: 'Tricolor Maine Coon',
    aliases: ['三花缅因'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-tricolor.png',
    hairColor: '三花',
    hairColorEnglish: 'Tricolor',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-三花-幼猫',
    englishName: 'Tricolor Maine Coon Kitten',
    aliases: ['缅因猫三花幼猫'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-tricolor-kitten.png',
    hairColor: '三花',
    hairColorEnglish: 'Tricolor',
    adultBreed: '缅因猫-三花',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-橘色',
    englishName: 'Orange Maine Coon',
    aliases: ['橘色缅因'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-orange.png',
    hairColor: '橘色',
    hairColorEnglish: 'Orange',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-橘色-幼猫',
    englishName: 'Orange Maine Coon Kitten',
    aliases: ['缅因猫橘色幼猫'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-orange-kitten.png',
    hairColor: '橘色',
    hairColorEnglish: 'Orange',
    adultBreed: '缅因猫-橘色',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-白色',
    englishName: 'White Maine Coon',
    aliases: ['白色缅因'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-white.png',
    hairColor: '白色',
    hairColorEnglish: 'White',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-白色-幼猫',
    englishName: 'White Maine Coon Kitten',
    aliases: ['缅因猫白色幼猫'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-white-kitten.png',
    hairColor: '白色',
    hairColorEnglish: 'White',
    adultBreed: '缅因猫-白色',
  ),
  // ⚠ 本项同时是缅因猫一族的**默认条目**（用户口径 2026-11-24：裸名「缅因猫」已从目录删掉，
  // 见上面那一段注释）：裸名写法由 [legacyNames] 归一到本项。
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-银白',
    englishName: 'Silver and White Maine Coon',
    aliases: ['银白缅因', '缅因', 'mainecoon', 'maine coon'],
    legacyNames: ['缅因猫', '缅因', 'mainecoon', 'maine coon', 'Maine Coon'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-silver-white.png',
    hairColor: '银白',
    hairColorEnglish: 'Silver and White',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-银白-幼猫',
    englishName: 'Silver and White Maine Coon Kitten',
    aliases: ['缅因猫银白幼猫', '缅因猫幼猫'],
    legacyNames: ['缅因猫-幼猫', '缅因猫幼猫', 'mainecoon kitten', 'Maine Coon Kitten'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-silver-white-kitten.png',
    hairColor: '银白',
    hairColorEnglish: 'Silver and White',
    adultBreed: '缅因猫-银白',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-黑色',
    englishName: 'Black Maine Coon',
    aliases: ['黑色缅因'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-black.png',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '缅因猫-黑色-幼猫',
    englishName: 'Black Maine Coon Kitten',
    aliases: ['缅因猫黑色幼猫'],
    avatar: '${PetAssets.breedAvatarDir}maine-coon-black-kitten.png',
    hairColor: '黑色',
    hairColorEnglish: 'Black',
    adultBreed: '缅因猫-黑色',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '加菲猫',
    englishName: 'Exotic Shorthair',
    aliases: ['异国短毛猫', '加菲', 'exotic shorthair'],
    avatar: '${PetAssets.breedAvatarDir}exotic-shorthair.png',
    legacyNames: ['异国短毛猫'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '加菲猫-幼猫',
    englishName: 'Exotic Shorthair Kitten',
    aliases: ['加菲猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}exotic-shorthair-kitten.png',
    adultBreed: '加菲猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '孟加拉豹猫',
    englishName: 'Bengal',
    aliases: ['豹猫', 'bengal'],
    avatar: '${PetAssets.breedAvatarDir}bengal.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '孟加拉豹猫-幼猫',
    englishName: 'Bengal Kitten',
    aliases: ['孟加拉豹猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}bengal-kitten.png',
    adultBreed: '孟加拉豹猫',
  ),
  // 2026-10-13 用户口径：宠物卡新增**「德文猫-黑白」的品种默认形象**，目录里补上这一档
  // 毛色变体（此前没有，裸名「德文猫」也还没有毛色档）。它与下面那条裸名「德文猫」是
  // **同一猫种的两个毛色档**（与「起司猫-黑白 / 起司猫-灰白」「缅因猫-银白 / 白色 /
  // 黑色 / 三花」「英国短毛猫-XX」同一型）：裸名照旧走 `devonRexIdleAnimation`（成年
  // 德文猫素材），带「黑白」的写法走 `devonRexBlackWhiteIdleAnimation`。
  // ⚠ **毛色档必须排在裸名之前**：注册表是 `contains` 匹配，目录名「德文猫-黑白」里含
  // 完整的「德文猫」，带「黑白」的文案两支都命中，列表顺序即优先级（见
  // `pet_idle_animations.dart` 的 `petIdleAnimations`）。
  // ⚠ `avatar` 落**专属色号图** `devon-rex-black-white.png`：本轮（2026-10-14）美术交付了
  // 这一档的成年黑白图，原先「同品种缺色号图就落主图」（`devon-rex.png`，与「泰迪犬-灰色」
  // 补图前同一处置）的兜底随之结束；下面那条「德文猫-黑白-幼猫」仍落同品种幼猫主图
  // `devon-rex-kitten.png`，专属幼猫图交付后把那一条改到
  // `devon-rex-black-white-kitten.png` 即可、其余不动。
  // 合并记录：本档在 2026-10-13 的远程分支与 2026-10-14 的本地分支各加过一次
  // （分别落主图 / 专属图），两边合并时收敛成**这一条**（取专属图，`aliases` 取并集），
  // 位置仍在裸名「德文猫」之前——毛色档优先级由列表顺序决定，见上面的 `contains` 说明。
  PetBreedOption(
    PetBreedSpecies.cat,
    '德文猫-黑白',
    englishName: 'Black and White Devon Rex',
    aliases: ['黑白德文猫', '德文猫黑白'],
    avatar: '${PetAssets.breedAvatarDir}devon-rex-black-white.png',
    hairColor: '黑白',
    hairColorEnglish: 'Black and White',
  ),
  // 2026-10-13 用户口径：宠物卡新增**「德文猫-黑白-幼猫」的品种默认形象**，目录里补上
  // 这一档**「毛色 × 年龄」组合条目**（与「起司猫-黑白-幼猫」「缅因猫-银白-幼猫」
  // 同一型）：`adultBreed` 指回上面那条成年「德文猫-黑白」（**成对出现、不留半支**，
  // 见 [petBreedPuppyNameFor] / [petBreedAdultNameFor] / [petBreedOptionsInAgeStage]），
  // 毛色沿用「黑白」。年龄档条目照旧**不进品种选择列表**（[petBreedIsYoungStage]）——
  // 用户在建档页选的是成年「德文猫-黑白」，年龄档由「年龄阶段 / 宠物年龄」推导，帧动画
  // 再按档位取幼年那一套（见 `pet_idle_animations.dart` 的
  // `devonRexBlackWhiteKittenIdleAnimation`）。
  // ⚠ `avatar` 落**同品种幼猫主图** `devon-rex-kitten.png`：美术还没交这一档的专属色号
  // 头像，按上面成年黑白档同一条规则（同品种缺某个色号的图时故意落该品种主图）；补到
  // 专属图后把这一行改到 `devon-rex-black-white-kitten.png` 即可、其余不动。
  PetBreedOption(
    PetBreedSpecies.cat,
    '德文猫-黑白-幼猫',
    englishName: 'Black and White Devon Rex Kitten',
    aliases: ['德文猫黑白幼猫'],
    avatar: '${PetAssets.breedAvatarDir}devon-rex-kitten.png',
    hairColor: '黑白',
    hairColorEnglish: 'Black and White',
    adultBreed: '德文猫-黑白',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '德文猫',
    englishName: 'Devon Rex',
    aliases: ['德文卷毛猫', '德文', 'devon rex'],
    avatar: '${PetAssets.breedAvatarDir}devon-rex.png',
    legacyNames: ['德文卷毛猫'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '德文猫-幼猫',
    englishName: 'Devon Rex Kitten',
    aliases: ['德文猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}devon-rex-kitten.png',
    adultBreed: '德文猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '无毛猫',
    englishName: 'Sphynx',
    aliases: ['斯芬克斯', '斯芬克斯无毛猫', 'sphynx'],
    avatar: '${PetAssets.breedAvatarDir}sphynx.png',
    legacyNames: ['斯芬克斯无毛猫'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '无毛猫-幼猫',
    englishName: 'Sphynx Kitten',
    aliases: ['无毛猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}sphynx-kitten.png',
    adultBreed: '无毛猫',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '曼基康猫',
    englishName: 'Munchkin',
    aliases: ['曼基康', 'munchkin'],
    avatar: '${PetAssets.breedAvatarDir}munchkin.png',
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '曼基康猫-幼猫',
    englishName: 'Munchkin Kitten',
    aliases: ['曼基康猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}munchkin-kitten.png',
    adultBreed: '曼基康猫',
  ),
  // ⚠ 2026-11-01 用户口径：下面 6 组**与其它条目共用头像的重复项**整体删除（每组都是
  // 「裸名 + 它的 -幼猫」，`adultBreed` 成对删、不留半支）——它们的头像都落通用猫 /
  // 通用猫幼年图，其中「三花猫 / 橘白猫」的名字或别名还与「狸花猫-三花 / 狸花猫-橘白」
  // 撞车（搜索同一串文案会同时列出两处）。删掉的是目录入口，注册表里那几支品种形象
  // 照旧保留：老数据（落库名 `三花猫-幼猫` 之类）仍按关键词命中自己那一支。
  PetBreedOption(
    PetBreedSpecies.cat,
    '阿比西尼亚猫',
    englishName: 'Abyssinian',
    aliases: ['阿比西尼亚', 'abyssinian'],
  ),
  PetBreedOption(
    PetBreedSpecies.cat,
    '阿比西尼亚猫-幼猫',
    englishName: 'Abyssinian Kitten',
    aliases: ['阿比西尼亚猫幼猫'],
    avatar: '${PetAssets.breedAvatarDir}cat-generic-kitten.png',
    adultBreed: '阿比西尼亚猫',
  ),
];
