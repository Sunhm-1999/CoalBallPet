import 'package:flutter/material.dart';

/// 「这棵子树现在在不在视口里」——**全工程唯一一份实现**（AGENTS §57）。
///
/// ## 它解决什么
///
/// 列表滑出视口但还在**预取区**里的条目仍然挂载：图片 / 动图解码、定时器、
/// `AnimationController` 全都在跑，只是不画（`RenderSliverList` 只布局、不绘制）。
/// 宠物卡的待机动图正是这一档：`PetAnimatedFramePause` 原来只能按 `TickerMode`
/// 与 App 前后台停，滚出视口那一段（首页 `scrollCacheExtent` 是 600dp，很长）
/// 停不下来——13~24fps 的整帧解码 + 逐帧热更新全白烧。
///
/// ## 怎么判
///
/// 从**子树的 render box** 取它当前的全局矩形，与屏幕矩形（`MediaQuery.sizeOf`）
/// 求交；向外放宽 [margin] 之后仍然不相交才算「看不见」。判据刻意偏向保守：
/// 贴边、被底栏或浮层盖住的一律继续算「看得见」（宁可多解几帧，也不要出现
/// 「明明看得见却停住」）。可见性变化**立刻**生效（恢复不延迟），真正停下来还要
/// 经过使用方各自的 settle 延时（见 `PetAnimatedFramePause.settleDelay`）。
///
/// ## 被 `AutomaticKeepAlive` 保活的条目（2026-11-24）
///
/// 条目被保活之后就不再参与绘制，框架会把它的 paint transform **整体置零**
/// （`RenderSliverMultiBoxAdaptor.applyPaintTransform` 里 `!paintsChild` 的分支；
/// `paintsChild` 对「进了 keep-alive 桶」的子项返回 false）。这时
/// `localToGlobal` 恒返回 `(0,0)`，按几何判会永远「看得见」——离屏解码就再也停
/// 不下来。所以这里先看变换是否退化（正规的平移/缩放矩阵 `m33` 恒为 1，置零后
/// 是 0），退化即**看不见**：那个条目确实一个像素都画不出来。
/// 注意这一档只覆盖「保活且已离开预取区」；还在预取区里的条目照旧走几何判定
/// （它们 `paintsChild` 仍为 true，变换是有效的）。
///
/// ## 滚动信号为什么取 `ScrollPosition` 而不是 `ScrollNotification`
///
/// `Notification` 只向上冒泡，条目自己是收不到外层滚动通知的；而
/// `Scrollable.maybeOf(context)?.position` 本身就是个 `Listenable`（`ViewportOffset`
/// 继承 `ChangeNotifier`），从子树里直接监听最省事，也天然只跟本条目所在的那一个
/// 滚动视图有关。
///
/// 逐帧回调里按位移**节流**（[measureThreshold] dp 才重算一次），算完只翻一个
/// [ValueNotifier]——不在滚动回调里 `setState`，也不重建任何页面。滚动停止时补算
/// 一次（`isScrollingNotifier` 落回 false 后排队到帧末），用的是这一帧布局后的
/// 几何。
///
/// ## 用法
///
/// ```dart
/// ViewportVisibility(child: 条目子树)
/// ```
///
/// 子树里（任意深度）的 `PetAnimatedFramePause` 会自动读到
/// [ViewportVisibilityScope]；没有这层包裹的地方行为与接入前逐字一致（一直算作
/// 看得见）。**注意**：`Scrollable.maybeOf` 取的是最近的祖先滚动视图，所以本组件
/// 要包在「竖向列表的条目」上（不要把条目内部再包一层横向滚动视图之后再包它）。
class ViewportVisibility extends StatefulWidget {
  const ViewportVisibility({
    required this.child,
    this.margin = defaultMargin,
    super.key,
  });

  /// 判定「看得见」时向屏幕外放宽的距离（逻辑像素）。
  ///
  /// 24dp 约等于一屏高度的 3%：滚动中测量到的矩形本身有一帧的滞后，这个宽度
  /// 足够把它盖住，又不会让真的看不见的条目继续解码太久。
  static const double defaultMargin = 24;

  /// 逐帧测量的位移节流：偏移变化不足这么多就不重算（逻辑像素）。
  static const double measureThreshold = 8;

  final Widget child;

  /// 见 [defaultMargin]。
  final double margin;

  @override
  State<ViewportVisibility> createState() => _ViewportVisibilityState();
}

class _ViewportVisibilityState extends State<ViewportVisibility> {
  /// 当前判定结果；初值「看得见」（首帧还没量，不能先停）。
  final ValueNotifier<bool> _visible = ValueNotifier<bool>(true);

