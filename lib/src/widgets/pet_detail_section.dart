import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 详情页里的一块卡：**小标题 + 一张奶白卡**。
///
/// 当前使用处：「品种百科」的词条详情（「适养建议」那一块，标题放在卡内）。
/// 当初是从两处同构实现里收敛出来的（AGENTS §56）；「能不能吃」的食物详情后来按参考图
/// 改成"一整段说明 + 反馈"，不再分块，于是只剩这一处在用——留着是因为它就是这个样式本身，
/// 下一个分块详情页直接取用即可。
class PetDetailSection extends StatelessWidget {
  const PetDetailSection({
    required this.title,
    required this.child,
    this.titleInCard = false,
    this.titleAsTag = false,
    this.titleIcon,
    this.titleIconAsset,
    super.key,
  });

  /// 这一块的标题。
  final String title;

  /// 标题是否放进**卡片内部**（默认 `false`＝卡外那行小号灰字标题）。
  ///
  /// 卡内标题用于"一屏里只有这一块内容"的详情页：标题当卡片第一行，页面上就只有**一张卡**，
  /// 不会出现"一条色块标题 + 一张白卡"两块看起来都像卡的东西（用户口径 2026-12-03：
  /// 「怎么是一个卡片，标题要是卡片吗」——原来「适养建议」是橙底渐变的横幅，贴在白卡上方，
  /// 那个色块本身就像第二张卡）。字号仍是 [PetType.section] 那一档，层级不与卡内小标题打架。
  final bool titleInCard;

  /// 卡内标题是否做成**左上角那条「标题带」**（可选图标 + 深墨标题 + 右侧延伸细线，
  /// 见 [_TagTitle]）。
  ///
  /// 三轮用户口径，都落在 2026-10-19：
  /// * 「适养建议的文案标题不好看，优化一下，可以做个左上角的大标签当作标题」——
  ///   标题从"卡内第一行深色大字"改成有形状的标签；
  /// * 「适养建议和健康建议的标题有点丑呀，你看怎么优化这个标题的展示形式」——
  ///   **满色珊瑚实底 + 白字**太抢，换成浅珊瑚胶囊 + 深珊瑚字 + 发丝描边 + 右侧细线；
  /// * 「健康建议和饲养建议标题不要那个浅红色的背景按钮了呀，然后文字颜色也对应优化下，
  ///   最好图标大一些」——撤掉胶囊底，标题变成纯「图标 + 深墨文案」，图标放大到 28dp。
  ///
  /// 默认 `false`＝原来的纯文字标题，既有调用方输出不变。
  final bool titleAsTag;

  /// 标题带左侧那枚字形图标（只在 [titleAsTag] 为真时用；为空时标题里只有文字）。
  final IconData? titleIcon;

  /// 标题带左侧的**位图图标**（与 [titleIcon] 二选一，本项优先）。
  ///
  /// 2026-10-19 品种百科详情页的两块建议改用美术插画当图标（用户口径：「将这两个图标
  /// 放在…对应的饲养建议和健康建议，作为图标，然后你就优化一下这两个标题，改为：
  /// 图标➕文案标题」）。插画自带白底与深蓝圆角外框，所以按 28dp 圆角小方图摆放、
  /// 不再叠一层底色（同日用户口径：「不要那个浅红色的背景按钮了呀…最好图标大一些」）；
  /// 字形图标 [titleIcon] 保持原样，留给纯图标场景。
  final String? titleIconAsset;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!titleInCard)
          Padding(
            padding: const EdgeInsets.only(
              left: PetSpacing.s1,
              bottom: PetSpacing.s2,
            ),
            child: Text(
              title,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
                fontFamily: PetFonts.sans,
              ),
            ),
          ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(PetSpacing.s4),
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.card),
            border: Border.all(color: PetColors.surfaceBorder),
          ),
          child: titleInCard
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (titleAsTag)
                      _TagTitle(
                        text: title,
                        icon: titleIcon,
                        iconAsset: titleIconAsset,
                      )
                    else
                      Text(
                        title,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.section,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.heavy,
                          fontFamily: PetFonts.sans,
                        ),
                      ),
                    const SizedBox(height: PetSpacing.s4),
                    child,
                  ],
                )
              : child,
        ),
      ],
    );
  }
}

