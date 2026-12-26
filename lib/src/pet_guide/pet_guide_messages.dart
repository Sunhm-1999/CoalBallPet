/// 新手指南页的用户可见文案（语言目录）。
///
/// 写法沿用工程既有目录（`home_messages.dart` / `first_use_messages.dart`）：
/// 同一个 getter 里用 `_english ? … : …` 给中英两版，中文逐字即线上口径。
///
/// 边界（AGENTS §27）：**组件里不散落业务文案**——页面、要点卡、锚点条上出现的
/// 每一个字都从这里取。纯装饰性数字（章节序号 `01`）不算文案，留在组件里。
library;

import '../config/app_config.dart';
import 'pet_guide_models.dart';

final class PetGuideMessageCatalog {
  const PetGuideMessageCatalog(this.language);

  const PetGuideMessageCatalog.chinese() : language = AppLanguage.chinese;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  // ———————————————— 页面骨架 ————————————————

  /// 二级页标题栏标题（与首页快捷入口那枚的名字保持一致）。
  String get pageTitle => _english ? 'Getting started' : '新手指南';

  /// 返回键的无障碍语义。
  String get backSemantic => _english ? 'Back to Furball House' : '返回毛球小屋';

  /// 进页面时对读屏用户的**一句总述**（视觉上不显示任何东西）。
  ///
  /// 为什么需要它：入口页是四章内容的目录，读屏用户若不先拿到「这一页是什么、
  /// 分几件事」，只能靠逐个元素去猜。视觉用户由首屏的大标题 + 四张入口卡
  /// 一次性讲清，读屏用户就由这一句承担同一件事。
  String get pageIntro => _english
      ? 'Getting started guide. Four chapters of checklists for new pets.'
      : '新手指南，四章内容，帮新宠物把基础打好。';

  /// 带宠物名的总述（读屏用户先知道「这是给谁看的」）。
  String pageIntroFor(String name) => _english
      ? 'Getting started guide for $name. Four chapters, with tips matched to this pet.'
      : '$name的新手指南，四章内容，按它的品种给提醒。';

  // ———————————————— 当前宠物卡（2026-10-20 按宠物定制）————————————————

  /// 顶部宠物卡右上角那枚按钮。
  String get switchPetLabel => _english ? 'Switch pet' : '换宠物';

  /// 「换宠物」按钮的无障碍语义。
  String get switchPetSemantic =>
      _english ? 'Switch to another pet' : '切换到账号下的另一只宠物';

  /// 换宠物弹层的标题（与按钮文案同一句）。
  String get petPickerTitle => _english ? 'Switch pet' : '换宠物';

  /// 账号下一只宠物都没有时，弹层里那一行说明。
  String get petPickerEmpty =>
      _english ? 'No pets in this account yet.' : '账号下还没有宠物';

  /// 没有账号宠物时，宠物卡上显示的名字。
  String speciesGuideName(PetGuideSpecies species) => _english
      ? (species.isCat ? 'Cat guide' : 'Dog guide')
      : (species.isCat ? '猫咪通用指南' : '狗狗通用指南');

  /// 物种展示名（账号宠物没填品种时的回落）。
  String speciesName(PetGuideSpecies species) => _english
      ? (species.isCat ? 'Cat' : 'Dog')
      : (species.isCat ? '猫咪' : '狗狗');

  /// 「分享来的宠物」来源小标（与「能不能吃」/ 切换宠物弹层逐字一致）。
  String sharedByLabel(String name) => name.trim().isEmpty
      ? (_english ? 'Shared pet' : '分享的宠物')
      : (_english ? "$name's pet" : '$name分享的宠物');

  // ———————————————— 专属模块 / 三条重点（入口页）————————————————

  // 2026-10-20 用户口径：「删除新手指南下面的先做这几件事的文案」「也删除四步看完
  // 文案」「不要叫什么什么的新手指南，因为顶部标题应该是新手指南了」——入口页两段
  // 内容的小标签、以及拼「<谁>的新手指南」的模块标题都已删除：宠物卡下面那行改为
  // 「品种简称（`petGuideBreedTitleName`）＋ 功能标签」，功能标签见 [guideMustDoLabel]。

