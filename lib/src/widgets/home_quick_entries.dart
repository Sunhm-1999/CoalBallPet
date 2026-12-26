import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'entry_badge_dot.dart';
import 'home_card_frame.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 快捷入口的四种图形。
///
/// 每种的图形与配色见 [_HomeQuickEntryIcon]：四枚都是「浅色圆角底 + 同色线性图形」，
/// 色相顺序为暖橙 / 草绿 / 蓝 / 紫，与各自入口页沿用的一套色相一一对应。
enum HomeQuickEntryKind {
  /// 新手指南（暖橙）。
  guide,

  /// 能不能吃（草绿）。
  canEat,

  /// 养宠政策（蓝）。
  policy,

  /// 品种百科（紫）。
  breedWiki,
}

/// 毛球小屋宠物卡下方那排快捷入口里的一项的**展示数据**。
///
/// 与 `HomePetFeatureGrid` 同一条边界：组件不承担业务状态，四个入口的名字、
/// 语义与点击行为全由首页（`home_page.dart`）算好传进来。
final class HomeQuickEntry {
  const HomeQuickEntry({
    required this.kind,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.showDot = false,
  });

  final HomeQuickEntryKind kind;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  /// 是否在图标右上角挂一枚未读红点（复用 [EntryBadgeDot]，与首页其它入口同款）。
  final bool showDot;
}

/// 毛球小屋宠物卡下方的**一排快捷入口**（新手指南 / 能不能吃 / 养宠政策 / 品种百科）。
///
/// 用户口径 2026-10-16（附参考图）：「在毛球小屋的宠物卡片下面加一排这个按钮」——
/// 版式照参考图：一张整宽白卡里**四等分**，每份是一枚「浅色圆角底 + 同色图形」的图标
/// 加一行 12dp 文案；第一个入口右上角可带一枚未读红点。
/// 四枚图标现为 **40dp** 的平色圆角底 + 22dp 同色线性图形（见 [_HomeQuickEntryIcon]）。
/// 卡面不另画：走首页唯一那份 [HomeCardFrame]（与宠物卡、宫格同一套玻璃/落影口径；
/// 卡面档位已在 2026-12-03 按下面那条口径换成偏白实色，边缘与圆角仍是同一份实现）。
///
/// **卡面档位**（用户口径 2026-12-03，附首页截图）：「宠物卡片下面的四个按钮的背景卡片
/// 太暗了，换为偏白色的」。原先这里与宠物卡取同一档半透玻璃，页面那条暖米极光底从卡面
/// 透上来又被糊开，卡面读起来是一块灰暖色。本轮换成 [HomeCardFrame] 已有的**「不透明
/// 卡面」档**（`glassSurfaceOpacity` 拉满 + 极光层不挂 + 实色近白渐变），卡面因此是一块
/// 干净的偏白底；玻璃高光边与圆角仍由同一份 [HomeLiquidGlassRim] 给，与相邻卡同一套卡面
/// 语言。取值与取舍见 [PetColors.homeQuickCardSurfaceStart] 一组。
///
/// 卡外投影**不落**：同一组影铺在半透卡底下时会从卡面透上来把卡压暗（这正是本卡原先
/// 「暗」的一部分），而这一档的卡面已经不透明，影只剩「卡底下压着一块灰」的观感——
/// 与首页「问问毛球」卡（`home_feature_grid.dart`）同一条口径：边界交给玻璃高光边。
///
/// 四项都已接入真页面：「新手指南」（`pages/pet_guide_page.dart`，走 `_openPetGuide`）、
/// 「能不能吃」（`pages/pet_food_safety_page.dart`，走 `_openPetFoodSafety`）、
/// 「养宠政策」（`pages/pet_policy_page.dart`，走 `_openPetPolicy`）与「品种百科」
/// （`pages/pet_breed_wiki_page.dart`，走 `_openBreedWiki`）。组件本身不承担路由，
/// [HomeQuickEntry.onTap] 由首页统一装配。
class HomeQuickEntries extends StatelessWidget {
  const HomeQuickEntries({
    required this.items,
    this.frosted = false,
    this.edgeStyle = HomeCardEdgeStyle.glassUiKit,
    super.key,
  });

  final List<HomeQuickEntry> items;
  final bool frosted;
  final HomeCardEdgeStyle edgeStyle;

