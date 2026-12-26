import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/pet_breed_catalog.dart';
import '../data/pet_food_safety_catalog.dart';
import '../home/home_models.dart';
import '../pet_food/pet_food_messages.dart';
import '../pet_food/pet_food_models.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'common_messages.dart';
import 'pet_action_button.dart';
import 'pet_avatar_image.dart';
import 'pet_row_avatar.dart';
import 'pet_header_avatar.dart';
import 'pet_info_sheet.dart';
import 'pet_pressable.dart';
import 'pet_segment_tabs.dart';
import 'shared_pet_owner_tag.dart';

import '../theme/pet_typography.dart';

// —— 版式常量：这一页所有间距 / 尺寸只在这里定义，组件一律引用（AGENTS §51）——
//
// 卡片宽度、列表高度这类大块几何全部走弹性布局（`Expanded` / `Wrap` / 自适应高度），
// 这里只登记「一枚头像多大」「行内间距多少」这类 token 级参数。

/// 三档结论的展示顺序：能吃 → 需谨慎 → 不能吃（页面分组、筛选条、统计都按它）。
const List<PetFoodVerdict> petFoodVerdictOrder = <PetFoodVerdict>[
  PetFoodVerdict.safe,
  PetFoodVerdict.caution,
  PetFoodVerdict.danger,
];

/// 三档结论档位对应的颜色与图标之间的映射只有这一份：切换按钮、详情页三段 tab、
/// 结论标签都从 [petFoodVerdictColor] / [petFoodVerdictGlyph] 取。
Color petFoodVerdictColor(PetFoodVerdict verdict) => switch (verdict) {
  // 「能吃」用 [PetColors.foodSafe]（鲜艳绿），不再是语义色 [PetColors.success] 的灰绿
  // ——2026-10-23 用户口径：「能吃的绿色改为鲜艳的绿」。
  PetFoodVerdict.safe => PetColors.foodSafe,
  PetFoodVerdict.caution => PetColors.warning,
  PetFoodVerdict.danger => PetColors.danger,
};

/// 三档切换按钮前面那枚图形的**字形**（绿勾 / 橙警告 / 红叉）。
///
/// 三张 `assets/pet_food/verdict-*.png` 页面不再读，但素材与它在 `pubspec.yaml` 的目录
/// 声明保留（删声明属于依赖/资源声明的独立改动，AGENTS §2）。
IconData petFoodVerdictGlyph(PetFoodVerdict verdict) => switch (verdict) {
  PetFoodVerdict.safe => LucideIcons.check,
  PetFoodVerdict.caution => LucideIcons.circleAlert,
  PetFoodVerdict.danger => LucideIcons.x,
};

/// 搜索候选行与「换宠物」弹层行里的头像：34dp，与共享弹层行默认那枚圆形图标同尺寸
/// （两者混排时行高不会跳）。
const double _rowAvatarSize = 48;
const double _rowAvatarRadius = 18;

/// 页面顶部那张**当前宠物卡**：告诉用户「这份清单是给谁看的」，并给出换宠物的入口。
///
/// 卡面走全页统一的奶白卡（[PetColors.surface] + [PetColors.surfaceBorder] 描边 +
/// [PetShadows.sm] 落影，与「洗澡记录」页的汇总卡同一套卡面语言）。
///
/// **卡里不放三档统计**：用户口径 2026-10-16——「能吃 / 需谨慎 / 不能吃」在卡**下面**那张
/// 清单卡里是一排可点的切换按钮（[PetFoodVerdictSwitcher]），不是卡里的一行死文案。卡只回答
/// 「这是谁」与「去哪儿换」。
class PetFoodAudienceCard extends StatelessWidget {
  const PetFoodAudienceCard({
    required this.audience,
    required this.messages,
    required this.onSwitch,
    this.reference,
    super.key,
  });

  final PetFoodAudience audience;
  final PetFoodMessageCatalog messages;

  /// 打开宠物选择器。
  final VoidCallback onSwitch;

  /// 身份区下面、**同一张卡内**的「参考数据」块（营养搭配页放体重那一行）。
  ///
  /// 用户口径 2026-10-23：「参考数据应该和顶部的切换宠物模块一体的」——它和头像 / 名字 /
  /// 换宠物同属这一张卡，不再单独在卡外起一块；块里自带标题与一行数据，卡这边只负责间距。
  final Widget? reference;

  @override
  Widget build(BuildContext context) {
    final artwork = _audienceAvatarArtwork(audience);
    return Container(
      key: const ValueKey('pet-food-audience-card'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // 头像＝**毛球小屋左上角那枚**（用户口径 2026-10-20：「能不能吃页面的宠物的头像
              // 需要跟毛球小屋的左上角的一样」）：56dp 抛光环 + 性别底色 + 左下角性别徽章，
              // 与顶栏共用 `PetHeaderAvatar`。改前这里是本页自己的 52dp 圆角小图（白描边 +
              // 桃色底），与顶栏那枚明显不是一款。
              PetHeaderAvatar(
                asset: artwork.asset,
                networkUrl: audience.avatarUrl,
                sex: audience.sex,
                icon: artwork.paw ? LucideIcons.pawPrint : null,
                language: messages.language,
                // 图源口径与弹层 / 详情行的小头像共用一份判定（见 `_audienceAvatarArtwork`），
                // 同一只宠物在卡片与弹层里不会是两张不同的图。
                imageKey: ValueKey<String>('pet-food-avatar-${audience.id}'),
                badgeKey: ValueKey<String>(
                  'pet-food-avatar-sex-${audience.id}',
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 标题行＝名字 + **分享来源小标**（用户口径 2026-10-20：「xxx分享的宠物
                    // 怎么在最右边，要跟切换宠物弹窗一样」）：小标挂在名字右侧、用青灰那一支
                    // `SharedPetOwnerTag`，不再拼进下面那行副标题的末尾。
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            petFoodAudienceName(audience, messages),
                            textScaler: PetType.fixedTextScaler,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.body,
                              height: PetTextHeight.single,
                              fontWeight: PetTextWeight.heavy,
                              fontFamily: PetFonts.sans,
                            ),
                          ),
                        ),
                        if (petFoodAudienceOwnerTag(audience, messages)
                            case final ownerTag?) ...[
                          const SizedBox(width: PetSpacing.s2),
                          Flexible(child: SharedPetOwnerTag(text: ownerTag)),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      petFoodAudienceBaseLabel(audience, messages),
                      textScaler: PetType.fixedTextScaler,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontFamily: PetFonts.sans,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              _SwitchAudienceButton(
                label: messages.switchAudienceLabel,
                semanticLabel: messages.switchAudienceSemantic,
                onTap: onSwitch,
              ),
            ],
          ),
          if (reference case final content?) ...[
            // 与身份区之间留 8dp（原来 12dp）：用户口径 2026-10-23「参考数据模块占了
            // 那么大的空间呀，上下太大」——这块是卡内一段次要资料，不需要再撑一段间距。
            const SizedBox(height: PetSpacing.s2),
            content,
          ],
        ],
      ),
    );
  }
}

