import 'package:flutter/widgets.dart';

import '../theme/pet_tokens.dart';

/// App 根部（`MaterialApp.builder`）使用的 `MediaQuery` 覆盖。
///
/// 两件事：
/// 1. 文字缩放 = 平台缩放 × [PetType.appScale]（既有行为，保持不变）。
/// 2. `supportsShowingSystemContextMenu` 强制为 `false`：iOS 16+ 上 Flutter 会把
///    `TextField` / `TextFormField` / `CupertinoTextField` / `SearchAnchor` 的长按
///    选择菜单交给 **iOS 系统原生菜单**渲染（见 `material/text_field.dart` 的
///    `_defaultContextMenuBuilder` → `SystemContextMenu`），而系统菜单的
///    「全选 / 拷贝 / 粘贴」标题**只认 iOS 系统语言**——Flutter 传给平台的只有动作
///    类型，连标题都不传（`IOSSystemContextMenuItemCopy.title` 恒为 null），App 无从
///    干预。于是「系统英文 + App 中文」时用户在输入框长按看到的就是
///    Select All / Paste / Cut（用户 2026-10-12 反馈，登录注册页）。
///
/// 关掉该开关后，所有输入框退回 Flutter 自绘的
/// `AdaptiveTextSelectionToolbar`，按钮文案取自 `CupertinoLocalizations` /
/// `MaterialLocalizations`，即跟随 `MaterialApp.locale`（App 语言），中英文都不再串味。
MediaQueryData petAppMediaQueryData(BuildContext context) {
  final mediaQuery = MediaQuery.of(context);
  final platformScale = mediaQuery.textScaler.scale(16) / 16;
  return mediaQuery.copyWith(
    textScaler: TextScaler.linear(platformScale * PetType.appScale),
    supportsShowingSystemContextMenu: false,
  );
}
