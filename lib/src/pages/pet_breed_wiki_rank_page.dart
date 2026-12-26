import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_breed_wiki_catalog.dart';
import '../pet_breed_wiki/pet_breed_wiki_messages.dart';
import '../pet_breed_wiki/pet_breed_wiki_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/pet_breed_wiki_widgets.dart';
import '../widgets/pet_pressable.dart';
import 'pet_breed_wiki_detail_page.dart';

import '../theme/pet_typography.dart';

/// **榜单页**：从「品种百科」列表页点那三枚榜单之一进来。
///
/// ## 版式（照用户给的参考图）
///
/// 顶栏固定是「品种百科」（用户口径 2026-10-19：「新手友好的榜单，还是标题就是品种百科」）；
/// 内容是——
///
/// 1. **榜名 + 分类说明 + 右侧分类图标**（用户口径 2026-10-19：「然后榜单名放在图标的左边」）：
///    榜名不再占用顶栏，而是回到内容区、紧贴分类图标左侧；下面跟一句「这个分类按什么挑」的
///    分类说明；
/// 2. **TOP 3 领奖台**：三张立牌，中间的 TOP·1 最高、左右两侧低一档，每张是
///    「名次 → 品种立绘 → 品种名 → 『查看详情』提示」，**整张立牌可点**进详情；
/// 3. **TOP 4 起的列表**：与列表页同一张词条卡，只是左侧多一枚名次徽标。
///
/// ## 物种
///
/// 物种在列表页顶部先选好（用户口径 2026-10-19：「应该先选择汪星人还是喵星人，这样新手
/// 友好这些表单的顶部就不需要再选择汪星人或者喵星人了」），所以这一页**不再自带物种切换**：
/// 进来沿用列表页当前选中的 [species]；要换物种就回列表页顶部切。
///
/// ## 名次怎么来的
///
/// **名次＝词条表里的出现顺序**：`petBreedWikiCatalog` 是按"大众熟悉度"排的，所以
/// 「新手友好榜」的前三名天然是贵宾（泰迪）/ 金毛 / 比熊——与参考图一致。要调名次就调词条表
/// 里那几条的先后，不用另立一份排名数据。
class PetBreedWikiRankPage extends ConsumerWidget {
  const PetBreedWikiRankPage({
    required this.list,
    this.species = PetBreedSpecies.dog,
    super.key,
  });

  /// 看哪个榜。
  final PetBreedWikiList list;

  /// 列表页当前选中的物种（榜单只列这一类）。
  final PetBreedSpecies species;

  /// 该榜在当前物种下的品种，**按词条表顺序**（＝名次）。
  List<PetBreedWikiBreed> _ranked() {
    final byName = <String, PetBreedWikiBreed>{
      for (final breed in petBreedWikiBreeds(petBreedWikiCatalog))
        breed.name: breed,
    };
    final result = <PetBreedWikiBreed>[];
    for (final entry in petBreedWikiCatalog) {
      if (!entry.inList(list)) continue;
      final breed = byName[entry.breedName];
      if (breed == null || breed.option.species != species) continue;
      result.add(breed);
    }
    return result;
  }

