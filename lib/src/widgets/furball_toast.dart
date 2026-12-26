import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';

import '../theme/pet_typography.dart';

/// 全局居中卡通 toast 的展示变体。
enum FurballToastVariant {
  /// 常规提示：暖白卡片 + 珊瑚爪印图标。
  normal,

  /// 错误提示：暖白卡片 + 珊瑚错误图标，用于失败/校验类提示。
  error,
}

/// toast 的归属范围。
enum FurballToastOwnership {
  /// 默认：跟随当前路由/页内 surface，surface 一换就收起。
  route,

  /// 明确允许跨路由的全局完成提示（目前只有「退出登录 / 注销」这类既有口径）。
  /// 新代码不要默认使用；优先让目标页用 inline 状态承接。
  app,
}

/// 已经插入 Overlay、但尚未移除的 toast 条目（正常最多 1 条）。
///
/// 这里必须记录条目本身，不能用 `OverlayEntry.mounted` 判断“是否还在屏幕上”：
/// `mounted` 只有在 Overlay 构建过该条目之后才为 true。同一帧内先后两次
/// `showFurballToast`（例如两次爱心点赞的服务端结论在同一帧返回）时，第一条
/// 条目还没被构建就已被第二条顶掉——若此时按 `mounted` 跳过 `remove()`，它不
/// 会被任何后续 `hideFurballToast()` 清掉，会永久留在 Overlay 上（表现为
/// 「爱心升级 · LvN · 阶段」这类 toast 文案一直挂在宠物卡上不消失，无法点击
/// 关闭，只能重启 App）。
///
/// 2026-12-03 起每条 toast 还记录它的**归属**（当前路由 + 页内 surface）；
/// 路由/页面层级一变就只收该归属下的条目，避免 toast 跨页盖住下一页（用户
/// 反馈的解绑成功 toast 盖住设备页空态即属此类）。
final Set<_LiveToast> _liveToasts = <_LiveToast>{};

/// 立即移除当前正在展示的全局 toast（无 toast 时为空操作）。
void hideFurballToast() {
  _hideToastsWhere((_) => true);
}

/// 按归属筛选收起；只移除确实记录在案的条目，避免同一 entry 被 remove 两次。
void _hideToastsWhere(bool Function(_LiveToast toast) test) {
  if (_liveToasts.isEmpty) return;
  final doomed = _liveToasts.where(test).toList(growable: false);
  if (doomed.isEmpty) return;
  _liveToasts.removeWhere(doomed.contains);
  for (final toast in doomed) {
    toast.entry.remove();
  }
}

/// 页内次级面（设备详情/设置、我的页 surface、福利中心 layer 等）的 toast 作用域。
///
/// 路由切换由 [FurballToastRouteObserver] 统一收口；不是路由的页内层级切换则靠
/// 这一层：作用域 dispose（或被置为 inactive）时，它名下已插入的 toast 一起收起。
/// 这样「设置页弹完 toast 立刻回列表」不会再让 toast 留到列表页。
class FurballToastScope extends StatefulWidget {
  const FurballToastScope({required this.child, this.active = true, super.key});

  final Widget child;

  /// 作用域当前是否可见。主 Tab 这类常驻页面可随选中态切换；为 false 时新的
  /// toast 不会插入，已有的也会立即收起。
  final bool active;

  /// 取最近的 toast 作用域；没有则返回 null（按当前路由归属处理）。
  static FurballToastScopeController? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<_FurballToastScopeInherited>()
        ?.controller;
  }

  @override
  State<FurballToastScope> createState() => _FurballToastScopeState();
}

/// [FurballToastScope] 的运行时句柄：记录 active 并负责收起自己名下的条目。
class FurballToastScopeController {
  FurballToastScopeController({required this.active});

  bool active;

  void _dismissOwnedToasts() {
    _hideToastsWhere((toast) => identical(toast.scope, this));
  }
}

class _FurballToastScopeState extends State<FurballToastScope> {
  late final FurballToastScopeController _controller =
      FurballToastScopeController(active: widget.active);

  @override
  void didUpdateWidget(covariant FurballToastScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    _controller.active = widget.active;
    if (!widget.active) _controller._dismissOwnedToasts();
  }

  @override
  void dispose() {
    _controller.active = false;
    _controller._dismissOwnedToasts();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FurballToastScopeInherited(
      controller: _controller,
      child: widget.child,
    );
  }
}

class _FurballToastScopeInherited extends InheritedWidget {
  const _FurballToastScopeInherited({
    required this.controller,
    required super.child,
  });

  final FurballToastScopeController controller;

  @override
  bool updateShouldNotify(_FurballToastScopeInherited oldWidget) {
    return oldWidget.controller != controller;
  }
}

/// 路由切换时收起旧页面的 toast；挂在 `MaterialApp.navigatorObservers`。
///
/// 规则：路由一换（push / pop / replace / remove），只保留归属当前最上层路由的
/// 条目。这样：
/// - 在设置页弹 toast 后立刻 pop，toast 不会跟到设备列表；
/// - 打开 dialog / bottom sheet 时，下层页面残留的 toast 不会盖在新 surface 上；
/// - `await Navigator.push(...)` 返回**之后**才弹的 toast（添加设备、创建宠物、
///   签到页绑定体验卡）归属发起页，仍会正常显示。
final class FurballToastRouteObserver extends NavigatorObserver {
  FurballToastRouteObserver({this.onRouteChanged});

