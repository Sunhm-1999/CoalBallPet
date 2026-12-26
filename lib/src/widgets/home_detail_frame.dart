import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import 'pet_app_background.dart';
import 'profile_back_button.dart';

class HomeDetailFrame extends StatelessWidget {
  const HomeDetailFrame({
    required this.title,
    required this.child,
    this.headerHeight = PetSizes.pageHeaderHeight,
    this.header,
    this.onBack,
    this.trailing,
    this.trailingWidth = 44,
    this.centerTitleInHeader = false,
    this.backSemanticLabel,
    this.resizeToAvoidBottomInset,
    this.messages = const HomeMessageCatalog.chinese(),
    this.background,
    this.titleStyle,
    this.backIcon,
    this.backIconSize,
    this.headerHorizontalPadding,
    super.key,
  });

  final String title;
  final Widget child;
  final double headerHeight;

  /// **自定义顶栏**：给了它就用它整条替换默认的「返回键 + 居中标题」。
  ///
  /// 用途：页面的顶部不需要标题、而要放**别的东西**时（当前唯一使用方：「能不能吃」页
  /// 把标题换成搜索框——用户口径 2026-12-03「把能不能吃换为搜索框，不要标题了」）。
  /// 高度由调用方通过 [headerHeight] 给；[title] 在这一档下不渲染（调用方仍要传一个
  /// 语义化的标题，供读屏与调试定位用）。
  ///
  /// 不传（其余所有二级页）＝逐像素走原来的「返回键 + 居中标题」，行为一字不变。
  final Widget? header;

  final VoidCallback? onBack;
  final Widget? trailing;
  final double trailingWidth;

  /// 尾部宽度大于返回键占位（44）时，标题可用区会整体左偏；
  /// 需要标题落在整条头部水平中线上的页面传 `true`。
  final bool centerTitleInHeader;

  /// 键盘弹出时是否压缩页面高度（透传给 [Scaffold]）。
  ///
  /// 不传 = `Scaffold` 默认 `true`，**既有页面行为一字不变**。
  ///
  /// 什么时候要传 `false`：页面底是**铺满的固定背景图**（[PetAppBackground]）时，压缩
  /// body 会让背景跟着变矮、`BoxFit.cover` 重新裁切，用户读起来是「点一下输入框，背景
  /// 被顶上去了」。传 `false` 后 body 保持全屏、背景不动，键盘遮挡交给页面自己的滚动区
  /// （底部按 `MediaQuery.viewInsetsOf(context).bottom` 补 padding，用户照样能滚到最底）。
  final bool? resizeToAvoidBottomInset;

  /// 返回键的无障碍语义；不传时按 [messages] 取目录里的默认口径。
  final String? backSemanticLabel;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  /// 页面底图；不传时保持全 App 统一的插画模糊底。
  ///
  /// 宠物档案 / 身份证这组页面要铺一块淡暖渐变底，又不能修改其他二级页的
  /// 共用底图，所以单独留这个入口。底图在顶栏和正文后面连续铺满，不改变
  /// 安全区、顶栏高度或正文布局。
  final Widget? background;

  /// 顶栏标题样式；不传时仍是全 App 统一的 `PetTypography.pageTitle`。
  ///
  /// 只给需要按页面微调的档案族用，避免改全局二级页标题。
  final TextStyle? titleStyle;

  /// 返回箭头字形；不传时仍是全 App 统一的 `LucideIcons.chevronLeft`。
  final IconData? backIcon;

  /// 返回箭头字形边长；不传时仍是默认的 20dp 图标框。
  final double? backIconSize;

