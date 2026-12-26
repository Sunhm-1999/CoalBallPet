import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../pet_breed_wiki/pet_breed_health_guide.dart';
import '../pet_breed_wiki/pet_breed_wiki_messages.dart';
import '../pet_breed_wiki/pet_breed_wiki_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_detail_section.dart';
import '../widgets/pet_avatar_image.dart';
import '../widgets/pet_breed_wiki_widgets.dart';

import '../theme/pet_typography.dart';

/// 品种词条**详情页**：从「品种百科」列表点「详情 ›」进来。
///
/// 版式：顶上大图与名字（含别名、上榜图标、标签），下面依次是两张卡——「适养建议」（品种简介 /
/// 能力图谱 / 一句话总结）与「健康建议」（重点关注 / 日常护理 / 异常表现）；两张卡的标题都是
/// **卡内左上角那枚大标签**。内容全部来自传进来的
/// [option]（目录项：名字、别名、图、毛色）与 [entry]（词条：简介、标签、榜单）——这一页
/// **没有自己的状态、也不发请求**，所以是 [ConsumerWidget]。
class PetBreedWikiDetailPage extends ConsumerWidget {
  const PetBreedWikiDetailPage({required this.breed, super.key});

  /// 一个常见主品种（名字＝归并后的主名，图 / 别名＝目录代表条目，介绍与标签＝词条）。
  final PetBreedWikiBreed breed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = PetBreedWikiMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    final language = messages.language;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final entry = breed.entry;
    // 这个品种上了哪几个榜（用户口径 2026-10-16：详情页要有上榜类型，放在头像右边）。
    final listed = PetBreedWikiList.values
        .where((list) => entry?.inList(list) ?? false)
        .toList(growable: false);
    // 适养建议那块要用的派生数据：五维评分 + 最值得注意的一项（图谱下面那段总结按它组织）。
    final scores = petBreedWikiAbilityScores(breed);
    final focus = _focusAbility(scores);
    // 底部「健康建议」那一块：按**品种类型档**取（短鼻 / 短腿 / 长毛 / 体型 / 脸型 / 耳型…），
    // 归不到特殊档的落物种通用档，所以任何品种点进来都有内容（见该文件的档位说明）。
    final guide = petBreedHealthGuideFor(breed);

