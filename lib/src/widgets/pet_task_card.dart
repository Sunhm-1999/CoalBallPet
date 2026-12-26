import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_accent_capsule.dart';
import 'pet_pressable.dart';
import 'furball_icon.dart';

import '../theme/pet_typography.dart';

/// 任务清单的通用**横条**任务卡骨架。
///
/// 「陪他成长（任务中心）」三个分类下的任务项（每天小事、每日小事、日常护理项、
/// 动作学习入口）与爱心档案任务区共用这一条骨架：一行一条，左侧文案列
/// （标题 [+ 标题角标] / 描述 [+ 奖励] / 事实行 / 提示 / 尾行）、右侧动作芯片——
/// 排版逐项一致，只通过参数表达文案与状态（AGENTS §56/§57/§58：两处以上重复的
/// 任务卡骨架只写一次，新增任务类型不得再复制一份，也不得再摆一套照片带卡面）。
///
/// 用户口径 2026-10-09（附红果系「赚钱」任务页截图）：行首那枚**圆形图标已下线**
/// ——截图里每条只有「标题 + 橙色奖励 / 一行灰字 + 行尾按钮」，前置大图标会把
/// 文案列挤窄、也让一组条目看起来比截图重。图标下线后每条的强调色只剩奖励橙与
/// 主行动色两种（用户口径 2026-10-10：主行动色从薄荷绿改回品牌珊瑚，奖励橙不变）。
///
/// 行尾动作芯片与 [progress] 进度条都是**可选**的：前者是「点这里办事」，
/// 后者是「现在做到哪了」。「每天小事」按用户口径 2026-10-09 只留后者
/// （按钮下线、改摆一条进度条，用户口径 2026-10-10 再补上行尾百分比），
/// 其余调用方照旧只给芯片。
///
/// 用户口径 2026-10-12（附「陪他成长 · 每天小事」截图）：一页全是文字读起来枯燥，
/// 每条任务在**行首补一张方形配图**，一眼看出这条是「人牵着狗遛弯」还是「人陪狗玩
/// 飞盘」。图是**可选**的（[imageAsset]），没出图的那条不占位——一行一条的清单节奏
/// 与卡高都不变。
///
/// 用户口径 2026-10-15（**需求变更**，附任务中心截图）：整个任务模块原来只有「每日
/// 任务」那一族在标题右侧摆了一枚橙色奖励标签，其余任务（每天小事、日常护理）第一层
/// 读下来完全不知道**做完能拿到什么**；现在统一把奖励口径收到**描述行末尾**
/// （[descriptionReward]），那枚标题右侧的标签与毛球硬币一起下线。奖励是**可选**的，
/// 没给就与加它之前逐像素一致。
///
/// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住
/// 「完成 +1 毛球」）：上一轮把奖励接在描述行末尾，实机上「读得到、看不出来」——
/// 12dp 的橙字跟在灰色说明后面，第一眼读过去仍旧只读到那句说明。这一轮奖励升格成
/// **独立一行的奖励条**（见 [_rewardStrip]）：淡橙底 + 橙描边 + 毛球硬币 + 一档更大的
/// 橙字；卡片随之长高一行、卡内上下留白也放宽一档（[_cardVerticalPadding]），描述句
/// 同时拿回整列宽度——不再与奖励抢同一行的宽度（用户口径：「奖励做的明显点，
/// 卡片高度高点，排列科学点」）。
///
/// 用户口径 2026-10-15 续三（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那串
/// 「完成 +1 毛球」）：奖励条本身留着（第一层看得见奖励的口径不变），但**条里只留面额**
/// ——「完成 +1 毛球」在一屏六张卡上把「完成」「毛球」各重复了六遍，而「完成」是这张清单
/// 本身的规则、单位已经由硬币画出来。文案收口在 [descriptionReward] 的入参上
/// （`OrdersMessageCatalog.completionReward` → `+1`），卡片这里只管画硬币 + 那串字，
/// 版式与其余各档一律未动。
///
/// 用户口径 2026-10-15 续六（**需求变更**，同一张截图红框改圈住条里的「已得 +1」）：
/// 「不用写已得吧，直接打钩会不会好点」——[claimed] 为 true 时条首加一枚成功绿对勾
/// （[_rewardCheckSize]），条里的文字与未完成那张逐字一致，状态不再靠多印两个字表达。
///
/// 用户口径 2026-10-15 续二（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住行首插画）：
/// 卡片长高之后，行首那枚「跟着整行高度放大」的图跟着涨到 130dp 上下、比文案列还重；
/// 「左边的插画太大了，还是和原来一样大小，但是垂直居中就行了」——图位边长因此加一条
/// 高度上限 [_thumbFillMaxSide]（回到奖励条上线前那一版的体量），多出来的高度在图位里
/// **上下均分**，文案列同时拿回被图占掉的约 48dp 宽度。版式与其余各档一律未动。
///
/// 用户口径 2026-10-15 续七（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那条
/// 奖励条）：「奖励条的位置挪到进度事实行的右边」——奖励条独立占一行时，卡片从上到下
/// 是「标题 → 描述 → 奖励 → 事实 → 条」，一行只放一个短元素，整卡显得一块一块地堆；
/// 现在接在事实行右端（[rewardInFactRow]），事实行只说「现在做到哪了」、奖励只说「做完
/// 能拿到什么」，两条短信息合成一行读。同时那一行的文案收成**纯事实**
/// （`OrdersMessageCatalog.dailyProgressCompact` → 「已记录 0/90 分钟」）：奖励条已经在
/// 同一行把「做完有奖励」说清楚了，「还差 90 分钟」这截与进度条上的 `0%` 读数互为
/// 倒数、属于多余信息，不再重复印一遍（用户口径：「去掉那个还剩多少 xx，多余的信息」）。
///
/// 用户口径 2026-10-15 续八（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那枚
/// 「毛球 +1」胶囊）：「这个右对齐展示」——续七那一行写的是 `Expanded(事实句)` + 8dp +
/// `Flexible(奖励条)`，两枚子项各占 `flex: 1`，`RenderFlex` 于是把**整行宽度对半分**
/// （见 [_factRowWithReward] 上方那段推导）：事实句的盒子拿了一半宽度、短文案下右边空着，
/// 奖励条接在它后面，落点因此是文案列**正中**而不是右缘——与下方进度条的 `0%` 读数对不成
/// 一列。这一版把条改成**不吃 flex 的定宽尾件**（[RenderFlex] 先量非弹性子项、再把剩下的
/// 宽度全给 `Expanded`），条右缘因此与 `0%` 读数落在同一条竖线上。条的形态、两档配色、
/// 事实句「钉死一行 + 省略号收尾」的口径一律未动。
///
/// 用户口径 2026-10-15 续十（**需求变更**，附「陪他成长 · 日常护理」截图红框圈住那张卡上
/// 独立占一行的「毛球 +1」）：「这个奖励的按钮放这里有点违和，然后统一放单个卡片的右上角
/// 那边吧，每日必做也一起改」——续八之后奖励条仍然有两种落点（护理项 / 每日任务那一族贴
/// 文案列左缘、自己占一行；每天小事那一族并进事实行右端），一屏卡片读下来各有各的摆法。
/// 这一轮三族**统一收到标题行右端**（[rewardInTitleRow]，＝卡内右上角）：标题独占左侧、
/// 放不下省略号收尾，护理行那枚「预约信息 / 我需要被护理啦」排在奖励条左边。奖励从此在
/// 每一张卡上的位置逐卡一致，卡内同时少一行、整卡变矮。
///
/// 用户口径 2026-10-15 续十二（**需求变更**，附「陪他成长 · 每日必做」截图，圈住那枚
/// 「毛球 +1」）：「感觉这个任务奖励不需要加底框」——续十那版奖励条坐在一枚淡橙底 +
/// 橙描边的胶囊上（[PetColors.taskSkinRewardSoft] + 奖励橙压到 0.28 透明度的边），
/// 为的是把奖励从满屏灰字里拎出来；实机上这圈底框读起来更像一枚**按钮**——护理行
/// 标题旁边本来就有一枚「预约信息 / 我需要被护理啦」胶囊，两者在同一个标题行里成了同一类
/// 东西，而奖励只是一句**读数**、不是可点的动作（可点的动作永远在行尾那枚芯片上）。这一轮
/// 把条身的**底与描边一起下线**：奖励只剩「对勾（已完成）+ 毛球硬币 + 面额」三件可见元素，
/// 靠 14dp w900 的橙字 / 成功绿字与那枚彩色硬币站在标题行里；内衬（[_rewardStripPadding]）
/// 原样留着，三档的落点、条内文字位置与整卡高度因此一寸不动，只是那圈底框不见了。
class PetTaskCard extends StatelessWidget {
  const PetTaskCard({
    required this.title,
    this.chipLabel,
    required this.claimed,
    this.rewardClaimed,
    required this.busy,
    required this.enabled,
    this.rewardLine = '',
    this.description,
    this.descriptionReward,
    this.descriptionRewardSemantic,
    this.expandText = false,
    this.hint,
    this.titleBadge,
    this.imageAsset,
    this.imageFillsHeight = false,
    this.footer,
    this.progress,
    this.progressColor,
    this.highlighted = false,
    this.borderColor,
    this.cardColor,
    this.claimedCardColor,
    this.claimedBorderColor,
    this.rewardColor,
    this.actionColor,
    this.chipActive,
    this.chipOnTap,
    this.chipSemanticLabel,
    this.onTap,
    this.cardKey,
    this.paneled = false,
    this.compactText = false,
    this.rewardAfterDescription = false,
    this.rewardInFactRow = false,
    this.rewardInTitleRow = false,
    super.key,
  });

  final String title;

  /// 长进度与大字体场景允许自然换行，既有卡片保持原布局。
  final bool expandText;

  /// 任务「简单描述」：一句话说明怎么完成（可空，空则不渲染该行）。
  final String? description;

  /// **奖励条**上的奖励口径（橙色，如 `+1`、`完成可得奖励`）。
  ///
  /// 用户口径 2026-10-15（需求变更，附任务中心截图）：奖励要在任务的**第一层**就露出来
  /// ——用户点进详情之前就得知道「做完这件事能拿到什么」（那一轮它接在描述行末尾）。
  ///
  /// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框）：接在描述
  /// 行末尾的写法在实机上不够跳（12dp 橙字跟在灰色说明后面，第一眼读过去仍是说明句），
  /// 奖励升格成**独立一行的奖励条**（见 [_rewardStrip]）——毛球硬币
  /// （`FurballIcon`）+ 14dp w900 橙字（[rewardColor]，缺省
  /// [PetColors.taskSkinReward]）（那一轮它还有淡橙底 + 橙描边，底框已在续十二下线，
  /// 见 [_rewardBadge]）。它排在
  /// [description] 之后、[rewardLine] 之前，卡内文案因此读成「这是什么 → 怎么算做到 →
  /// 做完能拿到什么 → 现在到哪了」。
  ///
  /// 用户口径 2026-10-15 续三（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那串
  /// 「完成 +1 毛球」）：条里只留**面额**（`+1`）——「完成」与「毛球」这两截在每一张卡上
  /// 逐条重复，前者是这张清单本身的规则、后者已由条首那枚硬币画出来。文案由
  /// `OrdersMessageCatalog.completionReward` 收口，调用方透传即可。
  ///
  /// 用户口径 2026-10-15 续五（**需求变更**）：**未做到与做到之后都挂这条奖励条、占同一个
  /// 位置**；两档的**文案**自续六起逐字一致（都是纯面额 `+1`，见
  /// `OrdersMessageCatalog.completionReward`），差别只落在条自己的视觉上——[claimed] 为
  /// true 时条首多一枚对勾、整条换成成功绿（见 [_rewardStrip]）。
  ///
  /// 用户口径 2026-10-15 续六（**需求变更**）：续五那版把状态写成两个字（`已得 +1`）作废
  /// ——「直接打钩会不会好点」。所以**状态不进这串文字**，调用方无论 [claimed] 与否都传
  /// 同一份面额；「已经到手」由 [claimed] 驱动的对勾表达。
  ///
  /// 宽度：条内是单行文字（上限 = 屏宽的 [_descriptionRewardMaxWidthFactor]），条本身
  /// 按内容宽收缩；放不下时**先换行、再省略号**收尾，不会把整卡撑爆。[description]
  /// 不再被奖励挤宽度（它自己占满整列），窄屏上那句说明因此比上一轮更完整。
  ///
  /// 摆位自 2026-10-15 续十起统一到**标题行右端**（[rewardInTitleRow]，＝卡内右上角）：
  /// 「独立占一行」与「并到事实行右端」两种旧落点只留给没开那一档的调用方（既有调用方
  /// 逐像素不变）。
  ///
  /// 可空：没给（或给了空串）时整条不占位，卡片与加它之前逐像素一致。
  final String? descriptionReward;

