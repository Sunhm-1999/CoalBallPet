import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../network/network_reachability_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';
import 'pet_app_background.dart';
import 'pet_peek_card.dart';

import '../theme/pet_typography.dart';

/// 整页断网接管（用户口径 2026-11-02）：**手机没有网络时，当前页面只显示这张失败卡**
/// ——「萌宠探头」素材卡 + 「网络连接失败，请检查网络后重试」+ 珊瑚胶囊「重试」，
/// 页面自己的内容（货架失败卡、空态、占位读数……）一律不出现。
///
/// 为什么放在 `MaterialApp.builder` 这一层：那里包着整个 `Navigator`，一处接线就能
/// 覆盖全 App 所有页面与二级路由（含浮层），不必在每个页面各写一遍断网分支。
///
/// 判据来自接口层（见 `network_reachability_controller_notifier.dart`）：
/// 连接层失败即接管；恢复出口有两条——接管层自己按固定节律（每 4 秒）打公开连通性
/// 接口，**以及卡上那颗「重试」**（用户口径 2026-11-02 第四轮：接管页要能手动重试，
/// 不能只剩一句干等）。
class NetworkOfflineGate extends ConsumerStatefulWidget {
  const NetworkOfflineGate({required this.child, super.key});

  /// 正常页面（整个 Navigator）。断网时它仍留在树上（状态与滚动位置不丢），
  /// 只是被上面那层不透明的接管页盖住。
  final Widget child;

  @override
  ConsumerState<NetworkOfflineGate> createState() => _NetworkOfflineGateState();
}

class _NetworkOfflineGateState extends ConsumerState<NetworkOfflineGate>
    with WidgetsBindingObserver {
  /// 断网期间的探测节律：接管页上没有别的可点，恢复主要靠这里主动探。
  /// 4 秒是本工程既有的短轮询量级（支付结果轮询同一档），用户可感知的等待很短，
  /// 又不会把探测打成压测。
  static const Duration _probeInterval = Duration(seconds: 4);

  /// 单次探测超时：没网时请求会一直挂着，必须自己收口，否则下个节拍不会触发。
  static const Duration _probeTimeout = Duration(seconds: 6);

  /// 用户点「重试」后白圈的**最小可见时长**。
  ///
  /// 本地 DNS 失败 / 建连被拒常常几十毫秒就返回，白圈刚画出来就被收掉，读起来就是
  /// 「点了没反应」（用户口径 2026-10-20：「怎么点击的加载根本看不见呀」）。给一个下限，
  /// 让用户看得见它在试；真连上了页面会先切走，这等待不影响恢复。
  static const Duration _minRetryLoading = Duration(milliseconds: 700);

  Timer? _probeTimer;

  /// 只在**用户点「重试」**时打开的白圈：这一次探测结束后关掉。
  ///
  /// 用户口径 2026-10-20：「你点重试起码按钮转个圈然后继续重试呀，如果还没网络的话」
  /// ——点击要看得见在试；而定时探测（每 4 秒）与回前台探测都走后台，不动按钮外观
  /// （否则又回到「一直闪」）。
  bool _retryLoading = false;

  /// 当前在飞的那次探测：点击「重试」时若已有探测在飞，就等它结束，不叠第二条请求。
  Future<void>? _probeFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncProbeTimer(ref.read(networkReachabilityProvider).reachable);
    ref.listenManual<NetworkReachabilityState>(
      networkReachabilityProvider,
      (previous, next) => _syncProbeTimer(next.reachable),
    );
  }

  @override
  void dispose() {
    _probeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 回前台立刻探一次：用户很可能刚从「没信号的地方」回到有网环境，
    // 不必再等一个节拍。
    if (state == AppLifecycleState.resumed) {
      unawaited(_probe());
    }
  }

  /// 按可达性开关探测节拍：接管期间才轮询，正常渲染时一个定时器都不留。
  void _syncProbeTimer(bool reachable) {
    if (reachable) {
      _probeTimer?.cancel();
      _probeTimer = null;
      return;
    }
    _probeTimer ??= Timer.periodic(_probeInterval, (_) {
      unawaited(_probe());
    });
    // 刚进入断网态就先探一次，缩短「网络已恢复但页面还盖着」的窗口。
    unawaited(_probe());
  }

  /// 打一枪公开连通性接口（`POST /furball_home/public/ping`，无鉴权、无副作用）：
  /// 成功即认定网络已恢复并把页面还回去；失败保持接管。取消/超时同样按「还没通」
  /// 处理——探测的唯一目的是把页面还回去，任何不确定都不该提前还。
  ///
  /// 同一条探测不叠第二条：在飞时直接返回同一个 future。
  Future<void> _probe() {
    final inFlight = _probeFuture;
    if (inFlight != null) return inFlight;
    final future = _runProbe();
    _probeFuture = future;
    return future.whenComplete(() => _probeFuture = null);
  }

  /// 用户点「重试」：白圈立刻亮起，至少亮 [_minRetryLoading] 再收——本地失败太快时
  /// 否则根本看不见。没网就回到常态，可以继续再点。
  Future<void> _retryFromUser() async {
    if (!mounted) return;
    setState(() => _retryLoading = true);
    final watch = Stopwatch()..start();
    await _probe();
    final elapsed = watch.elapsed;
    if (elapsed < _minRetryLoading) {
      await Future<void>.delayed(_minRetryLoading - elapsed);
    }
    if (mounted) setState(() => _retryLoading = false);
  }

  Future<void> _runProbe() async {
    try {
      await ref.read(authApiProvider).ping(timeout: _probeTimeout);
      if (!mounted) return;
      ref.read(networkReachabilityProvider.notifier).reportReachable();
    } on Object {
      // 仍然连不上：保持整页接管，等下一个节拍或用户再点。
    }
  }

  @override
  Widget build(BuildContext context) {
    final reachable = ref.watch(
      networkReachabilityProvider.select((state) => state.reachable),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // 接管期间下层页面不吃手势（误触底栏 / 误点卡片都不该发生）——用
        // `IgnorePointer` 而不是给接管页套 `AbsorbPointer`：后者会把「重试」也一起
        // 吃掉（按钮是接管页自己的子树），那是用户口径第四轮明确要的出口。
        IgnorePointer(ignoring: !reachable, child: widget.child),
        if (!reachable)
          Positioned.fill(
            child: _NetworkOfflineStage(
              key: const ValueKey('network-offline-stage'),
              retryLoading: _retryLoading,
              onRetry: () => unawaited(_retryFromUser()),
            ),
          ),
      ],
    );
  }
}