  /// 路由变化后的额外收口（例如根 ScaffoldMessenger 上的 SnackBar）。
  final VoidCallback? onRouteChanged;

  void _dismissToastsNotOwnedBy(Route<dynamic>? currentRoute) {
    _hideToastsWhere(
      (toast) =>
          toast.ownership == FurballToastOwnership.route &&
          toast.route != null &&
          !identical(toast.route, currentRoute),
    );
    onRouteChanged?.call();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _dismissToastsNotOwnedBy(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _dismissToastsNotOwnedBy(previousRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _dismissToastsNotOwnedBy(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _dismissToastsNotOwnedBy(newRoute);
  }
}

/// 在全局 Overlay 上居中弹出卡通风格 toast（毛球爪印暖风卡片）。
///
/// 与安全围栏点位上限提示同款 UI：暖白圆角卡片、浅棕描边、暖棕柔影与
/// 珊瑚爪印图标。重复调用会先移除上一条（含同帧内尚未构建的那条），避免
/// 多条堆叠或残留；默认 1800ms 后自动消失，[duration] 可按场景覆盖。
///
/// 归属规则（2026-12-03）：
/// - 当前路由已不是栈顶（被 dialog / 新页面盖住）时不弹；
/// - 最近的 [FurballToastScope] 不可见时不弹；
/// - 路由/作用域变化时，已插入的旧 toast 由 observer / scope 自动收起。
void showFurballToast(
  BuildContext context, {
  required String message,
  FurballToastVariant variant = FurballToastVariant.normal,
  Duration duration = const Duration(milliseconds: 1800),
  FurballToastOwnership ownership = FurballToastOwnership.route,
}) {
  if (!context.mounted) return;
  final route = ModalRoute.of(context);
  final scope = ownership == FurballToastOwnership.route
      ? FurballToastScope.maybeOf(context)
      : null;
  if (ownership == FurballToastOwnership.route) {
    // 主 Tab 常驻在同一个 PageView 里：切走的 Tab 只是 TickerMode=false，
    // 它上面的 provider listener 迟到触发时不能再把 toast 弹到当前 Tab 上。
    if (!TickerMode.valuesOf(context).enabled) return;
    if (route != null && !route.isCurrent) return;
    if (scope != null && !scope.active) return;
  }
  hideFurballToast();

  final overlay = Overlay.of(context, rootOverlay: true);
  late final _LiveToast liveToast;
  final entry = OverlayEntry(
    builder: (context) => _FurballToastEntry(
      message: message,
      variant: variant,
      duration: duration,
      onDismiss: hideFurballToast,
    ),
  );
  liveToast = _LiveToast(
    entry: entry,
    route: route,
    scope: scope,
    ownership: ownership,
  );
  // 插入成功后再登记：`hideFurballToast` 只对已插入 Overlay 的条目调用
  // `remove()`（同一 entry 只能 remove 一次），插入失败时不留脏引用。
  overlay.insert(entry);
  _liveToasts.add(liveToast);
}

/// 一条已插入 Overlay 的 toast 及其归属。
final class _LiveToast {
  const _LiveToast({
    required this.entry,
    required this.route,
    required this.scope,
    required this.ownership,
  });

  final OverlayEntry entry;
  final ModalRoute<dynamic>? route;
  final FurballToastScopeController? scope;
  final FurballToastOwnership ownership;
}

/// OverlayEntry 内部的 toast 内容；自动消失计时器随本组件生命周期管理，
/// 页面/Overlay 被销毁时同步取消，避免运行时与测试遗留挂起定时器。
class _FurballToastEntry extends StatefulWidget {
  const _FurballToastEntry({
    required this.message,
    required this.variant,
    required this.duration,
    required this.onDismiss,
  });

  final String message;
  final FurballToastVariant variant;
  final Duration duration;
  final VoidCallback onDismiss;

  @override
  State<_FurballToastEntry> createState() => _FurballToastEntryState();
}

class _FurballToastEntryState extends State<_FurballToastEntry> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onDismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: IgnorePointer(
            child: Semantics(
              liveRegion: true,
              container: true,
              label: widget.message,
              child: ExcludeSemantics(
                child: FurballToastCard(
                  message: widget.message,
                  variant: widget.variant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 全局卡通 toast 的卡片本体（暖白圆角 + 暖棕柔影 + 珊瑚爪印图标）。
///
/// 抽成公开组件是为了让出图目标与同族提示直接复用它，而不是各自再写一份卡片
/// 装饰（AGENTS §56）。
///
/// 用户口径 2026-10-12：这类提示框（「昵称已更新」/「已退出登录」…）**去掉描边** ——
/// 原先那圈 `toastBorder` 浅棕描边在真机上看起来就是一条黑边；去掉后只靠柔影把卡片
/// 从背景里托起来。颜色、圆角、阴影、内边距、字号一行未动。
class FurballToastCard extends StatelessWidget {
  const FurballToastCard({
    required this.message,
    this.variant = FurballToastVariant.normal,
    super.key,
  });

  final String message;
  final FurballToastVariant variant;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 280),
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: PetColors.toastSurface,
        borderRadius: BorderRadius.circular(PetRadius.toast),
        boxShadow: const [
          BoxShadow(
            color: PetColors.toastShadow,
            offset: Offset(0, 10),
            blurRadius: 24,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ComicIcon(
            variant == FurballToastVariant.error
                ? LucideIcons.circleAlert
                : LucideIcons.pawPrint,
            size: 17,
            color: PetColors.toastIcon,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.toastText,
                fontSize: PetTextSize.label,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