  /// 奖励条的**读屏口径**（可空，缺省回落可见文案 [descriptionReward]）。
  ///
  /// 用户口径 2026-10-15 续三起，条里的可见文案只剩面额（`+1`）——那串字脱离条首那枚
  /// 毛球硬币就不成句子，读屏会念成毫无意义的「加一」。所以调用方把完整口径
  /// （`OrdersMessageCatalog.completionRewardSemantic` → 「做完领 +1 毛球」）单独传进来，
  /// 只进 [PetPressable.semanticLabel]，不影响可见排版（§54：不牺牲无障碍）。
  ///
  /// 续六起完成态那枚对勾也不进可见文案，所以调用方在 [claimed] 时换成完成态的完整口径
  /// （`OrdersMessageCatalog.completionRewardEarnedSemantic` → 「已得 +1 毛球」）——读屏
  /// 用户听到的仍是「状态 + 面额 + 单位」一句整话。
  final String? descriptionRewardSemantic;

  /// **事实行**（例如「已记录 0/90 分钟 · 还差 50 分钟」「奖励：爱心值 +10」）。
  ///
  /// 可空：既是进度的明细节、又是行内事实的行各自按调用方口径给出；纯流程行（如动作学习
  /// 入口、护理项）没有这一行时传空字符串，整行不占位。
  ///
  /// 自 2026-10-15（用户口径：奖励要在第一层描述里就露出）起，**奖励口径不走这一行**
  /// ——它改由 [descriptionReward] 接在描述行末尾；方法名沿用历史，不改名（仓库里既有
  /// 测试按此名引用，按 §56 测试冻结的口径不动）。
  final String rewardLine;

  /// 右侧状态芯片文案。
  ///
  /// 为 null 时整行**不画动作芯片**：文案列与卡内其余内容占满整行宽度
  /// （用户口径 2026-10-09：「每天小事」每一条不再摆「自己记录」按钮，进度改由
  /// 事实行 + [progress] 那条进度条表达）。既有传了文案的调用方几何不变。
  final String? chipLabel;

  /// 已领取/已完成：卡片转灰、芯片转「已完成」态。
  final bool claimed;

  /// **奖励条**那一档的「这枚毛球已经到手」态；null = 跟随 [claimed]（既有调用方一行未动）。
  ///
  /// 用户口径 2026-10-15 续九（**需求变更**，附「陪他成长 · 每日必做」截图）：
  /// 「日常护理」那一族的奖励发放口径与卡片状态**不是同一件事**——护理项卡上没有
  /// 「一锤子办完」的概念（记过一条记录就是一次奖励，卡片自己继续长期挂着「上次护理 /
  /// 预约 / 该护理了」），所以那一族**不能**为了让奖励条转绿而把整卡转灰。这条参数因此
  /// 把奖励条的状态从卡片状态里拆出来：护理行传 `claimed: false` 保持卡面不变，
  /// 另用本参数把奖励条画成「✓ + 成功绿」。
  ///
  /// 「每日必做」那一族本轮卡片状态与奖励状态同源（达标未领 = 待领取、领过才转灰），
  /// 不传它，行为与拆出之前逐像素一致。
  final bool? rewardClaimed;

  /// 动作进行中（芯片转 loading）。
  final bool busy;

  /// 是否可点击（false 时无按压反馈、不可点，并在无障碍语义里标成「不可用」）。
  final bool enabled;

  /// 行尾状态芯片是否按「可操作」上色；**null = 跟随 [enabled]**（既有调用方一行未动）。
  ///
  /// 为什么把它和 [enabled] 分开：「已领取」那一档要的是**两件不同的事**——
  /// 芯片继续亮着成功绿（读的是**状态**：这件事已经办完了），但整卡不再点得进详情页
  /// （读的是**可操作性**：没有下一步动作）。用户口径 2026-10-15：「已完成的任务
  /// 就不能点击进入详情页了」。
  ///
  /// 为 true 时即便 [enabled] 为 false，芯片也照 [actionColor] 上色（不转灰）。
  final bool? chipActive;

  /// 行尾动作芯片**自己的**点击回调；为 null 时芯片不是按钮（点它等同点整张卡）。
  ///
  /// 用户口径 2026-10-15 续十一（**需求变更**，附「陪他成长 · 每日必做」截图）：
  /// 「领取在这个页面领取就可以了，不用去二级页面领取」——「每日必做」与「日常护理」
  /// 两族的「领取」这一步要在**列表卡**上就能办，而整卡的点击另有落点（进记录页 /
  /// 护理详情页补一条记录），所以行尾这枚芯片必须从卡片手势里独立出来：
  /// - 芯片外面套 [PetSizes.touchTarget] 触控区（§22：可见几何不被最小触控尺寸撑开，
  ///   与护理行那枚「预约信息」胶囊同一写法），内层 [GestureDetector] 在手势竞技场里
  ///   天然胜过整卡那一层（子级先入竞技场），点芯片不会顺带进详情页；
  /// - 芯片自带一枚按钮语义（[chipSemanticLabel]），整卡的读屏口径里因此**不再重复**
  ///   念一遍芯片文案（它已经是旁边那颗独立按钮，与 [titleBadge] 同一口径）。
  ///
  /// 没给这一档的调用方（「每日任务」族那枚只作提示的「领取 N / 去签到」芯片）几何与
  /// 语义逐字不变。
  final VoidCallback? chipOnTap;

  /// 行尾动作芯片的读屏口径；为空时回落可见文案 [chipLabel]。
  ///
  /// 可见文案只有「领取」两个字，脱离这张卡不成句子（§54：不为视觉简洁牺牲无障碍），
  /// 所以调用方把完整一句（`OrdersMessageCatalog.taskRewardClaimAction` 一族 +
  /// 面额与单位）传进来。
  final String? chipSemanticLabel;

  final Color? borderColor;

  /// 卡面底色（未领取态）。为 null 时用暖白 [PetColors.surface]：任务页族换成
  /// 纯白皮肤后由调用方传入 [PetColors.taskSkinSurface]，其余调用方观感不变。
  final Color? cardColor;

  /// 卡面底色（已领取 / 已完成态）。为 null 时用既有的 [PetColors.controlSecondary]。
  final Color? claimedCardColor;

  /// 卡面描边色（已领取 / 已完成态）。为 null 时用既有的 [PetColors.surfaceBorder]：
  /// 任务页族换成薄荷皮肤后由调用方传入 [PetColors.taskSkinBorder]，让「已完成」
  /// 与未完成只差底色深浅，不混进暖色描边；其余调用方观感不变。
  final Color? claimedBorderColor;

  final Color? rewardColor;
  final Color? actionColor;

  /// 可选补充提示（未达成原因等）。
  final String? hint;

  /// 标题行尾的可选徽标：护理项上的「预约信息」胶囊、动作学习行的勋章墙入口。
  ///
  /// 为 null 时不占位，既有调用方的标题宽度与几何完全不变。
  final Widget? titleBadge;

  /// 行首那枚**方形配图**（本地素材路径）：一条任务一张图，一眼看出这条在做什么。
  ///
  /// 为 null 时**不占位**——文案列照旧从左内边距起排，整卡几何与配图上线前完全一致
  /// （用户口径 2026-10-12：还没出图的那条不留空位、不摆灰块占位）。
  ///
  /// 用户口径 2026-10-12（**第三轮，需求变更**，附「陪它遛弯」截图红框）：开了
  /// [imageFillsHeight] 的那一族，这枚图**撑满整行高度**——不再是固定 72dp 的小方块，
  /// 而是「边长 = 文案列高度」的正方形（保底 [_thumbSize]），图变大的同时文案列与进度行
  /// 整体右移到图右侧；没开的调用方仍是固定 [_thumbSize] 方形缩略图。
  /// 图仍是**装饰**：读屏语义里不重复念一遍，任务信息由标题/描述/事实行给出。
  ///
  /// 清单里到底哪条配哪张图由调用方查 `PetTaskArt` 得到，本组件不认识任何业务枚举。
  final String? imageAsset;

  /// 行首配图是否**跟着整行高度放大**（[imageFillsHeight] 为 true 时）。
  ///
  /// 用户口径 2026-10-12（**第三轮，需求变更**，附「陪它遛弯」截图红框）：图从「固定
  /// [_thumbSize] 见方」改成「正方形，边长 = 整行高度」——卡越高图越大，图变宽的同时
  /// 文案列与进度行整体右移到图右侧（用户口径：「文字和进度条向右靠一靠」）。
  ///
  /// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框）：卡片为了
  /// 「奖励做的明显点」长高了一行，这条「边长 = 整行高度」于是让图从原来那版的 82dp 涨到
  /// 130dp 上下、反客为主——现在边长 = `min(行高, 图位宽度上限, [_thumbFillMaxSide])`：
  /// 短卡仍由行高决定（不会比 [_thumbSize] 小），长卡停在高度上限并在图位里**垂直居中**。
  ///
  /// **默认关闭**。2026-10-15 续十（**需求变更**）起「日常护理」那一族也开它：
  /// 用户口径「这个分签按每日必做的分签的标准修改一遍」——护理卡的插画与每日必做同档，
  /// 跟着行高放大、封顶 [_thumbFillMaxSide] 见方、在图位里垂直居中。
  ///
  /// 上一轮那两条「护理项不开」的实测理由（390dp 上频次胶囊从 1 行变 2 行、描述被省略号
  /// 截掉）随本轮版式一并变了口径：奖励条搬去标题行后卡内少一行、文案列也拿回那一行的
  /// 宽度，护理卡不再比每日必做挤，所以按同一档处理。
  ///
  /// 仍然没开的是「动作学习」入口那一族——它的卡只有「标题 + 描述 + 提示」三行，
  /// 没有奖励条、也不是本次口径点名的对象，图跟着行高放大只会把长提示挤成更多行。
  final bool imageFillsHeight;

  /// 文案列末尾可选的一整行自定义内容（护理项行尾的「上次护理」与预约明细行）。
  ///
  /// 为 null 时不占位。
  final Widget? footer;