  @override
  Widget build(BuildContext context) {
    return HomeCardFrame(
      radius: PetRadius.card,
      // 与相邻卡同一档边缘：实验版毛玻璃（首页其余卡片同样由调用方传档位）。
      style: edgeStyle,
      glassSurface: frosted,
      // 卡面＝偏白实色（用户口径 2026-12-03「背景卡片太暗了，换为偏白色的」）：
      // 白釉拉满 ⇒ 走 HomeCardFrame 的**不透明卡面档**，色相层与实时背景模糊整块
      // 不挂；面本身取下面这条近白渐变。调用方恒传 `frosted: true`（见
      // `home_page.dart`），所以生产路径就是这一档。
      glassSurfaceOpacity: PetColors.homeCardWhiteSurfaceOpacity,
      glassAuroraAlpha: PetColors.homeCardWhiteAuroraAlpha,
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          PetColors.homeQuickCardSurfaceStart,
          PetColors.homeQuickCardSurfaceEnd,
        ],
      ),
      // 卡外不留影：见类文档末段（影会把这张卡读成「底下一块灰」）。
      baseShadows: const [],
      child: Padding(
        // 上下 12 / 左右 6：四等分之后每份的内侧留白一致，图标不会贴到卡片圆角上。
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Row(
          children: [
            for (final item in items)
              Expanded(child: _HomeQuickEntryTile(item: item)),
          ],
        ),
      ),
    );
  }
}

class _HomeQuickEntryTile extends StatelessWidget {
  const _HomeQuickEntryTile({required this.item});

  final HomeQuickEntry item;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: item.onTap,
      borderRadius: PetRadius.control,
      semanticLabel: item.semanticLabel,
      feedback: PetPressFeedback.subtle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                _HomeQuickEntryIcon(kind: item.kind),
                if (item.showDot)
                  const Positioned(top: -3, right: -3, child: EntryBadgeDot()),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              item.label,
              textScaler: PetType.fixedTextScaler,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PetColors.homeEntryCardInk,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
                fontFamily: PetFonts.sans,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 一枚入口图标：**40dp 浅色圆角底 + 22dp 同色线性图形**。
///
/// 2026-12-26 用户口径：「新手指南、能不能吃、养宠政策、品种百科这几个 icon 增加一下
/// 不同的颜色，4 个颜色组合要设计一下」。四枚取同一组「浅底 + 深图形」四配色
/// （[PetColors.homeQuickGuideDeep] / [PetColors.homeQuickGuideSoft] 一组）：
/// 暖橙＝新手指南、草绿＝能不能吃、蓝＝养宠政策、紫＝品种百科。色相沿用旧版入口与
/// `PetGuideAccent` 同一套，入口和页面仍读成同一种颜色；四个图形色对白卡与各自
/// 浅底都 ≥ 4.5:1，四块浅底的明度也拉齐到同一档。
///
/// 尺寸沿用紧邻的「宠物档案 / 照护日历」入口：40dp 圆角方块（[PetRadius.sm]）+
/// 22dp 图形（[_glyphSize]）。平色、无投影、无渐变，仍是清白主题的图标语言。
///
/// 历史：本行曾用 320×320 透明底成品位图；2026-12-23 清白主题起收成单色线性字形，
/// 本轮在此基础上按入口补回四种颜色。
class _HomeQuickEntryIcon extends StatelessWidget {
  const _HomeQuickEntryIcon({required this.kind});

  /// 图标位边长：**40dp**（与「宠物档案 / 照护日历」入口的 40dp 图标底座同大）。
  static const _size = 40.0;

  /// 图形边长：**22dp**（同上那两张入口的图形档）。
  static const _glyphSize = 22.0;

  final HomeQuickEntryKind kind;

  /// 四枚入口的线性图标（取代原来的 3D 成品贴纸）。
  static IconData _iconOf(HomeQuickEntryKind kind) => switch (kind) {
    HomeQuickEntryKind.guide => LucideIcons.bookOpen,
    HomeQuickEntryKind.canEat => LucideIcons.utensils,
    HomeQuickEntryKind.policy => LucideIcons.scrollText,
    HomeQuickEntryKind.breedWiki => LucideIcons.pawPrint,
  };

  /// 图形实色（压在各自的浅色底上）。
  static Color _deepOf(HomeQuickEntryKind kind) => switch (kind) {
    HomeQuickEntryKind.guide => PetColors.homeQuickGuideDeep,
    HomeQuickEntryKind.canEat => PetColors.homeQuickEatDeep,
    HomeQuickEntryKind.policy => PetColors.homeQuickPolicyDeep,
    HomeQuickEntryKind.breedWiki => PetColors.homeQuickBreedDeep,
  };

  /// 圆角底浅色。
  static Color _softOf(HomeQuickEntryKind kind) => switch (kind) {
    HomeQuickEntryKind.guide => PetColors.homeQuickGuideSoft,
    HomeQuickEntryKind.canEat => PetColors.homeQuickEatSoft,
    HomeQuickEntryKind.policy => PetColors.homeQuickPolicySoft,
    HomeQuickEntryKind.breedWiki => PetColors.homeQuickBreedSoft,
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: _size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _softOf(kind),
          borderRadius: BorderRadius.circular(PetRadius.sm),
        ),
        child: Center(
          child: Icon(_iconOf(kind), size: _glyphSize, color: _deepOf(kind)),
        ),
      ),
    );
  }
}