  void _openDetail(BuildContext context, PetBreedWikiBreed breed) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => PetBreedWikiDetailPage(breed: breed),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = PetBreedWikiMessageCatalog(ref.watch(appLanguageProvider));
    final homeMessages = ref.watch(homeMessagesProvider);
    final ranked = _ranked();
    final podium = ranked.take(3).toList(growable: false);
    final rest = ranked.skip(3).toList(growable: false);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return HomeDetailFrame(
      // 顶栏固定写栏目名「品种百科」（用户口径 2026-10-19：「新手友好的榜单，还是标题就是
      // 品种百科」）；榜名回到内容区、放在分类图标左边（见 [_RankHero]）。
      title: messages.pageTitle,
      messages: homeMessages,
      onBack: () => Navigator.of(context).pop(),
      child: ranked.isEmpty
          ? ListView(
              key: const ValueKey('pet-breed-wiki-rank-scroll'),
              padding: EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                PetSpacing.s6,
                PetSizes.pageGutter,
                safeBottom + PetSpacing.s6,
              ),
              children: [
                Text(
                  messages.emptyTitle,
                  textScaler: PetType.fixedTextScaler,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PetColors.textNeutral,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontFamily: PetFonts.sans,
                  ),
                ),
              ],
            )
          : ListView(
              key: const ValueKey('pet-breed-wiki-rank-scroll'),
              padding: EdgeInsets.fromLTRB(
                PetSizes.pageGutter,
                PetSpacing.s5,
                PetSizes.pageGutter,
                safeBottom + PetSpacing.s6,
              ),
              children: [
                _RankHero(list: list, messages: messages),
                const SizedBox(height: PetSpacing.s5),
                if (podium.isNotEmpty) ...[
                  _Podium(
                    breeds: podium,
                    messages: messages,
                    tallHeight: _podiumTall,
                    shortHeight: _podiumShort,
                    onTap: (breed) => _openDetail(context, breed),
                  ),
                  const SizedBox(height: PetSpacing.s6),
                ],
                for (var index = 0; index < rest.length; index++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: index == rest.length - 1 ? 0 : PetSpacing.s3,
                    ),
                    child: PetBreedWikiCard(
                      breed: rest[index],
                      rank: index + 4,
                      messages: messages,
                      onTap: () => _openDetail(context, rest[index]),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// 领奖台三张立牌的高度：两侧比中间矮一档（参考图就是中间最高）。
const double _podiumTall = 236;
const double _podiumShort = 204;

/// 榜单页顶部那一块：**榜名 + 分类说明在左、分类图标在右**。
///
/// 用户口径 2026-10-19：「新手友好的榜单，还是标题就是品种百科，然后榜单名放在图标的
/// 左边」——顶栏只写「品种百科」，榜名回到内容区、作为图标左边的主标题；下面继续展示
/// 原来那句「这个分类按什么挑」的说明（新手友好＝性格稳、打理省心；高陪伴＝黏人或
/// 精力旺、需要更多陪伴；家庭友好＝对小孩和家人更宽容）。
///
/// 右侧仍是该分类在入口处用的那张**美术图标**（96dp，与首页/搜索框下面那三枚同源，见
/// `petBreedWikiListIconAsset`），不另造奖杯图形。
class _RankHero extends StatelessWidget {
  const _RankHero({required this.list, required this.messages});

  final PetBreedWikiList list;
  final PetBreedWikiMessageCatalog messages;

  /// 图标的展示边长（2026-10-20 用户口径「图标在大些」：96 → 120）。
  static const double _iconSize = 120;

  @override
  Widget build(BuildContext context) {
    // 用户口径 2026-10-20：「新手友好榜里面的图标和两个文案左右换一下位置」——
    // 改前是「文案在左、图标在右」（2026-10-19 的「榜单名放在图标的左边」），现在
    // **图标在左、榜名与分类说明在右**，与下面的领奖台/列表在同一条视觉起跑线上。
    return Row(
      key: const ValueKey('pet-breed-wiki-rank-hero'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 与入口那三枚同源的美术图（724×724 原图，按 2x 解码即可）。
        Image.asset(
          petBreedWikiListIconAsset(list),
          width: _iconSize,
          height: _iconSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          cacheWidth: (_iconSize * 2).round(),
        ),
        const SizedBox(width: PetSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                messages.listLabel(list),
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.page,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                  fontFamily: PetFonts.sans,
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              Text(
                messages.listCaption(list),
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.textNeutral,
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.medium,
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

/// TOP 3 领奖台：左 TOP·2、中 TOP·1（最高）、右 TOP·3。
class _Podium extends StatelessWidget {
  const _Podium({
    required this.breeds,
    required this.messages,
    required this.tallHeight,
    required this.shortHeight,
    required this.onTap,
  });

  /// 按名次排好的前几名（可能不足三名）。
  final List<PetBreedWikiBreed> breeds;

  final PetBreedWikiMessageCatalog messages;
  final double tallHeight;
  final double shortHeight;
  final ValueChanged<PetBreedWikiBreed> onTap;

  @override
  Widget build(BuildContext context) {
    // 名次 → 第几只（领奖台从左到右是 2、1、3）。
    const order = <int>[1, 0, 2];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var slot = 0; slot < order.length; slot++) ...[
          if (slot > 0) const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: order[slot] < breeds.length
                ? _PodiumCard(
                    breed: breeds[order[slot]],
                    rank: order[slot] + 1,
                    messages: messages,
                    height: order[slot] == 0 ? tallHeight : shortHeight,
                    onTap: () => onTap(breeds[order[slot]]),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }
}

/// 领奖台上的一张立牌：名次 → 立绘 → 品种名 → 「详情 ›」提示。
///
/// **整张立牌可点**（用户口径 2026-12-03：「排行榜的前三名，应该点击整个卡片都能够进入，
/// 而不是必须点查看详情」）：点击面是整个卡片，底部那枚胶囊只是"这儿能进详情"的视觉提示，
/// 不再自带交互。
class _PodiumCard extends StatelessWidget {
  const _PodiumCard({
    required this.breed,
    required this.rank,
    required this.messages,
    required this.height,
    required this.onTap,
  });

  final PetBreedWikiBreed breed;
  final int rank;
  final PetBreedWikiMessageCatalog messages;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final language = messages.language;
    return SizedBox(
      height: height,
      child: PetPressable(
        // 整张立牌可点（用户口径 2026-12-03：「排行榜的前三名，应该点击整个卡片都能够进入，
        // 而不是必须点查看详情」）：卡里那枚「查看详情」胶囊随之退回纯视觉提示，同一张卡只留
        // 一个可点节点与一套读屏语义（语义与词条卡那枚「详情」是同一句话）。
        onTap: onTap,
        borderRadius: PetRadius.cardLarge,
        semanticLabel: messages.entryDetailSemantic(
          breed.displayName(language),
        ),
        feedback: PetPressFeedback.subtle,
        // 立牌自带落影：不裁剪，否则影会被 [PetPressable] 的圆角裁掉一圈。
        clip: false,
        child: Container(
          key: ValueKey<String>('pet-breed-wiki-podium-$rank'),
          padding: const EdgeInsets.symmetric(
            horizontal: PetSpacing.s2,
            vertical: PetSpacing.s3,
          ),
          decoration: BoxDecoration(
            // 卡面走**全 App 现有那一档**（用户口径 2026-10-16：「把 top1、2、3 的榜单卡片按照
            // 现在 app 的风格来优化」）：白卡 + 发丝描边 + 一档落影 + 大圆角，与宠物卡 / 词条卡
            // 同族；不再用参考图那种暖黄渐变立牌。
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.cardLarge),
            border: Border.all(color: PetColors.surfaceBorder),
            boxShadow: PetShadows.sm,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                messages.listTopLabel(rank),
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.warning,
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                  fontFamily: PetFonts.sans,
                ),
              ),
              // 立绘：透明底 PNG，直接放在立牌上。
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
                  child: PetBreedWikiAvatar(breed: breed),
                ),
              ),
              Text(
                breed.displayName(language),
                textAlign: TextAlign.center,
                textScaler: PetType.fixedTextScaler,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                  fontFamily: PetFonts.sans,
                ),
              ),
              const SizedBox(height: PetSpacing.s2),
              PetBreedWikiDetailEntry(messages: messages),
            ],
          ),
        ),
      ),
    );
  }
}
