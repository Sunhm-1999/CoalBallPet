import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../device/device_messages.dart';
import '../device/map_navigation.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'common_messages.dart';
import 'furball_toast.dart';
import 'pet_bottom_sheet_surface.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

/// 「选择导航地图」底部弹层：列出设备上已安装、可唤起路线规划的地图 App。
///
/// 运动健康页、模拟地图页与门店任务详情页共用同一份实现：点击任意一行即
/// `pop` 回所选 [MapNavigationOption]，由调用方交给
/// [MapNavigationService.open] 拉起第三方地图 App。项圈定位页的弹层是
/// 「先选中、再点开始导航」的两步交互，与这里的一次性选择不同构，保留独立实现。
class MapAppPickerSheet extends StatelessWidget {
  const MapAppPickerSheet({
    required this.options,
    this.title,
    this.optionKeyPrefix = 'map-app-option',
    this.messages = const CommonMessageCatalog.chinese(),
    this.deviceMessages = const DeviceMessageCatalog.chinese(),
    super.key,
  });

  /// 设备上可用的导航 App（[MapNavigationService.availableOptions] 结果）。
  final List<MapNavigationOption> options;

  /// 弹层标题（用户可见文案由调用方按语言目录传入）；为空时用
  /// [messages] 的通用「选择导航地图」。
  final String? title;

  /// 单个选项的 key 前缀，便于各页面测试定位。
  final String optionKeyPrefix;

  /// 通用文案来源；默认中文（既有调用方输出逐字不变）。
  final CommonMessageCatalog messages;

  /// 设备目录：只用来把 [MapNavigationOption.name] / `shortName`（中文**值**，
  /// 见 `map_navigation.dart`）映射成英文展示名。默认中文态，输出逐字不变。
  final DeviceMessageCatalog deviceMessages;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return PetBottomSheetSurface(
      padding: EdgeInsets.fromLTRB(18, 20, 18, 18 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题居中 + 右上角关闭（用户口径 2026-10-30：「选择导航地图的底部弹窗
          // 怎么没有右上角的叉号按钮，大小要统一的叉号哦」）——与分享设备等弹层
          // 同一套顶栏：左侧等宽占位 + 居中标题 + `PrototypeDialogCloseButton`
          // （40dp 槽位 / 视觉 34dp），标题真正居中、关闭键落在弹层右留白内。
          Row(
            children: [
              const SizedBox(width: PetSizes.controlSmall),
              Expanded(
                child: Text(
                  title ?? messages.mapPickerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.text,
                    // 底部弹窗居中标题统一档（用户口径 2026-10-30）。
                    fontSize: PetTextSize.pageTitle,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              PrototypeDialogCloseButton(
                key: const ValueKey('map-app-picker-close'),
                semanticLabel: messages.closeSemantic,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final option in options)
            GestureDetector(
              key: ValueKey('$optionKeyPrefix-${option.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(option),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    if (option.iconAsset != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          option.iconAsset!,
                          width: 30,
                          height: 30,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: option.color,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          deviceMessages.mapAppShortLabel(option.shortName),
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: PetColors.onCoral,
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        deviceMessages.mapAppNameLabel(option.name),
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.cardTitle,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.medium,
                        ),
                      ),
                    ),
                    const ComicIcon(
                      LucideIcons.chevronRight,
                      color: PetColors.textTertiary,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 「选择地图 App → 拉起第三方地图导航」完整交互（弹层 + 跳转 + 失败提示）。
///
/// 调用方只提供目的地坐标与两条失败文案（走各自的消息目录，AGENTS §27）：
/// - 没有任何可用地图 App 时提示 [unavailableMessage]；
/// - 用户选中后拉起失败时提示 [failedMessage]。
///
/// 返回是否成功拉起地图 App；用户取消选择、页面已卸载或唤起失败都返回 false。
Future<bool> launchExternalMapNavigation(
  BuildContext context, {
  required double latitude,
  required double longitude,
  required String destinationName,
  required String unavailableMessage,
  required String failedMessage,
  String? pickerTitle,
  String optionKeyPrefix = 'map-app-option',
  CommonMessageCatalog messages = const CommonMessageCatalog.chinese(),
  DeviceMessageCatalog deviceMessages = const DeviceMessageCatalog.chinese(),
  Key? sheetKey,
}) async {
  final options = await const MapNavigationService().availableOptions(
    latitude: latitude,
    longitude: longitude,
    destinationName: destinationName,
  );
  if (!context.mounted) return false;
  if (options.isEmpty) {
    showFurballToast(context, message: unavailableMessage);
    return false;
  }
  final selected = await showModalBottomSheet<MapNavigationOption>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => MapAppPickerSheet(
      key: sheetKey,
      options: options,
      title: pickerTitle,
      optionKeyPrefix: optionKeyPrefix,
      messages: messages,
      deviceMessages: deviceMessages,
    ),
  );
  if (selected == null || !context.mounted) return false;
  final opened = await const MapNavigationService().open(selected);
  if (!opened && context.mounted) {
    showFurballToast(context, message: failedMessage);
  }
  return opened;
}