/// 卡内左上角那条**「标题带」**：插画图标 + 深墨色标题 + 右侧延伸到卡右缘的一条发丝细线。
///
/// 演进（三轮用户口径，都发生在 2026-10-19）：
/// 1. 第一版：满色珊瑚实底 + 白字的大标签——颜色与面积都压过卡片本身，像一张贴纸；
/// 2. 第二版：浅珊瑚胶囊（[PetColors.peach] 底 + 深珊瑚字 + 发丝描边）+ 右侧细线；
/// 3. 第三版（当前）：「健康建议和饲养建议标题不要那个浅红色的背景按钮了呀，然后文字
///    颜色也对应优化下，最好图标大一些」——撤掉胶囊底与描边，标题回到**纯「图标 + 文案」**：
///    图标放大到 28dp（[assetIconSize]），文案改用卡内主墨色 [PetColors.text]、
///    升到 [PetType.body] 并保持 w900，与卡内其他小标题同档但靠图标与位置读出层级；
///    右侧细线保留，标题仍是这一块的抬头线而不是一块色块。
class _TagTitle extends StatelessWidget {
  const _TagTitle({required this.text, this.icon, this.iconAsset});

  final String text;

  /// 标题左侧那枚字形图标（与文字同色）；为空时标题里只有文字。
  final IconData? icon;

  /// 标题左侧那枚位图图标（优先于 [icon]）。
  final String? iconAsset;

  /// 字形图标的边长。
  static const double _iconSize = 20;

  /// 位图图标的展示边长：2026-10-19 由 20 加到 28；2026-10-20 用户口径「饲养建议和
  /// 健康建议图标大一些」再放到 **36**。插画自带白底与深蓝圆角外框，放大后猫狗与
  /// 听诊器的细节才读得出来。
  static const double assetIconSize = 36;

  /// 位图图标的圆角（跟着插画外框走，约为边长的 1/4）。
  static const double _assetIconRadius = 9;

  /// 位图图标的解码宽：展示 36dp，按 3x 给 120（入包素材本身也是 120），不额外放大。
  static const int _assetIconCacheWidth = 120;

  /// 图标与文案的间距。
  static const double _iconGap = PetSpacing.s2;

  /// 右侧那条引导细线的高度（发丝级）。
  static const double _ruleHeight = 1;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: ValueKey<String>('pet-detail-title-tag-$text'),
      children: [
        if (iconAsset case final asset?) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(_assetIconRadius),
            child: Image.asset(
              asset,
              width: assetIconSize,
              height: assetIconSize,
              cacheWidth: _assetIconCacheWidth,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: _iconGap),
        ] else if (icon case final glyph?) ...[
          ComicIcon(glyph, size: _iconSize, color: PetColors.text),
          const SizedBox(width: _iconGap),
        ],
        Text(
          text,
          textScaler: PetType.fixedTextScaler,
          maxLines: 1,
          softWrap: false,
          style: const TextStyle(
            // 与卡内小标题同一档主墨色：标题靠"图标 + 更靠左上"读出层级，不再用品牌色。
            color: PetColors.text,
            fontSize: PetTextSize.body,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
            fontFamily: PetFonts.sans,
          ),
        ),
        const SizedBox(width: PetSpacing.s3),
        // 标题右侧那条引导细线：`Expanded` 把剩余宽度吃满，所以它必然停在卡右边缘
        // （卡内左右留白由 [PetDetailSection] 的内衬给）。
        const Expanded(
          child: SizedBox(
            height: _ruleHeight,
            child: ColoredBox(color: PetColors.surfaceBorder),
          ),
        ),
      ],
    );
  }
}
