import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_glass_icon_button.dart';
import 'pet_header_add_button.dart';
import 'pet_header_switcher.dart';

/// Native-normalized equivalent of home.html's shared 390x844 background.
@visibleForTesting
class HomeBackdropPainter extends CustomPainter {
  const HomeBackdropPainter({required this.centerY});

  final double centerY;

  static const _prototypeWidth = 390.0;
  static const _gradientCenterX = _prototypeWidth * 0.78;
  static const _gradientFadeRadius = 210.4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = PetColors.homeBackdropCanvas,
    );
    final center = Offset(
      size.width / 2 + _gradientCenterX - _prototypeWidth / 2,
      centerY,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader =
            const RadialGradient(
              colors: [Color(0xB3FFDFD5), Color(0x00FFDFD5)],
            ).createShader(
              Rect.fromCircle(center: center, radius: _gradientFadeRadius),
            ),
    );
  }

  @override
  bool shouldRepaint(covariant HomeBackdropPainter oldDelegate) {
    return centerY != oldDelegate.centerY;
  }
}

class HomeHeader extends StatelessWidget {
  const HomeHeader({
    required this.onAddTap,
    required this.onCareCalendarTap,
    required this.messages,
    this.showAdd = true,
    super.key,
  });

  /// 顶栏内容行高（不含状态栏）。
  ///
  /// 2026-12-25 用户附 QQ / 煤球宠物同屏截图，要求顶部高度对齐 QQ：
  /// 按截图 375dp 逻辑宽换算，QQ TopActionBar（头像 / 昵称 / 在线状态这一行，
  /// 不含其下方的搜索框）约 60dp；本顶栏原为 [PetSizes.pageHeaderHeight]（76dp）。
  /// 收到 60 后，与状态栏、首卡顶距 7dp 一起，正好对齐 QQ 的顶部区。
  ///
  /// 2026-12-27 顶栏左侧改为共用的宠物头像切换条（`PetHeaderSwitcher`），
  /// 高度仍为 60dp，与健康页顶栏一致。
  static const double height = PetHeaderSwitcher.height;

  final VoidCallback onAddTap;
  final VoidCallback onCareCalendarTap;

  /// 是否渲染顶栏「+」（添加 / 分享宠物）。
  ///
  /// 首页已有宠物时也保留这枚右上角入口，点击后直接打开「添加宠物」底部弹窗。
  final bool showAdd;
  final HomeMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: const ValueKey('home-header-paint'),
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
        child: Row(
          children: [
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: 7),
                child: PetHeaderSwitcher(keyPrefix: 'home-header-pet'),
              ),
            ),
            // 顶栏照护日历入口：在宠物头像切换条右侧，横向滚动与两端渐隐
            // 都在这枚按钮之前收口，不覆盖按钮。
            PetGlassIconButton(
              key: const ValueKey('home-header-care-calendar'),
              semanticLabel: messages.careCalendarSemantic,
              tooltip: messages.careCalendarSemantic,
              onPressed: onCareCalendarTap,
              child: const Icon(
                LucideIcons.calendarClock,
                size: PetGlassIconButton.iconSize,
                color: PetColors.text,
              ),
            ),
            if (showAdd) ...[
              const SizedBox(width: PetSpacing.s1),
              PetHeaderAddButton(
                key: const ValueKey('home-header-add-pet'),
                semanticLabel: messages.addOrSharePetSemantic,
                faceKey: const ValueKey('home-header-action-face'),
                depth: 4,
                onTap: onAddTap,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
