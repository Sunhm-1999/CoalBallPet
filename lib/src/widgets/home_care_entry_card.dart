import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../home/care_scene_guidance.dart';
import '../theme/pet_tokens.dart';
import 'home_auto_advance.dart';
import 'home_entry_badge.dart';
import 'home_liquid_glass_rim.dart';
import 'pet_pressable.dart';
import 'photo_backdrop_carousel.dart';

import '../theme/pet_typography.dart';

/// 照片带的宽高比：照片铺满整卡，卡高由**照片按本比例铺满卡宽后的高度 +
/// 底部引导区 + 卡底那条页码点条带**算出来（390dp 屏 350×(112.5+125)），
/// 随屏宽等比而不是写死。
///
/// 本比例 = 原来的 `21 / 9` **再矮 1/4**（`21 / 9 / 0.75`，≈3.111:1），也就是照护卡
/// 卡面主体（照片）的高度**正好缩到原来的 75%**，宽度不变（用户口径 2026-10-16：
/// 「红圈内的卡片，高度缩小 1/4」）。底部那条引导行与卡底页码点条带是**固定带高**
/// （[`_bandHeight`] / [`_dotsStripHeight`]，不随卡宽缩放、也不随本次缩高变化），
/// 所以卡的总高降幅按屏宽落在 12%~14%（350dp 卡宽：275dp → 237.5dp）。
///
/// ⚠ 用户口径 2026-10-14：底部依据行整行下线，[_bandHeight] 又减掉它那一行
/// （34dp，见 [_bandHeight]）——所以 350dp 卡宽下**当前卡高比上面那个 237.5dp 再矮
/// 34dp**（≈203.5dp）。本比例只决定照片那一段的高度，与这次减高无关。
///
/// 底图素材是 1260×540（21:9），本比例比素材**更扁**，所以 `BoxFit.cover` 会按宽度
/// 铺满、纵向只取中间那一段（约可见 78%）；纵向取景居中（`Alignment.center`），
/// 六帧的主体（狗头 / 飞盘 / 人手）都在中线附近，裁完主体仍完整。
/// 换图必须重新按本比例确认取景，否则 `BoxFit.cover` 会二次裁切、取景跑掉。
const double _photoAspectRatio = 21 / 9 / 0.75;

/// 卡宽拿不到有限约束时的兜底宽度（正常布局里永远用不到，只避免出 NaN）。
const double _cardFallbackWidth = 350;

/// 照片带那六帧各自的图标，**顺序与 `PetAssets.homeCarePhotos` 一致**
/// （玩耍 / 洗澡 / 看病 / 学习 / 比赛 / 出门）：改动前滑到哪一帧，左上角胶囊上就挂
/// 哪一枚，一眼能认出这一帧是什么事。
///
/// ⚠ 用户口径 2026-10-14：那枚逐帧白胶囊**整颗下线**（左上角让给 [HomeEntryBadge]），
/// 本卡已不再渲染这六枚图标。**映射本身按原样保留**——它是「第几帧是什么事」的唯一一份
/// 对照表，而且 `test/` 里有守着它与 [PetAssets.homeCarePhotos] 长度 / 顺序一致的既有
/// 用例（AGENTS §56：测试冻结，本轮不动 `test/`；删掉会让那些用例编译不过）。
/// 胶囊（或等价的逐帧标记）回来时，这份表直接可用。
const List<IconData> homeCareSceneIcons = <IconData>[
  LucideIcons.toyBrick,
  LucideIcons.bath,
  LucideIcons.briefcaseMedical,
  LucideIcons.graduationCap,
  LucideIcons.trophy,
  LucideIcons.car,
];

/// 卡面圆角：与快乐时光卡同一档。
const double _cardRadius = PetRadius.cardPhoto;

/// 卡面**左上角**那枚角标在照片上的**水平**内缩量（改用 [HomeEntryBadge] 起，
/// 它顶替了原来压在同一位置的逐帧白胶囊）。
///
/// 用户口径 2026-11-05（附首页任务卡截图）：「首页任务卡片左上角增加一个任务中心，
/// 然后轮播图，最好和文字保持一致」——角标（「任务中心」）的左缘**与底部那行文案的
/// 左缘取同一个内缩**（[_bandPaddingLeft]），两处因此落在同一条竖线上：改动前角标是
/// 12、底部那行是 18，差 6dp 读起来是两条错开的边。这里不另写字面量 18——两处要一起动
/// 才有意义，所以角标这一档直接引用底部那一档（AGENTS §51：几何只给一次）。
///
/// 用户口径 2026-11-07 第三轮（底部胶囊下线、角标内距归零）时，这两处曾**连文字左缘也
/// 合上**（两条文字左缘同为 18dp）；第四轮角标的底衬胶囊挂回来后，对齐回到**栏边对文字**：
/// 角标那颗胶囊的**外框**落在 18dp（它自己内部再让 12dp 内距，文字因此在 30dp），
/// 底部那句任务描述仍是裸字、左缘就是 18dp——卡面左侧读起来是一条竖直内容栏，
/// 与 2026-11-05 那条「同一条竖线」的原意（两处取同一道内缩）一致。
const double _badgeLeftInset = _bandPaddingLeft;

/// 角标距卡面**上**缘的内缩量：这一档**一字未动**（原口径「左缘与上缘各留 12」里的
/// 上缘那一半）。用户 2026-11-05 只要求左缘与底部文案对齐，纵向的呼吸按原样保留，
/// 所以它与 [_badgeLeftInset] 拆成两条常量，不共用一个数。
const double _badgeTopInset = 12;

