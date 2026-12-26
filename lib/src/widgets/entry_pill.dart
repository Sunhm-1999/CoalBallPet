import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 首页整宽卡左上角的「胶囊标签」：半透明白胶囊 + 同族图标/圆点 + 短标签。
///
/// 收敛来源（AGENTS §56/§58）：原先它是「问问毛球」卡里的私有 `_EntryPill`；
/// 「照护 / 带它出门」卡也要挂同款标题胶囊，因此在写入第二处之前把它提到共享
/// 组件，两处共用同一份实现——圆角、内边距、图标尺寸与字重都只有一处定义，
/// 改一处两张卡同步。
///
/// [keyId] 只用于诊断 key（`<keyPrefix>-<keyId>`），不参与视觉；[color] 是胶囊里
/// 那枚圆点 / 图标的实色（各卡取自己那一族的深色）。
class EntryPill extends StatelessWidget {
  const EntryPill({
    required this.keyId,
    required this.label,
    this.color,
    this.icon,
    this.imageAsset,
    this.emphasized = false,
    this.keyPrefix = 'home-feature-pill',
    this.labelFade = false,
    super.key,
  }) : assert(
         color != null || icon != null || imageAsset != null,
         '胶囊上要么有圆点、要么有图标，不然只剩一行字',
       );

  /// 诊断 key 的后缀（两个使用方各自传入自己的入口 id）。
  final String keyId;

  /// 胶囊里的短标签（如「养宠问答」「带你闯荡世界」）。
  final String label;

  /// 圆点 / 图标的实色；传了 [icon] 时用它上色。
  final Color? color;

  /// 图标：给了就用图标代替那枚圆点（照护卡按当前这一帧配一枚）。
  final IconData? icon;

  /// **成品贴纸**图标（优先于 [icon] 与圆点）：给了就直接显示这张图。
  ///
  /// 2026-10-26 用户口径（附 `icon-help.png`：「养宠问答入口前面也增加图标」）：
  /// 彩色贴纸不适合走 [icon]（那是单色字形），因此多这一档；尺寸按普通 / 放大两档
  /// 各定一次（见 [_iconSize] 与 [_emphasizedIconSize]），胶囊几何不变。
  final String? imageAsset;

  /// 是否放大一档（照护卡这种「压在大图上的标题」用）：字、图标、内边距与柔影
  /// 各放大一档，白底胶囊依旧是白底胶囊，不换色、不加边。
  final bool emphasized;

  /// 定位 key 前缀：`<前缀>-<keyId>` 与 `<前缀>-label-<keyId>`。
  final String keyPrefix;

  /// 标签是否做淡入淡出：随内容切换标签的入口卡（如照护卡按当前帧换标题）打开，
  /// 胶囊底色与位置不动，只有文字跟着换——与照片的羽化切图同一套观感。
  final bool labelFade;

  @override
  Widget build(BuildContext context) {
    const foreground = PetColors.homeEntryCardCaption;
    final markColor = color ?? foreground;
    return Container(
      key: ValueKey('$keyPrefix-$keyId'),
      constraints: emphasized
          ? const BoxConstraints(minHeight: _emphasizedMinHeight)
          : null,
      padding: emphasized
          ? const EdgeInsets.fromLTRB(10, 5, 12, 5)
          : const EdgeInsets.fromLTRB(7, 3, 9, 3),
      decoration: BoxDecoration(
        color: PetColors.homeEntryCardChipSurface,
        borderRadius: BorderRadius.circular(PetRadius.round),
        boxShadow: [
          BoxShadow(
            color: PetColors.homeEntryCardChipShadow,
            offset: Offset(0, emphasized ? 4 : 3),
            blurRadius: emphasized ? 12 : 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 优先级：成品贴纸 > 单色字形 > 圆点（三档至少有一个，见构造断言）。
          if (imageAsset case final asset?)
            Image.asset(
              asset,
              width: emphasized ? _emphasizedImageSize : _imageSize,
              height: emphasized ? _emphasizedImageSize : _imageSize,
              fit: BoxFit.contain,
              // 贴纸是装饰件：胶囊的读屏语义由标签文字承担。
              excludeFromSemantics: true,
            )
          else if (icon case final glyph?)
            ComicIcon(
              glyph,
              size: emphasized ? _emphasizedIconSize : 12,
              color: markColor,
            )
          else
            DecoratedBox(
              decoration: BoxDecoration(
                color: markColor,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: emphasized ? 6 : 5),
            ),
          SizedBox(width: emphasized ? 6 : 5),
          Flexible(
            child: labelFade
                // 外层 keyed subtree 随标签变化触发切换，内层 Text 仍用固定 key
                // （既有断言与诊断口径不受影响）。
                ? AnimatedSwitcher(
                    duration: PetMotion.fast,
                    child: KeyedSubtree(
                      key: ValueKey(label),
                      child: _labelText(foreground),
                    ),
                  )
                : _labelText(foreground),
          ),
        ],
      ),
    );
  }

  Widget _labelText(Color foreground) {
    return Text(
      label,
      key: ValueKey('$keyPrefix-label-$keyId'),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: TextStyle(
        color: foreground,
        // 放大一档走 caption（12），普通版仍是 micro（11）。
        fontSize: emphasized ? PetType.caption : PetType.micro,
        height: PetTextHeight.title,
        fontWeight: emphasized ? PetTextWeight.heavy : PetTextWeight.bold,
      ),
    );
  }
}

/// 放大一档的白胶囊几何（[EntryPill.emphasized] 用）。
const double _emphasizedMinHeight = 28;
const double _emphasizedIconSize = 14;

/// 成品贴纸在普通胶囊里的边长：与单色字形同量级，胶囊高度仍由文字行高决定。
const double _imageSize = 14;

/// 放大一档胶囊里的贴纸边长（照护卡那种压在大图上的标题）。
const double _emphasizedImageSize = 16;