  /// 顶栏左右留白；不传时保持既有 14dp。
  final double? headerHorizontalPadding;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF5F6F8),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(
              constraints.maxWidth,
              PetLayout.contentMaxWidth,
            );
            final safeTop = MediaQuery.paddingOf(context).top;
            return Center(
              child: SizedBox(
                width: width,
                height: constraints.maxHeight,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: background ?? const PetAppBackground(),
                    ),
                    Positioned(
                      top: safeTop + headerHeight,
                      right: 0,
                      bottom: 0,
                      left: 0,
                      child: ClipRect(child: child),
                    ),
                    Positioned(
                      top: safeTop,
                      right: 0,
                      left: 0,
                      height: headerHeight,
                      // 自定义顶栏优先（见 [header]）；不给就仍是全 App 统一的
                      // 「返回键 + 居中标题」。
                      child:
                          header ??
                          HomeDetailHeader(
                            title: title,
                            onBack: onBack ?? () => Navigator.of(context).pop(),
                            trailing: trailing,
                            trailingWidth: trailingWidth,
                            centerTitleInHeader: centerTitleInHeader,
                            backSemanticLabel:
                                backSemanticLabel ??
                                messages.backToHouseSemantic,
                            titleStyle: titleStyle,
                            backIcon: backIcon,
                            backIconSize: backIconSize,
                            headerHorizontalPadding: headerHorizontalPadding,
                          ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class DailyDetailFrame extends StatelessWidget {
  const DailyDetailFrame({
    required this.title,
    required this.child,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final String title;
  final Widget child;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFF5F6F8),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(
              constraints.maxWidth,
              PetLayout.contentMaxWidth,
            );
            final safeTop = MediaQuery.paddingOf(context).top;
            return Center(
              child: SizedBox(
                width: width,
                height: constraints.maxHeight,
                child: Stack(
                  children: [
                    const Positioned.fill(child: PetAppBackground()),
                    Positioned(
                      top: safeTop + PetSizes.pageHeaderHeight,
                      right: 0,
                      bottom: 0,
                      left: 0,
                      child: ClipRect(child: child),
                    ),
                    Positioned(
                      top: safeTop,
                      right: 0,
                      left: 0,
                      height: PetSizes.pageHeaderHeight,
                      child: DailyDetailHeader(
                        title: title,
                        messages: messages,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class DailyDetailHeader extends StatelessWidget {
  const DailyDetailHeader({
    required this.title,
    this.messages = const HomeMessageCatalog.chinese(),
    super.key,
  });

  final String title;

  /// 页面文案目录（语言注入）；不传时回落中文，保持既有默认口径。
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          // 2026-09-21 用户口径：二级页返回键统一用全 App 标准那枚
          // （`ProfileBackButton`：44 触控区 / 42 圆钮 + 统一箭头），
          // 不再有「圆角白卡 / 对话框关闭键」两套分支。
          SizedBox(
            width: 44,
            height: PetSizes.pageHeaderHeight,
            child: Align(
              alignment: Alignment.centerLeft,
              child: ProfileBackButton(
                key: const ValueKey('home-detail-back'),
                semanticLabel: messages.backToHouseSemantic,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              key: const ValueKey('daily-detail-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: PetTypography.pageTitle,
            ),
          ),
          const SizedBox(width: 44, height: 44),
        ],
      ),
    );
  }
}

class HomeDetailHeader extends StatelessWidget {
  const HomeDetailHeader({
    required this.title,
    required this.onBack,
    required this.trailing,
    required this.trailingWidth,
    required this.centerTitleInHeader,
    required this.backSemanticLabel,
    this.titleStyle,
    this.backIcon,
    this.backIconSize,
    this.headerHorizontalPadding,
    super.key,
  });

  final String title;
  final VoidCallback onBack;
  final Widget? trailing;
  final double trailingWidth;
  final bool centerTitleInHeader;
  final String backSemanticLabel;
  final TextStyle? titleStyle;
  final IconData? backIcon;
  final double? backIconSize;
  final double? headerHorizontalPadding;

  /// 返回键占位固定 44：左侧补上与尾部多出来的等量留白，
  /// 标题区中心才会回到整条头部的水平中线。
  double get _titleLeadInset =>
      centerTitleInHeader ? math.max(0, trailingWidth - 44) : 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('home-detail-header-bar'),
      padding: EdgeInsets.symmetric(horizontal: headerHorizontalPadding ?? 14),
      child: Row(
        children: [
          // 2026-09-21 用户口径：二级页返回键统一用全 App 标准那枚
          // （`ProfileBackButton`），不再有「圆角白卡 / 裸箭头」两套分支。
          ProfileBackButton(
            key: const ValueKey('home-detail-back'),
            semanticLabel: backSemanticLabel,
            onPressed: onBack,
            icon: backIcon,
            iconSize: backIconSize,
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: _titleLeadInset),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textScaler: PetType.fixedTextScaler,
                style: titleStyle ?? PetTypography.pageTitle,
              ),
            ),
          ),
          SizedBox(width: trailingWidth, height: 44, child: trailing),
        ],
      ),
    );
  }
}