  /// 这一条的当前进度（0..1）：非空时在整行内容**下方**补一条进度条 + 行尾百分比。
  ///
  /// 为 null 时不画进度条，既有调用方的观感与几何完全不变。
  ///
  /// 用户口径 2026-10-10（**需求变更**）：进度条不再通栏——通栏那条 0 进度时既占满
  /// 整行、又只剩一条空轨道，读不出「现在做到哪」；改成「条 + 行尾百分比」，
  /// 数字就贴在条旁边。已记录多少、还差多少的明细仍由 [rewardLine]
  /// 那行事实文案给出（用户口径 2026-10-09：按钮下线后「当前做到哪了」要看得见，
  /// 且事实行照旧保留）。
  ///
  /// 用户口径 2026-10-10（**第二轮，需求变更**，附任务中心「每天小事」截图）：
  /// 条连「剩余宽度」也不必占满——**只占进度行宽度的四分之一**就够，读数紧跟在条后，
  /// 行内其余宽度留白。
  ///
  /// 用户口径 2026-10-13（**第四轮，需求变更**，附「陪它遛弯」截图红框圈住进度行）：
  /// 上面那条「只占四分之一、右侧一大段留白」**已作废**——条改回吃满「文案列宽度 −
  /// 读数 − 间距」的剩余宽度，读数**右对齐顶到卡内最右边**，整行宽度用满；读数框仍按
  /// `100%` 的宽度兜底，所以同一组卡片里条长与数字右边缘都一致（见 [_progressRow]）。
  ///
  /// 用户口径 2026-10-12（**第三轮**）：「进度条跟着文案列走」——进度行从此挂在**文案列
  /// 里面**（不再是整卡宽度下的独立一行），左端天然与标题/描述、与行首配图的右边缘对齐，
  /// 谁也不用再按图宽手算一个缩进量。没有配图的那条几何与加图前完全一致（文案列就是
  /// 整卡内容宽度）。
  ///
  /// 条形与填充色沿用工程既有口径（`pet_daily_record_page` 的每日进度、[PetTaskPanel]
  /// 这一族的皮肤）：6dp 高圆角条，轨道 [PetColors.controlSecondary]。
  final double? progress;

  /// 进度条填充色覆盖：为空时沿用任务页族的主行动色 [PetColors.taskSkinAction]。
  final Color? progressColor;

  /// 是否是推送点击定位到的那一张卡：只换边框强调色与线宽，不改尺寸与布局。
  final bool highlighted;

  final VoidCallback? onTap;

  /// 外层容器 key（页面测试按任务 code 定位单行）。
  final Key? cardKey;

  /// 是否是 [PetTaskPanel] 里的一「条」。
  ///
  /// 为 true 时这一行不再自带卡面（圆角 / 描边 / 投影 / 白底）与行间距——白色
  /// 卡面与行间发丝分隔线由面板统一给——图标随之收小一档、行内边距收 1dp，
  /// 一条挨着一条排下来。
  ///
  /// **文案口径不变**：任务页族的卡片文案一律不截断（`expandText` 那一支保持自然
  /// 换行，`task_center_page_test` 有「卡内文案不得用省略号」的断言），所以条目的
  /// 高度仍由文案决定；面板只负责把「一张卡一行」变成「一张卡多条」。
  ///
  /// 用户口径 2026-10-09（附红果系「赚钱」任务页截图）：任务页族的清单改成一张
  /// 白卡里「一条一条」排下来；已领取态仍保留自己那条淡底。
  ///
  /// 用户口径 2026-10-09（**第二轮，需求变更**）：任务清单改回「一个任务一个卡片」
  /// ——四条清单（每日任务 / 每天小事 / 护理项 / 动作学习入口）都走
  /// [PetTaskCardList] + 本开关为 false 的那一支，各自带自己的卡面；这个「同一张卡里
  /// 多条」的开关因此当前没有任务清单调用方（面板只剩详情页的信息条在用），
  /// 保留给后续同族场景。
  final bool paneled;

  /// 是否是截图那种**紧致条**：标题之外的说明行收成单行省略，奖励（橙色数值 +
  /// 毛球硬币）并排到标题行右侧、放不下时自动落到下一行。
  ///
  /// 用户口径 2026-10-09（**需求变更**）：任务页族要「和截图那种保持差不多」，
  /// 所以这里放弃了「行内文案一律不截断」的旧口径——一条只留一行说明，完整的
  /// 玩法/进度说明在详情页（每日任务详情、护理详情、每天小事记录页）里读。
  /// 单条入口（动作学习那种没有下一级长说明的）不传这个开关，文案仍整段可读。
  final bool compactText;

  /// 事实行（[rewardLine]）是否**排到 [description] 之后**、独自占一行。
  ///
  /// **默认关闭**：紧致条（[compactText]）沿用既有口径——事实行并到标题行右侧
  /// （`Wrap`，放不下时自动落到标题下一行），描述紧随其后，「每日任务 / 日常护理」
  /// 那一族的观感与几何完全不变。
  ///
  /// 用户口径 2026-10-13（**第五轮，需求变更**，附「陪它成长 · 每日必做」截图红框）：
  /// 「每日必做」这一族的文案列从上到下要读成「标题 → 副标题（品种 / 玩法说明）→
  /// 文字进度（已记录 x/y …）→ 进度条」。这一族的事实行很长（「已记录 40/90 分钟 ·
  /// 还差 50 分钟」），并到标题行时只会自己换行、把副标题挤到它下面，读起来像
  /// 「进度排在说明前面」；开这个开关后事实行回到描述之后单独一行，副标题紧跟标题。
  final bool rewardAfterDescription;

  /// 奖励条（[descriptionReward]）是否**并到事实行（[rewardLine]）的右端**，
  /// 与此前「独立占一行、排在描述之后」的写法互斥。
  ///
  /// **默认关闭**：奖励条仍是独立一行（[_rewardStrip]），既有调用方的观感与几何不变。
  /// 本档保留（`build` 仍按它分支、[_factRowWithReward] 仍被引用），但 2026-10-15 续十
  /// 起任务模块三族（每天小事 / 每日任务 / 日常护理）**统一改走** [rewardInTitleRow]，
  /// 当前没有调用方再传它——留着是为了随时能回退到续八那一版摆位。
  ///
  /// 用户口径 2026-10-15 续七（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住
  /// 那条奖励条）：「奖励条的位置挪到进度事实行的右边」——那一族原来从上到下是
  /// 「标题 → 描述 → 奖励条 → 事实行 → 进度条」，一屏六条读下来一块一块堆着；
  /// 打开这个开关后，奖励条接在事实行右端（见 [_factRowWithReward]），并与事实行
  /// **同一条基线**：左边一句「已记录 0/90 分钟」，右边一枚「硬币 +1」。
  ///
  /// 两处细节跟着这一档走：
  /// - 并进事实行的那条是**定宽尾件**（不吃 `flex`），右缘与下方进度条的 `0%` 读数对齐
  ///   （用户口径 2026-10-15 续八：「这个右对齐展示」——续七那版与事实句各占 `flex: 1`，
  ///   条被分到行中央去，见 [_factRowWithReward]）；事实句先让位，极窄屏 / 极限字号下它
  ///   省略号收尾，条再按自己的宽度上限把文字换行（[_rewardStripTextMaxLines]）。
  /// - 没有事实行（[rewardLine] 为空）时这一档**退化为独立一行**：奖励条照样画在描述
  ///   之后，不会凭空消失。
  final bool rewardInFactRow;

  /// 奖励条（[descriptionReward]）是否**贴到标题行右端**（＝卡片的右上角），
  /// 与此前两种摆位互斥：独立占一行（[_rewardStrip]）与并到事实行右端（[rewardInFactRow]）。
  ///
  /// **默认关闭**：既有调用方的观感与几何完全不变。
  ///
  /// 用户口径 2026-10-15 续十（**需求变更**，附「陪他成长 · 日常护理」截图红框圈住那张
  /// 卡上独立占一行的「毛球 +1」）：「这个奖励的按钮放这里有点违和，然后统一放单个卡片的
  /// 右上角那边吧，每日必做也一起改」——奖励条原先有两种落点（护理项 / 每日任务那一族是
  /// **描述之后的独立一行、贴文案列左缘**，每天小事那一族是**事实行右端**），第一层看下来
  /// 一屏卡片各有各的摆法；这一档把三族的奖励条统一收到**标题行右端**：标题独占左侧
  /// （放不下时省略号收尾），右侧依次是 [titleBadge]（护理行的「预约信息 / 我需要被护理啦」）
  /// 与奖励条，奖励条因此落在卡内右上角、与卡片右边距同一条竖线上。
  ///
  /// 卡片整体随之**变矮**：奖励条从「自己占一行（8dp 间隔 + 4dp 间隔 + 条高）」或
  /// 「与事实行同一行」搬进标题行后，卡内少一行，标题行只长高到条的那一档
  /// （条高约 29dp > 标题行原先的 18dp）。
  ///
  /// 打开这一档时 [rewardInFactRow] 不再生效（同一枚奖励只画一次）；[descriptionReward]
  /// 为空（或给了空串）时本开关没有任何作用，卡片逐像素不变。
  final bool rewardInTitleRow;

