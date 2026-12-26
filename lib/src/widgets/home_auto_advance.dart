import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/navigation_providers.dart';

/// 首页卡片动效门控：系统「减少动态效果」、App 退后台、或主 Tab 不在
/// 「毛球小屋」时，卡片内的自动动效一律不推进（轮播 / 打字机 / 星点 / 漂浮共用）。
///
/// 退后台的口径是「**已经确定不在前台**」：`lifecycleState` 在引擎送出第一条生命
/// 周期消息之前是 `null`（`SchedulerBinding._lifecycleState` 的初值），这一小段
/// 不能当成「退后台」——否则 App 冷启动的第一帧里所有卡片动效都会不动，要等生命
/// 周期消息到了才起来。切到别的 App 时的 `inactive` 档**算**不可见：那正是系统过渡
/// 动画要和本页抢资源的那一段（用户口径「从毛球小屋切到其它 App 时明显卡顿」）。
bool homeCardMotionEnabled(BuildContext context, WidgetRef ref) {
  if (MediaQuery.disableAnimationsOf(context)) return false;
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
    return false;
  }
  return ref.read(selectedTabProvider) == 0;
}

/// [HomeAutoAdvance] 的**外部句柄**：给「自动播放 + 用户也能自己翻」的卡用。
///
/// 用户手动翻到某一帧之后调 [restart]，把节拍重置成「从现在起再等一个完整间隔」——
/// 否则用户刚翻到的那一帧可能零点几秒后就被自动翻走（与福利中心橱窗 `_select`
/// 里那句「重开定时器」同口径）。不传句柄的调用方行为与改造前完全一致。
class HomeAutoAdvanceHandle {
  _HomeAutoAdvanceState? _state;

  /// 重置节拍：下一拍从此刻起算一个完整 [HomeAutoAdvance.interval]。
  ///
  /// 尚未挂载（或已经 dispose）时是空操作。
  void restart() => _state?._restartTimer();

  void _attach(_HomeAutoAdvanceState state) => _state = state;

  void _detach(_HomeAutoAdvanceState state) {
    if (identical(_state, state)) _state = null;
  }
}

/// 首页卡片「自动推进」节拍器：默认 4.8s 推进一步，把当前索引交给 [builder]。
///
/// 收敛来源（`AGENTS.md` 第 56/58 条）：原「快乐时光」卡私有轮播
/// （[PhotoBackdropCarousel]）与「签到 / 问问」卡的文案轮播是同一套节拍与门控，
/// 抽成单一实现，避免两处各写一份定时器：
/// - 尊重系统「减少动态效果」：不自动推进；
/// - App 退到后台不推进（不可见无意义），回前台按原节律继续；
/// - 主 Tab 外壳下只有「毛球小屋」可见这些卡，切到其它 Tab（PageView 保活）
///   时不推进；独立路由 / 预览默认 Tab 0。
///
/// 两种用法（同一份节拍与门控）：
/// - **自渲染**（默认）：不传 [onAdvance]，由 [builder] 按当前索引渲染整块内容；
/// - **自驱动**：传 [onAdvance]，节拍只把「该走下一帧了」通知给调用方——它自己
///   持有控制器（如 `PageController`）与当前帧，例如「陪你玩个够」卡既是自动轮播、
///   又要支持手动滑动，见 `home_care_entry_card.dart`。
class HomeAutoAdvance extends ConsumerStatefulWidget {
  const HomeAutoAdvance({
    required this.length,
    required this.builder,
    this.interval = const Duration(milliseconds: 4800),
    this.onAdvance,
    this.handle,
    super.key,
  }) : assert(length > 0, 'HomeAutoAdvance 至少要有一帧');

  /// 步数；小于 2 时不会自动推进。
  final int length;

  /// 推进间隔。
  final Duration interval;

  /// 渲染当前步；[reduceMotion] 与过渡时长同源。
  final Widget Function(BuildContext context, int index, bool reduceMotion)
  builder;

  /// 这一拍由调用方自己驱动（可选）。
  ///
  /// 传了它就**不再自增相位、也不再 `setState`**：调用方通常自己有控制器与
  /// 「当前帧」，由它自己前进、自己渲染，[builder] 只需要返回内容本体（它给的
  /// `index` 可以忽略）。其余语义一概不变：仍是 [interval] 一拍、仍由本组件负责
  /// 三道门控；**并且只在子树可见时才回调**（被不透明路由盖住时不推进——这类
  /// 调用方的帧是自己维护的，「回来接着看」比「回来发现跳了好几帧」更合口径）。
  final VoidCallback? onAdvance;