/// 底部引导区的带高与左右内缩：**只剩一行**「现在该做什么」，高度写死，卡高不抖。
///
/// 用户口径 2026-10-14：原第二行依据句（「本月已解锁泰山、玄武湖等 5 处，上次玩疯了」）
/// 整行下线，带高同步减去它那一行（原 `_basisRowHeight` 34dp），卡面不留空档——
/// 整卡因此比改动前矮 34dp，照片档高度（[_photoAspectRatio] 那一档）不变。
const double _bandPaddingV = 6;
const double _actionRowHeight = 42;
const double _bandHeight = _bandPaddingV * 2 + _actionRowHeight;
const double _bandPaddingLeft = 18;
const double _bandPaddingRight = 14;

/// 切图羽化的位移量（逻辑像素）：相邻帧只错开这一小段，主体不做整屏平移。
/// 与「快乐时光」卡的照片轮播（相对卡宽 1.2%）同档，两处照片卡切图手感一致。
const double _photoSlideOffset = 4;

/// **自动轮播间隔**（用户口径 2026-10-14：「陪你玩个够这个卡片，没有自动轮播，
/// 要 5 秒自动轮播」）。
///
/// 节拍本身不在这里实现：走首页共用的 `HomeAutoAdvance`（AGENTS §56/§58），
/// 「减少动效 / 退后台 / 主 Tab 不在毛球小屋」三道门控也只有那一份。
const Duration homeCareAutoPlayInterval = Duration(seconds: 5);

/// 自动轮播切图时长 / 曲线：与「快乐时光」卡的照片轮播同一档手感
/// （400ms + `Cubic(0.22, 0.8, 0.22, 1)`）。
const Duration _autoPlayTransition = Duration(milliseconds: 400);
const Curve _autoPlayCurve = Cubic(0.22, 0.8, 0.22, 1);

/// 无限循环页码的起点（× 帧数 = `PageController.initialPage`）。
///
/// 页码不取模的话，滑到末帧就再也前进不了，自动轮播也只能倒着扫回首帧
/// （一路把中间几帧扫一遍，读起来像快退）。从一个足够大的页码起步，前后都能一直滑：
/// 帧号 = 页码 % 帧数，末帧之后自然回到首帧，切图仍走同一套交叉淡入。
const int _loopOriginPages = 1000;

/// 把「页码 − 帧号」折回 `[-帧数/2, 帧数/2]`：无限循环的页码差要取**最短**那一段，
/// 否则末帧 → 首帧那一步会算成「隔着 5 帧」，淡入淡出直接断掉。
double _wrapToFrameDelta(double delta, int count) =>
    delta - (delta / count).roundToDouble() * count;

/// 页码点距**卡底**的内缩量（与左上角那枚角标同一档，取间距 token
/// [PetSpacing.s3]，不用裸数值 —— AGENTS §51）。
///
/// 用户口径 2026-10-15（附两轮红圈截图）：第一轮把页码点从右上角角标那一列
/// 移到照片带下沿居中；第二轮再要求「红圈里这个切换的图标，应该下移到文字下方」
/// —— 页码点因此越过底部引导的两行文案，落到**引导文案下方、卡底内侧居中**
/// （见 [_dotsLayer]，版式与几何由 `home_care_entry_card_test.dart` 守着）。
const double _dotsBottomInset = PetSpacing.s3;

/// 引导文案下沿与页码点之间的缝（一档间距 token）。
const double _dotsTopGap = PetSpacing.s2;

/// 卡底那条**页码点条带**的总高：缝 + 圆点自身高（[PhotoCarouselDots.height]，
/// 几何只在那边定义一次）+ 距卡底内缩。
///
/// 条带贴在引导区之下、卡底之上，卡高因此在「照片 + 引导区」之外再多这一条；
/// 引导区与页码点都按它定位，不会互相压字。
const double _dotsStripHeight =
    _dotsTopGap + PhotoCarouselDots.height + _dotsBottomInset;

