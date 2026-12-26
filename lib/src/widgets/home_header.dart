import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/pet_demo_data.dart';
import '../home/home_messages.dart';
import '../theme/pet_tokens.dart';
import 'pet_header_add_button.dart';
import 'pet_header_avatar.dart';
import 'pet_header_press_feedback.dart';

import '../theme/pet_typography.dart';

/// 头部宠物名的字号（2026-10-29 用户口径「现在有些太大了……适配一下页面显示」：
/// 20 → **18**；问候语同步 15 → 13）。仍固定字号、不随名称长度缩放。
const _homeCss18FontSize = 18 / PetType.fixedScale;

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
    required this.pet,
    required this.onPetTap,
    required this.onAddTap,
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
  static const double height = 60;

  final PetDemoProfile pet;
  final VoidCallback onPetTap;
  final VoidCallback onAddTap;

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
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 右侧工具区只按实际可见的添加按钮计宽，并贴右对齐。
            // 不再为空余额胶囊预留 98dp，窄屏也因此能把更多宽度还给左侧问候语和宠物名。
            final toolsWidth = showAdd ? PetHeaderAddButton.size : 0.0;
            final profileWidth = math.max(
              0.0,
              constraints.maxWidth - toolsWidth,
            );
            final greeting = _homeGreeting(DateTime.now(), messages);
            return Row(
              children: [
                SizedBox(
                  width: profileWidth,
                  height: height,
                  child: PetHeaderPressFeedback(
                    semanticLabel: messages.switchPetSemantic,
                    onTap: onPetTap,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              key: const ValueKey('home-header-avatar-box'),
                              width: PetHeaderAvatar.size,
                              height: PetHeaderAvatar.size,
                              // 头像本体＝全 App **唯一一份**「毛球小屋左上角头像」
                              // （`PetHeaderAvatar`，AGENTS §57/§58）：几何（外框 56 /
                              // 内衬 4 / 圆角 19·图 15）与材质（抛光定向光边）都收在
                              // 那一份里；2026-10-20 起「能不能吃」页的宠物卡也用它，
                              // 两处逐像素一致。性别不参与发光（光晕保持纯品牌色），
                              // 个性由**性别底色**与**性别徽章**表达。
                              child: PetHeaderAvatar(
                                asset: pet.image,
                                networkUrl: pet.networkImageUrl,
                                sex: pet.sex,
                                language: messages.language,
                                imageKey: const ValueKey(
                                  'home-header-avatar-image',
                                ),
                                badgeKey: const ValueKey('home-header-pet-sex'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: math.max(0.0, profileWidth - 75),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 2026-10-29 用户口径（逐字）：「怎么下午好呀和下面的
                                  // 文字会随着名称字数多变小呢？不需要」——两行原来都包
                                  // 在 `FittedBox.scaleDown` 里，名字一长整列被压，问候语
                                  // 跟着一起缩；这里全部去掉缩放：字号钉死，名字过长走
                                  // 单行省略号（chevron 固定 18dp 不缩）。
                                  Text(
                                    greeting.text,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    textScaler: PetType.fixedTextScaler,
                                    style: TextStyle(
                                      color: greeting.color,
                                      fontSize:
                                          PetTextSize.label /
                                          PetType.fixedScale,
                                      height: PetTextHeight.title,
                                      fontWeight: PetTextWeight.heavy,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          pet.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textScaler: PetType.fixedTextScaler,
                                          style: const TextStyle(
                                            color: PetColors.text,
                                            fontSize: _homeCss18FontSize,
                                            height: PetTextHeight.title,
                                            fontWeight: PetTextWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const SizedBox(
                                        key: ValueKey(
                                          'home-header-pet-chevron',
                                        ),
                                        width: 18,
                                        height: 18,
                                        child: CustomPaint(
                                          painter: _HeaderChevronPainter(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: toolsWidth,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // 顶栏「+」= 共享的珊瑚胶囊按钮（AGENTS §56/§58）：
                      // 与设备页顶栏「添加设备」是同一份实现，只差语义标签与 key。
                      // 2026-10-28 用户口径（逐字）：「那个添加按钮跟其他的不太一样哦，
                      // 使用跟专属形象一样的，现在有点偏橘」——改用与宠物卡入口同一套：
                      // `PetAccentCapsuleFace` 的 3D 珊瑚面（`depth: 4`、`PetRadius.round`
                      // 圆角、同一份三段渐变），中间是自绘白色加号；不再用扁平档。
                      if (showAdd)
                        PetHeaderAddButton(
                          key: const ValueKey('home-header-add-pet'),
                          semanticLabel: messages.addOrSharePetSemantic,
                          faceKey: const ValueKey('home-header-action-face'),
                          depth: 4,
                          onTap: onAddTap,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GreetingData {
  const _GreetingData(this.text, this.color);

  final String text;
  final Color color;
}

_GreetingData _homeGreeting(DateTime now, HomeMessageCatalog messages) {
  return _GreetingData(messages.greeting(now), PetColors.textSecondary);
}

class _HeaderChevronPainter extends CustomPainter {
  const _HeaderChevronPainter();

  /// 箭头半宽 / 半高：与改造前写死的 (5.5,6.5)→(9,10)→(12.5,6.5) 同形同尺寸。
  static const _halfWidth = 3.5;
  static const _halfHeight = 1.75;

  /// 视觉中心下移量：宠物名是 CJK 字形，字形墨迹在「20dp / 行高 1.3」的行框里
  /// 比几何中心低约 1.5dp；箭头按几何居中就显得「偏上」（2026-09-21 用户口径：
  /// 名称右边的箭头要跟名称上下居中）。真机实测差 6 设备像素 ≈ 2.2dp，其中
  /// 0.75dp 来自改造前写死坐标的上偏、1.5dp 来自这个字形偏移。
  static const _inkCenterNudge = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF4B5563)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final centerX = size.width / 2;
    final centerY = size.height / 2 + _inkCenterNudge;
    canvas.drawPath(
      Path()
        ..moveTo(centerX - _halfWidth, centerY - _halfHeight)
        ..lineTo(centerX, centerY + _halfHeight)
        ..lineTo(centerX + _halfWidth, centerY - _halfHeight),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