  /// 外部句柄（可选）：手动接管后重置节拍，见 [HomeAutoAdvanceHandle]。
  final HomeAutoAdvanceHandle? handle;

  @override
  ConsumerState<HomeAutoAdvance> createState() => _HomeAutoAdvanceState();
}

class _HomeAutoAdvanceState extends ConsumerState<HomeAutoAdvance> {
  Timer? _timer;
  int _index = 0;

  /// 本子树是否处于「可动」状态（框架 `TickerMode` 的 `enabled`）。
  ///
  /// 顶层是**不透明**路由时，`Overlay` 会把下面这条 entry 的 `TickerMode` 关掉
  /// （SDK `overlay.dart`：顶层不透明 entry 之下的 entry `tickerEnabled: false`），
  /// 而入场动画**走完**才置 `opaque`（SDK `routes.dart` 的 `_handleStatusChanged`）；
  /// 底部弹层这类非不透明浮层则不会关。所以这个信号正好等于「这棵卡片子树是不是
  /// 真的看不见」——比「本路由是否 current」准确（后者会把半透明浮层下的卡片也算成
  /// 不可见，那会让用户看着卡片却停止推进）。
  bool _tickersEnabled = true;

  ValueListenable<TickerModeData>? _tickerMode;

  @override
  void initState() {
    super.initState();
    widget.handle?._attach(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 用 `getValuesNotifier`（**不**建立依赖）：被盖住/恢复不会走
    // `didChangeDependencies` ⇒ 节拍不被重启、相位不平移，既有节拍语义不变。
    final listenable = TickerMode.getValuesNotifier(context);
    if (!identical(listenable, _tickerMode)) {
      _tickerMode?.removeListener(_handleTickerModeChanged);
      _tickerMode = listenable;
      listenable.addListener(_handleTickerModeChanged);
      _tickersEnabled = listenable.value.enabled;
    }
    _restartTimer();
  }

  /// 由「被不透明路由盖住」恢复可见的那一刻：补一帧，把盖住期间积攒的相位
  /// 立刻呈现出来（相位本身一直在推进，见 [_tick]）。
  void _handleTickerModeChanged() {
    final enabled = _tickerMode?.value.enabled ?? true;
    if (enabled == _tickersEnabled) return;
    _tickersEnabled = enabled;
    if (!enabled || !mounted) return;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant HomeAutoAdvance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.handle, widget.handle)) {
      oldWidget.handle?._detach(this);
      widget.handle?._attach(this);
      _restartTimer();
    }
    if (oldWidget.length != widget.length ||
        oldWidget.interval != widget.interval) {
      _index = 0;
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    if (widget.length < 2) return;
    if (!homeCardMotionEnabled(context, ref)) return;
    _timer = Timer.periodic(widget.interval, (_) => _tick());
  }

  /// 一拍（§4.2 / TEST-03）：
  /// - 门控不过（减少动效 / 退后台 / 主 Tab 不在毛球小屋）⇒ **不推进**（保持既有语义）；
  /// - 通过、但本子树被不透明路由盖住 ⇒ **只推进相位、不 `setState`**：
  ///   既不再每拍重建整棵卡片子树（宫格顶那只 12fps 的小狗原先一直在后台重建），
  ///   恢复后相位又与「一直可见」完全一致（简单 `return` 会把相位冻住，返回时
  ///   看到的帧位置与一直显示不同）；
  /// - 可见 ⇒ 正常 `setState`。
  ///
  /// 传了 [HomeAutoAdvance.onAdvance] 的调用方自己维护帧：可见时把这一拍交给它，
  /// 被盖住时连它也不叫（见该参数注释）。
  void _tick() {
    if (!mounted) return;
    if (!homeCardMotionEnabled(context, ref)) return;
    final onAdvance = widget.onAdvance;
    if (onAdvance != null) {
      if (!_tickersEnabled) return;
      onAdvance();
      return;
    }
    final next = (_index + 1) % widget.length;
    if (!_tickersEnabled) {
      _index = next;
      return;
    }
    setState(() => _index = next);
  }

  @override
  void dispose() {
    widget.handle?._detach(this);
    _timer?.cancel();
    _tickerMode?.removeListener(_handleTickerModeChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      _index % widget.length,
      MediaQuery.disableAnimationsOf(context),
    );
  }
}
