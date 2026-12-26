import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../pages/devices_common_constants.dart';
import 'comic_icon.dart';
import 'common_messages.dart';

import '../theme/pet_typography.dart';

import '../theme/pet_tokens.dart';

/// 地图上的"正在定位设备…"提示。
///
/// 触发设备定位后要等设备搜星/回落基站上报（实测 7~9 秒）才会有新位置，
/// 这里用最轻的静态样式给出反馈。刻意**不放无限动画的进度条**：
/// 既省电，也不会让 widget 测试里的 `pumpAndSettle` 永远收敛不了
/// （仓库里已有先例：无限 CircularProgressIndicator 会让页面测试超时）。
class MapLocatingChip extends StatelessWidget {
  const MapLocatingChip({
    super.key,
    this.label,
    this.messages = const CommonMessageCatalog.chinese(),
  });

  /// 展示文案；为空时用 [messages] 的通用「正在定位设备…」。
  final String? label;

  /// 通用文案来源；默认中文（既有调用方输出逐字不变）。
  final CommonMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xCC1F2933),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const ComicIcon(
              LucideIcons.locateFixed,
              size: 14,
              color: PetColors.onCoral,
            ),
            const SizedBox(width: 6),
            Text(
              label ?? messages.locatingDevice,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.onCoral,
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