/// 毛球小屋首页的「一起长大」入口卡（照护 / 陪伴 / 成长）。
///
/// 版式（E）：**整卡就是一张铺满的实拍照片**，卡面圆角 30（`PetRadius.cardPhoto`），
/// 卡高 = 卡宽 ÷ [_photoAspectRatio] + [_bandHeight] + [_dotsStripHeight]；照片一直
/// 铺到卡底，照片与内容之间**不再有第二条内容带与那道横向的缝**，底部那片是压在照片
/// 上的（下沿蒙层 + 暖白字）。
///
/// 分工：**照片说感情，压在上面的两样东西说内容**——左上角那枚角标说「这张卡通向
/// 哪一批事」（[badgeLabel]），底部那一行说「这一帧是什么事」（[titles] 里与当前帧
/// 对应的那句**通用任务描述**）。照片是**场景轮播**（[photos]：公园玩耍 / 洗澡 /
/// 去医院 / 去学校 / 去比赛 / 自驾出游）：**每 5 秒自动换一帧**
/// （[homeCareAutoPlayInterval]）、**可手动左右滑**、**首尾循环**（帧号取页码模，
/// 末帧之后回到首帧，前后两个方向都能一直滑）；告诉用户「这里可以滑」的页码点落在
/// **底部那行文案之下、卡底内侧、水平居中**（用户口径 2026-10-15 第二轮，
/// 见 [_dotsLayer]）。
///
/// 用户口径 2026-10-14（附首页红框截图）：照片上原来那两样**都下线**——
/// ① 左上角那枚逐帧白胶囊（「带你闯荡世界 / 陪你玩个够…」）整颗不再渲染；
/// ② 底部第二行依据句（「本月已解锁泰山、玄武湖等 5 处，上次玩疯了」）整行删除
/// （带高同步收掉它那一行）。卡面因此只剩「一张照片 + 左上角角标 + 一行动作句 +
/// 卡底页码点」这四样。
///
/// 关于自动轮播（用户口径 2026-10-14：「陪你玩个够这个卡片，没有自动轮播，
/// 要 5 秒自动轮播」，取代原先「不自动播放」的取舍）：这几张照片仍不是广告位，
/// 所以节拍取 5s（比广告位常用的 2~3s 慢）、停在任意一帧都不影响这张卡的用途；
/// 用户一旦手动滑动，节拍立刻重置——刚翻到的那一帧不会零点几秒后就被自动翻走。
///
/// 节拍复用首页共用的 `HomeAutoAdvance`（AGENTS §56/§58：不再写第三份定时器，
/// 三道门控也只有那一份），节拍只通过它的 `onAdvance` 通知「该走下一帧了」，
/// 当前帧仍以本卡的 `PageController` 为准——因为这张卡要同时支持手动滑动。
///
/// 底部那行文案**逐帧一份**（[titles]：玩耍帧「今天陪它玩会儿飞盘」、洗澡帧
/// 「该给它洗个香香澡了」…，见 [captions] 的覆盖口径），随当前帧切换、与照片一起
/// 淡入淡出（[PetMotion.fast]）；这一行**不是第二个按钮**——卡面上点哪儿都进同一个落点
/// （任务中心的「每日必做」那一栏）。
///
/// 用户口径 2026-11-05：「每日必做不放，任务卡片的轮播放一些待做的任务」——那一轮这一行
/// 一度由首页喂进来的**真实待做**（[captions]：今天还没做完的每日必做）接管；
/// **用户口径 2026-11-07**（附该胶囊截图：「每一个轮播图增加一句通用的任务描述，比如去玩耍，
/// 去洗澡，去医院打疫苗」）把这一行改回**与照片场景对得上的通用任务描述**：首页不再传
/// [captions]，这一行就读 [titles] 里逐帧那份（`OrdersMessageCatalog.careEntryTitles`），
/// 待做任务清单因此不再上这张卡；同日第二轮（用户样例：「出门玩耍的这个，要是一种通用的
/// 任务形式，别忘了这周带它去游山玩水噢，然后去医院的类似于要定期检查身体」）这六句由
/// **场景名**换成**任务口吻的邀请句**，逐句长度口径见那份目录。
///
/// 卡面**没有动作胶囊**：整张卡就是一个入口，照片上那句话本身已经是邀请，再加一个
/// 「一起去」反而把陪伴说成了任务。
///
/// 卡面不做进度、不做勾选。左上角那枚**角标**（[badgeLabel]，用户口径
/// 2026-10-14 起挂「每日必做」、同日从右上角挪到左上角）是这张卡唯一一处「这是哪一批
/// 事」的标注：它是**静态分类标签**，不读进度、不挂红点，没有数字也不随完成度变化；
/// 不传就整颗不渲染（不传时左上角空着；页码点不受影响，仍在动作句下方的条带里居中）。
/// ⚠ 文案随后续几轮改过几次：2026-11-05 首页一度**不传它**（「每日必做不放」），同日
/// 又按用户口径「首页任务卡片左上角增加一个任务中心」挂回，改由
/// `OrdersMessageCatalog.taskCenterEntryBadgeLabel` 给「任务中心」；用户口径
/// 2026-11-06（附首页任务卡截图）「任务卡片去掉『任务中心』」——首页**再次不传它**，
/// 那张卡的左上角恢复留空；用户口径 **2026-11-07**（「左侧左上角加个任务中心，白色
/// 文字，不要珊瑚红的底色，任务中心要大，可以加个透明背景啥的」）——角标**再挂回来**，
/// 样式从珊瑚实色面片改成**白字 + 半透暖黑底衬**、并放大一档；同日第二轮（「任务中心红色
/// 胶囊去掉，只保留文字」）——**面片整身下线**，
/// 这个位置只剩一行白字。
///
/// 用户口径 2026-11-07 第三轮（专业 UI 复核）：角标由 20 收到 **16 / w700 / 无柔影、
/// 层高 26**——它是分类标注，不该比底部那句内容更大（材质与字号都落在 `HomeEntryBadge` 里）。
///
/// 用户口径 2026-11-07（附该胶囊截图：「黄点去掉」）：动作行文案前那枚蜜杏小圆点下线，
/// 动作行只剩文案一项，彩色强调色一处也没有。
///
/// 用户口径 2026-11-07 第三轮（同一批复核）：**底部那颗胶囊整颗下线**，那一行回到裸字
/// （字重 w800 → w700、去掉柔影），底衬交给卡面下沿那条蒙层；理由是「卡上只留一层保护」+
/// 「长文案不再撑出黑胶带」+「两条文字落在同一条 18dp 左基准线」，三条都写在 [_actionLine]
/// 的注释里。同一轮为「裸字角标」临时补了一条照片上沿蒙层。
///
/// 用户口径 2026-11-07 第四轮（「任务中心增加胶囊背景，具体的任务描述不要背景」）：
/// 角标的**底衬胶囊挂回来**（半透暖黑 + 发丝白边、纯白字 16 / w700、层高 28），那一行的
/// 可读性由它独家负责，**第三轮那条照片上沿蒙层随之整条撤掉**——同一件事不做两层，
/// 照片顶部也不再被无谓压暗；底部那句任务描述保持**裸字、无任何面片**。
/// 卡面上因此只有**一枚**面片，就在左上角那颗角标上。
///
/// 组件不承担业务状态：照片帧与文案由首页按 provider 计算后传入；当前滑到第几帧
/// 是纯本地 UI 状态，因此本组件是 [StatefulWidget]（[PageController] 在 dispose
/// 里释放）。
class HomeCareEntryCard extends StatefulWidget {
  const HomeCareEntryCard({
    required this.photos,
    required this.titles,
    required this.guidance,
    required this.semanticLabel,
    required this.onTap,
    this.captions,
    this.badgeLabel,
    super.key,
  }) : assert(
         photos.length == titles.length,
         '每一帧都要有一句标签：photos 与 titles 一一对应',
       ),
       assert(
         photos.length == guidance.length,
         '每一帧都要有一条引导：photos 与 guidance 一一对应',
       ),
       assert(
         captions == null || photos.length == captions.length,
         '有覆盖文案时也要逐帧一份：photos 与 captions 一一对应',
       );