/// 宠物卡右上角那枚「换宠物」胶囊。
///
/// 材质走全 App 唯一的珊瑚主行动按钮 [PetPrimaryActionButton]（用户口径 2026-12-03：
/// 「能不能吃里面的换宠物的按钮有的有点太浅了，使用统一的那种」）。改前这里是本页自己写的
/// 浅桃底（[PetColors.peach]）+ 深珊瑚字（[PetColors.coralDeep]）小胶囊，压在白色宠物卡上
/// 读不出「这是能按的入口」；现在整枚换成与其余页面同款的珊瑚主行动胶囊（扁平）+ 白字。
///
/// 几何**沿用原来的取值**（高 [PetSizes.controlSmall] / 圆角 [PetRadius.round] /
/// 横向 [PetSpacing.s3] 留白 / 图标与文案间距 [PetSpacing.s1] / 字号
/// [PetType.compactButton]），只有材质与字色换档，宠物卡里那行的排布一行未动。
class _SwitchAudienceButton extends StatelessWidget {
  const _SwitchAudienceButton({
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 主行动按钮的面片内容层是 `Center`：有界宽度下会撑满，所以按工程惯例用
    // `Row(mainAxisSize: MainAxisSize.min)` 给它无界主轴，宽度仍按内容收缩
    // （卡里那行是「头像 + 名字（Expanded）+ 这枚胶囊」，胶囊不能被拉宽）。
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PetPrimaryActionButton(
          label: label,
          onTap: onTap,
          semanticLabel: semanticLabel,
          height: PetSizes.controlSmall,
          radius: PetRadius.glassControl,
          fontSize: PetTextSize.label,
          contentPadding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
          leading: const ComicIcon(
            LucideIcons.arrowLeftRight,
            size: 16,
            color: PetColors.onCoral,
          ),
          leadingGap: PetSpacing.s1,
          faceKey: const ValueKey('pet-food-switch-audience'),
        ),
      ],
    );
  }
}

/// 受众头像的**本地兜底素材**与「是否画爪印」：宠物卡那枚大图（毛球小屋同款）与弹层 /
/// 详情行里的小图共用这一份判定。
///
/// 三种受众各自的图源：
/// * **账号宠物** → 服务端头像（[PetFoodAudience.avatarUrl]），缺图回落物种素材；
/// * **品种档**（页面顶部搜品种选中）→ 品种目录里那一支的 [PetBreedOption.avatarAsset]
///   （自带「专属图 → 物种通用图」兜底），于是搜「金毛」时看到的就是金毛的头像；
/// * **物种通用档**（账号下没有宠物的兜底）→ 一枚爪印，不假装成某只具体的宠物。
///
/// 之所以两处共用它：同一只宠物在宠物卡与「换宠物」弹层里必须是**同一张图**，
/// 各算一遍就会漂（AGENTS §56–§59）。
({String asset, bool paw}) _audienceAvatarArtwork(PetFoodAudience audience) {
  final breedAsset = audience.isBreed
      ? petBreedOptionFor(audience.breed)?.avatarAsset
      : null;
  final asset =
      breedAsset ??
      (audience.species == HomePetSpecies.cat
          ? PetAssets.petCat
          : PetAssets.petSamoyed);
  return (asset: asset, paw: audience.isGeneric && breedAsset == null);
}

/// **行内小头像**（「换宠物」弹层 34dp / 详情页「你的宠物」行 40dp）：真实宠物用服务端
/// 头像（缺图回落物种素材），物种通用档用一枚爪印。
///
/// 复用全 App 唯一的宠物头像出口 [PetAvatarImage]（AGENTS §57），不在这里另写一份
/// 「网络图 + 兜底 + 解码宽度」的口径。
///
/// ⚠ 页面顶部的宠物卡**不再用它**：那里改成毛球小屋左上角同款的大头像
/// （`PetHeaderAvatar`，用户口径 2026-10-20）。本组件只服务行内尺寸——34/40dp 上套
/// 56dp 那套抛光环与性别徽章会糊成一团。
class PetFoodAudienceAvatar extends StatelessWidget {
  const PetFoodAudienceAvatar({
    required this.audience,
    required this.size,
    required this.radius,
    super.key,
  });

  final PetFoodAudience audience;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final artwork = _audienceAvatarArtwork(audience);
    // 2026-11-24：视觉与「切换宠物」弹窗同款（`PetRowAvatar`），尺寸仍走调用方。
    return PetRowAvatar(
      size: size,
      asset: artwork.asset,
      networkUrl: audience.avatarUrl,
      imageKey: ValueKey<String>('pet-food-avatar-${audience.id}'),
      paw: artwork.paw,
    );
  }
}