  @override
  Widget build(BuildContext context) {
    // 事实行并到标题行：紧致条（[compactText]）把「标题 + 橙色事实（奖励 / 进度）」
    // 摆成截图那样一行，用 `Wrap` 而不是 `Row`——长标题或窄屏放不下时事实行自动落到
    // 下一行，不会把两段一起挤扁。[rewardAfterDescription] 那一族不走这条：事实行照
    // 「标题 → 描述 → 事实行 → 进度条」的顺序排下去（用户口径 2026-10-13 第五轮）。
    //
    // 注意这里只承载 [rewardLine] 那一行**事实**（「已记录 0/90 分钟」这类）；
    // **奖励口径**自 2026-10-15 起不走这条，改由 [descriptionReward] 接在描述行末尾。
    final inlineReward =
        compactText && rewardLine.isNotEmpty && !rewardAfterDescription;
    final titleLine = Text(
      title,
      maxLines: compactText ? 1 : (expandText ? null : 1),
      overflow: compactText || !expandText
          ? TextOverflow.ellipsis
          : TextOverflow.visible,
      textScaler: expandText ? null : PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.label,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.heavy,
      ),
    );
    final hasDescription = description?.isNotEmpty ?? false;
    final hasReward = descriptionReward?.trim().isNotEmpty ?? false;
    // 奖励条贴到标题行右端那一档（用户口径 2026-10-15 续十，见 [rewardInTitleRow]）：
    // 它优先级最高——给了这一档就不再走事实行右端，同一枚奖励只画一次。
    final rewardInTitle = hasReward && rewardInTitleRow;
    // 奖励条并到事实行右端那一档（用户口径 2026-10-15 续七）：**只有事实行真的在场时**
    // 才并过去——没有事实行可并（如动作学习入口那种纯流程行）退回独立一行
    // （[rewardOwnLine]），奖励不会因为这一档凭空不见。
    final rewardWithFactLine = hasReward && rewardInFactRow && !rewardInTitle;
    final rewardOwnLine = hasReward && !rewardWithFactLine && !rewardInTitle;
    // 事实行并进标题行那一支（紧致条的既有口径）抽成一段：只被下面 [inlineReward] 那一支
    // 挂上树（其余调用方构造出来不用，`Wrap` 只是几个 widget 对象，不建 Element），
    // 贴奖励条的那一档在它外面再罩一层 `Row` 把奖励条摆到右端。
    final inlineTitleLine = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: PetSpacing.s2,
      runSpacing: 2,
      children: [titleLine, ?titleBadge, _rewardText()],
    );
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (inlineReward)
          rewardInTitle
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: inlineTitleLine),
                    const SizedBox(width: PetSpacing.s2),
                    _rewardStrip(context),
                  ],
                )
              : inlineTitleLine
        else if (rewardInTitle)
          // 奖励条贴卡内右上角（用户口径 2026-10-15 续十，见 [rewardInTitleRow]）：
          // 标题独占左侧，右侧一「组」是 [titleBadge]（护理行的「预约信息 / 我需要被护理啦」）
          // 与奖励条，奖励条因此落在卡内右缘、与卡片右边距同一条竖线上。
          //
          // 为什么是 `Wrap(spaceBetween)` 而不是 `Expanded + 非弹性尾件`：这一组里徽标的宽度
          // 由内容决定（护理胶囊最多 30% 屏宽），而 `Row` 的非弹性子项拿的是**无界主轴约束**、
          // 不会自己收窄——窄屏 + 最宽那枚徽标下，「标题（`Expanded` 保底 0）+ 徽标 + 奖励条」
          // 会超过文案列宽度，直接 `RenderFlex overflowed`（AGENTS §30：不溢出）。`Wrap` 放不下
          // 时把整组落到第二行，标题仍钉死一行、省略号收尾；正常档位（这一行放得下）与
          // `Expanded` 版逐像素一致：标题贴左缘、这一组贴右缘。
          //
          // 这里不能用 `LayoutBuilder` 量行宽（[imageFillsHeight] 那一支的 [IntrinsicHeight]
          // 内在尺寸量算会直接抛异常，理由同 [_rewardStrip]），所以换行由 `Wrap` 自己判。
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: PetSpacing.s2,
            runSpacing: 2,
            children: [
              titleLine,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (titleBadge != null) ...[
                    // 徽标保持**内容宽**（不套 `Flexible`）：它在两种摆位里的可见几何必须
                    // 一致（§60），套上弹性子项会让它的盒子按份额撑到整条宽度、
                    // 胶囊在盒子里居中、位置凭空左移一截（`Align` 拿到有限宽度就不再收缩）。
                    titleBadge!,
                    const SizedBox(width: PetSpacing.s2),
                  ],
                  // 奖励条是这一组里**唯一**的弹性子项：它随时可以让位（窄屏 + 徽标最宽那一档
                  // 只剩几十 dp，条里的 `Flexible(Text)` 因此把面额压到极限），徽标与标题都
                  // 不会被它挤动；正常档位它按内容宽收边（`ConstrainedBox` 那条 40% 上限 + 里面
                  // 的 `Row(min)`），与 `Expanded` 版逐像素一致。
                  Flexible(child: _rewardStrip(context)),
                ],
              ),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: titleLine),
              if (titleBadge != null) ...[
                const SizedBox(width: PetSpacing.s2),
                titleBadge!,
              ],
            ],
          ),
        const SizedBox(height: 4),
        if (hasDescription) _descriptionText(),
        // 奖励条独立占一行（用户口径 2026-10-15 续「奖励做的明显点、卡片高度高点」）：
        // 它排在描述之后、进度事实行之前——文案列因此读成「标题 → 描述 → 奖励 →
        // 进度事实 → 进度条」。与描述之间留一档 8dp，让这条底色块自己站住。
        if (rewardOwnLine) ...[
          const SizedBox(height: PetSpacing.s2),
          _rewardStrip(context),
        ],
        if (hasDescription || rewardOwnLine) const SizedBox(height: 4),
        // 事实行：并进奖励条那一档给它右端留出位置（用户口径 2026-10-15 续七，
        // 见 [rewardInFactRow]；续八把那条钉到文案列右缘）；其余调用方仍是
        // 「一行纯事实文案」，逐像素不变。
        if (!inlineReward && rewardLine.isNotEmpty)
          rewardWithFactLine ? _factRowWithReward(context) : _rewardText(),
        if (hint?.isNotEmpty ?? false) ...[
          const SizedBox(height: 3),
          _hintText(),
        ],
        if (footer != null) ...[const SizedBox(height: PetSpacing.s2), footer!],
      ],
    );
    final chip = chipLabel == null
        ? null
        : PetTaskActionChip(
            busy: busy,
            label: chipLabel!,
            // 状态色与可点性分开读：给 [chipActive] 时以它为准（「已领取」那一档
            // 不可点、但芯片仍亮成功绿），没给就照旧跟随 [enabled]。
            active: chipActive ?? enabled,
            activeColor: actionColor,
          );
    // 芯片自己是按钮那一档（见 [chipOnTap]）：外面套一层 44dp 触控区，里面那层
    // `GestureDetector` 在手势竞技场里先于整卡那一层胜出，点芯片不会顺带进详情页；
    // 可见的芯片本体仍是同一枚、同一个位置，只是多了可点性（§22：可见几何不被最小
    // 触控尺寸撑开——与护理行那枚「预约信息」胶囊同一写法）。
    final action = chip == null || chipOnTap == null
        ? chip
        : PetPressable(
            semanticLabel: chipSemanticLabel ?? chipLabel,
            borderRadius: PetRadius.round,
            enabled: enabled,
            onTap: chipOnTap,
            // 自带落影的面片不裁剪，避免圆角削掉阴影边缘。
            clip: false,
            child: SizedBox(
              height: PetSizes.touchTarget,
              // `Center` 必须带 `widthFactor: 1`：不带时它在**有界**主轴里会撑满可用
              // 宽度（`RenderPositionedBox` 的既有语义，与 [PetTaskActionChip] 那条
              // 「面片内是 Center，有界宽度下会撑满」同一件事）——窄屏版式里芯片本来
              // 落在 `Align(centerRight)` 里、拿到的正是有界宽度，撑满之后会从「贴右缘」
              // 变成「居中」，触控区也会横贯整行。带上它以后这一格永远按内容宽收缩，
              // 只把高度撑到 44dp（§22：可见几何不被最小触控尺寸撑开）。
              child: Center(widthFactor: 1, child: chip),
            ),
          );
    return Container(
      key: cardKey,
      // 面板模式：卡面（白底 / 圆角 / 描边 / 投影）由 [PetTaskPanel] 统一给，
      // 这一行只保留「已领取」那条自己的淡底；推送定位高亮改成一条贴着本行的
      // 珊瑚描边 + 极淡底（面板里没有「卡边框」可换色，见 AGENTS §60：只换强调色，
      // 不改尺寸与布局）。
      decoration: paneled
          ? BoxDecoration(
              color: highlighted
                  ? PetColors.coral.withValues(alpha: 0.06)
                  : claimed
                  ? claimedCardColor ?? PetColors.taskSkinSurfaceMuted
                  : null,
              borderRadius: highlighted
                  ? BorderRadius.circular(PetRadius.card)
                  : null,
              border: highlighted
                  ? Border.all(color: PetColors.coral, width: 2)
                  : null,
            )
          : BoxDecoration(
              color: claimed
                  ? claimedCardColor ?? PetColors.controlSecondary
                  : cardColor ?? PetColors.surface,
              borderRadius: BorderRadius.circular(PetRadius.card),
              border: Border.all(
                color: highlighted
                    ? PetColors.coral
                    : claimed
                    ? claimedBorderColor ?? PetColors.surfaceBorder
                    : borderColor ?? PetColors.peach,
                width: highlighted ? 2 : 1,
              ),
              boxShadow: claimed ? null : PetShadows.xs,
            ),
      child: PetPressable(
        semanticLabel: <String>[
          title,
          if (description?.isNotEmpty ?? false) description!,
          // 奖励接在描述之后读出：它在视觉上就是描述行的一部分，
          // 读屏时与前一句只隔一个 ` · ` 停顿，不会被念成另起一块。
          // 视觉口径自 2026-10-15 续三起只剩面额（`+1`），所以读屏优先读
          // [descriptionRewardSemantic]（完整一句），没给时才回落可见文案。
          if (_rewardSemantic.isNotEmpty) _rewardSemantic,
          if (rewardLine.isNotEmpty) rewardLine,
          if (hint?.isNotEmpty ?? false) hint!,
          // 芯片已经是旁边那颗独立按钮时（[chipOnTap]）不再并进整卡这一句：整卡与芯片
          // 是语义树上两枚按钮，同一件事念两遍只会让读屏用户多听一次（与 [titleBadge]
          // 那枚「预约信息」胶囊同一口径）。
          if (chipOnTap == null && chipLabel != null) chipLabel!,
        ].join(' · '),
        // 面板里的条目是「一条」而不是一张卡：按压涟漪不切圆角，由面板的
        // ClipRRect 负责把首尾两条的涟漪裁到圆角内。
        borderRadius: paneled ? 0 : PetRadius.card,
        // 不可点时两层都要给：`enabled: false` 让无障碍语义标成「不可用」，
        // `onTap: null` 让 [PetPressable] 连按压反馈都不播（它只看 onTap 是否为 null）。
        enabled: enabled,
        onTap: enabled ? onTap : null,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 撑满行高那一档的图位宽度上限 = 卡内容宽度的 [_thumbMaxWidthFactor]
            // （§28：比例算，不写死像素），并保底 [_thumbSize]。内在量算那一遍按这个
            // 上限计宽，量出来的行高只多不少（详见 [_thumb]）。
            final maxThumb = math.max(
              _thumbSize,
              (constraints.maxWidth - _cardHorizontalPadding * 2) *
                  _thumbMaxWidthFactor,
            );
            final leading = _thumb(maxThumb: maxThumb);
            // 「芯片放不下就另起一行」的窄屏分支：判据是卡宽，两种版式一致。
            final narrow = action != null && constraints.maxWidth < 320;
            final Widget content;
            if (imageFillsHeight) {
              // 跟着行高那一档（用户口径 2026-10-12 第三轮）：文案列 + 进度行先拼成一列，
              // 再和图并排；图是「正方形，边长 = min(整行高度, 高度上限)」，而行高正是
              // 文案列的高度、文案列的宽度又要扣掉图的宽度——两个方向互相依赖，只有
              // [IntrinsicHeight] 这种「先量后定」的布局能一次算准（§62 例外：动态尺寸
              // 自适应的根布局）：它先把文案列量一遍得到行高，再把行高交给 `stretch` 定成
              // 图位的可用高度（图自己按 [_thumbFillMaxSide] 收小、在图位里垂直居中，见
              // [_thumb]）。没有配图（或还没出图）时退回单列，几何与加图前一致。
              final body = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                // 图位顶到上限、行高比文案列实际需要的高时，多出来的那一档留白**均分**
                // 在文案列上下（而不是全堆在底边）；文案列本来就填满行高时这一项没有
                // 任何影响。
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (narrow)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        copy,
                        const SizedBox(height: PetSpacing.s2),
                        Align(alignment: Alignment.centerRight, child: action),
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: copy),
                        if (action != null) ...[
                          const SizedBox(width: 10),
                          action,
                        ],
                      ],
                    ),
                  // 进度行挂在**文案列里面**：左端天然与标题、与图右侧对齐，不需要再按
                  // 图宽手算缩进（用户口径 2026-10-12 第三轮：「进度条跟着文案列一起右移」）。
                  if (progress != null) ...[
                    const SizedBox(height: _progressTopGap),
                    _progressRow(),
                  ],
                ],
              );
              content = leading == null
                  ? body
                  : IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          leading,
                          const SizedBox(width: PetSpacing.s3),
                          Expanded(child: body),
                        ],
                      ),
                    );
            } else {
              // 固定 [_thumbSize] 方形图那一档：版式与加图前**逐像素一致**——图与文案同排
              // 一行，进度行挂在整行下方、左端按图位缩进，行高由文案列自然决定。
              final copyRow = Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (leading != null) ...[
                    leading,
                    const SizedBox(width: PetSpacing.s3),
                  ],
                  Expanded(child: copy),
                ],
              );
              final row = Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: copyRow),
                  if (action != null) ...[const SizedBox(width: 10), action],
                ],
              );
              content = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (narrow)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        copyRow,
                        const SizedBox(height: PetSpacing.s2),
                        Align(alignment: Alignment.centerRight, child: action),
                      ],
                    )
                  else
                    row,
                  if (progress != null) ...[
                    const SizedBox(height: _progressTopGap),
                    // 进度行跟着行首配图右移，左端与配图右侧的文案列左边缘齐平
                    // （用户口径 2026-10-12 第二轮：「进度条和右边的文案齐平」）；
                    // 没有配图的那条缩进为 0。
                    Padding(
                      padding: EdgeInsets.only(
                        left: leading == null ? 0 : _thumbIndent,
                      ),
                      child: _progressRow(),
                    ),
                  ],
                ],
              );
            }
            return Padding(
              padding: EdgeInsets.fromLTRB(
                _cardHorizontalPadding,
                paneled ? 12 : _cardVerticalPadding,
                _cardHorizontalPadding,
                paneled ? 12 : _cardVerticalPadding,
              ),
              child: content,
            );
          },
        ),
      ),
    );
  }

  /// 行首那枚配图（[imageFillsHeight] 决定是 [_thumbSize] 见方还是跟着行高放大）；
  /// 调用方没给图（或还没出图）时返回 null、整块不占位。
  ///
  /// **跟着行高那一档**（用户口径 2026-10-12 第三轮，附「陪它遛弯」截图红框）：图是
  /// 「正方形，边长 = 整行高度」，卡越高图越大（保底 [_thumbSize]），图变宽的同时文案列
  /// 与进度行整体右移（用户口径：「文字和进度条向右靠一靠」）。
  ///
  /// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框）：卡片加了
  /// 奖励条之后行高从 82dp 涨到 130dp 上下，图跟着涨到「一整行」就太大了——这一档因此加一条
  /// **高度上限** [_thumbFillMaxSide]：图边长 = `min(行高, 图位宽度上限, 高度上限)`，卡再高
  /// 图也不再放大，多出来的高度在图位里**上下均分**（垂直居中）。
  ///
  /// 行高由**右侧文案列**给出（`IntrinsicHeight` + `stretch` 的紧高度）：这是「先量后定」
  /// 的一遍布局，量的时候图位按 [maxThumb]（= 卡内容宽度的 [_thumbMaxWidthFactor]，
  /// 保底 [_thumbSize]）计宽。上限这一档兜住两件事：
  /// - **不溢出**：真实布局里图位宽度 = `min(行高, maxThumb, 高度上限)` ≤ `maxThumb`，文案列
  ///   因此只会比量算时更宽、不会多折一行（紧高度压下去不会 `RenderFlex overflowed`）；
  ///   量算按上限给宽，最坏也只是行高比实际需要高一档（那点留白由文案列上下均分）。
  /// - **不失控**：文案再长（自由折行的长说明）也不让图把文案列挤成一条缝。
  ///
  /// 图宽没顶到上限时它就是**正方形**——不变形也不裁切（[AspectRatio] 按行高给宽）；
  /// 顶到上限时按上限见方居中（不拉长、不裁切）。`BoxFit.cover` 只在 [Align] 收边之后
  /// 兜底（AGENTS §25：只固定一个解码维度，宽高比由引擎保持），正常档位里它是无操作。
  ///
  /// 已完成/已领取的那条把图调暗到 [_claimedThumbOpacity]，与事实行同一个「办完了」的
  /// 口径（不换图、不改尺寸；奖励条上那枚硬币不跟着压暗，见 [_rewardStrip]）。
  Widget? _thumb({required double maxThumb}) {
    final asset = imageAsset;
    if (asset == null) return null;
    if (!imageFillsHeight) {
      // 固定方框那一档：几何与加图前逐像素一致（行高仍由文案列自然决定）。
      final fixed = SizedBox(
        width: _thumbSize,
        height: _thumbSize,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_thumbRadius),
          child: _thumbImage(
            asset,
            decodeHint: _thumbSize,
            // 固定方框那一档沿用上一版的解码宽度（72dp × 2 档），不因为这一轮改动
            // 把不变的那几族（护理项 / 动作学习）的解码内存一起放大。
            cacheWidth: (_thumbSize * 2).round(),
          ),
        ),
      );
      if (!claimed) return fixed;
      return Opacity(opacity: _claimedThumbOpacity, child: fixed);
    }
    // 图的实际边长 = min(行高, 图位宽度上限 [maxThumb], [_thumbFillMaxSide])：
    // - 「行高」那一项由外层 `stretch` 给（紧高度），保证文案再短图也不比 [_thumbSize]
    //   那版小（行高 ≤ 上限时它正好铺满整行高度）；
    // - 后两项是上限：文案一长会跑赢宽度上限，卡片一高（奖励条那一行）会跑赢高度上限。
    //
    // 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住行首插画）：
    // 卡片为「奖励做的明显点」长高之后，这条「边长 = 整行高度」把图从奖励条上线前的 82dp
    // 一路涨到 130dp 上下、比文案列还重；现在加一条高度上限，图回到原来那一版的体量，
    // 多出来的高度**上下均分**（图在图位里垂直居中），不再由图的边长决定卡高。
    final image = Align(
      alignment: Alignment.center,
      // 正方形包在 [Align] 里按自身尺寸收边（`widthFactor/heightFactor` = 1）：图位宽度
      // 就等于图自己的边长，行更高时图在图位里**垂直居中**。
      widthFactor: 1,
      heightFactor: 1,
      // 上限放**里层**（紧贴 [AspectRatio]）：`stretch` 进来的紧高度被 [Align] 放松成上界
      // 之后，里层这组上限才真的作用于布局（放外层会被紧高度顶掉：`enforce` 会把
      // `maxHeight` 抬到紧高度上去）。
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.max(maxThumb, 0.0),
          maxHeight: _thumbFillMaxSide,
        ),
        child: AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_thumbRadius),
            child: _thumbImage(
              asset,
              decodeHint: _thumbFillMaxSide,
              cacheWidth: _thumbDecodeWidth,
            ),
          ),
        ),
      ),
    );
    if (!claimed) return image;
    return Opacity(opacity: _claimedThumbOpacity, child: image);
  }

  /// 配图本体：`decodeHint` 是**内在尺寸**的参考宽度（不是显示尺寸——显示尺寸由外层
  /// 方框 / [AspectRatio] 决定，紧约束进来时它会盖掉这个请求值，见 §28）；
  /// `cacheWidth` 只固定解码宽度这一个维度，宽高比由引擎保持（§25）。
  Widget _thumbImage(
    String asset, {
    required double decodeHint,
    required int cacheWidth,
  }) => Image.asset(
    asset,
    width: decodeHint,
    fit: BoxFit.cover,
    cacheWidth: cacheWidth,
    filterQuality: FilterQuality.medium,
  );

  /// 进度行：一条 6dp 圆角条 + 顶在行尾的百分比读数。
  ///
  /// 用户口径 2026-10-13（**第四轮，需求变更**，附「陪它遛弯」截图红框）：读数**右对齐
  /// 顶到卡内最右边**，条吃满读数左边剩下的宽度（`Expanded` + 行尾读数），整行不再留白。
  /// 读数框给 [PetType.caption] 下 `100%` 的宽度兜底（[_progressValueWidth]）并右对齐：
  /// 同一组卡片里数字右边缘一致、条长也一致，位数（`0%` / `100%`）不会让条跳来跳去。
  ///
  /// 条高 6dp、轨道 [PetColors.controlSecondary]、填充色、百分比取整口径（不满一格不进位）
  /// 一律未动。
  ///
  /// 这里不能再拿 [LayoutBuilder] 取行宽：进度行挂在文案列里，文案列要参与
  /// [IntrinsicHeight] 的内在尺寸量算，而 `LayoutBuilder` 在内在量算里会直接抛异常。
  Widget _progressRow() {
    final fraction = progress!.clamp(0.0, 1.0).toDouble();
    return Row(
      key: const ValueKey('pet-task-progress-row'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: _progressBar(fraction)),
        const SizedBox(width: _progressValueGap),
        // 让位兜底：极窄屏 / 极限字号下读数框可以比兜底宽度更宽（不裁字），此时由条
        // 让位缩短；正常档位里框就是 [_progressValueWidth]，条长与数字右边缘都稳定。
        Container(
          constraints: const BoxConstraints(minWidth: _progressValueWidth),
          alignment: Alignment.centerRight,
          child: Text(
            _progressPercentLabel(fraction),
            key: const ValueKey('pet-task-progress-value'),
            maxLines: 1,
            softWrap: false,
            textScaler: expandText ? null : PetType.fixedTextScaler,
            style: TextStyle(
              // 满格转成功绿（与条的完成态同色系），其余沿用卡片墨字：这条数字是
              // 读数，不跟奖励橙那行事实文案抢强调。
              color: claimed ? PetColors.success : PetColors.text,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }

  /// 进度条：6dp 圆角条 + 任务页族主行动色填充（满了转成功绿由调用方给色）。
  ///
  /// 轨道沿用工程既有的次要底色 [PetColors.controlSecondary]。
  Widget _progressBar(double fraction) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(PetRadius.round),
      child: SizedBox(
        height: _progressBarHeight,
        child: LinearProgressIndicator(
          value: fraction,
          color: progressColor ?? PetColors.taskSkinAction,
          backgroundColor: PetColors.controlSecondary,
        ),
      ),
    );
  }

  /// 百分比读数：整数百分比，**不满一格不进位**（99.6% 仍读 99%），只有真的到
  /// 1.0 才给 `100%`——不让「数字说满了、条却没满」这种自相矛盾的读数出现。
  String _progressPercentLabel(double fraction) =>
      '${fraction >= 1 ? 100 : (fraction * 100).floor()}%';

  /// 奖励条进读屏语义的那串字：优先 [descriptionRewardSemantic]（完整口径），
  /// 没给时回落可见文案 [descriptionReward]；两者都空则整段不出现。
  String get _rewardSemantic {
    final spoken = descriptionRewardSemantic?.trim() ?? '';
    if (spoken.isNotEmpty) return spoken;
    return descriptionReward?.trim() ?? '';
  }

  /// 奖励条：对勾（已完成）+ 毛球硬币 + 奖励口径（续七起也可并到进度事实行右端，
  /// 见 [rewardInFactRow]，不再只能独立占一行）。
  ///
  /// **底与描边自 2026-10-15 续十二起下线**（用户口径：「感觉这个任务奖励不需要加底框」，
  /// 见 [_rewardBadge]）。所以下面这段历史里凡是「面 / 边 / 半径 / 小胶囊」的说法，都只
  /// 描述那一轮的样子；条内**内衬 / 硬币 / 字号 / 条的位置**这条主线一直有效。
  ///
  /// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那串
  /// 「完成 +1 毛球」）：奖励要**一眼可见**，所以给它自己的底色、自己的描边、自己的
  /// 一行，以及全卡仅次于标题的那一档排印（14dp / w900，标题是 14dp / w900 的墨字，
  /// 奖励靠这枚橙底块与硬币与整屏的灰字拉开层级；那圈底框已在续十二下线，拉开层级的
  /// 只剩字号、橙字与那枚彩色硬币）。上一轮「接在描述行末尾、与描述
  /// 同档字号」的写法已作废（那版描述与奖励互相抢宽度，窄屏上两头都被截）。
  ///
  /// 用户口径 2026-10-15 续三（**需求变更**，附「陪他成长 · 每日必做」截图红框）：条里
  /// 的文字收成**纯面额**（`+1`）——硬币已经画出单位，清单本身已经说明「做完才有」，
  /// 原来那句「完成 +1 毛球」在一屏六条上把这两截各重复六遍。条的面 / 边 / 内衬 / 硬币
  /// 尺寸与位置都不动，只是通栏观感明显变小（短文案下它就是贴着文案列左缘的一枚小胶囊）。
  ///
  /// 宽度（§28：按比例算，不写死像素）：条内文字先按字号**换行**，最多
  /// [_rewardStripTextMaxLines] 行；外面罩一层 [_descriptionRewardMaxWidthFactor] × 屏宽的
  /// 宽度上限，真放不下才省略号收尾（自续八起两档共用这一份带上限的条，见 [_rewardStrip]）。
  /// 条本身 `MainAxisSize.min`——奖励短（`+1`）时它就是一枚小胶囊，不通栏：独立占一行时
  /// 贴文案列左缘，并到事实行时贴文案列**右缘**（与进度条的 `0%` 读数同一列）。
  ///
  /// 已做到 / 已领取那一档换成**成功绿那一套**（续十二前是白面 + 绿描边 + 绿字，
  /// 底框下线后只剩绿字与行首那枚对勾），与卡上满格的
  /// 进度条、「100%」读数同一门「办完了」的语言；硬币按原色画。
  ///
  /// 用户口径 2026-10-15 续五（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住那张 100% 的
  /// 卡）：「已经完成的任务需要有已经获得毛球的信息展示，位置的话保持和未完成的位置一致」
  /// ——做完之后也要摆出「这枚毛球已经到手」。而完成态原来的面取
  /// [PetColors.taskSkinSurfaceMuted]，与完成态卡面（调用方给的 `claimedCardColor` 正是
  /// 这枚）**同色**：整条只剩一圈发丝边，等于没画。因此完成态改成白面
  /// （[PetColors.taskSkinSurface]）——在薄荷白卡面上压出一枚小胶囊，边与字接住成功绿
  /// （白面与绿边已随续十二的底框下线一起撤销：没有底框之后「面与卡面同色」这件事不再
  /// 存在，完成态只剩绿字 + 对勾）；
  /// 硬币也不再压暗到 [_claimedThumbOpacity]：条里那枚就是**已经到手**的那枚毛球，压暗会把它
  /// 读成「还没拿到」。
  ///
  /// 用户口径 2026-10-15 续六（**需求变更**，同一张截图，红框改圈住条里的「已得 +1」）：
  /// 「不用写已得吧，直接打钩会不会好点」——续五那版把状态写进条里那两个字上；这一版
  /// **状态改由行首一枚对勾画出来**（见 [_rewardCheckSize]），条里的文字与未完成那张逐字
  /// 一致（都是纯面额 `+1`）：两档的差别只剩「对勾 + 成功绿」与「无对勾 + 奖励橙」这两处
  /// 视觉信号，不再靠多印两个字。面 / 边 / 内衬 / 半径 / 硬币尺寸与条的位置一律未动（§28），
  /// 只有完成态多了一枚 15dp 的对勾与 4dp 的间距。
  ///
  /// 这里不能改用 [LayoutBuilder] 取行宽：奖励条挂在文案列里，文案列要参与
  /// [imageFillsHeight] 那一支的 [IntrinsicHeight] 内在尺寸量算，而 `LayoutBuilder`
  /// 在内在量算里会直接抛异常（同 [_progressRow]）。所以上限按屏宽比例给。
  ///
  /// 用户口径 2026-10-15 续七（**需求变更**，同一张截图红框圈住这条奖励条）：
  /// 「奖励条的位置挪到进度事实行的右边」——并过去的是**条的位置**，条的形态一律不动。
  /// 因此条身这一段（面 / 边 / 内衬 / 半径 / 对勾 / 硬币 / 字）拆成 [_rewardBadge]，
  /// 两种摆位共用同一份实现（AGENTS §56/§58：同一结构只写一次）；本方法只剩「条的宽度
  /// 上限」这一件事（[LayoutBuilder] 取行宽的行不通，理由见上）。
  ///
  /// 用户口径 2026-10-15 续八（**需求变更**，附件截图红框圈住那枚「毛球 +1」胶囊）：
  /// 「这个右对齐展示」——续七把宽度上限只判给「独立一行」那一档（并到事实行的条改由
  /// `Flexible` 收边），续八改回**两档共用这一份带上限的条**：并进事实行时它是定宽尾件，
  /// 上限在那一档只是「万一奖励文案很长」的兜底（量算见 [_factRowWithReward]）。
  Widget _rewardStrip(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth:
            MediaQuery.sizeOf(context).width * _descriptionRewardMaxWidthFactor,
      ),
      child: _rewardBadge(),
    );
  }

  /// 事实行 + 右端奖励条（用户口径 2026-10-15 续七，见 [rewardInFactRow]）。
  ///
  /// 一行两条短信息：左边一句事实（「已记录 0/90 分钟」这类纯进度），右边一枚
  /// 硬币面额胶囊。奖励条**顶到文案列右缘**（与下方进度条的 `0%` 读数同一列），与左边那句
  /// 只在极窄屏 / 极限字号下才互相挤压：那一档由事实行先省略号收尾（**钉死一行**，不给它
  /// 折行去挤奖励条——事实行的完整明细本来就有下一级记录页可读），奖励条再按自己的宽度上限
  /// 把文字换行（最多 [_rewardStripTextMaxLines] 行）——奖励是这一行里更该完整露出的那半句
  /// （第一层看得见奖励的口径未变，见 [descriptionReward]）。
  ///
  /// **为什么左边用 [Expanded]、右边不留 `Flexible`**（用户口径 2026-10-15 续八，附截图
  /// 红框圈住那枚「毛球 +1」：「这个右对齐展示」）：续七那版两边都是弹性子项
  /// （`Expanded(flex: 1)` + `Flexible(flex: 1)`），而 `RenderFlex` 的弹性分配是
  /// `剩余空间 / 总 flex`——两枚各拿**一半行宽**（`_computeSizes` 第二遍：`spacePerFlex`）。
  /// 事实句短、它的盒子又是硬宽度，于是那半行右半边空着，奖励条接在盒子后面，落点读到
  /// 「文案列正中」而不是右缘。这一版把条退回**非弹性子项**：`RenderFlex` 先按内在宽量出
  /// 它（`非弹性子项在主轴上拿的是无界约束`），`Expanded` 再吃掉剩下的**全部**宽度，
  /// 条右缘因此钉在文案列右缘。窄屏下先让位的仍是事实句（它的框宽被压到剩余宽度、
  /// 文本自己省略号收尾），条只受 [_descriptionRewardMaxWidthFactor] 那条上限约束。
  ///
  /// 这里同样不能改用 [LayoutBuilder]（理由同 [_rewardStrip] 上方的说明）：事实行与奖励条
  /// 都按内容宽收缩，左边那句用 [Expanded] 吃满剩余宽度。
  Widget _factRowWithReward(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(child: _rewardText(singleLine: true)),
      const SizedBox(width: PetSpacing.s2),
      _rewardStrip(context),
    ],
  );

  /// 奖励条条身：对勾（完成态）+ 毛球硬币 + 面额（续十二前还坐在一枚淡底胶囊上，
  /// 底框已下线，见下）。
  ///
  /// 摆位有三种（2026-10-15 续十起任务模块三族统一走第一种），形态完全一致
  /// （内衬 / 硬币尺寸 / 字号都不随位置变）：
  /// - **贴标题行右端**：由 `build` 的标题行摆成非弹性尾件（[rewardInTitleRow]），
  ///   排在 [titleBadge] 右边（`Wrap(spaceBetween)` 那一段的实际落点见该方法注释）；
  /// - **独立一行**：由 [_rewardStrip] 罩一层宽度上限后排在描述之后（贴文案列左缘）；
  /// - **并到事实行右端**：由 [_factRowWithReward] 摆成非弹性尾件，**贴文案列右缘**，
  ///   宽度同样受 [_rewardStrip] 那条上限兜底。
  ///
  /// 用户口径 2026-10-15 续十二（**需求变更**，附「陪他成长 · 每日必做」截图，圈住那枚
  /// 「毛球 +1」）：「感觉这个任务奖励不需要加底框」——续五 / 续六那两轮的**底**
  /// （未做到是 [PetColors.taskSkinRewardSoft]，做到之后是卡面白）与**描边**（奖励橙 /
  /// [PetColors.success] 各压到 0.28）一起下线：奖励是**读数**不是动作，那圈底框在标题行里
  /// 与护理行那枚「预约信息」胶囊长得像同一类可点的东西（可点的动作只有行尾那枚芯片）。
  /// 剩下的只有「对勾（完成态）+ 硬币 + 字」，状态仍靠绿字 / 对勾与橙字区分。
  ///
  /// 内衬（[_rewardStripPadding]）**照旧留着**：它原来撑的是「胶囊里的墨」，
  /// 现在撑的是「条占的高度与左右落点」——三档的条内文字位置、与标题 / 事实行 /
  /// 进度条读数的对齐关系、以及整卡高度因此一寸不动（§28：底框下线不牵动版式）。
  Widget _rewardBadge() {
    final reward = descriptionReward!.trim();
    // 奖励条这一档的「已经到手」态：给 [rewardClaimed] 时以它为准（护理那一族的卡面
    // 不跟着转灰，见该参数注释），没给就跟随卡片状态（既有调用方逐像素不变）。
    final claimedReward = rewardClaimed ?? claimed;
    // 只有内衬、没有底与描边：`Padding` 与下线前那枚 `Container`（同一份 padding、
    // 同一份子级 `Row`）量出来的盒子逐像素一致，差的只是那圈底框。
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _rewardStripPadding,
        vertical: _rewardStripPadding / 2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 完成态行首那枚**对勾**（用户口径 2026-10-15 续六）：「这枚已经到手」这一截
          // 改由它对勾画出来（原来那两个字「已得」在一屏六条上重复六遍，而条下方那行
          // 进度事实本来就在说同一件事）。同样不进无障碍语义——那条完整口径
          // （`descriptionRewardSemantic`）已经在 [PetPressable.semanticLabel] 里读过一遍了。
          if (claimedReward) ...[
            const ComicIcon(
              LucideIcons.check,
              size: _rewardCheckSize,
              color: PetColors.success,
            ),
            const SizedBox(width: _rewardCheckGap),
          ],
          // 毛球硬币（全 App 唯一那份彩色线团绘制）：把「毛球」这个单位画出来，
          // 橙字因此不必靠加宽来强调。装饰性图标不进无障碍语义——那条口径
          // （`descriptionRewardSemantic`）已经在 [PetPressable.semanticLabel] 里读过一遍了。
          // 完成态同样按原色画（用户口径 2026-10-15 续五）：那枚硬币就是已经到手的那一枚。
          const SizedBox(
            width: _rewardCoinSize,
            height: _rewardCoinSize,
            child: FurballIcon(),
          ),
          const SizedBox(width: _rewardCoinGap),
          Flexible(
            child: Text(
              reward,
              maxLines: _rewardStripTextMaxLines,
              textScaler: expandText ? null : PetType.fixedTextScaler,
              style: TextStyle(
                // 完成态转成功绿（与卡上满格进度条、100% 读数同一门「办完了」的语言，
                // 用户口径 2026-10-15 续五）；未做到仍是奖励橙（[rewardColor]）。
                color: claimedReward
                    ? PetColors.success
                    : rewardColor ?? PetColors.taskSkinReward,
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 说明行文案（截图里标题下面那一行灰字）。
  Widget _descriptionText() => Text(
    description ?? '',
    maxLines: compactText ? 1 : (expandText ? null : 2),
    overflow: compactText || !expandText
        ? TextOverflow.ellipsis
        : TextOverflow.visible,
    textScaler: expandText ? null : PetType.fixedTextScaler,
    style: const TextStyle(
      color: PetColors.textSecondary,
      fontSize: PetTextSize.caption,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.medium,
    ),
  );

  /// 事实行文案（如「已记录 0/90 分钟」「还差 50 分钟」）。
  ///
  /// 奖励口径自 2026-10-15 起不再走这一行（改由 [descriptionReward] 接在描述行末尾），
  /// 这里只剩「现在做到哪了」这类事实；行首小图标（毛球硬币）随奖励标签一起下线，
  /// 所以它现在永远是一行纯文本。
  ///
  /// [singleLine] 只给「并到奖励条那一行」用（见 [_factRowWithReward]）：那一行里右边
  /// 还有一枚奖励条，事实句必须**钉死一行、先让位**（超出省略号收尾），否则它会自己折行把
  /// 奖励条挤到下一行去——那样又回到了改版前「奖励占一行」的样子。默认档（false）沿用
  /// 各调用方的既有行数口径，逐像素不变。
  Widget _rewardText({bool singleLine = false}) => Text(
    rewardLine,
    maxLines: singleLine ? 1 : (compactText ? 1 : (expandText ? null : 2)),
    softWrap: !singleLine,
    overflow: singleLine || compactText || !expandText
        ? TextOverflow.ellipsis
        : TextOverflow.visible,
    textScaler: expandText ? null : PetType.fixedTextScaler,
    style: TextStyle(
      color: claimed
          ? PetColors.textTertiary
          : rewardColor ?? PetColors.likeHeart,
      fontSize: PetTextSize.caption,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.heavy,
    ),
  );

  /// 补充提示行（未达成原因、进度等）。与标题/描述同一个 `expandText` 口径：
  /// 允许自然换行的调用方（口径说明较长、没有下一级可读）不受影响；紧致条收成
  /// 单行省略。
  Widget _hintText() => Text(
    hint!,
    maxLines: compactText ? 1 : (expandText ? null : 2),
    overflow: compactText || !expandText
        ? TextOverflow.ellipsis
        : TextOverflow.visible,
    textScaler: expandText ? null : PetType.fixedTextScaler,
    style: const TextStyle(
      color: PetColors.textTertiary,
      fontSize: PetTextSize.micro,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.medium,
    ),
  );
}

/// 奖励条那一整条的**宽度上限**（占屏宽比例，§28：按比例算，不写死像素）。
///
/// 上限只兜两件事，正常文案都用不到它：
/// - **不反客为主**：奖励再长（较长的奖励说明）也只能占四成
///   屏宽，超出先换行（[_rewardStripTextMaxLines] 行）再省略号收尾；
/// - **不撑爆窄屏**：320dp 屏 + 1.35 倍字号下条宽约 128dp，仍在一张卡的文案列之内，
///   不会把卡片顶出屏幕。
const double _descriptionRewardMaxWidthFactor = 0.4;

/// 奖励条的内衬（dp，token 级参数）：左右各 [PetSpacing.s3]、上下各一半。
///
/// 它原来是「一枚贴着文案列左缘的小胶囊」的内衬（胶囊的底 / 边自 2026-10-15 续十二起
/// 下线，见 [_rewardBadge]）；底框去掉之后这一档**照旧保留**，因为它同时担着另一件事：
/// 撑出条占的高度与左右落点，让奖励在标题行里的位置、与事实行 / 进度条读数的对齐、
/// 以及整卡高度都不因底框下线而挪动（§28：只去掉那圈框，不牵动版式）。
const double _rewardStripPadding = 12;

/// 奖励条行首那枚毛球硬币的边长与它到文字的间距（dp）。硬币与 14dp 的字排在一起时
/// 体量相当，行高由它这一档撑起来。
const double _rewardCoinSize = 16;
const double _rewardCoinGap = 5;

/// 完成态奖励条行首那枚**对勾**的边长与它到硬币的间距（dp）。
///
/// 用户口径 2026-10-15 续六（**需求变更**，附「陪他成长 · 每日必做」截图，红框圈住那张
/// 100% 卡上的「已得 +1」）：「不用写已得吧，直接打钩会不会好点」——条里的**文字**因此与
/// 未完成那张逐字一致（都是纯面额 `+1`），「已经到手」这一截只由这枚对勾承担。
///
/// 边长取 [_rewardCoinSize] 减 1（15dp）：与 14dp / w900 的字、16dp 的硬币排在同一行时
/// 体量相当，不抢硬币与面额的位置；间距比 [_rewardCoinGap] 再紧一档，对勾与硬币读成
/// 一组「已到手的毛球」，而不是两个各自独立的图标。
const double _rewardCheckSize = 15;
const double _rewardCheckGap = 4;

/// 奖励条文字最多几行：先换行、再省略号（窄屏 + 大字号下较长的奖励说明正好占两行，
/// 不必被截成半句）。
const int _rewardStripTextMaxLines = 2;

/// 卡内容左右内边距（dp，token 级参数）。图位宽度上限要按「卡内容宽度」算，所以
/// 这一档提出来共用，避免两处各写一个 14。
const double _cardHorizontalPadding = 14;

/// 卡内容上下内边距（dp，token 级参数）。
///
/// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图）：卡里的信息
/// （标题 / 描述 / 奖励条 / 进度事实 / 进度条）多了一层，13dp 的上下衬边在五行的卡上
/// 已经显得挤；按 [PetSpacing.s4] 放宽一档，卡间还是一屏五六张的节奏。面板里的「一条」
/// （[PetTaskCard.paneled]）不走这一档：它的上下由面板的行高给。
const double _cardVerticalPadding = PetSpacing.s4;

/// 行首任务配图的**保底**边长与圆角（token 级参数）。
///
/// 用户口径 2026-10-12（**第二轮，需求变更**，附「每天小事 · 陪它遛弯」截图红框）：
/// 行首这枚配图**再放大一档**——56dp 时整张缩略图在一屏清单里偏小，牵着狗遛弯还是
/// 陪它玩球要凑近才分得清；放大到 [_thumbSize] 后「一眼看出这条在做什么」才成立。
/// 与「附近门店 / 周边宠物学校」行首那张 56dp 门店图**从此不同档**（那两处不在本次
/// 口径内，保持 56dp 不变）。
///
/// 用户口径 2026-10-12（**第三轮，需求变更**）：这枚图不再固定 72dp——它按**整行高度**
/// 撑成正方形（见 [_thumb]），[_thumbSize] 从此是**保底边长**（文案再短也不会比这版
/// 小）。既有卡面的文案高度基本都在 84dp 以上，所以实际显示尺寸是「比 72dp 更大」，
/// 与第二轮的放大方向一致。
///
/// 用户口径 2026-10-15 续（**需求变更**）：跟着行高放大那一档加了高度上限
/// [_thumbFillMaxSide]，[_thumbSize] 仍是它的保底边长。
const double _thumbSize = 72;
const double _thumbRadius = PetRadius.sm;

/// 「跟着整行高度放大」那一档（[PetTaskCard.imageFillsHeight]）的图位宽度上限：
/// 卡内容宽度的比例（§28：不写死像素，按比例算），并保底 [_thumbSize]
/// （窄屏上不会比固定 72dp 那版还小）。
///
/// 行高由文案长度决定——不设上限，文案一旦变长就会把图拉大、把文案列越挤越窄、卡高成倍长。
/// 0.42 是「图最多占掉四成出头内容宽度」的口径，只在文案异常长时才兜底（那时图按上限见方
/// 居中、不再追着行高拉长）；正常档位里先咬住的是高度上限 [_thumbFillMaxSide]。
const double _thumbMaxWidthFactor = 0.42;

/// 「跟着整行高度放大」那一档（[PetTaskCard.imageFillsHeight]）的**边长上限**：
/// 图不再跟着卡片高度无限放大，最多 [_thumbFillMaxSide] 见方。
///
/// 用户口径 2026-10-15 续（**需求变更**，附「陪他成长 · 每日必做」截图红框圈住行首插画）：
/// 「左边的插画太大了，还是和原来一样大小，但是垂直居中就行了」——卡片为了「奖励做的明显点」
/// 长高了一行（[_cardVerticalPadding] 加一档 + 奖励条那一行），而图位边长原本 = 整行高度，
/// 于是从奖励条上线前的 82dp 一路涨到 130dp 上下、比文案列还重。这一档给图一条 84dp 的高度
/// 上限（≈ 奖励条上线前那一版在 390dp 上的实测 82dp）：卡再高图也不放大，多出来的高度在
/// 图位里**上下均分**（见 [_thumb]），文案列同时拿回被图占掉的约 48dp 宽度。
const double _thumbFillMaxSide = 84;

/// 行首配图的解码宽度（像素）。
///
/// 跟着行高那一档的边长实测 72~[_thumbFillMaxSide]dp，按「最大显示边长（84dp）× 3 档屏 =
/// 252」取整给 256；仍只固定一个维度，宽高比由引擎保持（AGENTS §25）。
const int _thumbDecodeWidth = 256;

/// 已完成 / 已领取那条**行首配图**的不透明度。
///
/// 奖励条上那枚毛球硬币自 2026-10-15 起不再跟着压暗（条里读的是「这枚已经到手」，
/// 见 [_rewardStrip]），这里只剩配图这一处，数值未动。
const double _claimedThumbOpacity = 0.55;

/// 进度条的条高与它到上方文案的间距（token 级参数：条高沿用
/// `pet_daily_record_page` 的每日进度条 6dp，间距沿用卡内 8dp 档）。
const double _progressBarHeight = 6;
const double _progressTopGap = 8;

/// 固定方框那一档里，进度行随行首配图右移的距离：图宽 + 图到文案的间距——与文案列
/// [_thumbSize] + [PetSpacing.s3] 的缩进同值（用户口径 2026-10-12 第二轮）。没有配图的
/// 那条缩进为 0，几何与加图前完全一致。
const double _thumbIndent = _thumbSize + PetSpacing.s3;

/// 进度行里读数的**兜底框宽**与它到条尾的间距（用户口径 2026-10-13 第四轮：读数右对齐
/// 顶到卡内最右边，条吃满它左边剩下的宽度；框宽按 `100%` 给足，条长因此不随位数变化）。
/// 条长本身仍是由行宽算出来的相对值，不写死像素（§28）。
const double _progressValueGap = PetSpacing.s2;
const double _progressValueWidth = 40;

/// 任务区分组头卡：圆形图标 + 标题 + 玩法提示 + 口径说明。
///
/// 「每日任务」「成长补给」「门店任务」三处分组头卡结构一致，只差图标、
/// 文案与 key，收敛为同一实现（AGENTS §56/§58）。
class PetTaskSectionHeaderCard extends StatelessWidget {
  const PetTaskSectionHeaderCard({
    required this.title,
    required this.hint,
    required this.note,
    required this.icon,
    this.accent = PetColors.likeHeart,
    this.trailing,
    this.cardKey,
    this.hintMaxLines = 2,
    super.key,
  });

  final String title;

  /// 玩法提示（较长，允许按调用方需要多行）。
  final String hint;

  /// 口径说明（奖励如何计入等）。
  final String note;

  final IconData icon;

  /// 分组强调色（图标与图标底座）。默认品牌珊瑚，既有三处调用方观感不变；
  /// 任务中心「线下任务」传门店绿，让两个分组在同一个浅底版式里仍可区分。
  final Color accent;

  /// 标题行尾可选进度/状态胶囊（为 null 时不占位，既有调用方观感不变）。
  final Widget? trailing;

  /// 外层容器 key（页面测试按分区定位）。
  final Key? cardKey;

  final int hintMaxLines;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.peach),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: ComicIcon(icon, size: 21, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hint,
            maxLines: hintMaxLines,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textSecondary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.medium,
            ),
          ),
        ],
      ),
    );
  }
}

