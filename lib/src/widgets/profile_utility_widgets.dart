import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_footer_safe_area.dart';
import 'pet_pressable.dart';
import 'pet_switch.dart';
import 'profile_back_button.dart';

import '../theme/pet_typography.dart';

class ProfileUtilityPage extends StatelessWidget {
  const ProfileUtilityPage({
    required this.title,
    required this.safeTop,
    required this.safeBottom,
    required this.onBack,
    this.child,
    this.slivers,
    this.action,
    this.onAction,
    this.headerTrailing,
    this.headerBottom,
    this.footer,
    this.footerHeight = 0,
    this.topInset = 4,
    // 2026-11-12：与全 App 页头标题统一（`PetType.pageTitle` = 20）。
    this.titleFontSize = PetType.pageTitle,
    this.actionFontSize = PetType.caption,
    this.fillViewport = false,
    this.scrollController,
    this.background,
    super.key,
  }) : assert(child != null || slivers != null, 'child 与 slivers 至少提供一个'),
       assert(
         headerTrailing == null || action == null,
         'headerTrailing 与文案型 action 二选一（同时给会被 trailing 覆盖）',
       );

  final String title;
  final double safeTop;
  final double safeBottom;
  final VoidCallback onBack;
  final Widget? child;

  /// 惰性列表模式（如账单行）：与 [child] 二选一；提供时用 CustomScrollView，
  /// 同一 padding 通过 SliverPadding + SliverMainAxisGroup 包裹整组 sliver，
  /// 保持与原单子滚动体一致的边距与裁剪语义。
  final List<Widget>? slivers;
  final String? action;
  final VoidCallback? onAction;

  /// 顶栏右侧的**自定义控件**（见 [ProfileUtilityHeader.trailing]）。
  ///
  /// 毛球明细页用它挂月周期切换器（用户口径 2026-10-14：日期放标题右侧）；
  /// 与文案型 [action] 二选一，不提供时整条顶栏逐像素不变。
  final Widget? headerTrailing;
  final Widget? headerBottom;
  final Widget? footer;
  final double footerHeight;
  final double topInset;
  final double titleFontSize;
  final double actionFontSize;
  final bool fillViewport;
  final ScrollController? scrollController;
  final Widget? background;

  @override
  Widget build(BuildContext context) {
    final extraHeader = headerBottom == null ? 0.0 : 54.0;
    // 页脚自身的底部安全区在 iOS 上只折算一半（见 `petFooterSafeBottom`），
    // 视口下沿必须用同一个值，否则内容区会与页脚上沿之间空出一条。
    final footerSafeBottom = footer == null
        ? 0.0
        : petFooterSafeBottom(context, safeBottom: safeBottom);
    return Stack(
      key: ValueKey('profile-utility-${title.isEmpty ? 'about' : title}'),
      children: [
        if (background != null)
          Positioned.fill(
            left: 0,
            right: 0,
            top: 0,
            bottom: 0,
            child: background!,
          ),
        Positioned(
          left: 0,
          right: 0,
          top: safeTop + PetSizes.pageHeaderHeight + extraHeader,
          bottom: footerHeight + footerSafeBottom,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 有底栏时视口本身已经停在「栏上沿 = footerHeight + 页脚安全区」处，
              // 底部内衬只留 34 的呼吸；没有底栏才需要把安全区补进来（2026-11-17
              // 吸底适配复核：改前两边都算了一次 safeBottom，滚到底多一条空带）。
              final padding = EdgeInsets.fromLTRB(
                20,
                topInset,
                20,
                footer == null ? 34 + safeBottom : 34,
              );
              if (slivers case final slivers?) {
                return CustomScrollView(
                  primary: false,
                  controller: scrollController,
                  clipBehavior: Clip.hardEdge,
                  slivers: [
                    SliverPadding(
                      padding: padding,
                      sliver: SliverMainAxisGroup(slivers: slivers),
                    ),
                  ],
                );
              }
              final viewportChild = fillViewport
                  ? ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - padding.vertical,
                      ),
                      child: IntrinsicHeight(child: child!),
                    )
                  : child!;
              return SingleChildScrollView(
                primary: false,
                controller: scrollController,
                clipBehavior: Clip.hardEdge,
                padding: padding,
                child: viewportChild,
              );
            },
          ),
        ),
        Positioned(
          top: safeTop,
          left: 0,
          right: 0,
          child: ProfileUtilityHeader(
            title: title,
            fontSize: titleFontSize,
            onBack: onBack,
            action: action,
            onAction: onAction,
            actionFontSize: actionFontSize,
            trailing: headerTrailing,
          ),
        ),
        if (headerBottom != null)
          Positioned(
            left: 20,
            right: 20,
            top: safeTop + PetSizes.pageHeaderHeight,
            child: headerBottom!,
          ),
        if (footer != null)
          Positioned(left: 0, right: 0, bottom: 0, child: footer!),
      ],
    );
  }
}

