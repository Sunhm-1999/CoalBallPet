import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../activity/app_settings_launcher.dart';
import '../app/providers/app_providers.dart';
import '../device/ble_device_scanner.dart';
import '../device/ble_permissions.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_action_button.dart';
import 'device_add_flow_painters.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddBluetoothPanel extends ConsumerWidget {
  const DeviceAddBluetoothPanel({
    required this.floatAnimation,
    required this.pulseAnimation,
    required this.scanning,
    required this.candidates,
    required this.failure,
    required this.onRetry,
    required this.onSelect,
    super.key,
  });

  final Animation<double> floatAnimation;
  final Animation<double> pulseAnimation;
  final bool scanning;
  final List<DeviceAddBleCandidate> candidates;
  final BleScannerFailure? failure;
  final VoidCallback onRetry;
  final ValueChanged<DeviceAddBleCandidate> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final failure = this.failure;
    // 毛球位置**保持原样**（毛球区 236dp、毛球居中于 18~198 那块，即 60~156），
    // 内容从毛球下沿 12dp 处起排（用户口径 2026-11-20：「你咋把毛小球的位置改变了，
    // 不要动，恢复」+「提示和去开启按钮离毛小球那么远」）。
    return Stack(
      key: const ValueKey('device-add-bluetooth-panel'),
      children: [
        Positioned(left: 0, right: 0, top: 18, height: 180, child: _orb()),
        Positioned(
          left: 0,
          right: 0,
          // 毛球下沿 156 + 12dp。
          top: 168,
          bottom: 0,
          child: failure != null
              ? DeviceAddBluetoothErrorCard(failure: failure, onRetry: onRetry)
              : candidates.isNotEmpty
              ? Column(
                  children: [
                    // 设备列表模块整体再往下让 40dp（用户口径 2026-11-20：「发现附近
                    // 设备的设备列表模块要下移」）。
                    const SizedBox(height: 40),
                    // 候选列表左上角的小标题（用户口径 2026-11-20：「设备列表」）。
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          messages.addFlowCandidateListTitle,
                          textScaler: deviceAddTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.cardTitle,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: DeviceAddBluetoothCandidateList(
                        candidates: candidates,
                        onSelect: onSelect,
                      ),
                    ),
                  ],
                )
              : !scanning
              ? Align(
                  alignment: Alignment.topCenter,
                  child: Text(
                    messages.addFlowNoBleDeviceLabel,
                    textAlign: TextAlign.center,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.textWarmMuted,
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      messages.addFlowSearchingLabel,
                      textScaler: deviceAddTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      messages.addFlowKeepPoweredHint,
                      textScaler: deviceAddTextScaler,
                      style: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// 毛球：固定 96 方形（脉冲时环另给 140 方框），外面再套 `Center` 保证在
  /// 「满宽 × 固定高」这类紧约束里也不会被拉伸变形。
  Widget _orb() {
    return AnimatedBuilder(
      animation: Listenable.merge([floatAnimation, pulseAnimation]),
      builder: (context, _) {
        final bob = -5 * Curves.easeInOut.transform(floatAnimation.value);
        const orb = SizedBox.square(
          dimension: 96,
          child: MaoqiuButlerOrb(size: 96),
        );
        final content = scanning
            ? SizedBox.square(
                dimension: 140,
                child: CustomPaint(
                  painter: DeviceAddBluetoothRingsPainter(
                    progress: pulseAnimation.value,
                    active: true,
                  ),
                  child: const Center(child: orb),
                ),
              )
            : orb;
        return Transform.translate(
          offset: Offset(0, bob),
          child: Center(child: content),
        );
      },
    );
  }
}

/// 蓝牙扫描起不来的失败卡（新人绑定向导与「添加设备」主链路共用同一张）。
///
/// 「蓝牙未开」这一态按用户口径 2026-10-13 改造：「没打开蓝牙的发现附近设备页面的
/// 提示不对，应该提示需要在右上角下滑到控制中心打开蓝牙，且应该没有重新搜索的
/// 按钮」——
/// - 文案换成控制中心指引（[DeviceMessageCatalog.bleOffLabel]）；
/// - **不摆**「重新搜索」：蓝牙都没开，点了也扫不到；改成**回前台自动重扫**——
///   用户照提示在控制中心开好蓝牙、切回 App（`AppLifecycleState.resumed`）时本卡
///   自动重起一次扫描，不需要按钮，也不会停在失败提示上；
/// - 其它失败原因（无权限 / 设备不支持 / 蓝牙暂时不可用 / 搜索失败）保持原样：
///   文案分支不变、仍给「重新搜索」，这些态的重试有效且与「用户离开 App 去开开关」
///   无关，自动重扫反而会打扰用户。
class DeviceAddBluetoothErrorCard extends ConsumerStatefulWidget {
  const DeviceAddBluetoothErrorCard({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final BleScannerFailure failure;
  final VoidCallback onRetry;

  @override
  ConsumerState<DeviceAddBluetoothErrorCard> createState() =>
      _DeviceAddBluetoothErrorCardState();
}

/// 权限被拒时缺的具体项（决定失败卡文案与「去开启」落点）。
enum _BlePermissionHint {
  bothMissing,
  bluetoothOnly,
  locationOnly,
  locationServiceOff,
}

class _DeviceAddBluetoothErrorCardState
    extends ConsumerState<DeviceAddBluetoothErrorCard>
    with WidgetsBindingObserver {
  /// 权限被拒时查到的具体缺项；null ＋ [_permissionResolved] 为 true ＝ 两项其实都开着。
  _BlePermissionHint? _permissionHint;

  /// 是否已经查过一轮权限状态（用于区分「查询中」与「都开着」）。
  bool _permissionResolved = false;

  @override
  void initState() {
    super.initState();
    // 本卡只在扫描失败期间存在，观察者跟着它的生命周期走：失败态消失（扫到设备 /
    // 切走流程）即摘掉，不会有页面级的常驻监听。
    WidgetsBinding.instance.addObserver(this);
    if (widget.failure == BleScannerFailure.permissionDenied) {
      unawaited(_resolvePermissionHint());
    }
  }

  /// 查「缺哪一项」：原生通道给附近设备 / 位置信息两项授权状态；只有
  /// `locationRequired`（Android 11 及以下）才用 geolocator 补一次「定位服务总开关」
  /// （权限都给了但开关关着，旧系统的 BLE 扫描照样扫不到）。Android 12+ 与 iOS
  /// 的扫描不依赖定位，这两个判断都不参与结论。
  Future<void> _resolvePermissionHint() async {
    final status = await const BlePermissionChannel().check();
    var locationServiceEnabled = true;
    if (status != null && status.locationRequired) {
      try {
        locationServiceEnabled = await Geolocator.isLocationServiceEnabled();
      } on Object {
        // 桌面 / 通道不可用：按「已开启」处理，不误报定位服务问题。
      }
    }
    if (!mounted) return;
    final hint = status == null
        ? _BlePermissionHint.bothMissing
        : switch ((
            status.bluetooth,
            status.locationRequired && !status.location,
          )) {
            (false, true) => _BlePermissionHint.bothMissing,
            (false, false) => _BlePermissionHint.bluetoothOnly,
            (true, true) => _BlePermissionHint.locationOnly,
            (true, false) =>
              locationServiceEnabled
                  ? null
                  : _BlePermissionHint.locationServiceOff,
          };
    setState(() {
      _permissionHint = hint;
      _permissionResolved = true;
    });
  }

  @override
  void didUpdateWidget(DeviceAddBluetoothErrorCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.failure == widget.failure) return;
    // 失败原因换了：权限结论作废，按新的失败原因重查一次。
    _permissionHint = null;
    _permissionResolved = false;
    if (widget.failure == BleScannerFailure.permissionDenied) {
      unawaited(_resolvePermissionHint());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    unawaited(_handleResume());
  }

  /// 回前台的重扫策略。
  ///
  /// - 「蓝牙未开」：用户去控制中心开好蓝牙回来 → 直接重扫；
  /// - 「权限被拒」：**先查权限，只有真的从「缺」变成「齐」才重扫**。
  ///
  /// 2026-11-20 用户口径（逐字）：「进入还是会闪，没有权限的时候，一直闪」——
  /// 上一版权限态每次 resumed 都无脑重扫，于是「搜索中 → 立刻失败」一遍遍循环，
  /// 毛球区与文案区来回切，看起来就是一直闪（华为下拉通知栏等操作都会补发 resumed）。
  Future<void> _handleResume() async {
    final failure = widget.failure;
    if (failure == BleScannerFailure.bluetoothOff) {
      widget.onRetry();
      return;
    }
    if (failure != BleScannerFailure.permissionDenied) return;
    final wasMissing = _permissionResolved && _permissionHint != null;
    await _resolvePermissionHint();
    if (!mounted) return;
    // 之前确实缺权限、现在两项都齐（含定位服务）→ 才值得重扫一次。
    if (!wasMissing || _permissionHint != null) return;
    widget.onRetry();
  }

  String _message(DeviceMessageCatalog messages) => switch (widget.failure) {
    BleScannerFailure.unsupported => messages.bleUnsupportedLabel,
    BleScannerFailure.bluetoothOff => messages.bleOffLabel,
    BleScannerFailure.permissionDenied => _permissionMessage(messages),
    BleScannerFailure.unavailable => messages.bleUnavailableLabel,
    BleScannerFailure.unknown => messages.bleSearchFailedLabel,
  };

  /// 权限被拒时的分项文案（用户口径 2026-11-20：两项都缺 / 缺一项 / 定位服务没开，
  /// 各给一句）。
  String _permissionMessage(DeviceMessageCatalog messages) {
    if (_permissionHint == null) {
      // 查询中按「两项都缺」兜底；查完发现两项都开着，问题不在权限 —— 落到搜索失败。
      return _permissionResolved
          ? messages.bleSearchFailedLabel
          : messages.blePermissionBothMissing;
    }
    return switch (_permissionHint) {
      null => messages.blePermissionBothMissing,
      _BlePermissionHint.bothMissing => messages.blePermissionBothMissing,
      _BlePermissionHint.bluetoothOnly => messages.bleNeedBluetoothPermission,
      _BlePermissionHint.locationOnly => messages.bleNeedLocationPermission,
      _BlePermissionHint.locationServiceOff => messages.bleNeedLocationService,
    };
  }

  /// 「去开启」：权限缺失时跳系统「应用信息 / 权限」页（Android 无直达蓝牙权限页的
  /// 公开入口，这一页是系统允许到达的最接近位置）；定位服务总开关没开时跳定位设置。
  /// 跳转失败时给 toast。
  Future<void> _openSettings() async {
    if (_permissionHint == _BlePermissionHint.locationServiceOff) {
      await Geolocator.openLocationSettings();
      return;
    }
    final opened = await openAppPermissionSettings();
    if (!mounted || opened) return;
    showFurballToast(
      context,
      message: ref.read(deviceMessagesProvider).bleOpenSettingsFailed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    // 权限被拒：文案用深墨、按钮换成「去开启」红色主行动（用户口径 2026-11-20：
    // 「请允许使用蓝牙和附近设备权限的文案颜色不对，要黑色，然后下面的按钮要使用
    // 那个红色按钮，文案就是去开启」）。
    final permissionDenied =
        widget.failure == BleScannerFailure.permissionDenied;
    // 查完发现两项权限都开着（hint == null）时不再摆权限提示，退回「搜索失败 + 重新搜索」。
    final permissionBlocked =
        permissionDenied && !(_permissionResolved && _permissionHint == null);
    // 「蓝牙未开」不给重搜入口：那一步该去控制中心做（文案已写明），不在这一页点。
    final showsRetry = widget.failure != BleScannerFailure.bluetoothOff;
    final message = Text(
      _message(messages),
      textAlign: TextAlign.center,
      textScaler: deviceAddTextScaler,
      style: TextStyle(
        color: permissionBlocked ? PetColors.text : PetColors.textWarmMuted,
        fontSize: PetTextSize.body,
        height: PetTextHeight.body,
        fontWeight: PetTextWeight.bold,
      ),
    );
    final actions = <Widget>[
      if (permissionBlocked) ...[
        const SizedBox(height: 16),
        SizedBox(
          width: 160,
          child: PetPrimaryActionButton(
            key: const ValueKey('device-add-bluetooth-open-settings'),
            label: messages.bleOpenSettingsLabel,
            height: 40,
            radius: 14,
            fontSize: PetTextSize.body,
            onTap: () => unawaited(_openSettings()),
          ),
        ),
      ] else if (showsRetry) ...[
        const SizedBox(height: 16),
        GestureDetector(
          key: const ValueKey('device-add-bluetooth-retry'),
          onTap: widget.onRetry,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFFE8E1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              messages.bleRescanLabel,
              textScaler: deviceAddTextScaler,
              style: const TextStyle(
                color: PetColors.coralDeep,
                fontSize: PetTextSize.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ],
    ];
    // 贴顶：提示模块紧贴毛球下方（用户口径 2026-11-20：「提示模块就要跟着毛小球
    // 上移了」）。可用高度有界 / 无界都走同一套，不再居中、也不沉底。
    return Align(
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [message, ...actions],
      ),
    );
  }
}

class DeviceAddBluetoothCandidateList extends StatelessWidget {
  const DeviceAddBluetoothCandidateList({
    required this.candidates,
    required this.onSelect,
    super.key,
  });

  final List<DeviceAddBleCandidate> candidates;
  final ValueChanged<DeviceAddBleCandidate> onSelect;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: candidates.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final candidate = candidates[index];
        return DeviceAddBluetoothCandidateCard(
          key: ValueKey('device-add-found-device-${candidate.remoteId}'),
          candidate: candidate,
          onTap: () => onSelect(candidate),
        );
      },
    );
  }
}

class DeviceAddBluetoothCandidateCard extends ConsumerWidget {
  const DeviceAddBluetoothCandidateCard({
    required this.candidate,
    required this.onTap,
    super.key,
  });

  final DeviceAddBleCandidate candidate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C0F172A),
              offset: Offset(0, 9),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFF2F8FF),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                messages.connectionTypeBluetoothLabel,
                textScaler: deviceAddTextScaler,
                style: const TextStyle(
                  color: PetColors.coralDeep,
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    // 广播名为空时的兜底设备名（「毛球设备」/「几米定位器」）是值，
                    // 保持中文；展示按语言取（真实广播名原样返回）。
                    messages.bleCandidateNameLabel(candidate.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  if (candidate.summary case final summary?
                      when summary.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      // 扫描层合成的副标题保持中文口径（值），展示按语言取。
                      messages.bleCandidateSummary(summary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceAddTextScaler,
                      style: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(
              width: 17,
              height: 17,
              child: Center(
                child: SizedBox(
                  width: 5,
                  height: 9,
                  child: CustomPaint(painter: DeviceAddForwardPainter()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