/// 任务卡右侧状态/动作芯片（与 [PetTaskCard] 配套的通用样式）。
///
/// 用户口径 2026-10-11（附「陪他成长 · 日常护理」截图，红框圈住四条护理项的
/// 「去看看」）：本页行尾那颗主行动芯片统一使用全 App 唯一的**珊瑚玻璃胶囊**材质
/// （[PetAccentCapsuleFace]：1.5dp 发丝亮边 + 上段受光 + 中段最饱和 + 贴底抬亮 +
/// 两端弧面内暗 + 三层柔影；与 `PetPrimaryActionButton` 同一份实现，AGENTS §56/§58）。
///
/// 口径边界（AGENTS §60：只换材质，不动几何、配色与状态语义）：
/// - **几何一律沿用旧值**：可见高 32dp、最小宽 76dp、左右内边距 12dp、
///   圆角 [PetRadius.round]、字号 [PetType.caption]、字重 w800、进度 loading 14dp；
/// - **只有「主行动珊瑚」那一支换材质**（[activeColor] 显式给成品牌强调色
///   [PetColors.coral] / [PetColors.taskSkinAction]）。失败态「已签到 / 已领到」的
///   成功绿与未激活的灰底仍是平底胶囊——它们读的是**状态**，不是「点这里办事」的
///   主行动；[activeColor] 为空时的旧默认色 [PetColors.likeHeart] 同样保持平底，
///   免得调用方给的颜色被材质静默改成珊瑚；
/// - busy 仍是同一颗 14dp 白圈 loading，压在玻璃面上。
class PetTaskActionChip extends StatelessWidget {
  const PetTaskActionChip({
    required this.label,
    required this.active,
    this.busy = false,
    this.activeColor,
    super.key,
  });