  /// 照片带上手动左右滑动的场景帧（每张都必须是 1260×540 的 21:9，顺序即滑动顺序）。
  ///
  /// 只有 1 帧时不显示页码点，卡面退化成单张照片。
  final List<String> photos;

  /// 逐帧一句**通用任务描述**（今天陪它玩会儿飞盘 / 该给它洗个香香澡了 /
  /// 记得定期带它检查身体 …），
  /// **逐帧一份**（与 [photos] 一一对应，文案见 `OrdersMessageCatalog.careEntryTitles`）。
  ///
  /// 用户口径 2026-11-07（附该胶囊截图）：「每一个轮播图增加一句通用的任务描述，比如去玩耍，
  /// 去洗澡，去医院打疫苗」——底部那一行读的就是这一份：**与当前照片场景对得上**的一句话，
  /// 不挑宠物、不读进度；同日第二轮把六句由场景名改成任务口吻的邀请句（口径与长度见那份目录）。它是这一行**默认的**文案源，[captions] 给了就由 [captions] 覆盖。
  ///
  /// 沿革：2026-10-14 压着这句话的那枚白胶囊（`EntryPill`）整颗下线（左上角让给
  /// [badgeLabel] 那枚角标），本参数随之不再参与渲染、只为不改公开构造契约而保留；
  /// 2026-11-05 底部那一行改由 [captions]（真实待做任务）接管；2026-11-07 这一行改回
  /// 逐帧的通用任务描述，本参数**重新参与渲染**（见 [_currentCaption]）。
  final List<String> titles;

  /// 每帧的照护引导，**逐帧一份**（与 [photos] 一一对应）。
  ///
  /// 一句话说「现在该做什么」（[CareSceneGuidance.action]），一句话给依据
  /// （[CareSceneGuidance.basis]）；文案见 `CareGuidanceMessageCatalog`。
  ///
  /// ⚠ 用户口径 2026-10-14：卡面**只渲染 [CareSceneGuidance.action] 那一行**；
  /// [CareSceneGuidance.basis] 那一行（「本月已解锁泰山、玄武湖等 5 处，上次玩疯了」）
  /// 整行下线。用户口径 2026-11-07（底部那一行改为逐帧通用任务描述，见 [titles]）之后，
  /// 这一份**不再参与渲染**——[titles] 是必传的逐帧文案，[CareSceneGuidance.action]
  /// 那层回落因此不再可达（留着会写成「左操作数不可能为 null」的死代码）。
  /// 依据句仍由目录逐帧给全、首页也照旧传满六帧（构造里那条长度 assert 仍在守着），
  /// 接真数据源的那条链路因此一行不动。
  final List<CareSceneGuidance> guidance;

  /// 卡面底部那一行的**逐帧覆盖文案**（与 [photos] 一一对应）。
  ///
  /// 用户口径 2026-11-05（附首页宠物卡截图）：「每日必做不放，任务卡片的轮播放一些
  /// 待做的任务」——首页当时把「今天还没做完的每日必做」按帧号取模铺成这一份。
  ///
  /// ⚠ 用户口径 2026-11-07（「每一个轮播图增加一句通用的任务描述」）：这一行改成**与照片
  /// 场景对得上的通用任务描述**（[titles]），**首页不再传本参数**——待做任务清单不再上
  /// 这张卡。参数与「传了就以它为准」的优先级原样保留（公开构造契约不动），
  /// 有真实清单要压在这一行时现成可用。
  final List<String>? captions;

  final String semanticLabel;
  final VoidCallback onTap;

