import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../theme/pet_tokens.dart';
import 'pet_solid_action_face.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 扁平按钮的语义档位（口径见 `PetFlatButtons` 的注释）。
enum PetFlatButtonTone {
  /// 品牌主行动：珊瑚渐变 + 白字 + 一层珊瑚柔影。
  primary,

  /// 次行动：白底 + 发丝描边 + 深墨字。
  secondary,

  /// 弱行动：暖中性实底 + 次级墨字（两页里的 `.chip.soft` / `.btn.ghost`）。
  soft,

  /// 极淡珊瑚水洗底 + 珊瑚字（两页里的 `.plan.on` / `.slot.on`）。
  wash,

  /// 危险行动：浅红底 + 危险字。
  danger,

  /// 危险文字行动：透明底 + 无描边 + 危险字，用于卡片里降级的「取消订单」。
  dangerGhost,

  /// 成功态：成功绿实底 + 白字。
  success,
}

/// 全 App **扁平按钮**的材质面（2026-12 用户口径）。
///
/// 只画面片，不管交互：外框尺寸 / 高度 / 圆角由调用方给，点击反馈由外层的
/// [PetPressable] 负责（与 [PetAccentCapsuleFace] 的职责边界一致）。
///
/// 材质口径见 [PetFlatButtons]：主行动是**一条**珊瑚渐变 + 一层柔影，其余档位都是
/// 平色 + 可选发丝描边，一律没有高光 / 亮边 / 内暗 / 多层落影。
class PetFlatButtonFace extends StatelessWidget {
  const PetFlatButtonFace({
    required this.height,
    this.tone = PetFlatButtonTone.primary,
    this.radius = PetFlatButtons.radius,
    this.contentPadding,
    this.minWidth,
    this.faceKey,
    this.child,
    this.shadowed = true,
    this.borderColor,
    super.key,
  });

  /// 可见高度（dp）。
  final double height;

  final PetFlatButtonTone tone;

  /// 外框圆角；芯片 / 小胶囊传 [PetFlatButtons.radiusPill]。
  final double radius;

  /// 面片内的内容内边距；为空时按高度取默认留白。
  final EdgeInsetsGeometry? contentPadding;

  /// 最小可见宽度（任务卡片的行动芯片需要保持体量）。
  final double? minWidth;

  /// 面片容器的 key（供几何回归测量）。
  final Key? faceKey;

  final Widget? child;

  /// 次行动的描边色覆盖；为空时用 [PetFlatButtons.secondaryBorder]。
  ///
  /// 2026-11-11 用户口径（逐字）：「继续添加的按钮描边也应该是灰色的呀」——共享的
  /// `secondaryBorder` 是偏绿的 `surfaceBorder`（0xFFE5E7EB），弹窗里需要中性灰时
  /// 由调用方显式传入（见 [PetFlatButtons.dialogSecondaryBorder]）。
  final Color? borderColor;

  /// 主行动面片是否带那层珊瑚柔影；默认 true（既有行为）。
  ///
  /// 分段控件里的小胶囊会传 false：那层柔影是给页面级主按钮用的，压在轨道/页面上
  /// 读起来是一圈红色光边（用户口径 2026-10-22：「切换按钮怎么还有阴影呢，红色的，
  /// 去掉」）。
  final bool shadowed;

  /// 高度对应的默认横向留白。
  static EdgeInsets paddingFor(double height) {
    if (height <= PetFlatButtons.heightSmall) {
      return PetFlatButtons.paddingSmall;
    }
    if (height >= PetFlatButtons.heightLarge) {
      return PetFlatButtons.paddingLarge;
    }
    return PetFlatButtons.paddingMedium;
  }

  /// 某一档位下压在面片上的前景色（文案 / 图标 / loading 圈）。
  static Color inkFor(PetFlatButtonTone tone) {
    return switch (tone) {
      PetFlatButtonTone.primary => PetFlatButtons.primaryInk,
      PetFlatButtonTone.secondary => PetFlatButtons.secondaryInk,
      PetFlatButtonTone.soft => PetFlatButtons.softInk,
      PetFlatButtonTone.wash => PetFlatButtons.washInk,
      PetFlatButtonTone.danger ||
      PetFlatButtonTone.dangerGhost => PetFlatButtons.dangerInk,
      PetFlatButtonTone.success => PetFlatButtons.successInk,
    };
  }

  @override
  Widget build(BuildContext context) {
    // 2026-12-25：HyperOS / Miuix 面片——squircle 圆角、无落影；各色调的色值
    // 沿用既有 token，保证同一条文案在旧页面与新页面仍是同一个语义色。
    final colors = MiuixTheme.of(context).colors;
    final Color faceColor;
    final BorderSide side;
    switch (tone) {
      case PetFlatButtonTone.primary:
        faceColor = colors.primary;
        side = BorderSide.none;
      case PetFlatButtonTone.secondary:
        faceColor = PetFlatButtons.secondaryFace;
        side = BorderSide(
          color: borderColor ?? PetFlatButtons.secondaryBorder,
          width: PetFlatButtons.borderWidth,
        );
      case PetFlatButtonTone.soft:
        faceColor = PetFlatButtons.softFace;
        side = BorderSide.none;
      case PetFlatButtonTone.wash:
        faceColor = PetFlatButtons.washFace;
        side = const BorderSide(
          color: PetFlatButtons.washBorder,
          width: PetFlatButtons.borderWidth,
        );
      case PetFlatButtonTone.danger:
        faceColor = PetFlatButtons.dangerFace;
        side = const BorderSide(
          color: PetFlatButtons.dangerBorder,
          width: PetFlatButtons.borderWidth,
        );
      case PetFlatButtonTone.dangerGhost:
        faceColor = Colors.transparent;
        side = BorderSide.none;
      case PetFlatButtonTone.success:
        faceColor = PetFlatButtons.successFace;
        side = BorderSide.none;
    }
    return Container(
      key: faceKey,
      height: height,
      constraints: minWidth == null
          ? null
          : BoxConstraints(minWidth: minWidth!),
      padding: contentPadding ?? paddingFor(height),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: faceColor,
        shape: MiuixSquircleBorder(cornerRadius: radius, side: side),
      ),
      child: child,
    );
  }
}

