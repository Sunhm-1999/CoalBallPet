import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';

/// 地图能力开关关闭时，所有地图位置的统一占位（2026-11-24 地图开关）。
///
/// 为什么要有它：开关关闭时不能创建高德地图 SDK（否则仍会加载瓦片、调用地图服务），
/// 但地图页 / 地图卡片仍要占住原来的布局，不能让页面塌成空白或一直转「加载中」。
///
/// 尺寸策略：高度不足 96dp 的小地图卡只画图标（文字会挤压）；整页 / 大卡片同时
/// 画图标与「地图服务已关闭」。背景用 [PetColors.surfaceMuted]，与地图卡底色同一
/// 浅色系，不抢页面其它内容。
class MapUnavailablePlaceholder extends ConsumerWidget {
  const MapUnavailablePlaceholder({this.compact, super.key});

  /// 是否强制紧凑样式（只画图标）；为 null 时按可用高度自动判断。
  final bool? compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(commonMessagesProvider);
    return ColoredBox(
      color: PetColors.surfaceMuted,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact =
              compact ??
              (constraints.maxHeight.isFinite &&
                  constraints.maxHeight < PetSizes.mapUnavailableCompactHeight);
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.map,
                  size: isCompact
                      ? PetSizes.mapUnavailableIconCompact
                      : PetSizes.mapUnavailableIcon,
                  color: PetColors.textTertiary,
                ),
                if (!isCompact) ...[
                  const SizedBox(height: PetSpacing.s1),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PetSpacing.s4,
                    ),
                    child: Text(
                      messages.mapServiceDisabled,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