  /// 可见高度（含上下各一条发丝亮边），与换材质前的实色块一致。
  static const double _height = 32;

  /// 最小可见宽度（旧实色块口径），短文案（「去看看」）时保持同一枚芯片的体量。
  static const double _minWidth = 76;

  /// 左右内边距（旧实色块口径）。
  static const double _horizontalPadding = 12;

  /// 进度 loading 的方框边长（旧实色块口径）。
  static const double _busySize = 14;

  final String label;
  final bool active;
  final bool busy;
  final Color? activeColor;

  /// 这一支是否走**珊瑚玻璃胶囊**（全 App 唯一主行动材质）。
  ///
  /// 判据只看「强调色是不是品牌珊瑚」：任务页族的主行动色 [PetColors.taskSkinAction]
  /// 就是 [PetColors.coral] 本身（见 token 注释），所以页面上未完成的护理项、
  /// 每日任务与动作学习入口都是它；已完成的成功绿不是。
  bool get _primaryFace =>
      active &&
      (activeColor == PetColors.coral ||
          activeColor == PetColors.taskSkinAction);

  @override
  Widget build(BuildContext context) {
    final foreground = active ? PetColors.onCoral : PetFlatButtons.softInk;
    final content = busy
        ? SizedBox(
            width: _busySize,
            height: _busySize,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        : Text(
            label,
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: foreground,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          );
    if (_primaryFace) {
      // 外面这层 `Row`（min）给材质面片**无界主轴**：面片内是 `Center`，
      // 有界宽度下它会撑满可用宽度（窄屏版式里芯片会因此变成通栏），
      // 所以行内也要按「内容宽」收缩，跟换材质前那颗实色块一样只占文案宽。
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: _minWidth),
            child: PetAccentCapsuleFace(
              height: _height,
              // 2026-10-28 用户口径：「记录按钮不够方」——这枚只有 32dp 高，
              // 14 的半径已接近半圆（读起来还是圆的）；再收一档到 **10**。
              radius: 10,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: _horizontalPadding,
              ),
              // 落影沿用主行动按钮那三层 [PetShadows.actionPill]（用户口径就是「和赠送弹窗
              // 那颗一致」）。试过按小控件收成同页分签那枚 [PetShadows.taskTabCoralThumb]：
              // 珊瑚环境光 blur 10 在 32dp 的小片子上会从下缘糊出一圈红雾，放大后比主按钮
              // 那版更浑；`actionPill` 的头一层暖白光晕压在**白卡**上几乎看不见，轮廓反而
              // 更干净，故保留默认值（对比图见 `codex_log/task_chip_glass_preview/`）。
              child: content,
            ),
          ),
        ],
      );
    }
    final background = active
        ? activeColor ?? PetColors.likeHeart
        : PetFlatButtons.softFace;
    return Container(
      height: _height,
      constraints: const BoxConstraints(minWidth: _minWidth),
      padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: content,
    );
  }
}