/// 受众的展示名（宠物卡、搜索候选与选择器共用一份判定，三处不会漂）。
///
/// 账号宠物读名字；品种档读目录里的**本地化品种名**（英文界面下 `Golden Retriever`，
/// 而不是落库的中文名）；物种通用档读物种名。
String petFoodAudienceName(
  PetFoodAudience audience,
  PetFoodMessageCatalog messages,
) {
  if (!audience.isGeneric) return audience.name;
  final breed = audience.breed?.trim();
  if (breed != null && breed.isNotEmpty) {
    return petBreedOptionFor(breed)?.displayName(messages.language) ?? breed;
  }
  return messages.speciesName(audience.species);
}

/// 受众副标题里**物种 / 品种**那一段（不含分享标记）。
///
/// 账号宠物给品种（目录规范名，认不出就回物种名）；品种档与物种通用档都给一行
/// 「通用清单」——它们都不是账号下某一只具体的宠物。
String petFoodAudienceBaseLabel(
  PetFoodAudience audience,
  PetFoodMessageCatalog messages,
) {
  if (audience.isGeneric) return messages.genericListLabel;
  final breed = audience.breed?.trim();
  return (breed == null || breed.isEmpty)
      ? messages.speciesName(audience.species)
      : petBreedCanonicalName(breed);
}

/// 分享来源小标的文案（账号自己的宠物返回 `null`）。
///
/// 用在**名字右侧**（宠物卡、详情页 / 识别结果页的「你的宠物」行、切换宠物弹层），
/// 不拼进副标题：用户口径 2026-10-20「xxx分享的宠物怎么在最右边，要跟切换宠物弹窗一样」。
String? petFoodAudienceOwnerTag(
  PetFoodAudience audience,
  PetFoodMessageCatalog messages,
) {
  final sharedBy = audience.sharedByDisplayName?.trim();
  // 只有"分享来的宠物"才有这一句；账号自己的宠物 sharedByDisplayName 为空。
  if (sharedBy == null || sharedBy.isEmpty) return null;
  return messages.sharedByLabel(sharedBy);
}

/// 「能吃 / 需谨慎 / 不能吃」三档**分段控件**（Segmented Control）：清单卡的头一行。
///
/// 用户口径 2026-10-16：这三档在这一页是**三个可点的切换按钮**（不是卡片里的一行死
/// 文案），点哪一档，下面就只展示那一档的条目。因此这里没有「全部」这一档——一次只看
/// 一类，「全部混在一起」恰恰是上一版被否掉的形态。
///
/// 控件本身走全 App 唯一的分段控件 [PetSegmentTabs]（与「养宠政策」「我的资产」
/// 「我的订单」同一份实现，AGENTS §56/§58），这一页只传两件事：
///
/// * 三档的值与档名（`petFoodVerdictOrder` + 文案目录）；
/// * **白色轨道**（用户口径 2026-10-21「我说的是切换按钮的背景」）：传
///   `trackColor: Colors.white`，轨道从半透明玻璃改成实色白底，选中胶囊仍是珊瑚。
///
/// 几何用 [PetSegmentTabs] 的默认档（46dp / caption 字号 / 无档前图标）：2026-10-21
/// 用户反馈放大档「很高、不好看」，已回到全 App 统一值。
class PetFoodVerdictSwitcher extends StatelessWidget {
  const PetFoodVerdictSwitcher({
    required this.selected,
    required this.messages,
    required this.species,
    required this.onSelected,
    super.key,
  });

  final PetFoodVerdict selected;
  final PetFoodMessageCatalog messages;
  final HomePetSpecies species;
  final ValueChanged<PetFoodVerdict> onSelected;

  @override
  Widget build(BuildContext context) {
    // 用户口径 2026-10-21：「顶部的切换按钮怎么有点奇怪，很高，然后不好看，看有没有统一的」——
    // 去掉这一页自己的放大档（52dp / body 字号 + 档前图标），回到全 App 分段控件的
    // **统一几何**（[PetSegmentTabs.defaultHeight] = 46dp、[PetType.caption] 字号、无图标），
    // 与「我的资产 / 我的订单 / 养宠政策」逐像素同一套。
    return PetSegmentTabs<PetFoodVerdict>(
      key: const ValueKey('pet-food-verdict-switcher'),
      value: selected,
      tabs: [
        for (final verdict in petFoodVerdictOrder)
          (verdict, messages.verdictLabel(verdict)),
      ],
      tabKeyBuilder: (verdict) =>
          ValueKey<String>('pet-food-tab-${verdict.name}'),
      onChanged: onSelected,
      // 用户口径 2026-10-22：「切换模块的背后的卡片不是背景呢？」——轨道那层白卡整块下线，
      // 三档直接落在页面背景上（[PetSegmentTabs.trackless]：无底色 / 描边 / 阴影 / 内衬），
      // 选中胶囊仍是珊瑚。
      trackless: true,
      // 2026-10-28 用户口径（逐字）：「能不能吃的食物清单里面的能吃切换按钮怎没改，
      // 这种切换按钮也要改，然后我觉得能吃的那个切换按钮有点太大了」——
      // ① 高度 52 → **46**（回到全 App 分段控件的默认档，比原来矮 6dp）；
      // ② 选中胶囊加 **3dp 底座**（[PetSegmentTabs.thumbDepth]）：这一页是无轨道的，
      //    胶囊直接落在页面背景上，加底座就是一枚实体按键；总高仍是 46，下面内容不动。
      height: PetSegmentTabs.defaultHeight,
      thumbDepth: 3,
      // 用户口径 2026-10-22：「切换按钮怎么还有阴影呢，红色的，去掉」——选中胶囊
      // 不再带珊瑚柔影（那一圈红边在无轨道的页面上特别扎眼）。
      thumbShadow: false,
      // 2026-11-10 用户口径（逐字）：「食物清单页面，好像顶部能吃、注意、不能吃的切换
      // 按钮下面的阴影被挡住了」——分段控件默认把选中片向下溢出的底座 / 投影裁在
      // 轨道内腔里（`clipThumbShadows: true`），加 3dp 底座后那条底座几乎整条被吃掉；
      // 这一页是无轨道的，关掉这层裁剪后底座直接落在页面背景上（与「养宠政策」
      // 「我的订单」「我的资产」「进食详情」同一口径）。
      clipThumbShadows: false,
    );
  }
}