    return HomeDetailFrame(
      // 顶栏标题用**栏目名**，不再重复品种名（用户口径 2026-12-03：「品种百科里面的宠物详情页
      // 的标题不要叫宠物名称，因为下面有，重复了」）：品种名已经在页面顶部那张大卡里居中显示
      // （见 [_DetailHero]），顶栏再写一遍就是同一屏内出现两次。改用 [pageTitle]（「品种百科」）
      // 之后，顶栏回到"这是哪个栏目的二级页"这一层信息，与「能不能吃」详情页顶栏写栏目名的口径
      // 也一致。
      title: messages.pageTitle,
      messages: homeMessages,
      child: ListView(
        key: const ValueKey('pet-breed-wiki-detail-scroll'),
        padding: EdgeInsets.fromLTRB(
          PetSizes.pageGutter,
          PetSpacing.s4,
          PetSizes.pageGutter,
          safeBottom + PetSpacing.s6,
        ),
        children: [
          _DetailHero(breed: breed, listed: listed, messages: messages),
          const SizedBox(height: PetSpacing.s4),
          if (entry != null)
            PetDetailSection(
              title: messages.detailCareTitle,
              // 标题收进卡片内部（用户口径 2026-12-03：「怎么是一个卡片，标题要是卡片吗」）：
              // 改前这里是一条橙底渐变的横幅贴在白卡上方，那个色块本身就像第二张卡；现在整块
              // 只剩一张白卡，「适养建议」是卡内第一行。
              titleInCard: true,
              // 标题做成**左上角那条「标题带」**（用户口径 2026-12-03：「可以做个左上角的大标签
              // 当作标题」→ 2026-10-19：「标题有点丑呀，你看怎么优化」）：28dp 插画图标 +
              // 深墨文案 + 右侧一条延伸到卡右缘的细线，见 `_TagTitle`。同日再一条
              // 「不要那个浅红色的背景按钮了呀…最好图标大一些」：胶囊底已撤掉。
              titleAsTag: true,
              titleIconAsset: PetAssets.breedGuideCareIcon,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CareHeading(messages.detailOverviewTitle),
                  const SizedBox(height: PetSpacing.s2),
                  Text(
                    entry.displaySummary(language),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textNeutral,
                      // 正文比卡内小标题大（14 → 16），用户口径 2026-10-20。
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                      fontFamily: PetFonts.sans,
                    ),
                  ),
                  const SizedBox(height: PetSpacing.s5),
                  _CareHeading(messages.detailAbilityTitle),
                  const SizedBox(height: PetSpacing.s2),
                  // 能力图谱：五项评分由词条标签 + 榜单派生（见
                  // `petBreedWikiAbilityScores`），不另存一份打分表。
                  PetBreedWikiRadarChart(
                    scores: scores.values,
                    labels: <String>[
                      for (final ability in PetBreedWikiAbility.values)
                        messages.abilityLabel(ability),
                    ],
                    minScore: PetBreedWikiAbilityScores.minScore,
                    maxScore: PetBreedWikiAbilityScores.maxScore,
                  ),
                  const SizedBox(height: PetSpacing.s2),
                  // 图谱下面**只要一段总的总结文案**（用户口径 2026-12-03：「能力图谱下面只要
                  // 有一段总的总结文案就好了，去除下面的多余所有文案」）。
                  //
                  // 改前这里是「分最高那一项的解读」+「新手适养」+「家庭适养」三块；本轮把后两块
                  // 整段删掉，并把第一块扩写成一段总口径（点出最值得注意的一项 + 怎么看待这张
                  // 图谱），见 [PetBreedWikiMessageCatalog.abilitySummary]。
                  _AbilityNoteCard(
                    title: messages.detailAbilitySummaryTitle,
                    note: messages.abilitySummary(focus, scores.levelOf(focus)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: PetSpacing.s4),
          // 底部那块「健康建议」（用户口径 2026-12-03：新增，按品种类型提醒"重点关注什么 /
          // 日常护理 / 异常表现"）。位置在适养建议卡**之后**、页面的最后一块。
          //
          // 这一块**不看 `entry`**：档位只由品种名 / 物种 / 标签判定，没写词条的品种照样有
          // 通用档可读，所以放在 `if (entry != null)` 之外。
          PetDetailSection(
            title: messages.detailHealthTitle,
            titleInCard: true,
            titleAsTag: true,
            // 与「饲养建议」同一套标题带，只是换成健康语义的插画（猫狗 + 听诊器 + 绿十字）。
            titleIconAsset: PetAssets.breedGuideHealthIcon,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HealthBlock(
                  title: messages.healthFocusTitle,
                  points: guide.displayFocus(language),
                  dotColor: PetColors.warning,
                ),
                const SizedBox(height: PetSpacing.s4),
                _HealthBlock(
                  title: messages.healthCareTitle,
                  points: guide.displayCare(language),
                  dotColor: PetColors.success,
                ),
                const SizedBox(height: PetSpacing.s4),
                _HealthBlock(
                  title: messages.healthWarningTitle,
                  points: guide.displayWarnings(language),
                  dotColor: PetColors.danger,
                ),
                const SizedBox(height: PetSpacing.s3),
                Text(
                  messages.healthDisclaimer,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textNeutralTertiary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontFamily: PetFonts.sans,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 顶部卡：头像 + 名字（居中）+ 别名 + 标签。
///
/// 内容全部取自 [PetBreedWikiBreed]：名字是**归并后的主名**（如「英国短毛猫」），图与别名
/// 取自目录里的代表条目，标签取自词条（没有词条时只显示名字与图）。
class _DetailHero extends StatelessWidget {
  const _DetailHero({
    required this.breed,
    required this.listed,
    required this.messages,
  });

  final PetBreedWikiBreed breed;

  /// 这个品种上了哪几个榜（按 [PetBreedWikiList] 的声明顺序）。
  final List<PetBreedWikiList> listed;
  final PetBreedWikiMessageCatalog messages;

  /// 立绘的展示边长（透明底 PNG，不套白底方框，所以这个尺寸就是图片本身的边长）。
  static const double _size = 132;

  @override
  Widget build(BuildContext context) {
    final language = messages.language;
    final option = breed.option;
    final entry = breed.entry;
    // 「常见的三种」：目录里的别名顺序即常见度（最常用的写法排在前面），取前三即可。
    final aliases = _displayAliases(option).take(3).join('、');
    return Container(
      key: const ValueKey('pet-breed-wiki-detail-hero'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.sm,
      ),
      child: Column(
        // 顶部这一块（用户口径 2026-12-03：「你怎么又把宠物头像顶到左边了，品种详情页，右边的
        // 图标和文案就要卡片右边边缘就好了」）：
        // * **头像居中**在卡片里（改前是 `Row` 的第一项 ⇒ 头像被顶在左侧，右边用 `Expanded`
        //   撑开，读起来整个人像是压在左半边）；
        // * **上榜项贴齐卡片右边缘**（改前它落在 `Expanded` 里、左对齐，离右边缘还空一大截）。
        // 两件事用 `Stack` 表达最直接：头像在底层居中，上榜项用 `Align(centerRight)` 钉在右侧、
        // 内部自身右对齐。下面仍是名字 / 别名 / 标签，三者整卡居中。
        children: [
          Stack(
            children: [
              Align(alignment: Alignment.center, child: _portrait(breed)),
              if (listed.isNotEmpty)
                Align(alignment: Alignment.centerRight, child: _listedColumn()),
            ],
          ),
          const SizedBox(height: PetSpacing.s3),
          Text(
            breed.displayName(language),
            textAlign: TextAlign.center,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.section,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
              fontFamily: PetFonts.sans,
            ),
          ),
          if (aliases.isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s1 + 2),
            Text(
              '${messages.detailAliasLabel}：$aliases',
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PetColors.textNeutralTertiary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
                fontFamily: PetFonts.sans,
              ),
            ),
          ],
          if (entry != null) ...[
            const SizedBox(height: PetSpacing.s3),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: PetSpacing.s1 + 2,
              runSpacing: PetSpacing.s1 + 2,
              children: [
                for (final tag in entry.displayTags(language))
                  PetBreedWikiTagPill(label: tag),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 头像：透明底 PNG，直接落在卡面上（不套白底方框，见 `_thumb` 那一轮的收口）。
  Widget _portrait(PetBreedWikiBreed breed) {
    return SizedBox(
      width: _size,
      height: _size,
      child: PetAvatarImage(
        asset: breed.option.avatarAsset,
        imageKey: ValueKey<String>('pet-breed-wiki-detail-thumb-${breed.name}'),
        fit: BoxFit.contain,
        alignment: Alignment.center,
        decodeWidth: (_size * 2).round(),
      ),
    );
  }

  /// 头像右侧那一块上榜：**一项就是「图标在上、文案在下」**（用户口径 2026-10-16：「不要图标和
  /// 文案左右排，就上下排」）。
  ///
  /// 多项**竖着往下排**（用户口径 2026-12-03：「像金毛那种有两个上榜图标，你就接着往下面排呀」）：
  /// 改前多项是横向 `Wrap`（放不下才换行），两个榜并排时会往左撑出去，与"贴齐卡片右边缘"打架；
  /// 现在换成竖 `Column`——一项一行、接着往下摞，右侧边界稳定不变。
  ///
  /// 整块仍然由调用方用 `Align(centerRight)` 钉在**卡片右边缘**（同一轮口径），`Column` 自身
  /// 交叉轴居中，所以每项的图标与文案在自己的行里对齐。
  Widget _listedColumn() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < listed.length; i++)
          Padding(
            // 首项不加上间距；用下标判断，别拿 `list == listed.first` 比（枚举值相等时那种写法
            // 会把后面同值的项也当成首项）。
            padding: EdgeInsets.only(top: i == 0 ? 0 : PetSpacing.s2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  petBreedWikiListIconAsset(listed[i]),
                  width: _listedIconSize,
                  height: _listedIconSize,
                  fit: BoxFit.contain,
                  // 只指定解码宽度（§25）：724×724 原图按 72 解码即可。
                  cacheWidth: (_listedIconSize * 2).round(),
                ),
                const SizedBox(height: PetSpacing.s1),
                Text(
                  messages.listLabel(listed[i]),
                  textScaler: PetType.fixedTextScaler,
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    color: PetColors.textNeutral,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                    fontFamily: PetFonts.sans,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 头像右侧上榜项的图标边长。
const double _listedIconSize = 36;

/// 词条的展示别名（名字下面那一行用）。
///
/// 取目录里声明过的别名并去重，**顺序就是目录顺序**（最常用的写法排在前面，所以调用方
/// `take(3)` 拿到的就是「常见的三种」）。
///
/// **只留中文别名**（用户口径 2026-10-16：「为啥有的别名会是英文的，我不要哦」）：目录里每个
/// 品种的 `aliases` 都是中英混排（哈士奇那一支就有 `husky` / `siberian husky`），页面上这一行
/// 只放中文叫法；英文名另有它自己的位置（英文界面下的品种名就是英文）。
///
/// 另外滤掉两类不该露给用户的写法：目录内部的**下划线 / 连字符标识**（`哈士奇_灰白`、
/// `金毛寻回犬-奶白色`）与纯符号。
List<String> _displayAliases(PetBreedOption option) {
  final seen = <String>{};
  final result = <String>[];
  for (final alias in option.aliases) {
    final text = alias.trim();
    if (text.isEmpty || !seen.add(text)) continue;
    if (text.contains('_') || text.contains('-')) continue;
    if (!_isHanAlias(text)) continue;
    result.add(text);
  }
  return List<String>.unmodifiable(result);
}

/// 是不是可以给用户看的**中文别名**：至少有一个汉字，且不含拉丁字母。
///
/// 允许中间出现数字、横杠、空格（目录里有 `金毛寻回犬-奶白色` 这类中文叫法），只要不含
/// 拉丁字母就算中文别名。
bool _isHanAlias(String text) {
  var hasHan = false;
  for (final rune in text.runes) {
    if (rune >= 0x4E00 && rune <= 0x9FFF) {
      hasHan = true;
      continue;
    }
    final isUpper = rune >= 0x41 && rune <= 0x5A;
    final isLower = rune >= 0x61 && rune <= 0x7A;
    if (isUpper || isLower) return false;
  }
  return hasHan;
}

/// 「适养建议」卡内的小标题（左对齐、加粗）。
class _CareHeading extends StatelessWidget {
  const _CareHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.text,
        // 用户口径 2026-10-20：「饲养建议和健康建议的文案应该比里面的标题要大」——
        // 小标题收到 14，正文放到 16（见下面的 summary / _HealthBlock / _AbilityNoteCard）。
        fontSize: PetTextSize.label,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.heavy,
        fontFamily: PetFonts.sans,
      ),
    );
  }
}

/// 图谱下面那条**灰底提示卡**：一行「维度：档位」+ 一段解读。
class _AbilityNoteCard extends StatelessWidget {
  const _AbilityNoteCard({required this.title, required this.note});

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PetSpacing.s3),
      decoration: BoxDecoration(
        // 2026-11-24 用户口径（逐字）：「一句话总结的卡片颜色要是能力图谱里面的黄色系呀」
        // ——底色改成与上方雷达图同一支暖黄（`PetColors.warning`，低透明度）+ 一圈同色
        // 淡描边，读成「这张图谱的注脚」。
        color: PetColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.warning.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
              fontFamily: PetFonts.sans,
            ),
          ),
          const SizedBox(height: PetSpacing.s1 + 2),
          Text(
            note,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textNeutral,
              // 正文 16 > 这条卡片自己的小标题（14），与两块建议同一口径。
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontFamily: PetFonts.sans,
            ),
          ),
        ],
      ),
    );
  }
}

/// 健康建议卡里的**一节**：小标题（复用 [_CareHeading]）+ 若干条提示，行首一枚色点。
///
/// 提示按条给、不写成一大段：这一块要的是"扫一眼就知道该记什么"。色点只做视觉分区
/// （重点关注＝[PetColors.warning]、日常护理＝[PetColors.success]、异常表现＝
/// [PetColors.danger]），每节都有自己的小标题，信息不只靠颜色表达（§54）。
class _HealthBlock extends StatelessWidget {
  const _HealthBlock({
    required this.title,
    required this.points,
    required this.dotColor,
  });

  final String title;
  final List<String> points;
  final Color dotColor;

  /// 行首那枚色点的边长。
  static const double _dotSize = 6;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CareHeading(title),
        const SizedBox(height: PetSpacing.s2),
        for (var i = 0; i < points.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : PetSpacing.s2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  // 色点压在这一行文字的首行中间（正文 16 / 行高 1.6）。
                  padding: const EdgeInsets.only(top: PetSpacing.s2 + 2),
                  child: Container(
                    width: _dotSize,
                    height: _dotSize,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: Text(
                    points[i],
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.textNeutral,
                      // 与饲养建议一致：正文 16，比本节小标题（14）大一档。
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                      fontFamily: PetFonts.sans,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 五个维度里**分数最高**的那一项（并列时取声明顺序靠前的）——图谱下面那条提示讲它。
PetBreedWikiAbility _focusAbility(PetBreedWikiAbilityScores scores) {
  var best = PetBreedWikiAbility.values.first;
  for (final ability in PetBreedWikiAbility.values) {
    if (scores[ability] > scores[best]) best = ability;
  }
  return best;
}