class ProfileUtilityHeader extends StatelessWidget {
  const ProfileUtilityHeader({
    required this.title,
    required this.onBack,
    this.fontSize = PetType.pageTitle,
    this.action,
    this.onAction,
    this.actionFontSize = PetType.caption,
    this.trailing,
    super.key,
  }) : assert(trailing == null || action == null, 'trailing 与文案型 action 二选一');

  final String title;
  final VoidCallback onBack;
  final double fontSize;
  final String? action;
  final VoidCallback? onAction;
  final double actionFontSize;

  /// 顶栏右侧的**自定义控件**（毛球明细页挂月周期切换器用）。
  ///
  /// 用户口径 2026-10-14：日期放到标题栏「毛球明细」右侧。这枚控件比文案型 [action]
  /// 宽得多，压在原来那套「标题绝对居中」的 [Stack] 上会顶到标题，所以提供 [trailing]
  /// 时顶栏改成**三段式**（`返回 / 标题居中于剩余空间 / trailing`，与 `AppBar` 的
  /// centerTitle 同一口径）；**不提供时仍是原来那套 [Stack]，逐像素不变**。
  /// [action] 与 [trailing] 二选一。
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // 提到局部变量：字段不做类型提升，落到下面那段条件里得写 `!`。
    final trailingWidget = trailing;
    // 返回键。原先是 [Stack] 里 `Align(centerLeft)`；[Row] 分支下不能再包 [Align]
    // （行方向约束无界，`Align` 会按无限宽撑开），所以只抽组件、不抽对齐。
    //
    // 2026-10 用户口径「app所有的返回按钮都用这个」：这里原先自己画一层 42dp
    // 白底 + 发丝描边（与 `ProfileBackButton` 的第二份实现），现在直接复用全 App
    // 唯一的那枚圆形返回键，样式 / 触控区 / 按压反馈都不再分家。
    final backButton = ProfileBackButton(
      key: const ValueKey('profile-utility-back'),
      onPressed: onBack,
      semanticLabel: '返回',
    );
    final titleWidget = title.isEmpty
        ? null
        : Transform.translate(
            offset: title == '铲屎官中心' ? const Offset(0, 0.6) : Offset.zero,
            child: Transform.scale(
              scaleX: title == '铲屎官中心' ? 0.96154 : 1,
              scaleY: title == '铲屎官中心' ? 0.95455 : 1,
              alignment: Alignment.topCenter,
              child: Text(
                title,
                maxLines: 1,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  fontSize: fontSize,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
          );
    final actionWidget = action == null
        ? null
        : Align(
            alignment: Alignment.centerRight,
            child: PetPressable(
              onTap: onAction,
              semanticLabel: action,
              borderRadius: 10,
              child: SizedBox(
                key: const ValueKey('profile-utility-action'),
                width: action!.length * actionFontSize > PetSizes.controlMedium
                    ? (action!.length * actionFontSize).ceilToDouble()
                    : PetSizes.controlMedium,
                height: 40,
                child: Center(
                  child: Text(
                    action!,
                    maxLines: 1,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: PetColors.coralDeep,
                      fontSize: actionFontSize,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ),
            ),
          );
    return SizedBox(
      key: const ValueKey('profile-utility-header'),
      height: PetSizes.pageHeaderHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: trailingWidget == null
            ? Stack(
                alignment: Alignment.center,
                children: [
                  Align(alignment: Alignment.centerLeft, child: backButton),
                  ?titleWidget,
                  ?actionWidget,
                ],
              )
            : Stack(
                alignment: Alignment.center,
                children: [
                  Align(alignment: Alignment.centerLeft, child: backButton),
                  // 用户口径 2026-10-16：「怎么铲屎官中心的标题不居中了，偏左」——
                  // 带 trailing 时标题改为**整条顶栏居中**：原来居中于「返回键与右侧
                  // 控件之间」的剩余空间，右侧控件比返回键宽，标题就整体偏左半个控件宽。
                  // 两侧各留出返回键那一档（42dp）的净空，长标题仍由 `FittedBox` 缩放。
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 42),
                    child: Center(
                      // 剩余空间放不下标题时只缩不溢出（窄屏 320dp + 大字号）。
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: titleWidget ?? const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: trailingWidget,
                  ),
                ],
              ),
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.label,
    this.detail,
    this.subtitle,
    this.danger = false,
    this.showArrow = true,
    this.onTap,
    this.switchValue,
    this.onSwitchChanged,
    this.switchEnabled = true,
    super.key,
  }) : assert(
         onSwitchChanged == null || switchValue != null,
         'switchValue is required when onSwitchChanged is provided',
       );

  final String label;
  final String? detail;

  /// 标签下方那行副文案（如「安全提醒不可关闭」）。
  ///
  /// 与 [detail] 的分工是「detail 在行尾、subtitle 在
  /// 标签下方」。默认 null 时布局与加它之前逐像素一致（既有调用方不受影响）。
  final String? subtitle;
  final bool danger;
  final bool showArrow;
  final VoidCallback? onTap;

  /// 开关模式：提供 [onSwitchChanged] 时行尾显示开关，整行点击切换，
  /// 此时 [detail] / [showArrow] / [onTap] 不生效。
  final bool? switchValue;
  final ValueChanged<bool>? onSwitchChanged;

  /// 开关是否可操作；false 时开关画成禁用态、整行点击不动作（锁定行用）。
  final bool switchEnabled;

  @override
  Widget build(BuildContext context) {
    final switchMode = onSwitchChanged != null;
    final semanticParts = <String>[
      label,
      if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
      if (switchMode) switchValue! ? '已开启' : '已关闭',
    ];
    return SizedBox(
      height: 63,
      child: PetPressable(
        onTap: switchMode
            ? (switchEnabled ? () => onSwitchChanged!(!switchValue!) : null)
            : onTap,
        semanticLabel: semanticParts.join('，'),
        borderRadius: 18,
        // 设置行自带底部投影/描边，按压缩放 + 下沉会让底边压进下一行被裁掉，
        // 表现为「下面的横线消失」，因此关闭按压位移反馈，仅保留点击语义。
        feedback: PetPressFeedback.none,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xF5FFFCF8),
            border: Border.all(
              color: danger ? const Color(0xFFF3DFD9) : const Color(0xFFE5E7EB),
              width: 0.8,
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 7),
                blurRadius: 16,
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: subtitle == null
                    ? Text(
                        label,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: danger
                              ? PetColors.coralDeep
                              : const Color(0xFF111827),
                          fontSize: PetTextSize.body,
                          fontWeight: PetTextWeight.bold,
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: danger
                                  ? PetColors.coralDeep
                                  : const Color(0xFF111827),
                              fontSize: PetTextSize.body,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.noScaling,
                            style: const TextStyle(
                              color: PetColors.textWarmMuted,
                              fontSize: PetTextSize.micro,
                              height: PetTextHeight.title,
                            ),
                          ),
                        ],
                      ),
              ),
              if (switchMode) ...[
                const SizedBox(width: 8),
                IgnorePointer(
                  // 2026-10-30 用户口径：全 App 开关统一成 [PetSwitch]（珊瑚渐变 +
                  // 3D 底座 + 红色投影）；原 M3 `Switch` 只有纯色轨道。
                  child: PetSwitch(
                    value: switchValue!,
                    onChanged: switchEnabled ? (_) {} : null,
                  ),
                ),
              ] else ...[
                if (detail != null)
                  Text(
                    detail!,
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetColors.textWarmMuted,
                      fontSize: PetTextSize.micro,
                    ),
                  ),
                if (showArrow) ...[
                  const SizedBox(width: 8),
                  // 行尾箭头改成几何绘制（原来是字号 20 的字形 `›`）：
                  // 字形墨迹落点由机型的中文字体决定，实测（vivo V2183A / 1080×2400 /
                  // DPR 3）字号 20 的 `›` 墨迹中心比 63dp 的行中心低 3.3dp（10px），
                  // 看上去就是「箭头没上下居中、有点偏下」。几何绘制的箭头尖端固定在
                  // 容器正中，各机型一致。
                  const SizedBox(
                    key: ValueKey('settings-row-chevron'),
                    width: 6,
                    height: 18,
                    child: CustomPaint(painter: SettingsRowChevronPainter()),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 账户设置行尾的「›」箭头。
///
/// 尺寸、颜色、线宽按原字形实测还原（墨迹 4×8.3dp、灰 `0xFF4B5563`），只是把
/// 「墨迹落点交给字体」换成「尖端几何居中」，因此行内位置与原来几乎重合。
/// 三个常量在 DPR 3 下按墨量标定过（原字形 `›` 归一化墨量 74.3、<215 像素 115，
/// 本参数 73.6 / 111），粗细与原字形一致。
class SettingsRowChevronPainter extends CustomPainter {
  const SettingsRowChevronPainter();

  /// 箭头顶端与底端相对尖端的水平/垂直半跨距（墨迹含线宽后约 3.9×8.3dp）。
  static const double _halfWidth = 1.42;
  static const double _halfHeight = 3.58;
  static const double _strokeWidth = 1.1;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF4B5563)
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final center = size.center(Offset.zero);
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - _halfWidth, center.dy - _halfHeight)
        ..lineTo(center.dx + _halfWidth, center.dy)
        ..lineTo(center.dx - _halfWidth, center.dy + _halfHeight),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
