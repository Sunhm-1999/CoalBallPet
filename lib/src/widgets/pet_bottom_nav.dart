import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/navigation_providers.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'common_messages.dart';
import 'nav_pet_avatar.dart';
import 'pet_avatar_frame.dart';
import 'pet_glass_surface.dart';
import 'pet_nav_feedback.dart';
import 'pet_sticker_icon.dart';
import 'tab_selection_motion.dart';

import '../theme/pet_typography.dart';

class PetPrimaryGlassControl extends StatelessWidget {
  const PetPrimaryGlassControl({
    required this.borderRadius,
    required this.child,
    this.boxShadow = const [],
    this.borderWidth = 1,
    this.insetTopHighlight = false,
    super.key,
  });

  final double borderRadius;
  final Widget child;
  final List<BoxShadow> boxShadow;
  final double borderWidth;
  final bool insetTopHighlight;

  @override
  Widget build(BuildContext context) {
    // 用户口径 2026-10-08（第二轮）：这枚小控件由**实色近白**改成**玻璃面**——
    // 与底部导航条、参考图顶部那几枚圆形玻璃按钮同一材质（共用 `PetGlassSurface`）。
    // 几何（40dp 方 / 圆角 / 落影）与调用方一行未动；调用方四处都套在
    // `SizedBox.square(dimension: 40)` 里，约束是紧的，因此换材质不会改尺寸。
    // 扁平口径（用户 2026-12）：白底 + 一条发丝暖描边，不再铺玻璃面、
    // 不做背景模糊、不落影、不画顶缘受光；几何由调用方给，一行未动。
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetFlatButtons.secondaryFace,
        borderRadius: BorderRadius.circular(borderRadius),
        border: borderWidth > 0
            ? Border.all(
                color: PetFlatButtons.secondaryBorder,
                width: PetFlatButtons.borderWidth,
              )
            : null,
      ),
      child: child,
    );
  }
}

class PetNavSolidSurface extends StatelessWidget {
  const PetNavSolidSurface({
    required this.child,
    this.docked = false,
    this.blurSigma = PetGlassSurface.defaultBlurSigma,
    super.key,
  });

  /// 悬浮底栏四角的圆角半径。
  ///
  /// 栏面形状和外面那层「引导期间压暗」的裁切必须**同一个值**（见
  /// `main_tab_page.dart` 里注册引导的压暗层），所以抽成常量，不再各写一份 24。
  static const double dockedCornerRadius =
      PetSizes.bottomNavigationFloatingRadius;

  /// 玻璃面的背景模糊强度（透传给 [PetGlassSurface.blurSigma]）。
  ///
  /// 传 0 = 静态档：栏面改用**不透明实色**（不再实时模糊），主 Tab 外壳在
  /// **切换 Tab 的那段动画期间**走这一档——动画里页面每帧都在底栏下滑动，实时模糊
  /// 每帧都要重新采样重算，是切换掉帧的主要来源；动画一结束立刻恢复默认强度，
  /// 静止时的玻璃观感一行不变（用户口径 2026-11-05）。
  ///
  /// 静态档为什么必须同时换实色面：底一旦没有模糊，`0xD9FFFFFF` 的半透明白就会把
  /// 页面内容清楚地透出来，整条栏读成「忽然变透明了一下」（用户口径 2026-10-14），
  /// 详见 `build` 里的注释。
  final double blurSigma;

  final Widget child;
  final bool docked;

  @override
  Widget build(BuildContext context) {
    final borderRadius = docked
        ? BorderRadius.circular(PetSizes.bottomNavigationFloatingRadius)
        : BorderRadius.circular(20);
    // `blurSigma == 0`（静态档）时，栏面底用不透明实色 `PetColors.surface`；
    // 清白主题下 `PetGlassSurface` 已统一为不透明白面，`blurSigma` 只保留兼容。
    final solidSurface = blurSigma <= 0;
    final surface = SizedBox(
      height: docked ? PetSizes.dockedBottomNavigation : 82,
      child: PetGlassSurface(
        blurSigma: blurSigma,
        fill: solidSurface ? PetColors.surface : PetColors.glassSurfaceFill,
        borderRadius: borderRadius,
        shadows: docked
            ? PetShadows.bottomNavigationFloating
            : const [
                BoxShadow(
                  color: Color(0x1A0F172A),
                  offset: Offset(0, 16),
                  blurRadius: 32,
                ),
              ],
        // 选中图标的圆底会越出栏面上沿；栏面自己的底与描边仍按圆角绘制，
        // 只是不把子级裁进这个圆角。
        clipChild: !docked,
        child: child,
      ),
    );
    if (!docked) return surface;
    // 2026-12-27 用户口径：底栏改为悬浮圆角。左右各让出 16dp，底部在系统
    // 安全区之上再让 4dp；不再把安全区折半塞进栏高。
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PetSizes.bottomNavigationFloatingHorizontalInset,
        0,
        PetSizes.bottomNavigationFloatingHorizontalInset,
        MediaQuery.paddingOf(context).bottom +
            PetSizes.bottomNavigationFloatingBottomInset,
      ),
      child: surface,
    );
  }
}