/// 断网接管页本体：整屏不透明的画布底 + 居中一张素材卡。
///
/// 卡面语言 2026-10-20 起与登录页「请先同意用户协议和隐私协议」那张提示卡统一：
/// 「萌宠探头」奶油卡素材当整张卡（[PetPeekCard]），文案与珊瑚胶囊「重试」摆进
/// 卡面空白区。用户口径 2026-11-02 第四轮：接管页原来只有一行裸文字，观感不对，
/// 要按福利中心那张失败卡的样子给（重试按钮同时兼作手动出口：点一下转白圈重试一次，
/// 没网就恢复原状、可以再点——见用户口径 2026-10-20「你点重试起码按钮转个圈然后继续重试」；
/// 后台的定时探测不动按钮外观，所以不会一直闪）。
///
/// 原先那枚 46dp 的 wifi 断线图标已撤掉（素材卡本身就是画面）。
class _NetworkOfflineStage extends ConsumerWidget {
  const _NetworkOfflineStage({
    required this.retryLoading,
    required this.onRetry,
    super.key,
  });

  /// 用户刚点过「重试」、这次探测还没结束：按钮显示白圈（几何不变，见
  /// `PetPrimaryActionButton.loading`）。
  ///
  /// 只有用户点击会打开它；定时探测（每 4 秒）与回前台探测都不碰，所以不会闪。
  final bool retryLoading;