/// 食物大类的图标（卡片上那枚"图"）。
///
/// 取 Material 里语义最贴的一枚：水果 / 蔬菜 / 肉 / 水产 / 蛋奶 / 主食 / 坚果 / 零食 /
/// 饮料 / 植物 / 其它各一支。工程没有 83 种食物的实拍素材，所以"图"用**分类图形**表达
/// （同一大类同一个图形）——含义稳定，也不会出现"苹果和梨共用一张照片"这种错配。
IconData petFoodCategoryIcon(PetFoodCategory category) => switch (category) {
  PetFoodCategory.fruit => LucideIcons.apple,
  PetFoodCategory.vegetable => LucideIcons.leaf,
  PetFoodCategory.meat => LucideIcons.beef,
  PetFoodCategory.seafood => LucideIcons.fish,
  PetFoodCategory.eggDairy => LucideIcons.egg,
  PetFoodCategory.grain => LucideIcons.wheat,
  PetFoodCategory.nut => LucideIcons.nut,
  PetFoodCategory.snack => LucideIcons.cookie,
  PetFoodCategory.drink => LucideIcons.coffee,
  PetFoodCategory.plant => LucideIcons.sprout,
  PetFoodCategory.other => LucideIcons.utensils,
};

/// 宠物店**商品**的图标（营养说明页「图标 + 名称」条目用）。
///
/// 主食罐、营养膏、鱼油、洁齿骨这类成品在 `assets/pet_app/food/` 里没有实拍图，
/// 分类又全是 `other`（[petFoodCategoryIcon] 会给出同一枚餐具），所以按商品 id 给
/// 一枚语义贴切的 Material 图形；没登记的商品回落到分类图标，不会空着。
///
/// 食物类条目（蛋白来源）仍走实拍图 [PetAssets.petFoodImage]，不走这里。
IconData petFoodShopProductIcon(String productId) => switch (productId) {
  'main-can' || 'low-fat-can' || 'low-allergen-can' => LucideIcons.utensils,
  'soup-can' => LucideIcons.soup,
  'chicken-paste' => LucideIcons.soup,
  'joint-paste' => LucideIcons.bandage,
  'lecithin-granules' => LucideIcons.dot,
  'hairball-paste' => LucideIcons.paintbrush,
  'taurine-paste' => LucideIcons.heart,
  'probiotics' => LucideIcons.flaskConical,
  'fish-oil' => LucideIcons.droplet,
  'goat-milk' => LucideIcons.cupSoda,
  'dental-chew' => LucideIcons.pawPrint,
  'cat-stick' => LucideIcons.cookie,
  _ => LucideIcons.utensils,
};

/// 网格里的一张食物卡：**上面一大块图、下面一行居中的名字**（用户口径 2026-10-16 定版，
/// 2026-12-03 按用户反馈收口：名字居中、去掉行尾箭头）。
///
/// * **图**占卡片的主体（[AspectRatio] 1:1，随卡宽自适应），底是浅珊瑚、图形是食物大类
///   的图标（[petFoodCategoryIcon]）——工程没有 83 种食物的实拍素材，所以"图"用分类图形
///   表达；整块用大号图形 + 大色块撑起来，读起来就是一张图的位置；
/// * **名字**在图下面一行、**水平居中**；不再有行尾箭头——原先那枚 `PetChevron` 会把名字挤到
///   左边，在方图下面读着是偏的，而去掉之后「点进去」这件事由卡片本身（[PetPressable] 的按下
///   反馈 + 卡片形状）承担；
/// * **结论与原因不在卡上**：结论已经由它所在的那一档（能吃 / 需谨慎 / 不能吃）表达，
///   原因在详情页里给足行数。
///
/// 卡片高度是"方图 + 一行字"，同一行各列天然等高，不需要 `IntrinsicHeight`。
class PetFoodTile extends StatelessWidget {
  const PetFoodTile({
    required this.item,
    required this.messages,
    this.onTap,
    this.framed = true,
    this.verdict,
    super.key,
  });

  final PetFoodItem item;
  final PetFoodMessageCatalog messages;

  /// 点进这条食物的详情页；`null` 时卡片不可点。
  final VoidCallback? onTap;

  /// 这一格是否套上**自己的白卡壳**（[PetColors.surface] 底 + 描边 + [PetShadows.xs]）。
  ///
  /// 默认 `true`＝"一屏三张独立卡片"（搜索结果就是这一档）；置 `false` 时只剩「方图 + 名字」
  /// （图区自己收 [PetRadius.card] 圆角），给**已经躺在一张白卡里**的清单用
  /// （[PetFoodVerdictPanel]）——卡中卡会糊成两层描边、两层落影。详情页不使用本组件。
  final bool framed;

  /// 在卡片**图上**标出的结论档；`null` = 不标（默认）。
  ///
  /// 用户口径 2026-10-22：「搜索后展示应该要在食物卡片上能够标明是能吃还是注意还是不能吃」
  /// ——搜索结果把三档混在一份清单里，卡上必须自己带结论；档内浏览时结论已由所在的档
  /// 表达，不传这个值，卡片保持原样（图 + 名称）。
  final PetFoodVerdict? verdict;

  /// 图区里那枚图标的边长（固定，不随卡宽缩放）。
  ///
  /// 2026-10-19 改三列后卡宽约 90~110dp，48dp 约占图区一半，居中后四周仍留 20dp 上下，
  /// 读起来仍是一张"图"的位置；三列下再小会显得空，再大会顶到图区边缘。
  static const double _glyphSize = 48;