/// Mirrors current maoqiuhome.html's final four-item DOM.
class PetBottomNav extends StatelessWidget {
  const PetBottomNav({
    required this.selectedIndex,
    required this.onSelected,
    this.entryIndex,
    this.petName = '团子',
    this.petImage,
    this.petImageUrl,
    this.htmlHomeStyle = false,
    this.dockedStyle = false,
    this.showAvatar = false,
    this.pairAvatarStyle = true,
    this.htmlLabelFontSize =
        PetSizes.bottomNavigationLabelSize / PetType.fixedScale,
    this.htmlLabelTextScaler = PetType.fixedTextScaler,
    this.glassBlurSigma = PetGlassSurface.defaultBlurSigma,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final int? entryIndex;
  final String petName;
  final String? petImage;
  final String? petImageUrl;
  final bool htmlHomeStyle;
  final bool dockedStyle;
  final bool showAvatar;
  final bool pairAvatarStyle;
  final double htmlLabelFontSize;
  final TextScaler htmlLabelTextScaler;

  /// 底栏玻璃面的背景模糊强度；见 [PetNavSolidSurface.blurSigma]。
  ///
  /// 主 Tab 外壳在切 Tab 动画期间传 0（静态玻璃）以避免每帧重算离屏模糊，
  /// 动画结束恢复默认值；其余调用方不传，行为与改前逐项一致。
  final double glassBlurSigma;

  /// 通用页三项（按语言目录取标签；第 0 项文案仍由 `petName` 覆盖）。
  static List<_NavItemData> _itemsFor(CommonMessageCatalog messages) =>
      <_NavItemData>[
        // 第 0 项是宠物名占位：渲染时由 `petName` 覆盖（宠物名不是文案，不翻译），
        // 图形由 `_TuanzNavItem` 的渐变爪印按钮负责，这里的图标不参与绘制。
        const _NavItemData(label: '团子', glyphIndex: 0),
        _NavItemData(label: messages.navDevices, glyphIndex: 1),
        _NavItemData(label: messages.navProfile, glyphIndex: 2),
      ];

  /// 首页毛球小屋三项（按语言目录取标签）。
  static List<PetNavBarItem> _htmlNavItemsFor(CommonMessageCatalog messages) =>
      <PetNavBarItem>[
        PetNavBarItem(
          label: messages.navHome,
          icon: LucideIcons.house,
          activeIcon: LucideIcons.house,
          itemKey: 'home-nav-item-0',
        ),
        PetNavBarItem(
          label: messages.navHealth,
          icon: LucideIcons.heartPulse,
          activeIcon: LucideIcons.heartPulse,
          itemKey: 'home-nav-item-1',
        ),
        PetNavBarItem(
          label: messages.navDevices,
          icon: LucideIcons.monitorSmartphone,
          activeIcon: LucideIcons.monitorSmartphone,
          itemKey: 'home-nav-item-2',
        ),
        PetNavBarItem(
          label: messages.navProfile,
          icon: LucideIcons.userRound,
          activeIcon: LucideIcons.userRound,
          itemKey: 'home-nav-item-3',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Consumer(
        builder: (context, ref, _) {
          final providerSelectedIndex = ref.watch(
            selectedTabProvider.select((state) => state),
          );
          return _buildNav(
            context,
            providerSelectedIndex,
            entryIndex: entryIndex,
            messages: ref.watch(commonMessagesProvider),
          );
        },
      ),
    );
  }

  Widget _buildNav(
    BuildContext context,
    int effectiveIndex, {
    int? entryIndex,
    required CommonMessageCatalog messages,
  }) {
    if (htmlHomeStyle) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PetBottomNavBar(
            items: _htmlNavItemsFor(messages),
            selectedIndex: effectiveIndex,
            entryIndex: entryIndex,
            onSelected: onSelected,
            showAvatar: showAvatar,
            petImage: petImage,
            petImageUrl: petImageUrl,
            pairAvatarStyle: pairAvatarStyle,
            dockedStyle: dockedStyle,
            indicatorKey: 'home-nav-liquid-indicator',
            labelFontSize: htmlLabelFontSize,
            labelTextScaler: htmlLabelTextScaler,
            glassBlurSigma: glassBlurSigma,
          ),
        ],
      );
    }
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final items = _itemsFor(messages);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: PetSizes.bottomNavigation + safeBottom,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EF).withValues(alpha: 0.94),
              border: const Border(top: BorderSide(color: Color(0x0E0F172A))),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14694230),
                  offset: Offset(0, -10),
                  blurRadius: 28,
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + safeBottom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List<Widget>.generate(items.length, (index) {
                  final item = items[index];
                  return Expanded(
                    child: _NavPressable(
                      semanticLabel: index == 0 ? petName : item.label,
                      onTap: () {
                        if (index != effectiveIndex) {
                          unawaited(PetNavFeedback.playSwitch());
                        }
                        onSelected(index);
                      },
                      child: index == 0
                          ? _TuanzNavItem(
                              label: petName,
                              selected: effectiveIndex == index,
                            )
                          : _RegularNavItem(
                              data: item,
                              selected: effectiveIndex == index,
                            ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 底部导航单项：文案 + 图标。通用页用 [icon]（Material 字形），首页毛球小屋
/// 用 [painterIndex] 走 [_navGlyphAssets]（成品图片）；[tapKey] 打在
/// 点击热区上，[itemKey] 打在内层容器上（首页保留 `home-nav-item-N` 语义键）。
class PetNavBarItem {
  const PetNavBarItem({
    required this.label,
    this.icon,
    this.activeIcon,
    this.painterIndex,
    this.assetIcon,
    this.tapKey,
    this.itemKey,
  });

  final String label;
  final IconData? icon;
  final IconData? activeIcon;

  /// 贴纸图标（`assets/pet_app/` 下的透明底 PNG）：非空时优先于 [icon] / [painterIndex]。
  ///
  /// 传入的贴纸图标按 32dp 铺在图标位里。
  final String? assetIcon;

  /// 取 [_navGlyphAssets] 里第几枚（底栏四枚图标都登记在那里）。
  ///
  /// 名字沿用历史上的 `painterIndex`（那时这里取的是手绘 / 位图图标的下标）：AGENTS
  /// §56 的口径下 `test/widgets/pet_bottom_nav_test.dart` 冻结在旧参数名上，改名会
  /// 让那个文件编译不过，因此**只改语义、不改参数名**。
  final int? painterIndex;
  final String? tapKey;
  final String? itemKey;
}

/// 首页毛球小屋底部导航同款切换效果：胶囊指示器（docked 态为隐形）在项之间
/// 滑动并带液体过冲回弹，图标与文案始终可见并随选中灰↔珊瑚渐变、轻微缩放
/// 回弹，按压 0.97 缩放；选中图标固定上跃 16dp 并带品牌蓝圆底，切换时沿
/// 欠阻尼弹簧弹入；非首页场景通过 [showAvatar] 关闭宠物头像。
class PetBottomNavBar extends StatefulWidget {
  const PetBottomNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.entryIndex,
    this.showAvatar = false,
    this.petImage,
    this.petImageUrl,
    this.pairAvatarStyle = true,
    this.dockedStyle = false,
    this.navKey,
    this.indicatorKey,
    this.labelFontSize =
        PetSizes.bottomNavigationLabelSize / PetType.fixedScale,
    this.labelTextScaler = PetType.fixedTextScaler,
    this.glassBlurSigma = PetGlassSurface.defaultBlurSigma,
  });

  final List<PetNavBarItem> items;
  final int selectedIndex;
  final int? entryIndex;
  final ValueChanged<int> onSelected;
  final bool showAvatar;
  final String? petImage;
  final String? petImageUrl;
  final bool pairAvatarStyle;
  final bool dockedStyle;
  final String? navKey;
  final String? indicatorKey;
  final double labelFontSize;
  final TextScaler labelTextScaler;

  /// 玻璃面的背景模糊强度；见 [PetNavSolidSurface.blurSigma]。
  final double glassBlurSigma;

  @override
  State<PetBottomNavBar> createState() => _PetBottomNavBarState();
}

class _PetBottomNavBarState extends State<PetBottomNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _selectionController;
  late final AnimationController _shellController;
  late List<AnimationController> _iconLiftControllers;
  AnimationController? _avatarController;
  late int _previousIndex;
  bool _entryAnimationStarted = false;

  @override
  void initState() {
    super.initState();
    final entryIndex = widget.entryIndex ?? widget.selectedIndex;
    _previousIndex = entryIndex;
    _selectionController = AnimationController(
      vsync: this,
      duration: widget.dockedStyle
          ? PetMotion.tabSwitchBounce
          : PetMotion.tabSelection,
      value: entryIndex == widget.selectedIndex ? 1 : 0,
    );
    _shellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      value: entryIndex == widget.selectedIndex ? 1 : 0,
    );
    _iconLiftControllers = _createIconLiftControllers();
    if (widget.showAvatar) {
      _avatarController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 400),
        value: entryIndex == widget.selectedIndex ? 1 : 0,
      );
    }
    if (entryIndex != widget.selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _entryAnimationStarted) return;
        _entryAnimationStarted = true;
        unawaited(_selectionController.forward());
        unawaited(_shellController.forward());
        unawaited(_avatarController?.forward());
      });
    } else {
      _entryAnimationStarted = true;
    }
  }

  @override
  void didUpdateWidget(covariant PetBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _selectionController.duration = widget.dockedStyle
        ? PetMotion.tabSwitchBounce
        : PetMotion.tabSelection;
    if (oldWidget.items.length != widget.items.length) {
      for (final controller in _iconLiftControllers) {
        controller.dispose();
      }
      _iconLiftControllers = _createIconLiftControllers();
    }
    if (oldWidget.selectedIndex == widget.selectedIndex) return;
    _previousIndex = oldWidget.selectedIndex;
    unawaited(_selectionController.forward(from: 0));
    unawaited(_shellController.forward(from: 0));
    unawaited(_avatarController?.forward(from: 0));
    _animateIconLiftToSelection();
  }

  @override
  void dispose() {
    _selectionController.dispose();
    _shellController.dispose();
    for (final controller in _iconLiftControllers) {
      controller.dispose();
    }
    _avatarController?.dispose();
    super.dispose();
  }

  void _handleItemSelected(int index) {
    if (index != widget.selectedIndex) {
      unawaited(PetNavFeedback.playSwitch());
    }
    widget.onSelected(index);
  }

  List<AnimationController> _createIconLiftControllers() {
    return List<AnimationController>.generate(
      widget.items.length,
      (index) => AnimationController.unbounded(
        vsync: this,
        value: index == widget.selectedIndex
            ? -PetMotion.tabIconHopDistance
            : 0,
      ),
    );
  }

  /// 选中图标沿欠阻尼弹簧弹到固定上跃位并停住；旧选中项沿同一弹簧落回原位。
  ///
  /// 每个图标各用一条独立弹簧，快速连续切换时从当前位移续接，不会先跳回
  /// 原位。这里只动图标的绘制偏移，不参与布局，所以标签和 44dp 以上的触控区
  /// 都不跟着移动。
  void _animateIconLiftToSelection() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final spring = SpringDescription.withDampingRatio(
      mass: PetMotion.tabIconHopMass,
      stiffness: PetMotion.tabIconHopStiffness,
      ratio: PetMotion.tabIconHopDampingRatio,
    );
    for (var index = 0; index < _iconLiftControllers.length; index++) {
      final controller = _iconLiftControllers[index];
      final target = index == widget.selectedIndex
          ? -PetMotion.tabIconHopDistance
          : 0.0;
      if (reduceMotion || (controller.value - target).abs() < 0.01) {
        controller.stop();
        controller.value = target;
        continue;
      }
      unawaited(
        controller.animateWith(
          SpringSimulation(
            spring,
            controller.value,
            target,
            0,
            tolerance: const Tolerance(distance: 0.05, velocity: 1),
            snapToEnd: true,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const navigationPadding = PetSizes.bottomNavigationPadding;
    // 2026-12-27 起底部导航悬浮：栏高只含栏面本身（安全区与悬空由
    // [PetNavSolidSurface] 在栏外让出），内容在栏内垂直居中，上下留白相等。
    final itemHeight =
        (widget.dockedStyle ? PetSizes.dockedBottomNavigation : 82.0) -
        navigationPadding * 2;
    final labelLineHeight =
        widget.labelTextScaler.scale(widget.labelFontSize) *
        PetTextHeight.single;
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final floatingInset = widget.dockedStyle
              ? PetSizes.bottomNavigationFloatingHorizontalInset * 2
              : 0.0;
          final itemWidth =
              (constraints.maxWidth - floatingInset - navigationPadding * 2) /
              widget.items.length;
          return AnimatedBuilder(
            animation: _shellController,
            builder: (context, child) {
              if (widget.dockedStyle ||
                  MediaQuery.disableAnimationsOf(context)) {
                return child!;
              }
              final scale = _navShellScale(_shellController.value);
              return Transform(
                key: const ValueKey('home-nav-shell-motion'),
                alignment: Alignment.bottomCenter,
                transform: Matrix4.diagonal3Values(scale.dx, scale.dy, 1),
                child: child,
              );
            },
            child: PetNavSolidSurface(
              key: widget.navKey != null
                  ? ValueKey<String>(widget.navKey!)
                  : null,
              docked: widget.dockedStyle,
              blurSigma: widget.glassBlurSigma,
              child: Stack(
                fit: StackFit.expand,
                // 选中图标的圆底会越出栏面上沿，栏面自身不裁子级。
                clipBehavior: Clip.none,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(
                      PetSizes.bottomNavigationPadding,
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedBuilder(
                          key: widget.indicatorKey != null
                              ? ValueKey<String>(widget.indicatorKey!)
                              : null,
                          animation: _selectionController,
                          builder: (context, child) {
                            final geometry =
                                MediaQuery.disableAnimationsOf(context)
                                ? TabSelectionGeometry(
                                    left: widget.selectedIndex * itemWidth,
                                    width: itemWidth,
                                    scaleY: 1,
                                  )
                                : tabSelectionGeometry(
                                    progress: _selectionController.value,
                                    previousIndex: _previousIndex,
                                    selectedIndex: widget.selectedIndex,
                                    itemWidth: itemWidth,
                                  );
                            return Positioned(
                              left: geometry.left,
                              top: 0,
                              bottom: 0,
                              width: geometry.width,
                              child: Transform.scale(
                                scaleY: geometry.scaleY,
                                child: child,
                              ),
                            );
                          },
                          child: _LiquidNavIndicator(
                            visible: !widget.dockedStyle,
                          ),
                        ),
                        Row(
                          children: List<Widget>.generate(widget.items.length, (
                            index,
                          ) {
                            final item = widget.items[index];
                            final selected = widget.selectedIndex == index;
                            final usesRasterIcon =
                                item.assetIcon != null ||
                                item.painterIndex != null;
                            final iconSlotHeight = usesRasterIcon
                                ? _NavAssetGlyph.standardSize + 4
                                : PetSizes.bottomNavigationIconSize;
                            final iconSlotWidth = item.painterIndex != null
                                ? _NavAssetGlyph.sizeFor(item.painterIndex!)
                                : usesRasterIcon
                                ? _NavAssetGlyph.standardSize
                                : PetSizes.bottomNavigationIconSize;
                            return Expanded(
                              child: AnimatedBuilder(
                                animation: _selectionController,
                                builder: (context, child) {
                                  if (MediaQuery.disableAnimationsOf(context)) {
                                    return child!;
                                  }
                                  final visual = widget.dockedStyle
                                      ? tabSwitchItemVisual(
                                          progress: _selectionController.value,
                                          index: index,
                                          previousIndex: _previousIndex,
                                          selectedIndex: widget.selectedIndex,
                                        )
                                      : tabSelectionItemVisual(
                                          progress: _selectionController.value,
                                          index: index,
                                          previousIndex: _previousIndex,
                                          selectedIndex: widget.selectedIndex,
                                        );
                                  return Opacity(
                                    opacity: visual.opacity,
                                    child: Transform.scale(
                                      scale: visual.scale,
                                      // 弹入时只缩绘，不缩触控区：动画中快速再点仍按整格命中。
                                      transformHitTests: false,
                                      child: child,
                                    ),
                                  );
                                },
                                child: _NavPressable(
                                  semanticLabel: item.label,
                                  htmlHomeStyle: true,
                                  pressedScale: widget.dockedStyle ? 0.9 : 0.97,
                                  itemKey: item.tapKey,
                                  onTap: () => _handleItemSelected(index),
                                  child: TweenAnimationBuilder<double>(
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : widget.dockedStyle
                                        ? PetMotion.tabSwitchColor
                                        : PetMotion.tabSelectionColor,
                                    tween: Tween<double>(end: selected ? 1 : 0),
                                    curve: Curves.ease,
                                    builder: (context, progress, _) {
                                      final labelColor = Color.lerp(
                                        PetColors.navLabelIdle,
                                        PetColors.navLabelActive,
                                        progress,
                                      )!;
                                      final iconColor = selected
                                          ? PetColors.onCoral
                                          : labelColor;
                                      final iconGlyph = item.assetIcon != null
                                          ? PetStickerIcon(
                                              item.assetIcon!,
                                              size: _NavAssetGlyph.standardSize,
                                            )
                                          : item.icon != null
                                          ? Icon(
                                              selected
                                                  ? (item.activeIcon ??
                                                        item.icon)
                                                  : item.icon,
                                              size: PetSizes
                                                  .bottomNavigationIconSize,
                                              color: iconColor,
                                            )
                                          : item.painterIndex != null
                                          ? _NavAssetGlyph(
                                              index: item.painterIndex!,
                                              size: _NavAssetGlyph.sizeFor(
                                                item.painterIndex!,
                                              ),
                                            )
                                          // 分签（自定义底栏 / 页签）里没有
                                          // 登记的图片下标 / 贴纸时，退回
                                          // `ComicIcon` 生成同一套图标（字形 + 底板）。
                                          : ComicIcon(
                                              item.icon ?? Icons.circle_rounded,
                                              color: iconColor,
                                              size: PetSizes
                                                  .bottomNavigationIconSize,
                                              plate: true,
                                            );
                                      final iconSlot = SizedBox(
                                        // 主 Tab 的四枚线性图标统一 24dp，
                                        // 不再套 36dp 的图标垫高层；历史位图 /
                                        // 贴纸图标仍按各自素材规格放进同高槽位。
                                        width: iconSlotWidth,
                                        height: iconSlotHeight,
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          alignment: Alignment.center,
                                          children: [
                                            if (selected)
                                              Positioned(
                                                left:
                                                    (iconSlotWidth -
                                                        PetSizes
                                                            .bottomNavigationSelectedBadgeSize) /
                                                    2,
                                                top:
                                                    (iconSlotHeight -
                                                        PetSizes
                                                            .bottomNavigationSelectedBadgeSize) /
                                                    2,
                                                width: PetSizes
                                                    .bottomNavigationSelectedBadgeSize,
                                                height: PetSizes
                                                    .bottomNavigationSelectedBadgeSize,
                                                child:
                                                    const _NavSelectedIconBadge(),
                                              ),
                                            iconGlyph,
                                          ],
                                        ),
                                      );
                                      final iconLiftController =
                                          _iconLiftControllers[index];
                                      final animatedIcon = AnimatedBuilder(
                                        animation: iconLiftController,
                                        child: iconSlot,
                                        builder: (context, child) {
                                          final disableAnimations =
                                              MediaQuery.disableAnimationsOf(
                                                context,
                                              );
                                          final lift = disableAnimations
                                              ? (selected
                                                    ? -PetMotion
                                                          .tabIconHopDistance
                                                    : 0.0)
                                              : iconLiftController.value;
                                          return Transform.translate(
                                            offset: Offset(0, lift),
                                            transformHitTests: false,
                                            child: child,
                                          );
                                        },
                                      );
                                      return Container(
                                        key: item.itemKey != null
                                            ? ValueKey<String>(item.itemKey!)
                                            : null,
                                        height: itemHeight,
                                        decoration: BoxDecoration(
                                          color: htmlNavItemBackground(
                                            progress,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            23,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            animatedIcon,
                                            const SizedBox(
                                              height: PetSizes
                                                  .bottomNavigationIconLabelGap,
                                            ),
                                            SizedBox(
                                              height: labelLineHeight,
                                              child: Center(
                                                child: Text(
                                                  item.label,
                                                  maxLines: 1,
                                                  textAlign: TextAlign.center,
                                                  textScaler:
                                                      widget.labelTextScaler,
                                                  style: TextStyle(
                                                    color: labelColor,
                                                    fontSize:
                                                        widget.labelFontSize,
                                                    height:
                                                        PetTextHeight.single,
                                                    fontWeight:
                                                        PetTextWeight.heavy,
                                                    letterSpacing: 0,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        if (widget.showAvatar)
                          AnimatedBuilder(
                            key: const ValueKey('home-nav-avatar-motion'),
                            animation: _avatarController!,
                            builder: (context, child) {
                              final disableAnimations =
                                  MediaQuery.disableAnimationsOf(context);
                              final progress = disableAnimations
                                  ? 1.0
                                  : _avatarController!.value;
                              final avatarLeft = tabAvatarLeft(
                                progress: progress,
                                previousIndex: _previousIndex,
                                selectedIndex: widget.selectedIndex,
                                itemWidth: itemWidth,
                                avatarSize: widget.pairAvatarStyle ? 36 : 27,
                              );
                              return Positioned(
                                left: avatarLeft,
                                top: widget.pairAvatarStyle ? 5 : 9,
                                child: IgnorePointer(
                                  child: Transform.scale(
                                    scale: disableAnimations
                                        ? 1
                                        : tabAvatarScale(progress),
                                    child: child,
                                  ),
                                ),
                              );
                            },
                            child: widget.pairAvatarStyle
                                ? NavPetAvatar(
                                    petImage:
                                        widget.petImage ?? PetAssets.petSamoyed,
                                    networkUrl: widget.petImageUrl,
                                    // 选中「毛球小屋」（第 0 项）时这枚扣子点亮；
                                    // 停在别的 Tab 时收暗一档（不新增控制器、不动
                                    // 既有 400ms 缩放动画，只换一档边光）。
                                    highlighted: widget.selectedIndex == 0,
                                  )
                                : _SinglePetAvatar(
                                    petImage:
                                        widget.petImage ?? PetAssets.petSamoyed,
                                    highlighted: widget.selectedIndex == 0,
                                  ),
                          ),
                      ],
                    ),
                  ),
                  if (!widget.dockedStyle) ...[
                    Positioned(
                      top: 1,
                      left: 22,
                      right: 22,
                      height: 20,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xF5FFFFFF), Color(0x00FFFFFF)],
                          ),
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 1,
                      left: 22,
                      right: 22,
                      height: 1,
                      child: ColoredBox(color: Color(0x30E5E7EB)),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

Offset _navShellScale(double progress) {
  final t = const Cubic(0.22, 0.78, 0.24, 1).transform(progress);
  if (t <= 0.3) {
    return Offset(_lerp(1, 0.994, t / 0.3), _lerp(1, 0.985, t / 0.3));
  }
  if (t <= 0.6) {
    return Offset(
      _lerp(0.994, 1.004, (t - 0.3) / 0.3),
      _lerp(0.985, 1.009, (t - 0.3) / 0.3),
    );
  }
  if (t <= 0.82) {
    return Offset(
      _lerp(1.004, 0.999, (t - 0.6) / 0.22),
      _lerp(1.009, 0.997, (t - 0.6) / 0.22),
    );
  }
  return Offset(
    _lerp(0.999, 1, (t - 0.82) / 0.18),
    _lerp(0.997, 1, (t - 0.82) / 0.18),
  );
}

double _lerp(double start, double end, double progress) {
  final t = progress.clamp(0.0, 1.0).toDouble();
  return start + (end - start) * t;
}

class _LiquidNavIndicator extends StatelessWidget {
  const _LiquidNavIndicator({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.expand();

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x176F4837),
            offset: Offset(0, 8),
            blurRadius: 18,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xADFFFFFF),
                    Color(0x42FFFFFF),
                    Color(0x6BFFFFFF),
                  ],
                  stops: [0, 0.52, 1],
                ),
                border: Border.all(color: const Color(0xC2FFFFFF)),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(1),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        begin: Alignment(-0.966, -0.259),
                        end: Alignment(0.966, 0.259),
                        colors: [
                          Color(0x2EFFFFFF),
                          Color(0x00FFFFFF),
                          Color(0x00FFFFFF),
                          Color(0x14FFFFFF),
                        ],
                        stops: [0, 0.30, 0.70, 1],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const RadialGradient(
                        center: Alignment(-0.52, -0.84),
                        radius: 0.72,
                        colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
                        stops: [0, 0.64],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              left: 9,
              right: 9,
              top: 1,
              height: 1,
              child: ColoredBox(color: Color(0xF0FFFFFF)),
            ),
            const Positioned(
              left: 10,
              right: 10,
              top: 11,
              height: 1,
              child: ColoredBox(color: Color(0x42FFFFFF)),
            ),
            const Positioned(
              left: 10,
              right: 10,
              bottom: 5,
              height: 1,
              child: ColoredBox(color: Color(0x84FFFFFF)),
            ),
            const Positioned(
              left: 9,
              right: 9,
              bottom: 1,
              height: 1,
              child: ColoredBox(color: Color(0x24CDC0B9)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 底栏跟随头像（27dp，双头像样式的 B 面）：同一份 `PetAvatarFrame` 的紧凑档。
///
/// 当前没有调用方传 `pairAvatarStyle: false`（首页 / 主 Tab 壳 / 设备 / 好物 / 我的
/// 五处都是 36dp 那支），保留它是为了不改公开参数语义；几何与裁切口径维持原样
/// （27 / 内衬 1.6 / 圆角 10·图 8.4，`tabAvatarLeft` 的 `avatarSize: 27` 那一支按它算）。
class _SinglePetAvatar extends StatelessWidget {
  const _SinglePetAvatar({required this.petImage, required this.highlighted});

  final String petImage;

  /// 当前选中的是否就是宠物那一项（选中时边光点亮）。
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('home-nav-pet-photo'),
      width: 27,
      height: 27,
      child: PetAvatarFrame(
        key: const ValueKey('home-nav-pet-frame'),
        style: PetAvatarFrameStyle.enamel,
        size: 27,
        radius: 10,
        inset: 1.6,
        imageRadius: 8.4,
        edgeLight: highlighted ? 1 : 0.62,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          fit: StackFit.expand,
          children: [
            const ColoredBox(
              key: ValueKey('home-nav-pet-background'),
              color: PetColors.onCoral,
            ),
            // 头像按原口径放大并偏移（框里只露脸）：图宽 = 外框 − 两侧内衬。
            Positioned(
              left: 0,
              top: 0,
              width: 23.8,
              child: Transform.scale(
                scale: 1.8,
                child: Image.asset(
                  petImage,
                  key: const ValueKey('home-nav-pet-image'),
                  width: 23.8,
                  fit: BoxFit.fitWidth,
                  alignment: const Alignment(0.44, -0.64),
                  cacheWidth: 96,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

@visibleForTesting
Color htmlNavItemBackground(double progress) {
  return const Color(0x00FFFFFF);
}

/// 底栏四枚图标的**资源表**（2026-10-23 起为成品图片）。
///
/// 用户口径（逐字）：「将小屋、设备、福利中心和我的图标对应换一下」——四枚与
/// `PetAssets.nav*` 一一对应：小屋（橙色房子 + 爪印）/ 设备（蓝色喂食器 + WiFi）/
/// 福利中心（黄色礼物盒）/ 我的（紫色人像 + 爪印）。
///
/// 处理口径：源图 1024×1024、四周透明边；入包前裁到内容边界、等比缩到 312 后居中
/// 放进 **320×320** 透明画布（与首页快捷入口同一口径）。四枚仍**恒定原色**
/// （2026-10-16 口径：选中态由标签颜色、字重与底部指示条表达，不靠图标变色），
/// 所以同一张图在选中 / 未选中都用。
final List<String> _navGlyphAssets = <String>[
  PetAssets.navHome,
  PetAssets.navFeeder,
  PetAssets.navProfile,
];

/// 「我的」那枚在 [_navGlyphAssets] 里的下标（底栏第三项）。
///
/// 只用来判断「这一枚要不要放大显示」：它是四枚里唯一画面四周全透明（人物 + 爪印
/// 贴纸）、没有实心底板的图，同尺寸铺进图标位时体量偏小（用户口径 2026-10-27）。
const int _profileNavIndex = 2;

/// 「设备」那枚在 [_navGlyphAssets] 里的下标（底栏第二项）。
///
/// 2026-10-28 用户口径（附智能项圈图）：「底部导航栏的设备图标也换为这个」——旧素材
/// 是喂食器、画面几乎撑满方形；项圈是**横向**素材，方形图标位里高度只占六成，
/// 同尺寸会读成明显小一圈，所以跟「我的」一样放大一档（见 [_NavAssetGlyph.sizeFor]）。
const int _deviceNavIndex = 1;

/// 底栏一枚图标：整张成品图片（320×320 透明底，展示 [size]）。
///
/// 只指定解码宽度（§25）：3x 屏 26dp → 78px、32dp → 96px，从 320 缩下来足够清晰。
Widget _navGlyphImage(int index, {required double size}) {
  final asset = _navGlyphAssets[index.clamp(0, _navGlyphAssets.length - 1)];
  return SizedBox.square(
    dimension: size,
    child: Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      cacheWidth: (size * 3).round(),
    ),
  );
}

/// 底栏一项的**图标**（小屋 / 设备 / 福利中心 / 我的），走 [_navGlyphAssets]。
///
/// 纯图片：底板与图形都在 320×320 的成品图里，不再由 `PetGradientIcons` 现算，因此
/// 与全 App 其余图标（首页快捷入口那排）是同一套素材口径。
class _NavAssetGlyph extends StatelessWidget {
  const _NavAssetGlyph({required this.index, this.size = standardSize});

  /// 底栏那格的图标框边长（与一级底栏其它图标位一致）。
  static const double standardSize = 32;

  /// 贴纸放大档的边长（「我的」那一档，见 [_profileNavIndex]）。
  ///
  /// 两枚都是四周全透明的贴纸：人物 + 爪印是方形素材，智能项圈是**横向**素材，
  /// 同按 32dp 铺进图标位时体量都明显偏小（用户口径 2026-10-27「我的你换完感觉
  /// 有点小」、2026-10-28「底部导航栏的设备图标也换为这个」）。
  static const double profileSize = 36;

  /// 智能项圈那一档：比「我的」再大 4dp。
  ///
  /// 用户口径 2026-10-28：「底部导航栏的项圈图标大一些」——项圈是**横向**素材
  /// （宽高比约 3:1），在方形图标位里 `contain` 之后实际可见高度只有框的六成，
  /// 36dp 的框量出来仍偏小，单独提到 40。
  static const double deviceSize = 40;

  /// 按 icon 下标给出这一枚该用多大：设备 40 / 我的 36 / 其余 32。
  static double sizeFor(int index) => switch (index) {
    _deviceNavIndex => deviceSize,
    _profileNavIndex => profileSize,
    _ => standardSize,
  };

  /// 当前这枚的显示边长。
  final double size;

  /// 取 [_navGlyphAssets] 里的第几枚。
  final int index;

  @override
  Widget build(BuildContext context) {
    return _navGlyphImage(index, size: size);
  }
}

/// 悬浮底栏选中图标背后的圆底：品牌蓝填满、白色圆环、轻落影。
///
/// 圆底由 `Stack` 的 `Positioned` 放在图标槽位后方并允许越界，跟随图标一起
/// 上跃；选中图标本身同时改用 [PetColors.onCoral]，避免蓝底蓝字。
class _NavSelectedIconBadge extends StatelessWidget {
  const _NavSelectedIconBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetColors.navLabelActive,
        shape: BoxShape.circle,
        border: Border.all(
          color: PetColors.surface,
          width: PetSizes.bottomNavigationSelectedBadgeRingWidth,
        ),
        boxShadow: PetShadows.xs,
      ),
      child: const SizedBox.square(
        dimension: PetSizes.bottomNavigationSelectedBadgeSize,
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({required this.label, required this.glyphIndex});

  final String label;

  /// 这一项的图标在 [_navGlyphAssets] 里的下标。
  final int glyphIndex;
}

class _RegularNavItem extends StatelessWidget {
  const _RegularNavItem({required this.data, required this.selected});

  final _NavItemData data;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? PetColors.coral : const Color(0xFF4B5563);
    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 实色渐变扁平的底板本身就是「选中/未选中」的那块面：选中时不再另叠
            // 一层浅珊瑚药丸（两层底会读成「方块里还有方块」），选中态交给下面那行
            // 标签的珊瑚色、字重与底部那条 16×3 指示条表达。
            //
            // 2026-10-27 用户口径：「我的你换完感觉有点小」——「我的」那枚换成人物 +
            // 爪印的贴纸后，画面本身四周是透明的（其余三枚是实心底板图），同按 26dp
            // 铺进图标位时视觉体量明显偏小。只给这一枚放大到 30dp（+4dp），其余三枚
            // 仍 26dp；图标位与标签基线都不动，底栏行高不变。
            //
            // 2026-10-28：设备那枚换成智能项圈（横向素材）后同样显小，跟「我的」一起
            // 走放大档 30dp；本条底栏与首页那条（[_NavAssetGlyph.sizeFor]）口径一致。
            // 2026-10-28 用户口径「底部导航栏的项圈图标大一些」：设备那枚再单独抬
            // 到 34dp（「我的」仍是 30，其余三枚 26）——项圈是横向素材，`contain` 之后
            // 实际可见高度只有框的六成，同尺寸读起来总小一圈。
            _navGlyphImage(
              data.glyphIndex,
              size: switch (data.glyphIndex) {
                _deviceNavIndex => 34,
                _profileNavIndex => 30,
                _ => 26,
              },
            ),
            const SizedBox(height: 5),
            Text(
              data.label,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: color,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
                fontWeight: selected
                    ? PetTextWeight.heavy
                    : PetTextWeight.medium,
                letterSpacing: 0,
              ),
            ),
          ],
        ),
        if (selected)
          const Positioned(
            bottom: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PetColors.coral,
                borderRadius: BorderRadius.all(Radius.circular(3)),
              ),
              child: SizedBox(width: 16, height: 3),
            ),
          ),
      ],
    );
  }
}

class _TuanzNavItem extends StatelessWidget {
  const _TuanzNavItem({required this.label, required this.selected});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned(
          top: -18,
          child: Transform.rotate(
            angle: 0.0872665,
            child: Container(
              key: const ValueKey('home-tuanz-button-box'),
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [PetColors.referenceGradientStart, PetColors.coral],
                ),
                border: Border.all(color: const Color(0xFFF8FAFC), width: 4),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x451978E4),
                    offset: Offset(0, 9),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  children: [
                    const Positioned(
                      left: 0,
                      right: 1,
                      top: 0,
                      height: 13,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(13)),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x59FFFFFF), Color(0x00FFFFFF)],
                          ),
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00125098), Color(0x29125098)],
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Transform.rotate(
                        angle: -0.0872665,
                        child: Image.asset(
                          PetAssets.meiqiuMark,
                          key: const ValueKey('home-tuanz-brand-mark'),
                          width: 30,
                          height: 30,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 35,
          child: Text(
            label,
            key: const ValueKey('home-pet-nav-label'),
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: selected ? PetColors.coral : PetColors.text,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
              letterSpacing: 0,
            ),
          ),
        ),
      ],
    );
  }
}

class _NavPressable extends StatefulWidget {
  const _NavPressable({
    required this.child,
    required this.onTap,
    required this.semanticLabel,
    this.htmlHomeStyle = false,
    this.pressedScale,
    this.itemKey,
  });

  final Widget child;
  final VoidCallback onTap;
  final String semanticLabel;
  final bool htmlHomeStyle;
  final double? pressedScale;
  final String? itemKey;

  @override
  State<_NavPressable> createState() => _NavPressableState();
}

class _NavPressableState extends State<_NavPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : PetMotion.instant;
    final pressedChild = AnimatedScale(
      duration: duration,
      scale: _pressed
          ? (widget.pressedScale ?? (widget.htmlHomeStyle ? 0.97 : 0.985))
          : 1,
      child: widget.htmlHomeStyle
          ? widget.child
          : AnimatedSlide(
              duration: duration,
              offset: _pressed ? const Offset(0, 0.035) : Offset.zero,
              child: widget.child,
            ),
    );
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        key: widget.itemKey != null ? ValueKey<String>(widget.itemKey!) : null,
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: pressedChild,
      ),
    );
  }
}