/// 全 App 共享的**扁平文字按钮**：主行动 / 次行动 / 弱行动 / 危险 / 危险文字 / 成功六档，
/// 自带禁用态与进行中态。
///
/// 用法（AGENTS §56/§58：同一结构只有这一份实现）：
/// - 页脚 CTA、表单提交、弹层双列按钮 → [PetFlatButtonTone.primary] /
///   [PetFlatButtonTone.secondary]；
/// - 卡片里的「记一次 / 我已处理 / 查看记录」→ [PetFlatButtonTone.soft]；
/// - 需要品牌色但不抢焦点的选中片 / 小胶囊 → [PetFlatButtonTone.wash]；
/// - 删除 / 解绑 → [PetFlatButtonTone.danger]；
/// - 卡片里需要降级的取消入口 → [PetFlatButtonTone.dangerGhost]（只有文字和热区）。
///
/// 几何默认值给的是两页里最常见的那档（44dp 高 / 16dp 圆角 / 14dp w800 字），
/// 调用方按自己的版式传 [height] / [radius] / [fontSize]；**不要**在 UI 层再手写
/// 面片装饰（AGENTS §51）。
class PetFlatButton extends StatelessWidget {
  const PetFlatButton({
    required this.label,
    required this.onTap,
    this.tone = PetFlatButtonTone.primary,
    this.height = PetFlatButtons.heightMedium,
    this.radius = PetFlatButtons.radius,
    this.fontSize = PetFlatButtons.fontSizeMedium,
    this.fontWeight = PetTextWeight.heavy,
    this.icon,
    this.iconSize = 16,
    this.iconGap = 6,
    this.loading = false,
    this.expand = false,
    this.contentPadding,
    this.semanticLabel,
    this.feedback = PetPressFeedback.subtle,
    this.faceKey,
    super.key,
  });

  final String label;

  /// 为空 = 禁用态（暖中性实底 + 次级墨字），与可用态几何逐项一致。
  final VoidCallback? onTap;

  final PetFlatButtonTone tone;
  final double height;
  final double radius;
  final double fontSize;
  final FontWeight fontWeight;

  /// 文案左侧的可选图标（按 [iconSize] 见方铺开）。
  final Widget? icon;
  final double iconSize;
  final double iconGap;

  /// 进行中：面片保持可用态材质，内容换成同色系 loading 圈并挡住点击。
  final bool loading;

  /// 是否撑满可用宽度（`SizedBox(width: double.infinity)`）。
  final bool expand;

  final EdgeInsetsGeometry? contentPadding;
  final String? semanticLabel;
  final PetPressFeedback feedback;
  final Key? faceKey;

  bool get _enabled => onTap != null && !loading;

  @override
  Widget build(BuildContext context) {
    final effectiveTone = onTap == null && !loading ? null : tone;
    final ink = effectiveTone == null
        ? PetFlatButtons.disabledInk
        : PetFlatButtonFace.inkFor(effectiveTone);

    final Widget content;
    if (loading) {
      content = SizedBox.square(
        dimension: fontSize + 4,
        child: CircularProgressIndicator(strokeWidth: 2.2, color: ink),
      );
    } else {
      final text = Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: ink,
          fontSize: fontSize,
          height: PetTextHeight.fixed,
          fontWeight: fontWeight,
          fontFamily: PetFonts.sans,
          // 弹层可能没有 Material 祖先，显式关掉兜底下划线。
          decoration: TextDecoration.none,
        ),
      );
      content = icon == null
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(dimension: iconSize, child: icon),
                SizedBox(width: iconGap),
                Flexible(child: text),
              ],
            );
    }

    final Widget face = effectiveTone == null
        ? Container(
            key: faceKey,
            height: height,
            padding: contentPadding ?? PetFlatButtonFace.paddingFor(height),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: PetFlatButtons.disabledFace,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: content,
          )
        // 2026-10-28 用户口径（逐字）：「将 app 内所有的这种红色按钮都改为这种 3d 的」
        // ——珊瑚主行动档（[PetFlatButtonTone.primary]）统一走 3D 实体按键面片，
        // 其余色调（白卡 / 弱化 / 危险 / 成功）仍是扁平，不跟着变。
        // 总高仍是调用方给的 [height]：主面 = height − depth，所以这一族的布局
        // （订单卡「去支付」34、分享页 46 等）一处都不用改。
        : effectiveTone == PetFlatButtonTone.primary
        ? PetSolidActionFace(
            height: height,
            radius: radius,
            depth: height >= 40 ? 4 : 3,
            faceKey: faceKey,
            child: contentPadding == null
                ? content
                : Padding(padding: contentPadding!, child: content),
          )
        : PetFlatButtonFace(
            height: height,
            tone: effectiveTone,
            radius: radius,
            contentPadding: contentPadding,
            faceKey: faceKey,
            child: content,
          );

    final sized = expand ? SizedBox(width: double.infinity, child: face) : face;

    final semantic = semanticLabel ?? label;
    if (!_enabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: semantic,
        child: sized,
      );
    }
    return PetPressable(
      onTap: onTap,
      borderRadius: radius,
      semanticLabel: semantic,
      feedback: feedback,
      clip: false,
      child: sized,
    );
  }
}