  @override
  Widget build(BuildContext context) {
    final label = item.displayName(messages.language);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            alignment: Alignment.center,
            // **必须开裁剪**：图区自己给了 `borderRadius`，但 `Container` 的圆角只画在
            // 背景上、不会裁子节点——换成分类图标时看不出，换成铺满的实拍图
            // （`BoxFit.cover`）后四角就溢成直角了（用户口径 2026-10-19：
            // 「怎么你的入口的图片没有圆角了呀」）。
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              // 浅珊瑚底只作**兜底**：图片铺满时它看不见；没有专属图（或加载失败）时，
              // 图标就落在这块底色上。
              color: PetColors.peach,
              // 图区顶部两角**始终**自己裁一次圆角：只靠外层 `Container` 的
              // `Clip.antiAlias` 时，深色图片贴着圆角边看起来像直角、边缘发硬
              // （用户口径 2026-11-02：「圆角不对，不圆润」）。这里让图区与卡片
              // 圆角一致，内外两层都裁。
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(PetRadius.card),
              ),
            ),
            // **实拍图优先**（2026-10-19 入包的 97 张 640×640 WebP，命名即食物 id）：
            // 同一大类现在不再是"共用一个图标"，每种食物都有自己的图。
            // 没放图的条目、或资源缺失时用 `errorBuilder` 回落成原来的分类图标——
            // 加食物的人只要补一张同名图即可，不用改代码。
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  PetAssets.petFoodImage(item.id),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  // 2026-10-27 用户口径：「进入能不能吃页面…闪一个东西」——图区兜底底色
                  // 是浅珊瑚，实拍图首次解码前会先露一下那块底色。这里让图解码完成后
                  // 120ms 淡入（同步命中缓存时不加动画），配合页面的首屏预解码，
                  // 进页基本不会再看到「色块 → 图片」的突跳。
                  frameBuilder:
                      (context, child, frame, wasSynchronouslyLoaded) {
                        if (wasSynchronouslyLoaded) return child;
                        return AnimatedOpacity(
                          opacity: frame == null ? 0 : 1,
                          duration: const Duration(milliseconds: 120),
                          curve: Curves.easeOut,
                          child: child,
                        );
                      },
                  errorBuilder: (context, error, stackTrace) => ComicIcon(
                    petFoodCategoryIcon(item.category),
                    size: _glyphSize,
                    color: PetColors.coralDeep,
                  ),
                ),
                // 搜索结果的结论标签：压在图的右上角，不挡主体。
                if (verdict != null)
                  Positioned(
                    top: PetSpacing.s1 + 2,
                    right: PetSpacing.s1 + 2,
                    child: _TileVerdictBadge(
                      verdict: verdict!,
                      messages: messages,
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PetSpacing.s3,
            vertical: PetSpacing.s2 + 2,
          ),
          // 名字**居中**、且不再挂行尾箭头（用户口径 2026-12-03：「你的食物的名词要在卡片
          // 居中呀，然后不需要箭头」）。改前是 `Row`：名字在左、右侧一枚 [PetChevron] 表示
          // 可点进去——箭头把名字挤到左边，在方图下面看着偏；去掉之后整张卡只剩「图 + 名字」，
          // 名字在一行里居中，与中间那枚方图成一条竖轴。
          child: Center(
            child: Text(
              label,
              textScaler: PetType.fixedTextScaler,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                fontFamily: PetFonts.sans,
              ),
            ),
          ),
        ),
      ],
    );
    final card = framed
        ? Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: PetColors.surface,
              // 16 → 20：与页面里其它白卡（`PetRadius.card`）一致——同一屏里食物卡 16、
              // 其它白卡 20，圆角读数不齐（用户口径 2026-11-02：「圆角不对，不圆润」）。
              borderRadius: BorderRadius.circular(PetRadius.card),
              border: Border.all(color: PetColors.surfaceBorder),
              boxShadow: PetShadows.xs,
            ),
            child: body,
          )
        : body;
    final tap = onTap;
    if (tap == null) return card;
    return PetPressable(
      onTap: tap,
      // 与卡面圆角同档（按压水波不会在圆角处露出直角）。
      borderRadius: PetRadius.card,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      // 卡面自带落影：不裁剪，否则影会被 [PetPressable] 的圆角裁掉一圈。
      clip: false,
      child: card,
    );
  }
}

/// 食物卡图上那枚结论小标签（能吃 / 注意 / 不能吃）。
///
/// 只用 [petFoodVerdictColor] 一支色相 + 浅描边，压在图的右上角：搜索结果里三档混排时，
/// 一眼能分清这张卡属于哪一档，不必点进详情。
class _TileVerdictBadge extends StatelessWidget {
  const _TileVerdictBadge({required this.verdict, required this.messages});

  final PetFoodVerdict verdict;
  final PetFoodMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final color = petFoodVerdictColor(verdict);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1 + 2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        messages.verdictLabel(verdict),
        maxLines: 1,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: color,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
          fontFamily: PetFonts.sans,
        ),
      ),
    );
  }
}

/// 三列网格：每行三张（条目按三张一组），行间与列间同一档间距。
///
/// 用户口径 2026-10-19：「一行就两个食物太浪费了，变为一行三个，搜索出来的结果也是」。
/// 卡片高度是"方图 + 一行字"（[PetFoodTile]），同列天然等高：不需要 `IntrinsicHeight`，
/// 也不锁 `childAspectRatio`。条目不是 3 的整数倍时，末行右侧留等宽空位，各列宽度不漂。
class PetFoodTileGrid extends StatelessWidget {
  const PetFoodTileGrid({
    required this.items,
    required this.messages,
    required this.onSelect,
    this.framed = true,
    this.verdictOf,
    super.key,
  });

  final List<PetFoodItem> items;
  final PetFoodMessageCatalog messages;

  /// 点某张卡：进那条食物的详情页。
  final ValueChanged<PetFoodItem> onSelect;