  /// 范围标题右半边的**功能标签**（「金毛巡回犬 · 新手必做」里的「新手必做」）。
  ///
  /// 为什么需要它（用户口径 2026-10-20：「现在就一个品种标签合适吗？起码下面是必须要
  /// 做的事的」）：只有品种名时，这一行是个没有谓语的纯名词，读者看不出下面那张清单
  /// 是「必须做的事」；补上功能标签后，一行同时回答「谁的 / 什么」。
  ///
  /// 两条口径要守住：
  /// * 不写「的新手指南」——顶栏标题已经是「新手指南」；
  /// * 不写条数（「三件事」）——`quickWins` 不保证正好三条，条数由清单自己数。
  String get guideMustDoLabel => _english ? 'Must-dos' : '新手必做';

  /// 四章卡上方的**分组小标签**（「详细做法」）。
  ///
  /// 用户口径 2026-10-20：四章需要一枚标题，但不要「四章内容」这种结构词（「章」是
  /// 编辑视角、用户不知道是啥），选定「详细做法」——它和上面的「新手必做」形成
  /// 「先做 → 怎么做」的递进，也是用户自己的说法。
  ///
  /// 不写条数（「四章」「四步」）：卡上已经有「第一步…第四步」；这里只回答
  /// 「必做之后看什么」。
  String get guideDetailsTitle => _english ? 'How to do it' : '详细做法';

  // ———————————————— 章节入口 ————————————————

  /// 章卡内、插画与章名之间的**步骤小字**（第一步 / 第二步……）。
  ///
  /// 用户口径 2026-10-20：「1234 有点丑，做成第一步、第二步这种」——中文用汉字序数，
  /// 英文用 `STEP n`；章节固定四章，超出时回落到阿拉伯数字。
  ///
  /// 2026-10-20 方案 C：入口卡也回到这句文字（不再用 `01`~`04` 徽章），与章节页头
  /// 逐字一致；卡片上因此只看得见「第一步」，读屏语义仍会补全章名。
  String sectionStepLabel(int step) {
    if (_english) return 'STEP $step';
    const numbers = <String>['一', '二', '三', '四'];
    final index = step - 1;
    return index >= 0 && index < numbers.length
        ? '第${numbers[index]}步'
        : '第$step步';
  }

  /// 入口页章节卡头（点它进本章完整内容）的无障碍语义。
  String openChapterSemantic(String title, int step) => _english
      ? 'Open the $title chapter, step $step'
      : '查看$title的完整做法，${sectionStepLabel(step)}';

  // ———————————————— 章节编号 / 要点卡 ————————————————

  // ———————————————— 章节条目数 ————————————————

  /// 一章有多少条要点（章节页总述与章节清单用）。
  String sectionTipsCount(int count) =>
      _english ? (count == 1 ? '1 tip' : '$count tips') : '$count 条要点';

  // ———————————————— 章节页 ————————————————

  /// 章节页给读屏用户的一句总述（视觉上是大标题 + 章号 + 导语）。
  String sectionPageIntro(String title, int number, int total, int count) =>
      _english
      ? '$title. Chapter $number of $total, $count tips.'
      : '$title，新手指南第 $number 章，共 $total 章，${sectionTipsCount(count)}。';

  /// 章节页返回键的语义：回的是**新手指南入口页**，不是毛球小屋。
  String get backToGuideSemantic => _english ? 'Back to guide' : '返回新手指南';

  // ———————————————— 免责说明（顶栏入口 → 独立页）————————————————
  //
  // 2026-10-20 用户口径：「新手指南页面也加相同的右上角的免责说明的入口，然后删除页面
  // 底部的请留意的模块，以及上面的依据国际兽医那一段」——原先挂在入口页 / 章节页底部的
  // 「请留意」卡（`PetGuideDisclaimer`）与来源小字（`coverSourceNote`）都已删除，免责正文
  // 改由顶栏那枚 `AppDisclaimerButton` 打开的独立页承载。标题因此对齐其它两个 feature 的
  // 「免责说明」（`AppDisclaimerPage` 的顶栏标题），不再叫「请留意」。

  String get disclaimerTitle => _english ? 'Please note' : '免责说明';