  /// 压在照片**左上角**的**角标**（见 [HomeEntryBadge]），如「任务中心」。
  ///
  /// 用户口径 2026-10-14：它从右上角挪到**左上角**——原位置让给下线的那枚逐帧胶囊
  /// （[titles]）；用户口径 2026-11-05：首页这张卡上它挂「任务中心」，且左缘与底部那行
  /// 文案左缘对齐（与底部那行同一条竖线，见 [_badgeLeftInset]）；用户口径 2026-11-06：
  /// 「任务卡片去掉『任务中心』」——首页一度**不传它**，左上角留空；用户口径 2026-11-07：
  /// 首页**重新传它**，样式改为白字 + 半透暖黑底衬并放大一档（材质在 [HomeEntryBadge]，
  /// 本组件这一层只负责摆位）。
  ///
  /// 它是**静态分类标签**：纯展示、不读进度、不挂红点、没有数字，也不随当前帧变化
  /// （角标说的是整张卡通向哪儿，不是这一帧在做什么）。不传（null 或空串）时整颗不
  /// 渲染，左上角空着；页码点不受影响（它在动作句下方居中，不在这一列）。
  ///
  /// 「哪一批事」的文案由调用方从 `OrdersMessageCatalog` 取，本组件不持有业务文案
  /// （AGENTS §27）。
  final String? badgeLabel;

  @override
  State<HomeCareEntryCard> createState() => _HomeCareEntryCardState();
}

class _HomeCareEntryCardState extends State<HomeCareEntryCard> {
  late final PageController _photoController;
  int _photoIndex = 0;
  bool _precached = false;

  /// 自动轮播的节拍句柄：用户手动滑动后用它重置节拍（见 [_handlePhotoChanged]）。
  final HomeAutoAdvanceHandle _autoAdvance = HomeAutoAdvanceHandle();