  /// 每格是否套独立白卡壳；透传给 [PetFoodTile.framed]，默认 `true`（搜索结果就是这一档），
  /// 卡内清单（[PetFoodVerdictPanel]）传 `false`。
  final bool framed;

  /// 在每张卡的图上标出结论档；`null` = 不标（档内浏览时结论已由档位表达）。
  ///
  /// 搜索结果**跨三档**，必须传（用户口径 2026-10-22：「搜索后展示应该要在食物卡片上
  /// 能够标明是能吃还是注意还是不能吃」）。
  final PetFoodVerdict Function(PetFoodItem item)? verdictOf;

  /// 每行几张。2026-10-19 由 2 改 3（用户口径：一行两个太浪费，搜索态同样）。
  static const int _columns = 3;

  /// 格子之间的横向间距（也是行距）。
  static const double _gap = PetSpacing.s2;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var start = 0; start < items.length; start += _columns)
          Padding(
            padding: EdgeInsets.only(
              bottom: start + _columns >= items.length ? 0 : _gap,
            ),
            child: _row(items, start),
          ),
      ],
    );
  }

  Widget _row(List<PetFoodItem> all, int start) {
    final cells = <Widget>[];
    for (var i = 0; i < _columns; i++) {
      if (i > 0) cells.add(const SizedBox(width: _gap));
      final index = start + i;
      cells.add(
        Expanded(
          child: index < all.length
              ? _tile(all[index])
              : const SizedBox.shrink(),
        ),
      );
    }
    return Row(children: cells);
  }

  Widget _tile(PetFoodItem item) {
    return PetFoodTile(
      item: item,
      messages: messages,
      framed: framed,
      verdict: verdictOf?.call(item),
      onTap: () => onSelect(item),
    );
  }
}

/// 打开「换宠物」选择器；返回用户选中的宠物，取消（点遮罩 / 关闭键）时返回 null。
///
/// **骨架走全 App 共享的信息清单弹层** [PetInfoSheet]（AGENTS §56/§57：底部弹层骨架只有
/// 一份，这一页不另写手柄 / 标题 / 关闭键），本页只参数化内容：**账号里现有的宠物**逐行
/// 列出，当前那行高亮、行尾标「当前」。
///
/// 用户口径 2026-10-16：这个弹层里**只有账号里有的宠物，也没有搜索框**——想看别的品种，
/// 走页面顶部那个搜索框（那里能搜任意品种）；弹层只负责「我自己家的这几只」。账号下没有
/// 宠物时只给一行提示（页面自身仍会兜底开出一份物种清单，不会空白）。
Future<PetFoodAudience?> showPetFoodAudiencePicker(
  BuildContext context, {
  required List<PetFoodAudience> pets,
  required PetFoodAudience selected,
  required PetFoodMessageCatalog messages,
  required CommonMessageCatalog commonMessages,
}) {
  return showModalBottomSheet<PetFoodAudience>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => PetInfoSheet(
      keyPrefix: 'pet-food-audience',
      // 宠物卡片走**白底无描边**（用户口径 2026-10-20：与毛球小屋「切换宠物」一致，
      // 去掉灰色描边与浅红底，当前那行只留行尾勾号）。
      plainRows: true,
      // 标题就是宠物卡上那枚按钮的文案（「换宠物」），一处定义两处用。
      title: messages.switchAudienceLabel,
      messages: commonMessages,
      // 标题整行居中（用户口径 2026-10-16），与「添加宠物」弹层同一口径。
      centerTitle: true,
      rows: [
        if (pets.isEmpty)
          PetInfoSheetRow(
            icon: LucideIcons.pawPrint,
            iconColor: PetColors.textTertiary,
            title: messages.pickerEmptyPets,
          )
        else
          for (final pet in pets)
            PetInfoSheetRow(
              // `icon` 是必填参数，实际不会画出来（下面的 `leading` 头像顶替了它）。
              icon: LucideIcons.pawPrint,
              iconColor: PetColors.coral,
              // 行的 key 用 petId：账号下两只宠物同名时标题会撞 key
              //（「我家旺财」这种重名完全可能）。
              id: pet.id,
              leading: PetFoodAudienceAvatar(
                audience: pet,
                size: _rowAvatarSize,
                radius: _rowAvatarRadius,
              ),
              title: petFoodAudienceName(pet, messages),
              // 副标题只留物种 / 品种；分享标记改由标题右侧小标承载
              // （用户口径 2026-10-20：「统一跟切换宠物一样的」，样式见
              // `PetInfoSheetRow.titleBadge` / `SharedPetOwnerTag`）。
              subtitle: petFoodAudienceBaseLabel(pet, messages),
              titleBadge: petFoodAudienceOwnerTag(pet, messages),
              // 当前那只是**行尾一枚勾号**（不是「当前」两个字），样式复用形象行那枚。
              trailingCheck: pet.id == selected.id,
              highlight: pet.id == selected.id,
              onTap: () => Navigator.of(sheetContext).pop(pet),
            ),
      ],
    ),
  );
}

/// 页面顶部搜索框命中的品种 / 宠物：一张卡里一行一只，点一下把整页清单切过去。
///
/// 候选**不做成弹层**：用户在外面敲字，结果就该在眼皮底下；弹层会盖住清单，让
/// 「搜到一个品种 → 看它的清单」这条动作链变成两次弹层进出。
class PetFoodAudienceMatches extends StatelessWidget {
  const PetFoodAudienceMatches({
    required this.audiences,
    required this.messages,
    required this.onSelected,
    super.key,
  });

  final List<PetFoodAudience> audiences;
  final PetFoodMessageCatalog messages;
  final ValueChanged<PetFoodAudience> onSelected;

