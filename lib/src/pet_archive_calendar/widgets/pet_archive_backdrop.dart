import 'package:flutter/material.dart';

import '../../theme/pet_archive_calendar_tokens.dart';

/// 宠物档案 / 宠物身份证这一组页面的淡暖渐变底。
///
/// 左上暖杏、右下浅蓝，中间留白；只做背景，不接收指针事件。它由
/// `HomeDetailFrame` 的 `background` 入口接入，因此顶栏和正文共用同一块底，不改变
/// 其他二级页原本的插画模糊背景。
class PetArchiveBackdrop extends StatelessWidget {
  const PetArchiveBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: PetArchiveVisuals.backdropGradient),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: PetArchiveVisuals.backdropWarmGlow,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: PetArchiveVisuals.backdropCoolGlow,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
