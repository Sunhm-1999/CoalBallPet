import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

import '../../home/home_messages.dart';
import '../../theme/pet_archive_calendar_tokens.dart';
import '../../widgets/home_detail_frame.dart';
import 'pet_archive_backdrop.dart';

/// 宠物档案 / 宠物身份证共用的页面外框。
///
/// 两块页面沿用同一块淡暖渐变底与同一个紧凑顶栏；顶栏样式只在这里传，
/// 不改其他二级页继承的 `HomeDetailFrame` 默认值。
class PetArchiveDetailFrame extends StatelessWidget {
  const PetArchiveDetailFrame({
    required this.title,
    required this.child,
    required this.messages,
    this.trailing,
    this.trailingWidth = 44,
    super.key,
  });

  final String title;
  final Widget child;
  final HomeMessageCatalog messages;
  final Widget? trailing;
  final double trailingWidth;

  @override
  Widget build(BuildContext context) {
    return HomeDetailFrame(
      title: title,
      messages: messages,
      trailing: trailing,
      trailingWidth: trailingWidth,
      background: const PetArchiveBackdrop(),
      headerHeight: PetArchiveVisuals.archiveHeaderHeight,
      headerHorizontalPadding: PetArchiveVisuals.archiveHeaderHorizontalPadding,
      titleStyle: PetArchiveVisuals.archiveHeaderTitleStyle,
      backIcon: LucideIcons300.chevronLeft,
      backIconSize: PetArchiveVisuals.archiveBackIconSize,
      child: child,
    );
  }
}