  @override
  Widget build(BuildContext context) {
    if (audiences.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('pet-food-matches'),
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s2,
        PetSpacing.s3,
        PetSpacing.s2,
      ),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 候选区**没有小标题**（用户口径 2026-10-19：「不需要那个点一下，看它的清单的为难」）：
          // 一行是头像 + 名称 + 一枚箭头，点一下就把清单切过去，标题那半句只是多一句解释。
          for (final audience in audiences)
            _MatchRow(
              audience: audience,
              messages: messages,
              onTap: () => onSelected(audience),
            ),
        ],
      ),
    );
  }
}

/// 候选区里的一行：头像 + 名字 + 副标题 + 尾部箭头（整行可点）。
class _MatchRow extends StatelessWidget {
  const _MatchRow({
    required this.audience,
    required this.messages,
    required this.onTap,
  });

  final PetFoodAudience audience;
  final PetFoodMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = petFoodAudienceName(audience, messages);
    return PetPressable(
      key: ValueKey<String>('pet-food-match-${audience.id}'),
      onTap: onTap,
      borderRadius: PetRadius.sm,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: PetSpacing.s2),
        child: Row(
          children: [
            PetFoodAudienceAvatar(
              audience: audience,
              size: _rowAvatarSize,
              radius: _rowAvatarRadius,
            ),
            const SizedBox(width: PetSpacing.s3),
            Expanded(
              // 只有**名称**一行（用户口径 2026-10-19：「也不需要名称下面的通用清单的文案」）：
              // 品种档与物种通用档的副标题都是「通用清单」这类解释，候选行要的就是"哪只宠物"。
              child: Text(
                label,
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
            ),
            const SizedBox(width: PetSpacing.s2),
            // 尾部只要一枚箭头（用户口径 2026-10-19：「如果是搜索宠物，应该就是搜索出来宠物头像
            // 和名称，然后右边只要一个箭头，不要查看按钮」）：整行本来就是可点的按钮，再套一枚
            // 「查看」胶囊会把视线从"头像 + 名字"上抢走。
            const ComicIcon(
              LucideIcons.chevronRight,
              size: 18,
              color: PetColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 页脚免责说明卡：这一页给的是通用喂养参考，不能替代兽医诊断。
///
/// 「能不能吃」列表页与食物详情页**共用这一份**（AGENTS §56：同构组件第二处即收敛）。
class PetFoodDisclaimer extends StatelessWidget {
  const PetFoodDisclaimer({required this.messages, super.key});

  final PetFoodMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ComicIcon(
            LucideIcons.info,
            size: 16,
            color: PetColors.textTertiary,
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  messages.disclaimerTitle,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                    fontFamily: PetFonts.sans,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  messages.disclaimerCopy,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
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

// ----------------------------------------------------- 详情页：我家宠物能不能吃

/// 食物**说明卡**：一整段「为什么 + 怎么喂」，内容逐条食物各不相同（见
/// `data/pet_food_safety_catalog.dart` 的 `note`）。
///
/// 食物详情页与拍照识别结果页**共用这一份**（用户对识别结果页的要求是「介绍内容就跟
/// 能不能吃的详情页的介绍一样」，两处必须逐字一致；AGENTS §56/§58：同构第二处即收敛）。
/// 卡底原先那排「没啥用 / 有帮助」反馈按钮已按用户口径 2026-12-03 删除，所以这张卡
/// 只有一段正文，也没有任何状态。
class PetFoodNoteCard extends StatelessWidget {
  const PetFoodNoteCard({
    required this.item,
    required this.messages,
    super.key,
  });

  final PetFoodItem item;

  final PetFoodMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // 2026-11-24 用户口径（逐字）：「能不能吃的具体的食物的详情介绍页，下面的
        // 纯文案的卡片也要是纯白色的呀」——底色从带薄荷调的 `surfaceMuted` 改成
        // **纯白**（`surface` = #FFFFFF），描边换成中性暖灰，和上方纯白的食物卡同族。
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFF3F4F6)),
        borderRadius: BorderRadius.circular(PetRadius.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(PetSpacing.s4),
        child: Text(
          _copy(),
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.label,
            height: PetTextHeight.body,
            fontFamily: PetFonts.sans,
          ),
        ),
      ),
    );
  }

  /// 说明正文：**只有一段**，这一条食物自己的「为什么 + 怎么喂」。
  ///
  /// 用户口径 2026-10-21（逐字）：「为啥能不能吃里面的食物的详情页介绍文案，只有上面的一段
  /// 文案不同食物不同，下面那个第一次先给一小块都是一样的呢？再说应该只有一段，不要分两段，
  /// 然后文案数根现在差不多」——改前是「食物自己的原因」+ 按结论档共用的一句「怎么喂」
  /// 拼成两段：同档（能吃的都写「第一次先给一小块…」）完全一样，读起来像模板。现在把喂法
  /// 并进每一条的 [PetFoodItem.note]（字数与原两段合计相当），这里只渲染这一段。
  String _copy() => item.displayNote(messages.language);
}

/// 详情页底部那张「你的宠物」卡：**只列账号下的宠物**，每行右侧直接给结论。
///
/// 拍照识别结果页也用它（只传 [targetAudience]，整卡只渲染那一只）；2026-10-23 用户
/// 口径「把页面底部的结论部分放在图片的上方，结论改为对象」——那一处它被放到照片上方，
/// 卡标题改由 [PetFoodMessageCatalog.scanTargetVerdictTitle] 给「对象」。
///
/// 用户口径演进（2026-10-20）：「不要那三个切换以及其他宠物能不能吃，只要显示用户下的宠物
/// 能吃、谨慎、不能吃」→ 同日再收口：「去除下面的点能吃，这个应该就在每个宠物的最右边」——
/// 不再按三档分组、不再有档位小标题；每只宠物一行（头像 + 名字 + 品种），行尾一枚
/// 「能吃 / 谨慎 / 不能吃」胶囊。
///
/// 结论走品种级 [petFoodVerdictForBreed]（先看品种差异、没有才回落物种通用表），与列表页
/// 同一口径。没有账号宠物时（从品种搜索进来）只显示当前受众的一行结论，不留空卡。
class PetFoodMyPetsVerdictCard extends StatelessWidget {
  const PetFoodMyPetsVerdictCard({
    required this.item,
    required this.pets,
    required this.messages,
    required this.fallbackAudience,
    this.targetAudience,
    super.key,
  });

  final PetFoodItem item;

  /// 账号下的宠物（共享清单，本页不另存一份）。
  final List<HomePet> pets;

  final PetFoodMessageCatalog messages;

  /// 账号里没有宠物时显示谁：详情页当前受众（品种档 / 物种通用档）。
  final PetFoodAudience fallbackAudience;

  /// **本次识别的目标**（拍照识别结果页传；详情页不传）。
  ///
  /// 非空时整张卡只给这一只的结论，标题改成「{名字}能不能吃」，不再列账号下所有宠物
  /// ——用户口径 2026-10-21：「结果页下面显示你的宠物，下面有账号下所有宠物……
  /// 应该要改造成结论，那个宠物能不能吃，而不是你的宠物」。
  final PetFoodAudience? targetAudience;

  /// 一只宠物对该食物的结论：品种级优先，品种认不出时回落物种表。
  PetFoodVerdict _verdictOf(PetFoodAudience audience) {
    final breed = audience.breed?.trim() ?? '';
    return petFoodVerdictForBreed(
      item,
      audience.species,
      breed.isEmpty ? null : petBreedCanonicalName(breed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = targetAudience;
    if (target != null) {
      return Container(
        padding: const EdgeInsets.all(PetSpacing.s4),
        decoration: BoxDecoration(
          color: PetColors.surfaceMuted,
          borderRadius: BorderRadius.circular(PetRadius.card),
          border: Border.all(color: PetColors.surfaceBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              messages.scanTargetVerdictTitle,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                fontFamily: PetFonts.sans,
              ),
            ),
            const SizedBox(height: PetSpacing.s2),
            _MyPetFoodRow(
              audience: target,
              verdict: _verdictOf(target),
              messages: messages,
              // 用户口径 2026-10-23：「去除对象里的右边的能不能吃」——这张卡只回答
              // 「这次识别的是哪只宠物」，结论已经由照片右下角那枚圆章表达，不再重复。
              showVerdict: false,
            ),
          ],
        ),
      );
    }

    // 账号宠物按列表顺序逐只列，结论放在每一行最右边（用户口径 2026-10-20：「去除下面的点
    // 能吃，这个应该就在每个宠物的最右边」）——不再按档分组、不再有档位小标题。
    final rows = <({PetFoodAudience audience, PetFoodVerdict verdict})>[];
    for (final pet in pets) {
      final audience = PetFoodAudience.fromHomePet(pet);
      rows.add((audience: audience, verdict: _verdictOf(audience)));
    }

    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rows.isEmpty)
            // 没有账号宠物（品种搜索进来）：只给当前受众一行结论，不假装有"你的宠物"。
            _MyPetFoodRow(
              audience: fallbackAudience,
              verdict: _verdictOf(fallbackAudience),
              messages: messages,
            )
          else ...[
            Text(
              messages.detailMyPetsTitle,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                fontFamily: PetFonts.sans,
              ),
            ),
            const SizedBox(height: PetSpacing.s2),
            for (final row in rows)
              _MyPetFoodRow(
                audience: row.audience,
                verdict: row.verdict,
                messages: messages,
              ),
          ],
        ],
      ),
    );
  }
}