  ScrollPosition? _position;
  Size? _screenSize;
  double? _lastMeasuredPixels;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleMeasure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screenSize = MediaQuery.maybeSizeOf(context);
    _attachToPosition(Scrollable.maybeOf(context)?.position);
    // 依赖变化（换滚动视图 / 屏幕尺寸变化 / 主题）之后几何可能已经变了。
    _scheduleMeasure();
  }

  @override
  void dispose() {
    _detachFromPosition();
    _visible.dispose();
    super.dispose();
  }

  void _attachToPosition(ScrollPosition? position) {
    if (identical(position, _position)) return;
    _detachFromPosition();
    _position = position;
    position?.addListener(_handleScrollOffset);
    position?.isScrollingNotifier.addListener(_handleScrollingChanged);
  }

  void _detachFromPosition() {
    final position = _position;
    if (position == null) return;
    position.removeListener(_handleScrollOffset);
    position.isScrollingNotifier.removeListener(_handleScrollingChanged);
    _position = null;
  }

  /// 滚动中的逐帧回调：按位移节流后才真的量一次。
  void _handleScrollOffset() {
    final position = _position;
    if (position == null || !position.hasPixels) return;
    final pixels = position.pixels;
    final last = _lastMeasuredPixels;
    if (last != null &&
        (pixels - last).abs() < ViewportVisibility.measureThreshold) {
      return;
    }
    _measure(pixels: pixels);
  }

  /// 滚动开始 / 停止：停止时补量一次（帧末几何是最终值）。
  void _handleScrollingChanged() {
    // `isScrollingNotifier` 是 `ScrollPosition` 上唯一一处「正在滚动」信号
    // （`ScrollActivity.isScrolling` 的对外投影）。
    if (_position?.isScrollingNotifier.value ?? false) return;
    _scheduleMeasure();
  }

  /// 排到帧末再量：这时本帧的布局已经完成，`localToGlobal` 拿到的是最终几何。
  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      _measure(
        pixels: _position?.hasPixels ?? false ? _position!.pixels : null,
      );
    });
  }

  void _measure({double? pixels}) {
    if (!mounted) return;
    // 先记下节流基准：无论这一次量没量得动，都以下一次位移为准重新计数。
    if (pixels != null) _lastMeasuredPixels = pixels;
    final box = context.findRenderObject();
    final screen = _screenSize;
    if (box is! RenderBox || !box.attached || !box.hasSize || screen == null) {
      return;
    }
    // 保活条目（`AutomaticKeepAlive`）离开预取区后不再参与绘制：框架把它的
    // paint transform 整体置零（见类注释），`localToGlobal` 于是恒为 `(0,0)`，
    // 再按矩形判就会永远「看得见」。正规的平移/缩放矩阵 `m33` 恒为 1，置零后是 0，
    // 以此判「这一帧根本没画它」⇒ 看不见。必须排在取矩形之前判。
    if (box.getTransformTo(null).entry(3, 3) == 0) {
      if (_visible.value) _visible.value = false;
      return;
    }
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (rect.isEmpty) {
      // 还没拿到尺寸（图还没布局出来 / 正在切换子层的空档）：按「看得见」处理。
      // 判据永远偏向「看得见」——停错了会让用户看到静止的宠物，而多解几帧的代价
      // 只是这一小段白花。
      if (!_visible.value) _visible.value = true;
      return;
    }
    final bounds = (Offset.zero & screen).inflate(widget.margin);
    final visible = rect.overlaps(bounds);
    if (_visible.value != visible) _visible.value = visible;
  }

  @override
  Widget build(BuildContext context) {
    return ViewportVisibilityScope(visible: _visible, child: widget.child);
  }
}

/// 把 [ViewportVisibility] 的判定结果向下提供（`InheritedNotifier`）。
///
/// 取值方在 `didChangeDependencies` 里读一次即可：判定翻转时本节点的通知会让
/// **依赖它的** State 重新走 `didChangeDependencies`（`InheritedNotifier` 的通知
/// 语义），不需要自己挂监听、也不需要 `setState`。
class ViewportVisibilityScope extends InheritedNotifier<ValueNotifier<bool>> {
  const ViewportVisibilityScope({
    required ValueNotifier<bool> visible,
    required super.child,
    super.key,
  }) : super(notifier: visible);

  /// 本子树当前是否在视口里；外层没有 [ViewportVisibility] 时返回 `null`
  /// （调用方按「看得见」处理，与接入本组件之前逐字一致）。
  static bool? maybeVisibleOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ViewportVisibilityScope>()
        ?.notifier
        ?.value;
  }
}