/// 任务详情页 hero 的状态胶囊语义色。
///
/// 门店任务详情页与每日任务详情页的胶囊结构一致、只差状态色，收敛为同一实现
/// （AGENTS §56/§58）。
enum PetTaskStatusTone {
  /// 可参与 / 待领取：任务页奖励橙（用户口径 2026-10-08）。
  ///
  /// 这三处胶囊都坐在浅色「淡黄 → 薄荷」hero 上，薄荷绿胶囊压在薄荷渐变上会糊，
  /// 橙在黄绿底上最跳、也正好是这一套皮肤的奖励强调色（主行动色已于用户口径
  /// 2026-10-10 改回品牌珊瑚，这条「橙在黄绿底上最跳」的判断不变）。
  active,

  /// 进行中：琥珀警示色。
  pending,

  /// 已完成 / 已领取：成功绿。
  done,

  /// 已过期 / 不可参与：中性灰。
  muted,
}

/// 任务详情页 hero 右上角的状态胶囊（可参与/进行中/已完成/已过期/已领取）。
class PetTaskStatusPill extends StatelessWidget {
  const PetTaskStatusPill({required this.label, required this.tone, super.key});

  final String label;
  final PetTaskStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      PetTaskStatusTone.active => (PetColors.taskSkinReward, Colors.white),
      PetTaskStatusTone.pending => (PetColors.warning, Colors.white),
      PetTaskStatusTone.done => (PetColors.success, Colors.white),
      PetTaskStatusTone.muted => (
        PetColors.surfaceMuted,
        PetColors.textTertiary,
      ),
    };
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        label,
        maxLines: 1,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: foreground,
          fontSize: PetTextSize.micro,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 任务清单的「一个任务一个卡片」竖排骨架：每条任务各占一张自己的卡
