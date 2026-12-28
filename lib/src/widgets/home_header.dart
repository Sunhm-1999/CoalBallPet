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
  /// 顶栏左侧是共用的当前宠物入口（`PetHeaderSwitcher`）：紧凑头像 + 名字 / 性别 /
  /// 下拉 / 年龄。行高与健康页顶栏共用同一份 token，系统字号放大时由 [heightFor]
  /// 一起撑高，避免文案被裁切。
  static const double height = PetHeaderSwitcher.height;

  /// 顶栏右侧两枚操作图标的本体尺寸。
  ///
  /// 按钮面片与触控区保持原尺寸，只把 20dp 的图形收到 16dp 档，让图标在
  /// 42dp / 40dp 面片里更轻、更克制。
  static const double _actionIconSize = PetIconSize.inline;

  /// 当前系统字号下的实际顶栏高度。
  static double heightFor(BuildContext context) =>
      PetHeaderSwitcher.heightFor(context);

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
        height: heightFor(context),
        padding: const EdgeInsets.symmetric(horizontal: PetSizes.pageGutter),
        child: Row(
          children: [
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: 7),
                child: PetHeaderSwitcher(keyPrefix: 'home-header-pet'),
              ),
            ),
            // 顶栏照护日历入口：在宠物入口右侧，与切换弹层互不遮挡。
            PetGlassIconButton(
              key: const ValueKey('home-header-care-calendar'),
              semanticLabel: messages.careCalendarSemantic,
              tooltip: messages.careCalendarSemantic,
              onPressed: onCareCalendarTap,
              contentSize: _actionIconSize,
              child: const Icon(
                LucideIcons.calendarClock,
                size: _actionIconSize,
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
                iconSize: _actionIconSize,
                onTap: onAddTap,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