  /// 免责正文（2026-10-20 用户口径：「里面的内容一定要足够免责呀，意思就是出现问题与我们
  /// 无关」）。
  ///
  /// 三段分工：① 说明来源与性质（一般性参考，不是诊断/处方）；② 责任限制（个体差异、
  /// 决定与后果由用户自负、不承担损失）；③ 就医优先（与兽医意见冲突时以兽医为准）。
  /// 段落之间用空行，`AppDisclaimerPage` 会按空行分段排版。
  String get disclaimerBody => _english
      ? 'This guide is compiled from widely used international veterinary nutrition, '
            'behaviour and preventive-care guidelines and public materials. It is general '
            'reference for everyday care only: it is not a veterinary diagnosis, treatment '
            'plan or prescription, and it cannot replace a licensed veterinarian’s '
            'examination and judgement for your own pet.\n\n'
            'Every pet differs in breed, age, weight, medical history and current condition, '
            'so the same routine may not suit yours. Any decision you make based on this '
            'guide, and any consequence of that decision, is your own responsibility. To the '
            'extent permitted by law, we accept no liability for any loss arising from the '
            'use of, or reliance on, the content of this guide.\n\n'
            'If your pet seems unwell or shows any abnormal sign, contact a licensed '
            'veterinarian promptly. Where this guide differs from your veterinarian’s advice, '
            'follow your veterinarian.'
      : '本指南依据国际兽医营养、行为与预防医学的通行指南及公开资料整理，仅用于日常照护的'
            '一般性参考：不构成兽医诊断、治疗方案或用药建议，也不能替代执业兽医对您爱宠的'
            '检查与判断。\n\n'
            '每只宠物的品种、年龄、体重、既往病史与当下状态都不同，同一套做法未必适用于您的'
            '宠物。您依据本指南做出的任何决定及由此产生的后果，由您自行承担；在法律法规允许的'
            '范围内，因使用或依赖本指南内容而造成的任何损失，我们不承担责任。\n\n'
            '宠物出现异常或不适，请及时联系执业兽医；本指南内容与执业兽医的意见不一致时，'
            '以执业兽医的意见为准。';

  String get backToTop => _english ? 'Back to top' : '回到顶部';

  // ———————————————— 页尾收束（完成态）———————————————
  //
  // 2026-10-16 新增：这一页原先读到末尾只有一张免责声明 —— 十几张卡的长内容
  // 没有任何收束，也没有回顶部的出口（`backToTop` 这句一直躺在目录里但**没有接线**）。
  // 现在页尾加一块收束卡：完成态插画 + 一句收束 + 「回到顶部」次按钮。

  // ⚠ 这里原先还有一条「顶栏物种切换器的首次引导」文案（`switcherHint` /
  // `switcherHintSemantic`），用户 2026-10-16 要求**去掉那枚气泡与箭头**，已整条退役
  // （连同页面里的浮层、`PetGuideStyle` 的引导 token、`petGuideSwitcherHintSeenProvider`
  // 与 `petGuideSwitcherHint` 素材）。不要再加回来。

  // ———————————————— 依据来源展示名 ————————————————

  String sourceName(PetGuideSource source) => switch (source) {
    PetGuideSource.nutrition =>
      _english ? 'WSAVA Global Nutrition' : 'WSAVA 全球营养指南',
    PetGuideSource.aaha =>
      _english ? 'AAHA lifestyle & behaviour care' : 'AAHA 生活方式与行为照护',
    PetGuideSource.catEnvironment =>
      _english ? 'AAFP / ISFM cat environment needs' : 'AAFP / ISFM 猫科环境需求指南',
    PetGuideSource.parasite =>
      _english ? 'CAPC parasite control' : 'CAPC 寄生虫防控指南',
    PetGuideSource.fearFree =>
      _english ? 'Fear Free handling' : 'Fear Free 无恐惧操作',
    PetGuideSource.poison =>
      _english ? 'ASPCA toxic plants & foods' : 'ASPCA 有毒植物与食物库',
    PetGuideSource.chinaImmunization =>
      _english
          ? 'CN vaccination guidance & animal epidemic law'
          : '中国兽医协会免疫指南与动物防疫法',
    PetGuideSource.emergency =>
      _english ? 'Veterinary emergency red lines' : '兽医急症通行红线',
    PetGuideSource.breedGuide =>
      _english ? 'Breed care & health guides' : '品种饲养与健康指南',
  };
}