  /// 「重试」：点一下转圈重试一次；没网就恢复成常态，可以再点。
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final common = ref.watch(commonMessagesProvider);
    final padding = MediaQuery.paddingOf(context);
    return DecoratedBox(
      // 整屏不透明的画布底：接管页把下层页面整块盖住（下层另有 `IgnorePointer`）。
      decoration: const BoxDecoration(color: PetColors.canvas),
      child: Stack(
        children: [
          // 与其它整页一致用 App 极光底：换页/返回时露出的底色不变，
          // 不会在断网瞬间闪出一块纯色。
          const Positioned.fill(child: PetAppBackground()),
          Center(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                padding.top + 24,
                20,
                padding.bottom + 24,
              ),
              child: ConstrainedBox(
                // 与登录页「请先同意用户协议和隐私协议」那张卡同宽（同一个素材模板）。
                constraints: const BoxConstraints(
                  maxWidth: _OfflineCardStyle.cardWidth,
                ),
                child: PetPeekCard(
                  cardKey: const ValueKey('network-offline-card'),
                  // 用户口径 2026-10-20：「网络连接失败的提示弹窗的样式不对，使用跟登录时的，
                  // 未勾选弹窗的那个提醒卡片图片」——卡面换成「萌宠探头」奶油卡模板素材
                  // （与 `AuthTermsPromptDialog` 同一张图，几何共用 `PetPeekCard`）；
                  // 原先那枚 46dp 的 wifi 断线图标撤掉，卡面本身就是画面。
                  artAsset: PetAssets.authTermsCardArt,
                  // 用户口径 2026-10-20：「文案太靠卡片的左右边缘了」——左右内缩从共享默认的
                  // 0.135 加到 0.175，文案两侧离卡面边多出约 14dp。
                  contentInsetX: 0.175,
                  content: Text(
                    common.networkUnavailableMessage,
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: _OfflineCardStyle.message,
                  ),
                  // 外面这层 `Row`（min）给按钮**无界主轴**：玻璃面片里是 `Center`，
                  // 有界宽度下它会撑满可用宽度（与同族失败卡同一处理）。
                  footer: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PetPrimaryActionButton(
                        key: const ValueKey('network-offline-retry'),
                        label: common.retryLabel,
                        // 点完到探测结束之间转白圈；`loading` 期间按钮自己会挡住点击，
                        // 所以不会叠请求（与 [_probe] 的在飞守卫是同一件事的两道保险）。
                        loading: retryLoading,
                        onTap: onRetry,
                        height: _OfflineCardStyle.actionHeight,
                        radius: PetRadius.control,
                        fontSize: _OfflineCardStyle.actionFontSize,
                        contentPadding: _OfflineCardStyle.actionPadding,
                        semanticLabel: common.retryLabel,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 断网接管卡的字面与行动按钮（只服务这张整屏接管卡）。
///
/// 2026-10-20 起卡面不再是自绘的暖白卡，而是与登录页「请先同意用户协议和隐私协议」
/// 共用的「萌宠探头」素材卡（见 [PetPeekCard]）——图标、卡内留白、图标 / 按钮间距
/// 都交给素材与共享几何，这里只留文案样式、卡片宽度与那颗胶囊。
abstract final class _OfflineCardStyle {
  /// 卡片宽度：与 `AuthTermsPromptDialog` 的素材卡同档（同一个模板，宽度一致才像同一张卡）。
  static const cardWidth = 360.0;

  /// 失败原因：正文档 + 加粗居中。
  ///
  /// **`decoration` 必须显式写成 `none`**：接管页挂在 `MaterialApp.builder` 这一层
  /// （包着整个 `Navigator`，头顶没有 `Material`），于是继承 `MaterialApp` 的兜底
  /// `DefaultTextStyle`（`_errorTextStyle`：纯黄 `#FFFF00` + `TextDecorationStyle.double`）。
  /// `Text` 会把自己那份 style 并在继承来的样式上，只给颜色/字号/字重是压不掉的
  /// ——**文案下面会漏出两条黄线**（用户 2026-10-14 反馈，就是这张卡的截图）。
  /// 这里钉死，接管页不再依赖祖先补 `Material`（同类修复见 `PetPrimaryActionButton`、
  /// `session_expired_dialog`；回归用例在 `test/widgets/network_offline_gate_test.dart`）。
  static const message = TextStyle(
    color: PetColors.textSecondary,
    fontSize: PetTextSize.body,
    height: PetTextHeight.title,
    fontWeight: PetTextWeight.heavy,
    decoration: TextDecoration.none,
  );

  /// 「重试」珊瑚胶囊：大号控件档（接管期间整屏唯一的点击目标，触控区给足）。
  static const actionHeight = PetSizes.controlLarge;
  static const actionFontSize = PetType.body;
  static const actionPadding = EdgeInsets.symmetric(horizontal: PetSpacing.s6);
}