/// 一只宠物一行：**真实头像 + 名字 + 品种**，结论胶囊放在最右边。
///
/// 副标题沿用「品种 · 由 XX 分享」口径；结论与列表页三档同一份色相（能吃 / 谨慎 / 不能吃）。
class _MyPetFoodRow extends StatelessWidget {
  const _MyPetFoodRow({
    required this.audience,
    required this.verdict,
    required this.messages,
    this.showVerdict = true,
  });

  final PetFoodAudience audience;
  final PetFoodVerdict verdict;
  final PetFoodMessageCatalog messages;

  /// 是否在行尾画结论胶囊。
  ///
  /// 结果页的「对象」卡传 false（用户口径 2026-10-23：「去除对象里的右边的能不能吃」），
  /// 详情页的「你的宠物」卡保持 true。
  final bool showVerdict;

  static const double _avatarSize = 40;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          PetFoodAudienceAvatar(
            audience: audience,
            size: _avatarSize,
            radius: PetRadius.control,
          ),
          const SizedBox(width: PetSpacing.s2 + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 名字 + 分享来源小标同行（与切换宠物弹窗 / 顶部宠物卡同一处口径）：
                // 小标是青灰那一支独立组件，不再拼进下面那行「品种」副标题。
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        petFoodAudienceName(audience, messages),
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
                    ),
                    if (petFoodAudienceOwnerTag(audience, messages)
                        case final ownerTag?) ...[
                      const SizedBox(width: PetSpacing.s1 + 2),
                      Flexible(child: SharedPetOwnerTag(text: ownerTag)),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  petFoodAudienceBaseLabel(audience, messages),
                  textScaler: PetType.fixedTextScaler,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontFamily: PetFonts.sans,
                  ),
                ),
              ],
            ),
          ),
          if (showVerdict) ...[
            const SizedBox(width: PetSpacing.s2),
            _MyVerdictPill(verdict: verdict, messages: messages),
          ],
        ],
      ),
    );
  }
}

/// 行尾那枚结论小胶囊：同色相 12% 浅底 + 档名，与列表页三档同一份色相。
class _MyVerdictPill extends StatelessWidget {
  const _MyVerdictPill({required this.verdict, required this.messages});

  final PetFoodVerdict verdict;
  final PetFoodMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final color = petFoodVerdictColor(verdict);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        messages.verdictLabel(verdict),
        textScaler: PetType.fixedTextScaler,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          color: color,
          fontSize: PetTextSize.caption,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
          fontFamily: PetFonts.sans,
        ),
      ),
    );
  }
}