  @override
  void initState() {
    super.initState();
    // 页码从一个足够大的整数起步（首帧 = `_loopOriginPages × 帧数`）：往前滑到末帧
    // 之后能绕回首帧、往回滑也不撞墙，自动轮播因此可以一路向前。
    _photoController = PageController(
      initialPage: _loopOriginPages * widget.photos.length,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // 先把其余几帧解码好：手动左滑时不会先闪一下白底再出图（首帧由页面自己加载）。
    for (final path in widget.photos.skip(1)) {
      unawaited(precacheImage(AssetImage(path), context));
    }
  }

  @override
  void didUpdateWidget(covariant HomeCareEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = widget.photos.length;
    if (count == 0 || _photoIndex < count) return;
    // 帧表变短时把当前帧收回范围内（帧表来自素材清单，正常不会变）。
    _photoIndex %= count;
  }

  @override
  void dispose() {
    _photoController.dispose();
    super.dispose();
  }

  /// 页码 → 帧号：无限循环的轮播里**帧号 = 页码 % 帧数**。
  ///
  /// 落到新的一帧（无论是自动节拍推的还是用户自己滑的）都把节拍重置：下一拍从这一刻
  /// 起算一个完整 [homeCareAutoPlayInterval]，用户刚翻到的那一帧不会被马上翻走，
  /// 自动轮播也因此稳定在「每 5 秒一帧」。
  void _handlePhotoChanged(int page) {
    final count = widget.photos.length;
    if (count == 0) return;
    _autoAdvance.restart();
    final frame = page % count;
    if (frame == _photoIndex) return;
    setState(() => _photoIndex = frame);
  }

  /// 自动节拍的一拍：前进一帧（末帧之后绕回首帧——无限循环的页码一路向前即可）。
  ///
  /// 门控（减少动效 / 退后台 / 主 Tab 不在毛球小屋）由 `HomeAutoAdvance` 负责；
  /// 这里只补一条：**滑动还在进行时这一拍不插一脚**（用户正拖着，或在收尾动画里），
  /// 免得跟手指抢方向。
  void _advanceToNextFrame() {
    if (widget.photos.length < 2) return;
    if (!_photoController.hasClients) return;
    if (_photoController.position.isScrollingNotifier.value) return;
    unawaited(
      _photoController.nextPage(
        duration: _autoPlayTransition,
        curve: _autoPlayCurve,
      ),
    );
  }

  /// 当前帧底部那一行的文案（[_photoIndex] 越界时兜到最后一帧，正常永远用不到）。
  ///
  /// 有 [captions] 时用它（那是调用方给的**逐帧覆盖文案**），否则读 [titles] ——
  /// 用户口径 2026-11-07 起首页喂进来的这份就是「与当前照片场景对得上的通用任务描述」
  /// （见 `OrdersMessageCatalog.careEntryTitles`）。
  String get _currentCaption {
    final index = _photoIndex.clamp(0, widget.photos.length - 1);
    final captions = widget.captions;
    if (captions != null && index < captions.length) return captions[index];
    return widget.titles[index];
  }

  @override
  Widget build(BuildContext context) {
    // 自动轮播的节拍走首页共用的 `HomeAutoAdvance`（§56/§58）：这一卡同时要支持
    // 手动滑动，所以当前帧以 PageView 为准（[_photoIndex]），节拍只通过 [onAdvance]
    // 让 PageController 前进一帧，`builder` 给的那一帧这里用不上；用户滑动之后
    // 由 [_autoAdvance] 重置节拍。
    return HomeAutoAdvance(
      length: widget.photos.length,
      interval: homeCareAutoPlayInterval,
      onAdvance: _advanceToNextFrame,
      handle: _autoAdvance,
      builder: (context, _, _) => _card(),
    );
  }

  Widget _card() {
    return PetPressable(
      key: const ValueKey('home-care-entry'),
      borderRadius: _cardRadius,
      semanticLabel: widget.semanticLabel,
      onTap: widget.onTap,
      // 描边层自带圆角，不裁剪卡面——裁剪会把卡外那圈柔影一起切掉。
      clip: false,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 卡高 = 照片按 [_photoAspectRatio] 铺满卡宽后的高度 + 底部话题区的高度 +
          // 卡底那条页码点条带。卡宽由父级给，所以这里用 LayoutBuilder 算，
          // 不写死任何一处尺寸。
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = width.isFinite
                  ? width / _photoAspectRatio + _bandHeight + _dotsStripHeight
                  : _cardFallbackWidth / _photoAspectRatio +
                        _bandHeight +
                        _dotsStripHeight;
              return SizedBox(height: height, child: _cardSurface());
            },
          ),
          // 液态玻璃边缘压在照片与内容带之上：四角因此有和宠物卡一样的玻璃棱，
          // 并且是首页所有模块共用的那一份（无色柔光白边，AGENTS §56）。
          const Positioned.fill(
            child: HomeLiquidGlassRim(
              key: ValueKey('home-care-entry-rim'),
              radius: _cardRadius,
              // 照片卡与浅色卡共用同一条边（不着色）：压在照片边缘上
              // 是玻璃反光，不会像原来的暖灰发丝轮廓那样显脏（那条线已按 macOS 口径下线）。
            ),
          ),
        ],
      ),
    );
  }

  /// 卡面本体：**整卡都是一张照片**（背景图铺满整卡，含底部话题区那一片），
  /// 文字与话题压在照片之上，因此照片带与内容带之间不再有那道横向的缝。
  ///
  /// 照片仍按 `BoxFit.cover` 铺满整卡：底图是 21:9、卡比它更扁（≈3.11:1），
  /// cover 会裁掉上下两侧（取中间那段），这是「整卡一张图」的必然代价——见 ui 调整日志
  /// 2026-09-16（横向裁切）与 2026-10-16（压高度后的纵向裁切）。
  Widget _cardSurface() {
    // 角标的文案为空（null 或空串）＝这张卡不挂分类角标，左上角空着。
    final badgeLabel = widget.badgeLabel;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_cardRadius),
        // 渐变只作照片解码时 / 缺图时的兜底底色，铺满后看不见。
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PetColors.homeCareCardStart,
            PetColors.homeCareCardMid,
            PetColors.homeCareCardEnd,
          ],
          stops: [0, 0.5, 1],
        ),
        // 不再用内圈 1px 描边：那会把照片整体缩进 1dp、四角也只剩一圈被照片
        // 吃掉的浅边。边缘改由压在内容之上的 [HomeLiquidGlassRim] 负责。
        boxShadow: const [
          BoxShadow(
            color: PetColors.homeEntryPolaroidCardShadow,
            offset: Offset(0, 20),
            blurRadius: 46,
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _photoLayer(),
          // ⚠ 用户口径 2026-11-07 第四轮（「任务中心增加胶囊背景，具体的任务描述不要背景」）：
          // 第三轮为「裸字角标」加的那条**照片上沿蒙层已整条撤掉**——角标的底衬胶囊挂回来后
          // 由胶囊独家负责那一行的可读性（实测六帧最差 4.60:1），同一件事不再做两层，
          // 照片顶部也不再被无谓压暗。卡面上因此只剩下面这一条下沿蒙层（管底部那句裸字）。
          //
          // 整卡下沿蒙层：底部那行要压字（「别忘了这周带它去游山玩水噢」那句），
          // 不给蒙层就读不清；用户口径 2026-11-07 第三轮底部胶囊下线后，它接替了底部那份
          // 底衬——实测六帧该行最差 7.54:1，仍远超 4.5:1，所以浓度一行未动。
          // 第四轮用户明确「任务描述不要背景」，因此这里也**不加任何面片**。
          const IgnorePointer(
            child: DecoratedBox(
              key: ValueKey('home-care-entry-scrim'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    PetColors.homeCarePhotoScrimClear,
                    PetColors.homeCarePhotoScrimClear,
                    PetColors.homeCarePhotoScrimMid,
                    PetColors.homeCarePhotoScrimThick,
                  ],
                  stops: [0, 0.42, 0.68, 1],
                ),
              ),
            ),
          ),
          // 左上角那枚角标（用户口径 2026-10-14：从右上角挪到左上角；2026-11-07 第三／四轮：
          // 16 号 w700、底衬胶囊挂回来、纯白字、高 28，材质与几何都在 `HomeEntryBadge` 里）。
          // 不传角标时这一层整个不进树——`StackFit.expand` 下放一个空的非定位子节点会
          // 被拉满整卡，所以这里用集合 if，而不是塞一个占位盒。
          if (badgeLabel != null && badgeLabel.isNotEmpty)
            _badgeLayer(badgeLabel),
          // 底部引导区（一行动作句）：压在照片下沿，下边让出卡底那条页码点条带。
          Positioned(
            left: 0,
            right: 0,
            bottom: _dotsStripHeight,
            child: _band(),
          ),
          // 页码点：**那行动作句之下、卡底内侧、水平居中**（用户口径 2026-10-15
          // 第二轮）。只有一帧（不可滑）时不渲染，与改动前的口径一致；放在引导区
          // 之后入栈，压在蒙层最厚的那一段上，暖白圆点读得清。
          if (widget.photos.length > 1) _dotsLayer(),
        ],
      ),
    );
  }

  /// 照片层：整卡铺满的场景轮播（自动 5s 一帧 + 可手动左右滑 + 首尾循环）。
  Widget _photoLayer() {
    final scrollable = widget.photos.length > 1;
    return Stack(
      fit: StackFit.expand,
      children: [
        // 手势与吸附仍由 PageView 提供（它同时给出滑动进度），但页面本身只做
        // 透明占位——真正的画面是下面那层按进度羽化的照片，切图因此是交叉淡入，
        // 不是整屏平移硬切。
        //
        // 不传 `itemCount`（无限）：帧号 = 页码 % 帧数，末帧之后回到首帧、
        // 首帧往回滑到末帧，自动轮播因此可以一路向前（末帧倒着扫回首帧会读成快退）。
        PageView.builder(
          key: const ValueKey('home-care-entry-photo'),
          controller: _photoController,
          physics: scrollable
              ? const PageScrollPhysics(parent: ClampingScrollPhysics())
              : const NeverScrollableScrollPhysics(),
          onPageChanged: _handlePhotoChanged,
          itemBuilder: (context, index) => const ColoredBox(
            color: Color(0x00000000),
            child: SizedBox.expand(),
          ),
        ),
        IgnorePointer(child: _photoFadeLayer()),
      ],
    );
  }

  /// 左上角那枚**角标**（[HomeEntryBadge]，首页这张卡上挂「任务中心」）。
  ///
  /// 用户口径 2026-10-14：它由右上角挪到**左上角**——原来压在这个位置的是逐帧白胶囊
  /// （[titles]），本轮那颗胶囊整颗下线，左上角让给角标。角标贴左、贴上：左缘留
  /// [_badgeLeftInset]（用户口径 2026-11-05：与底部那行文案左缘同一条竖线）、上缘留
  /// [_badgeTopInset]（原口径 12，未动）；文案为空时不进树（见 [_cardSurface] 里的
  /// 集合 if）。
  ///
  /// 用户口径 2026-11-07：样式从珊瑚实色面片改成**白字 + 半透暖黑底衬**、整颗放大一档
  /// （28 → 36 高）；同日第二轮面片整身下线、第三轮（专业 UI 复核）收到 16 号字与层高 26
  /// 并临时改用照片上沿蒙层保可读性；**第四轮底衬胶囊挂回来**（高 28、纯白字 16 / w700、
  /// 无柔影，上沿蒙层同轮撤掉）——四轮的材质与字号全部落在 [HomeEntryBadge] 里，
  /// 这一层只负责摆位，摆位的两个内缩量一行未动。
  ///
  /// 这一层必须 `IgnorePointer`：角标（含它内部的 [Semantics]）的命中会吃掉这一片的
  /// 指针事件，而 `Stack` 命中一个子节点后就不再往下传，轮播会整片滑不动。
  Widget _badgeLayer(String label) {
    return Positioned(
      left: _badgeLeftInset,
      top: _badgeTopInset,
      child: IgnorePointer(child: HomeEntryBadge(label: label)),
    );
  }

  /// 轮播页码点：**底部那行动作句之下、卡底内侧、水平居中**（用户口径 2026-10-15
  /// 第二轮，附红圈截图：「红圈里面的切换的图标，应该下移到文字下方」——第一轮只是把它
  /// 从角标那一列挪到照片带下沿，仍压在文案**上方**；这一轮越过文案，落到文案下方那条
  /// 条带里；2026-10-14 依据行下线后它仍在这条条带里，位置口径不变）。
  ///
  /// 竖直锚点取**卡底**：卡高 = 照片按比例铺满卡宽的高度 + [_bandHeight] +
  /// [_dotsStripHeight]，引导区贴住条带顶端（见 [_cardSurface] 里 `_band()` 的
  /// `bottom: _dotsStripHeight`），所以自卡底往上让 [_dotsBottomInset] 就是这一层的
  /// 下沿，与动作句之间还留着 [_dotsTopGap] 那道缝 —— 两者由 [_dotsStripHeight]
  /// 一次算清，不互相压字。条带高、缝与内缩都是 token/常量，不随卡宽变化。
  ///
  /// 圆点配色仍是压在照片上的那一档（暖白实心 + 柔影 + 半透白），所以照片亮部上也
  /// 读得清；只在帧数 > 1（可滑）时渲染。
  ///
  /// 这一层横跨整卡宽，必须 `IgnorePointer`：命中会吃掉轮播的横向拖动，
  /// 与 [_badgeLayer] 同一条理由。
  Widget _dotsLayer() {
    return Positioned(
      left: 0,
      right: 0,
      // 卡底往上让一档内缩；条带剩下的高度留给「缝 + 圆点 + 内缩」三段。
      bottom: _dotsBottomInset,
      child: IgnorePointer(
        child: Center(
          child: PhotoCarouselDots(
            key: const ValueKey('home-care-entry-page-dots'),
            count: widget.photos.length,
            index: _photoIndex,
            reduceMotion: MediaQuery.disableAnimationsOf(context),
            activeColor: PetColors.homeCarePhotoInk,
            inactiveColor: PetColors.homeCarePhotoInk.withValues(alpha: 0.45),
            shadows: PetShadows.onPhotoDot,
          ),
        ),
      ),
    );
  }

  /// 照片层：按当前滑动进度交叉淡入（羽化过渡）。
  ///
  /// 进度取自 [PageController]：`page` 落在第 i 帧上时第 i 张完全不透明，
  /// 拖到两帧中间时两张各半透、并只错开 [_photoSlideOffset]，因此拖动过程中
  /// 画面是「化开」的，不会有整屏平移的硬边。只有透明度大于 0 的帧才会建树，
  /// 一次最多合成两张图。
  ///
  /// 页码是无限循环的（`_loopOriginPages × 帧数` 起步），所以「页码 − 帧号」要先
  /// 折回最短那一段（[_wrapToFrameDelta]）：末帧 → 首帧那一步因此与帧间切换走
  /// **同一条**淡入路径，不会有快退整屏的观感。
  Widget _photoFadeLayer() {
    final count = widget.photos.length;
    return AnimatedBuilder(
      animation: _photoController,
      builder: (context, _) {
        final page =
            _photoController.hasClients &&
                _photoController.position.hasContentDimensions
            ? _photoController.page ?? _photoIndex.toDouble()
            : _photoIndex.toDouble();
        final layers = <Widget>[];
        for (var index = 0; index < count; index++) {
          final delta = _wrapToFrameDelta(page - index, count);
          final opacity = (1 - delta.abs()).clamp(0.0, 1.0);
          if (opacity <= 0) continue;
          layers.add(
            Opacity(
              opacity: opacity,
              child: Transform.translate(
                offset: Offset(-delta * _photoSlideOffset, 0),
                child: Image.asset(
                  widget.photos[index],
                  key: ValueKey('home-care-entry-photo-$index'),
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.medium,
                  // 底图已在生成阶段按 21:9 压到 1260×540（约 3.6x 显示宽度），
                  // 解码尺寸不再二次指定，避免与 cover 取景互相打架。卡比素材扁时
                  // cover 只取纵向中间那一段（见 [_photoAspectRatio]）。
                  excludeFromSemantics: true,
                ),
              ),
            ),
          );
        }
        return Stack(fit: StackFit.expand, children: layers);
      },
    );
  }

  /// 引导区：**只剩一行**「现在该做什么」（用户口径 2026-10-14：第二行依据句整行下线，
  /// 见 [guidance] 与 [_bandHeight]）。
  ///
  /// 这一行只是字，**不是第二个按钮**：整张卡仍是任务中心入口，点哪儿都进同一处
  /// （文案跟随当前帧切换，与照片一起淡入淡出）。带高固定 [_bandHeight]，卡高不随文案
  /// 长短抖动。引导区下边让出 [_dotsStripHeight]（卡底那条页码点条带，见 [_dotsLayer]），
  /// 所以页码点在这行文案**下面**，不压字。
  Widget _band() {
    return SizedBox(
      key: const ValueKey('home-care-entry-band'),
      height: _bandHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _bandPaddingLeft,
          _bandPaddingV,
          _bandPaddingRight,
          _bandPaddingV,
        ),
        child: AnimatedSwitcher(
          duration: PetMotion.fast,
          child: KeyedSubtree(key: ValueKey(_photoIndex), child: _actionLine()),
        ),
      ),
    );
  }

  /// 动作行：本卡唯一的一行内容（「别忘了这周带它去游山玩水噢」）。
  ///
  /// 用户口径 2026-11-06（附首页任务卡截图）：「banner 上的文案突出一下，可以加个
  /// 背景」——那一轮这一行从「压在照片上的裸字」改成**带底衬的胶囊**（暖黑半透底 +
  /// 一圈发丝白边 + [PetRadius.round]）。
  ///
  /// 用户口径 2026-11-07 第三轮（专业 UI 复核后选定「标准叠层」）：**胶囊整颗下线**，
  /// 这一行回到裸字，底衬改由卡面下沿那条蒙层承担（`home-care-entry-scrim`）。取舍按三条：
  /// ① **卡上只留一层保护**——柔影与底衬解决的是同一件事，同时上会让白字边缘发脏，
  ///    因此底衬（胶囊）与柔影一起去掉，可读性只由蒙层给（实测六帧最差 7.54:1）；
  /// ② **长文案不再撑出黑胶带**——13 字那句 + 胶囊内距在 320dp 窄屏上占卡宽 74%，
  ///    一条半宽深色带压在左下角，与左上角标一起把重心拽偏；裸字没有这个问题；
  /// ③ **文字左缘落在引导带的左内缩**（[`_bandPaddingLeft`]，18dp）上，与左上角标那颗
  ///    胶囊的**外框**同一条竖线（用户口径 2026-11-07 第四轮角标底衬挂回来后，
  ///    对齐口径就是这条「栏边对文字」；③ 里「与角标文字左缘同线」只在第三轮那版成立）。
  ///
  /// 用户口径 2026-11-07 第四轮（「具体的任务描述不要背景」）：这一行**继续保持裸字**
  /// ——底衬只挂给左上角那枚角标（见 `HomeEntryBadge`），这句不挂任何面片。
  ///
  /// 字重由 w800 收到 w700：底衬没了，压在亮照片上的字靠蒙层就够，w800 在照片上偏重。
  /// 文案那句、字号 / 行高与暖白字颜色一字未动；带高 [_bandHeight]、页码点条带与
  /// 左右内缩也一行未动（**卡高与改动前逐像素相同**）。
  Widget _actionLine() {
    return Align(
      // 这一行的 key 仍挂在这一层：`test/` 与出图目标从它往下找 RichText。
      key: const ValueKey('home-care-entry-guidance-action'),
      alignment: Alignment.centerLeft,
      child: Text(
        _currentCaption,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.homeCarePhotoInk,
          fontSize: PetTextSize.label,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.bold,
          // 不加柔影：可读性由上面两层蒙层负责（见本方法的注释①）。
        ),
      ),
    );
  }
}