/// （卡面由 [PetTaskCard] 给，即 [PetTaskCard.paneled] 为 false 的那一支），
/// 卡与卡之间留 [PetSpacing.s3] 的竖向空隙。
///
/// 用户口径 2026-10-09（**第二轮，需求变更**，附任务中心截图）：任务清单不要同一天
/// 上一轮那种「一张白卡里多条 + 发丝分隔线」，改成「一个任务一个卡片」，同一天的两次
/// 口径以本条为准。四条清单共用这一条排法：每日任务、每天小事、护理项、动作学习入口。
///
/// 与 [PetTaskPanel] 是一对相反的排法：**任务**一条一张卡用本组件，详情页的**信息条**
/// （[PetTaskInfoRow]）仍在同一张卡里一条一条排（那个场景没有「一卡一任务」的语义）。
class PetTaskCardList extends StatelessWidget {
  const PetTaskCardList({required this.children, this.cardKey, super.key});

  /// 清单里的任务卡，按顺序排下来（两条之间自动留一段竖向空隙）。
  final List<Widget> children;

  /// 外层容器 key（页面测试按分组定位整段清单）。
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    // 一条都没有时不占位（与 [PetTaskPanel] 同一口径：空清单什么都不画，
    // 不留一段无名空白）。
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      key: cardKey,
      // 撑满可用宽度：卡内文案列用的是 `Expanded`，需要一张有界宽度的卡。
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) const SizedBox(height: PetSpacing.s3),
          children[index],
        ],
      ],
    );
  }
}

/// 任务页族的「一条一条」面板：同一张白卡里装多条任务行，行间用发丝分隔线分条。
///
/// 用户口径 2026-10-09（附红果系「赚钱」任务页截图）：任务页族的清单不再是
/// 「每行各占一张带圆角与投影的小卡」，而是一张白卡里一条一条排下来——面板给白色
/// 卡面（圆角 / 描边 / 柔影），行只给内容（见 [PetTaskCard.paneled]）。这样同一屏
/// 能看到的条目更多，组内层级也更干净；一张面板就是一组任务。
///
/// 面板**只负责容器与分隔线**，不掺任何业务语义：调用方按数据顺序传行即可。
///
/// 用户口径 2026-10-09（**第二轮，需求变更**）：任务清单不再用面板装多条（改回
/// [PetTaskCardList] 的「一个任务一个卡片」），本面板现在只被详情页的信息条
/// （[PetTaskInfoRow]）使用。
class PetTaskPanel extends StatelessWidget {
  const PetTaskPanel({required this.children, this.cardKey, super.key});

  /// 面板里的条目，按顺序排下来（两条之间自动插一条发丝分隔线）。
  final List<Widget> children;

  /// 外层容器 key（页面测试按分组定位面板）。
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    // 一条都没有时不摆一张空面板（例如「今天没有派给它的任务」那一支要的是
    // 「什么都不画」，不是一张空卡）。
    if (children.isEmpty) return const SizedBox.shrink();
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) rows.add(const PetTaskPanelDivider());
      rows.add(children[index]);
    }
    return DecoratedBox(
      key: cardKey,
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.taskSkinBorder),
        boxShadow: PetShadows.xs,
      ),
      // 圆角裁在面板**内部**：涟漪裁到圆角，面板自己的投影不被裁掉。
      child: ClipRRect(
        borderRadius: BorderRadius.circular(PetRadius.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        ),
      ),
    );
  }
}

/// 面板内两条之间的发丝分隔线：左右各让出行内边距，读起来是「分条」而不是「分格」。
class PetTaskPanelDivider extends StatelessWidget {
  const PetTaskPanelDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 14,
      endIndent: 14,
      color: PetColors.taskSkinBorder,
    );
  }
}

/// 任务详情页的「一条」信息行：左侧标签（可跟一段说明），右侧数值或动作。
///
/// 用户口径 2026-10-09：详情页的指标块也从「两列小方块」改成截图那种横向信息条
/// ——标签在左、橙色数值在右，几条用 [PetTaskPanel] 装进同一张白卡。列表页的任务
/// 行与它同属任务页族，但一个是「可点的任务」、一个是「不可点的信息」，所以是两条
/// 实现而不是同一副骨架（AGENTS §56：骨架差异大于共性时不强行合并）。
class PetTaskInfoRow extends StatelessWidget {
  const PetTaskInfoRow({
    required this.label,
    this.value,
    this.description,
    this.valueHighlight = false,
    this.trailing,
    super.key,
  });

  /// 行首标签（「今天做到哪了」「陪伴奖励」「门店位置」…）。
  final String label;

  /// 行尾数值（为 null 时不占位）。
  final String? value;

  /// 标签下面的一段说明（玩法说明、门店名与地址…），可空。
  final String? description;

  /// 数值是否是奖励强调（任务页奖励橙）。
  final bool valueHighlight;

  /// 行尾的自定义动作（如「查看门店」），为 null 时不占位。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final descriptionText = description;
    final valueText = value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                if (descriptionText != null && descriptionText.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    descriptionText,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (valueText != null) ...[
            const SizedBox(width: PetSpacing.s3),
            Flexible(
              child: Text(
                valueText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: valueHighlight
                      ? PetColors.taskSkinReward
                      : PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
          if (trailing != null) ...[
            const SizedBox(width: PetSpacing.s3),
            trailing!,
          ],
        ],
      ),
    );
  }
}
