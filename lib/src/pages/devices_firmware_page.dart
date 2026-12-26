// 固件升级全量页：暖白 AppBar + 暖米底暖白圆角卡，复刻原 App
// FirmwareSettingsScreen 的可取 UI（状态图标、三行信息、胶囊进度、双按钮），
// 颜色沿用当前 App 的暖珊瑚可爱风格。
// 电量门禁等不适用的功能已去掉；检查/开始升级/状态轮询仍对接真实后端。
// 流程按服务端 OTA 状态机：进页先查升级状态，1/2/3 恢复进度页；4/5/6 或
// 没有任务才查版本，5 分钟预算到点不本地判失败，以服务端 4/5/6 为准。

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_foreground_provider.dart';
import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../network/api_transport_types.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_detail_bottom_bar.dart';
import '../widgets/pet_firmware_status_badge.dart';
import '../widgets/pet_progress_sweep.dart';
import '../widgets/pet_solid_action_face.dart';
import 'devices_common.dart';
import 'devices_settings_widgets.dart';

import '../theme/pet_typography.dart';

enum _FirmwarePhase { idle, running, succeeded, failed }

/// 终态失败的业务分类：6 ABANDONED 在状态接口里仍映射成 FAILED，
/// 只有 error_message 的 `abandoned:` 前缀能把它和设备失败区分开。
enum _FirmwareFailureKind { none, device, timeout, statusUnavailable }

class FirmwareUpgradePage extends ConsumerStatefulWidget {
  const FirmwareUpgradePage({
    super.key,
    required this.currentVersion,
    required this.onBack,
    this.license = '',
    this.safeBottom = 0,
    this.onUpgradeSucceeded,
  });

  final String currentVersion;

  /// 物理设备 license（设备列表原样透传）；预览模式（未注入真实仓库）为空时
  /// 保留本地演示。
  final String license;

  final VoidCallback onBack;
  final double safeBottom;

  /// 升级成功（真实轮询 SUCCEEDED、进页恢复的历史成功任务或本地演示完成）后
  /// 回调，父页用于刷新版本。
  final ValueChanged<String>? onUpgradeSucceeded;

  @override
  ConsumerState<FirmwareUpgradePage> createState() =>
      _FirmwareUpgradePageState();
}

class _FirmwareUpgradePageState extends ConsumerState<FirmwareUpgradePage>
    with WidgetsBindingObserver {
  static const _demoLatestVersion = 'v2.5.0';
  static const _pollInterval = Duration(milliseconds: 1500);

  /// 服务端总预算：dispatched_at 起 5 分钟，包含下载、烧录、重启。
  static const _otaBudget = Duration(minutes: 5);

  /// 超过这个窗口的终态任务不再当作「本次升级」的结果展示。
  static const _terminalTaskFreshWindow = Duration(minutes: 10);
  static const _maxTransientEmptyPolls = 5;
  static const _maxPollFailures = 3;

  Timer? _timer;
  Timer? _pollTimer;
  Timer? _otaDeadlineTimer;
  RequestCancellation? _checkCancellation;
  RequestCancellation? _upgradeCancellation;
  RequestCancellation? _statusCancellation;
  bool _statusPollInFlight = false;
  bool _initialAutoCheckDone = false;
  late String _currentVersion;
  String? _latestVersion;
  FirmwarePackage? _firmware;
  bool _checking = false;
  bool _checked = false;
  bool _foundUpdate = false;
  bool _dispatching = false;
  bool _legacyDemoMode = false;
  bool _demoUpgrading = false;
  bool _demoUpgradeSuccess = false;

  /// 本地演示升级的假进度：由 80ms 定时器推进（12.5Hz）。
  ///
  /// 用 [ValueNotifier] 而不是 `setState`——原实现每 80ms 重建整页
  /// （`build` 约 100 行），只为移动进度条与百分比文案；现在只有进度区块
  /// （`_buildProgressSection`）随它重建，页面其余部分不受影响。
  final ValueNotifier<double> _demoProgress = ValueNotifier<double>(0);
  String? _statusText;
  _FirmwarePhase _phase = _FirmwarePhase.idle;
  _FirmwareFailureKind _failureKind = _FirmwareFailureKind.none;
  String _failureMessage = '';
  String _otaStatusName = '';
  int _otaProgressPercent = 0;

  /// 本轮 OTA 的开始时刻：`result` 的 `costMs`（04-A §18）。
  DateTime? _otaStartedAt;

  /// 固件域事件入口（04-A §18）。
  void _trackFirmware(
    String eventKey, {
    required AnalyticsEtype etype,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          eventKey,
          etype: etype,
          pageId: AnalyticsPageId.deviceFirmware,
          flowId: AnalyticsFlowId.deviceFirmware,
          params: params,
        );
  }

  /// OTA 进度（演示态必须带 `preview:true`，否则污染真实 OTA 指标）。
  void _trackOtaProgress({
    required String status,
    required int pct,
    bool preview = false,
  }) {
    _trackFirmware(
      AnalyticsEventKey.otaProgress,
      etype: AnalyticsEtype.step,
      params: <String, Object?>{
        'status': status,
        'pct': pct,
        if (preview) 'preview': true,
      },
    );
  }

  /// OTA 终态（`abandoned` 只在展示态映射时能识别，04-A §18）。
  void _trackOtaResult({
    required bool ok,
    String? code,
    bool abandoned = false,
    bool preview = false,
  }) {
    final startedAt = _otaStartedAt;
    _otaStartedAt = null;
    _trackFirmware(
      AnalyticsEventKey.result3,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': ok,
        'costMs': startedAt == null
            ? 0
            : DateTime.now().difference(startedAt).inMilliseconds,
        'abandoned': abandoned,
        'code': ?code,
        if (preview) 'preview': true,
      },
    );
  }

  DateTime? _otaDispatchedAt;
  bool _otaDeadlineReached = false;
  int _emptyTaskPolls = 0;
  int _pollFailures = 0;
  String _pollRetryNotice = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentVersion = _normalizeVersion(widget.currentVersion);
    // 进入页面先查升级状态（而不是先查版本）：1/2/3 直接恢复进度页，
    // 4/5/6 或没有任务才走检查更新。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // 2026-10-29 用户口径（逐字）：「不要进入固件升级，那个toast提示」——
      // 进入页面时的自动检查只更新页面状态，不再弹「已是最新版本 / 发现新版本」。
      _resolveEntry();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _checkCancellation?.cancel();
    _upgradeCancellation?.cancel();
    _statusCancellation?.cancel();
    _pollTimer?.cancel();
    _otaDeadlineTimer?.cancel();
    _timer?.cancel();
    _demoProgress.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_phase != _FirmwarePhase.running) return;
    if (state == AppLifecycleState.resumed) {
      _resumeStatusPolling();
    } else {
      _pauseStatusPolling();
    }
  }

  /// 当前语言的设备词表（页面各状态文案均取自此处）。
  DeviceMessageCatalog get _messages => ref.read(deviceMessagesProvider);

  static String _normalizeVersion(String value) {
    // 上游「未上报固件版本」时的兜底串带「已是最新 / Up to date」后缀，中英两
    // 种口径都要剥掉；`已是最新` 串逐字沿用改造前的匹配（SPEC §1.1）。
    final cleaned = value
        .replaceAll(RegExp(r'\s*·\s*(?:已是最新|Up to date)'), '')
        .trim();
    return cleaned.isEmpty ? 'v2.4.1' : cleaned;
  }

  static List<int> _versionParts(String version) {
    final match = RegExp(r'\d+(?:\.\d+)*').firstMatch(version);
    if (match == null) return const [];
    return match.group(0)!.split('.').map(int.parse).toList();
  }

  static int _versionCompare(String a, String b) {
    final left = _versionParts(a);
    final right = _versionParts(b);
    final length = math.max(left.length, right.length);
    for (var i = 0; i < length; i++) {
      final leftValue = i < left.length ? left[i] : 0;
      final rightValue = i < right.length ? right[i] : 0;
      if (leftValue != rightValue) return leftValue.compareTo(rightValue);
    }
    return 0;
  }

  String get _resolvedLatest {
    final current = _currentVersion;
    return _versionCompare(current, _demoLatestVersion) > 0
        ? current
        : _demoLatestVersion;
  }

  bool get _upgradingVisual =>
      _dispatching || _phase == _FirmwarePhase.running || _demoUpgrading;

  /// 只有服务端已确认任务（1/2/3）或本地演示才画进度；下发请求只禁用按钮，
  /// 避免请求还没回来就画一条假进度。
  bool get _showProgress => _phase == _FirmwarePhase.running || _demoUpgrading;

  /// 进度条上的炫光是否运行。
  ///
  /// 2026-11-10 用户口径（逐字）：「这里的进度条应该是一个从 0% 到 100% 的不断有炫光
  /// 效果刷新的进度条，而不是现在这种左右来回刷新的进度条」——不再有不确定型分支，
  /// 进度永远按服务端 `progressPercent` 确定型填充（0% 就显示 0%），炫光在已填充段里
  /// 一直走。App 退后台或系统关闭动画（§54）时停在静止的一帧，不空跑 ticker。
  bool get _progressShineActive =>
      ref.watch(appForegroundProvider) &&
      !MediaQuery.disableAnimationsOf(context);

  int get _progressValue {
    if (_demoUpgrading) return _demoProgress.value.round();
    if (_phase == _FirmwarePhase.running) return _otaProgressPercent;
    return 0;
  }

  String get _pageTitle {
    final messages = _messages;
    if (_phase == _FirmwarePhase.failed) {
      return switch (_failureKind) {
        _FirmwareFailureKind.timeout => messages.firmwareTimeoutTitle,
        _FirmwareFailureKind.statusUnavailable =>
          messages.firmwareStatusUnavailableTitle,
        _ => messages.firmwareFailedTitle,
      };
    }
    if (_upgradingVisual) return messages.firmwareUpdatingTitle;
    if (_demoUpgradeSuccess) return messages.firmwareUpToDateTitle;
    if (_checked && _foundUpdate) return messages.firmwareUpdateFoundTitle;
    if (_phase == _FirmwarePhase.succeeded) {
      return messages.firmwareUpToDateTitle;
    }
    if (!_checked) return messages.firmwarePageTitle;
    return messages.firmwareUpToDateTitle;
  }

  bool get _canStartUpgrade =>
      !_checking &&
      !_dispatching &&
      !_demoUpgrading &&
      !_demoUpgradeSuccess &&
      _phase != _FirmwarePhase.running &&
      _checked &&
      _foundUpdate &&
      (_firmware != null || _legacyDemoMode);

  void _checkVersion({bool silent = false}) {
    if (_checking ||
        _dispatching ||
        _demoUpgrading ||
        _phase == _FirmwarePhase.running ||
        _failureKind == _FirmwareFailureKind.statusUnavailable) {
      return;
    }
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.license.trim();
    if (repository == null) {
      _startLegacyCheck(silent: silent);
      return;
    }
    if (license.isEmpty) {
      _initialAutoCheckDone = true;
      if (!silent) {
        _showToast(_messages.firmwareDeviceIdMissingNotice, error: true);
      }
      return;
    }
    unawaited(_runRemoteCheck(repository, license, silent: silent));
  }

  /// 进入页面时的唯一入口：先查升级状态，再决定进入进度页还是走检查更新。
  ///
  /// 服务端不会在 CheckDeviceFirmwareUpdate 里屏蔽进行中的任务，因此顺序不能反：
  /// 先查 status 才能保证 1/2/3 时不会误调检查接口、也不会露出「开始升级」。
  void _resolveEntry({bool silent = true}) {
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.license.trim();
    if (repository == null) {
      _startLegacyCheck(silent: silent);
      return;
    }
    if (license.isEmpty) {
      _initialAutoCheckDone = true;
      if (!silent) {
        _showToast(_messages.firmwareDeviceIdMissingNotice, error: true);
      }
      return;
    }
    unawaited(_probeStatusOnEntry(repository, license));
  }

  /// 无真实仓库时的本地演示：与既有 mock 行为保持一致。
  void _startLegacyCheck({bool silent = false}) {
    if (_checking || _dispatching || _demoUpgrading) return;
    if (_phase == _FirmwarePhase.running) return;
    _stopStatusPolling();
    setState(() {
      _checking = true;
      _checked = false;
      _foundUpdate = false;
      _legacyDemoMode = true;
      _firmware = null;
      _latestVersion = null;
      _demoUpgradeSuccess = false;
      _demoProgress.value = 0;
      _statusText = null;
      _phase = _FirmwarePhase.idle;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
    });
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      final latest = _resolvedLatest;
      final found = _versionCompare(latest, _currentVersion) > 0;
      setState(() {
        _checking = false;
        _checked = true;
        _foundUpdate = found;
        _latestVersion = found ? latest : _currentVersion;
        _initialAutoCheckDone = true;
      });
      if (!silent) {
        _showToast(
          found
              ? _messages.firmwareUpdateFoundTitle
              : _messages.firmwareUpToDateTitle,
        );
      }
    });
  }

  /// 检查更新。终态结果页（成功 / 失败 / 超时）需要保留主标题与结果文案时，
  /// 传 [keepCurrentPhase] = true，只刷新版本/可升级状态。
  Future<void> _runRemoteCheck(
    DeviceRepository repository,
    String license, {
    bool silent = false,
    bool keepCurrentPhase = false,
  }) async {
    _checkCancellation?.cancel();
    final cancellation = RequestCancellation();
    _checkCancellation = cancellation;
    _stopStatusPolling();
    if (!keepCurrentPhase) _cancelOtaDeadline();
    setState(() {
      _checking = true;
      _checked = false;
      _foundUpdate = false;
      _legacyDemoMode = false;
      _firmware = null;
      _latestVersion = null;
      _dispatching = false;
      if (!keepCurrentPhase) {
        _phase = _FirmwarePhase.idle;
        _failureKind = _FirmwareFailureKind.none;
        _failureMessage = '';
        _demoUpgrading = false;
        _demoUpgradeSuccess = false;
        _demoProgress.value = 0;
        _statusText = null;
        _otaStatusName = '';
        _otaProgressPercent = 0;
        _otaDispatchedAt = null;
        _otaDeadlineReached = false;
        _pollRetryNotice = '';
      }
    });
    final result = await repository.checkFirmwareUpgrade(
      license: license,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_checkCancellation, cancellation)) return;
    _checkCancellation = null;
    String? checkFailureCode;
    switch (result) {
      case DeviceSucceeded<FirmwareUpgradeCheck>(:final value)
          when !value.needsUpgrade:
        setState(() {
          _checking = false;
          _checked = true;
          _foundUpdate = false;
          _firmware = null;
          _latestVersion = _currentVersion;
          _initialAutoCheckDone = true;
          if (!keepCurrentPhase) _phase = _FirmwarePhase.idle;
        });
        if (!silent) _showToast(_messages.firmwareUpToDateTitle);
      case DeviceSucceeded<FirmwareUpgradeCheck>(:final value):
        final firmware = value.firmware!;
        setState(() {
          _checking = false;
          _checked = true;
          _foundUpdate = true;
          _firmware = firmware;
          _latestVersion = firmware.version;
          _initialAutoCheckDone = true;
          if (!keepCurrentPhase) _phase = _FirmwarePhase.idle;
        });
        if (!silent) _showToast(_messages.firmwareUpdateFoundTitle);
      case DeviceFailed<FirmwareUpgradeCheck>(:final failure):
        checkFailureCode = failure.serverCode ?? failure.kind.name;
        setState(() {
          _checking = false;
          _checked = false;
          _foundUpdate = false;
          _firmware = null;
          _latestVersion = null;
          _initialAutoCheckDone = true;
          if (!keepCurrentPhase) {
            _phase = _FirmwarePhase.idle;
            _failureKind = _FirmwareFailureKind.none;
            _failureMessage = '';
            _statusText = null;
          }
        });
        if (!silent) {
          _showToast(
            _messages.firmwareCheckFailureToast(
              _messages.firmwareCheckFailureMessage(failure),
            ),
            error: true,
          );
        }
    }
    // 检查更新结果（04-A §18 `check_result`）。
    _trackFirmware(
      AnalyticsEventKey.checkResult,
      etype: AnalyticsEtype.result,
      params: <String, Object?>{
        'ok': checkFailureCode == null,
        'hasUpdate': _foundUpdate,
        'latestVersion': ?_latestVersion,
        'code': ?checkFailureCode,
      },
    );
  }

  /// 进入页面 / 状态未知时重试专用：先查 GetDeviceFirmwareUpgradeStatus。
  Future<void> _probeStatusOnEntry(
    DeviceRepository repository,
    String license,
  ) async {
    if (_checking || _dispatching || _phase == _FirmwarePhase.running) return;
    _checkCancellation?.cancel();
    final cancellation = RequestCancellation();
    _checkCancellation = cancellation;
    _stopStatusPolling();
    _cancelOtaDeadline();
    setState(() {
      _checking = true;
      _checked = false;
      _foundUpdate = false;
      _legacyDemoMode = false;
      _firmware = null;
      _latestVersion = null;
      _dispatching = false;
      _phase = _FirmwarePhase.idle;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
      _demoUpgrading = false;
      _demoUpgradeSuccess = false;
      _demoProgress.value = 0;
      _statusText = null;
      _otaStatusName = '';
      _otaProgressPercent = 0;
      _otaDispatchedAt = null;
      _otaDeadlineReached = false;
      _emptyTaskPolls = 0;
      _pollFailures = 0;
      _pollRetryNotice = '';
      _initialAutoCheckDone = false;
    });
    final result = await repository.getFirmwareUpgradeStatus(
      license: license,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_checkCancellation, cancellation)) return;
    _checkCancellation = null;
    setState(() => _checking = false);
    switch (result) {
      case DeviceSucceeded<FirmwareUpgradeStatus>(:final value):
        final task = value.task;
        if (task == null) {
          _beginCheckAfterEntry(repository, license);
          return;
        }
        // 1/2/3：直接恢复进度页，绝不调用检查更新、也不允许再次升级。
        if (task.inProgress) {
          _beginOtaProgress(task);
          return;
        }
        if (task.succeeded) {
          // 很久以前的成功任务不再当成“当前升级”，但仍要刷新版本后再查更新。
          if (_isStaleTerminalTask(task)) {
            _applyReportedVersion(task);
            _beginCheckAfterEntry(repository, license);
            return;
          }
          _handleOtaSucceeded(task, notify: false);
          return;
        }
        if (task.failed) {
          // 很久以前的失败/超时任务与当前升级无关，直接走检查更新。
          if (_isStaleTerminalTask(task)) {
            _beginCheckAfterEntry(repository, license);
            return;
          }
          _handleOtaFailed(task, notify: false);
          return;
        }
        _beginCheckAfterEntry(repository, license);
      case DeviceFailed<FirmwareUpgradeStatus>(:final failure):
        if (failure.kind == DeviceFailureKind.notFound ||
            failure.kind == DeviceFailureKind.permissionDenied) {
          widget.onBack();
          return;
        }
        final message = failure.kind == DeviceFailureKind.unauthenticated
            ? _messages.firmwareCheckFailureMessage(
                const DeviceFailure(kind: DeviceFailureKind.unauthenticated),
              )
            : _messages.firmwareStatusQueryFailedNotice;
        setState(() {
          _phase = _FirmwarePhase.failed;
          _failureKind = _FirmwareFailureKind.statusUnavailable;
          _failureMessage = message;
          _initialAutoCheckDone = true;
        });
    }
  }

  void _beginCheckAfterEntry(DeviceRepository repository, String license) {
    if (!mounted) return;
    unawaited(_runRemoteCheck(repository, license, silent: true));
  }

  /// 6 ABANDONED 在状态接口里仍映射成 FAILED，用 error_message 前缀识别。
  static bool _isAbandonedTask(FirmwareUpgradeTask task) =>
      task.failed &&
      task.errorMessage.trimLeft().toLowerCase().startsWith('abandoned:');

  static bool _isStaleTerminalTask(FirmwareUpgradeTask task) {
    if (!task.isTerminal) return false;
    final at = task.updatedAt ?? task.dispatchedAt;
    return DateTime.now().difference(at) > _terminalTaskFreshWindow;
  }

  void _startUpgrade() {
    if (!_canStartUpgrade) return;
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.license.trim();
    final firmware = _firmware;
    _otaStartedAt = DateTime.now();
    // 升级提交（04-A §18 `upgrade_submit`）。
    _trackFirmware(
      AnalyticsEventKey.upgradeSubmit,
      etype: AnalyticsEtype.submit,
      params: <String, Object?>{
        'fromVersion': _currentVersion,
        'toVersion': firmware?.version ?? _latestVersion ?? _currentVersion,
      },
    );
    if (repository == null) {
      if (!_legacyDemoMode) return;
      _startLegacyUpgrade();
      return;
    }
    if (license.isEmpty || firmware == null) return;
    unawaited(_dispatchUpgrade(repository, license, firmware));
  }

  /// 本地演示：开始升级后的假进度仅在无真实后端时使用。
  void _startLegacyUpgrade() {
    if (!_canStartUpgrade) return;
    _otaStartedAt = DateTime.now();
    // 演示进度：必须带 `preview:true`，不得混入真实 OTA 指标（04-A §18）。
    _trackFirmware(
      AnalyticsEventKey.upgradeSubmit,
      etype: AnalyticsEtype.submit,
      params: <String, Object?>{
        'fromVersion': _currentVersion,
        'toVersion': _latestVersion ?? _currentVersion,
        'preview': true,
      },
    );
    setState(() {
      _demoUpgrading = true;
      _demoProgress.value = 0;
      _statusText = null;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 80), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _demoProgress.value + 4;
      if (next >= 100) {
        timer.cancel();
        setState(() {
          _demoUpgrading = false;
          _demoUpgradeSuccess = true;
          _demoProgress.value = 100;
          _currentVersion = _latestVersion ?? _currentVersion;
        });
        _trackOtaProgress(status: 'SUCCEEDED', pct: 100, preview: true);
        _trackOtaResult(ok: true, preview: true);
        widget.onUpgradeSucceeded?.call(_currentVersion);
        _showToast(_messages.firmwareUpgradeSucceededNotice);
      } else {
        // 只通知进度区块重建，不再 setState 整页。
        _demoProgress.value = next;
        // 每 20% 记一档，避免 80ms 节拍把进度事件打成洪流。
        if (next.round() % 20 == 0) {
          _trackOtaProgress(
            status: 'DOWNLOADING',
            pct: next.round(),
            preview: true,
          );
        }
      }
    });
  }

  Future<void> _dispatchUpgrade(
    DeviceRepository repository,
    String license,
    FirmwarePackage firmware,
  ) async {
    _upgradeCancellation?.cancel();
    final cancellation = RequestCancellation();
    _upgradeCancellation = cancellation;
    _cancelOtaDeadline();
    setState(() {
      _dispatching = true;
      _phase = _FirmwarePhase.idle;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
      _statusText = null;
      _otaStatusName = 'DEVICE_OTA_STATUS_DISPATCHED';
      _otaProgressPercent = 0;
      _otaDispatchedAt = null;
      _otaDeadlineReached = false;
      _pollRetryNotice = '';
    });
    final result = await repository.upgradeFirmware(
      license: license,
      firmware: firmware,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_upgradeCancellation, cancellation)) return;
    _upgradeCancellation = null;
    switch (result) {
      case DeviceSucceeded<FirmwareUpgradeTask>(:final value):
        // 成功响应里的 task_id / status / dispatched_at 直接带入进度页；
        // 只有 4 才是成功，2/3 即使 progress=100 也继续轮询。
        if (value.inProgress) {
          _beginOtaProgress(value);
        } else if (value.succeeded) {
          _handleOtaSucceeded(value);
        } else if (value.failed) {
          _handleOtaFailed(value);
        } else {
          setState(() {
            _dispatching = false;
            _statusText = _messages.firmwareTaskAbnormalNotice;
          });
          _showToast(
            _messages.firmwareUpgradeFailureToast(
              _messages.firmwareTaskAbnormalNotice,
            ),
            error: true,
          );
        }
      case DeviceFailed<FirmwareUpgradeTask>(:final failure):
        await _handleDispatchFailure(repository, license, failure);
    }
  }

  /// 下发请求失败后不要自动重试：先查真实状态，再决定进进度页还是失败页。
  Future<void> _handleDispatchFailure(
    DeviceRepository repository,
    String license,
    DeviceFailure failure,
  ) async {
    if (failure.serverCode == 'DEVICE_FIRMWARE_ALREADY_LATEST') {
      setState(() {
        _dispatching = false;
        _checked = true;
        _foundUpdate = false;
        _firmware = null;
        _latestVersion = _currentVersion;
        _phase = _FirmwarePhase.idle;
        _failureKind = _FirmwareFailureKind.none;
        _failureMessage = '';
        _statusText = null;
      });
      _showToast(_messages.firmwareUpToDateTitle);
      return;
    }

    final offline =
        failure.serverCode == 'DEVICE_OFFLINE' ||
        failure.kind == DeviceFailureKind.deviceRejected;
    if (offline) {
      // 设备离线不是升级任务失败：保留「开始升级」入口，只在下方提示原因。
      final message = _messages.firmwareUpgradeFailureMessage(failure);
      setState(() => _statusText = message);
      _showToast(message, error: true);
      final task = await _fetchCurrentTask(repository, license);
      if (!mounted) return;
      if (task != null && task.inProgress) {
        _beginOtaProgress(task);
        return;
      }
      setState(() => _dispatching = false);
      return;
    }

    // 409 表示已有进行中的任务（可能是别的目标版本），按契约直接进进度页。
    if (failure.serverCode == 'DEVICE_OTA_IN_PROGRESS') {
      _beginOtaProgress();
      return;
    }

    // 超时 / 未确认 / 其它失败：刷新真实状态，绝不自动二次下发。
    final task = await _fetchCurrentTask(repository, license);
    if (!mounted) return;
    if (task != null) {
      if (task.inProgress) {
        _beginOtaProgress(task);
        return;
      }
      // 终态任务太旧说明它不是本次下发产生的，不能拿它冒充本次结果。
      if (_isStaleTerminalTask(task)) {
        _applyDispatchFailure(failure);
        return;
      }
      if (task.succeeded) {
        _handleOtaSucceeded(task);
        return;
      }
      if (task.failed) {
        _handleOtaFailed(task);
        return;
      }
    }
    _applyDispatchFailure(failure);
  }

  Future<FirmwareUpgradeTask?> _fetchCurrentTask(
    DeviceRepository repository,
    String license,
  ) async {
    _statusCancellation?.cancel();
    final cancellation = RequestCancellation();
    _statusCancellation = cancellation;
    final result = await repository.getFirmwareUpgradeStatus(
      license: license,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_statusCancellation, cancellation)) return null;
    _statusCancellation = null;
    return switch (result) {
      DeviceSucceeded<FirmwareUpgradeStatus>(:final value) => value.task,
      DeviceFailed<FirmwareUpgradeStatus>() => null,
    };
  }

  void _applyDispatchFailure(DeviceFailure failure) {
    final message = _messages.firmwareUpgradeFailureMessage(failure);
    final expired = failure.kind == DeviceFailureKind.validation;
    setState(() {
      _dispatching = false;
      _phase = _FirmwarePhase.idle;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
      _statusText = message;
      // 固件信息过期后不能拿旧包重试，先让用户重新检查版本。
      if (expired) {
        _checked = false;
        _foundUpdate = false;
        _firmware = null;
        _latestVersion = null;
      }
    });
    _showToast(_messages.firmwareUpgradeFailureToast(message), error: true);
  }

  void _beginOtaProgress([FirmwareUpgradeTask? task]) {
    if (!mounted) return;
    _cancelOtaDeadline();
    setState(() {
      _dispatching = false;
      _checking = false;
      _phase = _FirmwarePhase.running;
      _checked = false;
      _foundUpdate = false;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
      _statusText = null;
      _otaStatusName = task?.status ?? 'DEVICE_OTA_STATUS_DISPATCHED';
      _otaProgressPercent = (task?.progressPercent ?? 0).clamp(0, 100).toInt();
      _otaDispatchedAt = task?.dispatchedAt;
      _otaDeadlineReached = false;
      _emptyTaskPolls = 0;
      _pollFailures = 0;
      _pollRetryNotice = '';
      if (task != null && task.version.trim().isNotEmpty) {
        _latestVersion = task.version;
      }
      _initialAutoCheckDone = true;
    });
    _scheduleOtaDeadline();
    _trackOtaProgress(
      status: _otaStatusName == 'DEVICE_OTA_STATUS_DOWNLOADING'
          ? 'DOWNLOADING'
          : _otaStatusName == 'DEVICE_OTA_STATUS_INSTALLING'
          ? 'INSTALLING'
          : 'DISPATCHED',
      pct: _otaProgressPercent,
    );
    unawaited(_pollStatusOnce());
    _startStatusPolling();
  }

  /// 只负责把「5 分钟到了」显示成“正在确认设备状态”，绝不本地判失败。
  /// 服务端 sweeper 每 10 秒扫一次，到点后可能还要多轮询约 10 秒才拿到 4/5/6。
  void _scheduleOtaDeadline() {
    _otaDeadlineTimer?.cancel();
    _otaDeadlineTimer = null;
    final dispatchedAt = _otaDispatchedAt;
    if (dispatchedAt == null) return;
    final remaining = dispatchedAt.add(_otaBudget).difference(DateTime.now());
    if (remaining <= Duration.zero) {
      if (!_otaDeadlineReached && mounted) {
        setState(() => _otaDeadlineReached = true);
      }
      return;
    }
    // 任务被换成更晚下发的新任务时，把上一轮的“正在确认”收回来。
    if (_otaDeadlineReached && mounted) {
      setState(() => _otaDeadlineReached = false);
    }
    _otaDeadlineTimer = Timer(remaining, () {
      if (!mounted || _phase != _FirmwarePhase.running) return;
      setState(() => _otaDeadlineReached = true);
    });
  }

  void _cancelOtaDeadline() {
    _otaDeadlineTimer?.cancel();
    _otaDeadlineTimer = null;
  }

  /// 只刷新任务回报的固件版本，不进入“本次升级成功”结果页。
  void _applyReportedVersion(FirmwareUpgradeTask task) {
    final reported = task.version.trim();
    if (reported.isEmpty) return;
    final version = _normalizeVersion(reported);
    setState(() {
      _currentVersion = version;
      _latestVersion = version;
    });
    widget.onUpgradeSucceeded?.call(version);
  }

  void _handleOtaSucceeded(FirmwareUpgradeTask task, {bool notify = true}) {
    if (!mounted) return;
    _stopStatusPolling();
    _cancelOtaDeadline();
    final reported = task.version.trim();
    final version = reported.isEmpty
        ? _currentVersion
        : _normalizeVersion(reported);
    setState(() {
      _checking = false;
      _dispatching = false;
      _phase = _FirmwarePhase.succeeded;
      _otaStatusName = task.status;
      _otaProgressPercent = task.progressPercent.clamp(0, 100).toInt();
      _currentVersion = version;
      _latestVersion = version;
      _firmware = null;
      _checked = false;
      _foundUpdate = false;
      _failureKind = _FirmwareFailureKind.none;
      _failureMessage = '';
      _statusText = null;
      _otaDeadlineReached = false;
      _initialAutoCheckDone = true;
    });
    widget.onUpgradeSucceeded?.call(version);
    _trackOtaResult(ok: true);
    if (notify) _showToast(_messages.firmwareUpgradeSucceededNotice);
    // 成功后再检查一次：只按服务端返回决定是否还显示「开始升级」。
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.license.trim();
    if (repository != null && license.isNotEmpty) {
      unawaited(
        _runRemoteCheck(
          repository,
          license,
          silent: true,
          keepCurrentPhase: true,
        ),
      );
    }
  }

  void _handleOtaFailed(FirmwareUpgradeTask task, {bool notify = true}) {
    if (!mounted) return;
    _stopStatusPolling();
    _cancelOtaDeadline();
    final messages = _messages;
    final timeout = _isAbandonedTask(task);
    final raw = task.errorMessage.trim();
    // 6 ABANDONED 的 error_message 是英文（abandoned: ...），只做识别，不直接展示。
    final message = timeout
        ? messages.firmwareTimeoutNotice
        : (raw.isEmpty ? messages.firmwareUpgradeGenericFailure : raw);
    final reported = task.version.trim();
    setState(() {
      _checking = false;
      _dispatching = false;
      _phase = _FirmwarePhase.failed;
      _failureKind = timeout
          ? _FirmwareFailureKind.timeout
          : _FirmwareFailureKind.device;
      _failureMessage = message;
      _statusText = null;
      _otaStatusName = task.status;
      _otaProgressPercent = task.progressPercent.clamp(0, 100).toInt();
      if (reported.isNotEmpty) _latestVersion = reported;
      _firmware = null;
      _checked = false;
      _foundUpdate = false;
      _otaDeadlineReached = false;
      _initialAutoCheckDone = true;
    });
    if (notify) {
      _showToast(
        timeout ? message : messages.firmwareUpgradeFailureToast(message),
        error: true,
      );
    }
    _trackOtaResult(ok: false, code: task.status, abandoned: timeout);
    // 失败后仍要按 needs_upgrade 决定是否露出「开始升级」，不自动重试。
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.license.trim();
    if (repository != null && license.isNotEmpty) {
      unawaited(
        _runRemoteCheck(
          repository,
          license,
          silent: true,
          keepCurrentPhase: true,
        ),
      );
    }
  }

  void _startStatusPolling() {
    _pollTimer?.cancel();
    if (_phase != _FirmwarePhase.running || !mounted) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (_phase == _FirmwarePhase.running && mounted) {
        unawaited(_pollStatusOnce());
      }
    });
  }

  void _pauseStatusPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _statusCancellation?.cancel();
    _statusCancellation = null;
    _statusPollInFlight = false;
    _cancelOtaDeadline();
  }

  void _resumeStatusPolling() {
    if (!mounted || _phase != _FirmwarePhase.running) return;
    _pollFailures = 0;
    _pollRetryNotice = '';
    _scheduleOtaDeadline();
    setState(() {});
    unawaited(_pollStatusOnce());
    _startStatusPolling();
  }

  void _stopStatusPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _statusCancellation?.cancel();
    _statusCancellation = null;
    _statusPollInFlight = false;
    _cancelOtaDeadline();
  }

  Future<void> _pollStatusOnce() async {
    if (!mounted || _phase != _FirmwarePhase.running || _statusPollInFlight) {
      return;
    }
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.license.trim();
    if (repository == null || license.isEmpty) {
      _stopStatusPolling();
      return;
    }
    final cancellation = RequestCancellation();
    _statusCancellation?.cancel();
    _statusCancellation = cancellation;
    _statusPollInFlight = true;
    final result = await repository.getFirmwareUpgradeStatus(
      license: license,
      cancellation: cancellation,
    );
    if (!mounted || !identical(_statusCancellation, cancellation)) {
      _statusPollInFlight = false;
      return;
    }
    _statusCancellation = null;
    _statusPollInFlight = false;
    switch (result) {
      case DeviceSucceeded<FirmwareUpgradeStatus>(:final value):
        _handleStatusSucceeded(value);
      case DeviceFailed<FirmwareUpgradeStatus>(:final failure):
        _handleStatusFailure(failure);
    }
  }

  void _handleStatusSucceeded(FirmwareUpgradeStatus status) {
    if (!mounted || _phase != _FirmwarePhase.running) return;
    final task = status.task;
    if (task == null) {
      _emptyTaskPolls += 1;
      if (_emptyTaskPolls > _maxTransientEmptyPolls) {
        // 连续多轮确实没有任务：按「没有任务」走检查更新，而不是本地判失败。
        _stopStatusPolling();
        final repository = ref.read(deviceRepositoryProvider);
        final license = widget.license.trim();
        setState(() {
          _phase = _FirmwarePhase.idle;
          _checked = false;
          _foundUpdate = false;
          _firmware = null;
          _latestVersion = null;
          _statusText = null;
        });
        if (repository != null && license.isNotEmpty) {
          unawaited(_runRemoteCheck(repository, license, silent: true));
        }
        return;
      }
      return;
    }
    _emptyTaskPolls = 0;
    _pollFailures = 0;
    _pollRetryNotice = '';
    if (task.succeeded) {
      _handleOtaSucceeded(task);
      return;
    }
    if (task.failed) {
      _handleOtaFailed(task);
      return;
    }
    if (task.inProgress) {
      _applyInProgressTask(task);
      return;
    }
    // 未知状态不当作终态，保持轮询，等 4/5/6 收口。
    setState(() {
      _otaStatusName = task.status;
      _otaProgressPercent = task.progressPercent.clamp(0, 100).toInt();
      _pollRetryNotice = _messages.firmwareTaskAbnormalNotice;
    });
  }

  void _applyInProgressTask(FirmwareUpgradeTask task) {
    final deadlineChanged = _otaDispatchedAt != task.dispatchedAt;
    if (deadlineChanged) _otaDispatchedAt = task.dispatchedAt;
    setState(() {
      _phase = _FirmwarePhase.running;
      _otaStatusName = task.status;
      _otaProgressPercent = task.progressPercent.clamp(0, 100).toInt();
      if (task.version.trim().isNotEmpty) {
        _latestVersion = task.version;
      }
      _pollFailures = 0;
      _pollRetryNotice = '';
    });
    // 进度轮询（04-A §18 `ota_progress`）：状态与百分比按服务端回吐的档位记。
    _trackOtaProgress(
      status: switch (task.status) {
        'DEVICE_OTA_STATUS_DOWNLOADING' => 'DOWNLOADING',
        'DEVICE_OTA_STATUS_INSTALLING' => 'INSTALLING',
        _ => 'DISPATCHED',
      },
      pct: task.progressPercent.clamp(0, 100).toInt(),
    );
    if (deadlineChanged) _scheduleOtaDeadline();
  }

  void _handleStatusFailure(DeviceFailure failure) {
    if (!mounted || _phase != _FirmwarePhase.running) return;
    switch (failure.kind) {
      case DeviceFailureKind.notFound:
      case DeviceFailureKind.permissionDenied:
        _stopStatusPolling();
        widget.onBack();
        return;
      case DeviceFailureKind.unauthenticated:
      case DeviceFailureKind.validation:
        _stopStatusPolling();
        final message = failure.kind == DeviceFailureKind.unauthenticated
            ? _messages.firmwareCheckFailureMessage(
                const DeviceFailure(kind: DeviceFailureKind.unauthenticated),
              )
            : _messages.firmwareStatusQueryFailedNotice;
        setState(() {
          _phase = _FirmwarePhase.failed;
          _failureKind = _FirmwareFailureKind.statusUnavailable;
          _failureMessage = message;
          _statusText = null;
        });
        _showToast(_messages.firmwareUpgradeFailureToast(message), error: true);
        return;
      default:
        break;
    }
    _pollFailures += 1;
    if (_pollFailures >= _maxPollFailures) {
      _stopStatusPolling();
      final message = _messages.firmwareProgressUnavailableNotice;
      setState(() {
        _phase = _FirmwarePhase.failed;
        _failureKind = _FirmwareFailureKind.statusUnavailable;
        _failureMessage = message;
        _statusText = null;
      });
      _showToast(_messages.firmwareUpgradeFailureToast(message), error: true);
      return;
    }
    setState(() {
      _pollRetryNotice = _messages.firmwareNetworkRetryingLabel;
    });
  }

  void _retryFlow() {
    if (_dispatching || _checking) return;
    // 状态未知时重试必须先重新查状态；不能直接查版本，否则可能把进行中的任务
    // 误判成“可升级”。
    if (_failureKind == _FirmwareFailureKind.statusUnavailable) {
      _resolveEntry(silent: false);
      return;
    }
    // 终态 5/6 之后已经拿到确定结果，手动重试走检查更新。
    _checkVersion();
  }

  String _progressStatusText() {
    final messages = _messages;
    if (_demoUpgrading) return messages.firmwareUpdatingTitle;
    return switch (_otaStatusName) {
      // 左侧是服务端契约常量（值），右侧才是展示文案。
      'DEVICE_OTA_STATUS_DOWNLOADING' => messages.firmwareDownloadingLabel,
      'DEVICE_OTA_STATUS_INSTALLING' => messages.firmwareInstallingLabel,
      'DEVICE_OTA_STATUS_DISPATCHED' => messages.firmwareUpdatingTitle,
      'DEVICE_OTA_STATUS_SUCCEEDED' => messages.firmwareUpToDateTitle,
      'DEVICE_OTA_STATUS_FAILED' => messages.firmwareFailedTitle,
      _ => messages.firmwareUpdatingTitle,
    };
  }

  void _showToast(String message, {bool error = false}) {
    if (!mounted) return;
    showFurballToast(
      context,
      message: message,
      variant: error ? FurballToastVariant.error : FurballToastVariant.normal,
      duration: const Duration(milliseconds: 1000),
    );
  }

  Future<void> _copyValue(String value) async {
    if (value.isEmpty || value == '-') return;
    await Clipboard.setData(ClipboardData(text: value));
    _showToast(_messages.firmwareCopySucceededNotice);
  }

  Widget _buildStatusIcon() {
    // 2026-11-11 用户口径（逐字）：「发现新版本的图片不应该是一个黄色的对号。然后这个
    // 图片的 UI 效果过于静态了……检测到有新版本应该给人一种橙黄色然后有小感叹号之类的」
    // ——原来无论什么状态都贴同一张绿色对勾贴纸（`PetAssets.firmwareStatusIcon`），
    // 「发现新版本 / 正在升级 / 升级失败」全读成「已完成」。现在按 [_statusBadgeTone]
    // 换成会动的四档状态徽章：发现新版本是暖琥珀环 + 感叹号 + 呼吸光晕 / 轻浮 / 扫光，
    // 正在升级是旋转进度弧，升级失败是珊瑚红感叹号。尺寸仍是 110dp、仍居中于信息卡
    // 左缘，版式一行未动。
    return PetFirmwareStatusBadge(tone: _statusBadgeTone);
  }

  /// 顶部状态徽章的档位：失败 > 升级中 > 已成功 / 已最新 > 发现新版本。
  ///
  /// 失败优先：5/6 之后即使检查接口仍返回 needs_upgrade，页面主标题已是失败文案，
  /// 徽章不能再显示「有新版本」的琥珀感叹号。
  FirmwareStatusBadgeTone get _statusBadgeTone {
    if (_phase == _FirmwarePhase.failed) {
      return FirmwareStatusBadgeTone.failed;
    }
    if (_upgradingVisual) return FirmwareStatusBadgeTone.upgrading;
    if (_demoUpgradeSuccess || _phase == _FirmwarePhase.succeeded) {
      return FirmwareStatusBadgeTone.upToDate;
    }
    if (_checked && _foundUpdate) {
      return FirmwareStatusBadgeTone.updateAvailable;
    }
    return FirmwareStatusBadgeTone.upToDate;
  }

  Widget _buildInfoRow({
    required String label,
    required String value,
    bool last = false,
  }) {
    final display = value.isEmpty ? '-' : value;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: last
          ? null
          : const BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: PetColors.firmwareScreenDivider,
                  width: 0.5,
                ),
              ),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.firmwareScreenText,
              fontSize: PetTextSize.cardTitle,
              fontWeight: PetTextWeight.medium,
            ),
          ),
          const SizedBox(width: 12),
          // 2026-10-29 用户口径（逐字）：「当前版本和最新版本的右边数字没有右对齐」——
          // 原来是 `Spacer` + `Flexible` 两条 flex 均分剩余空间：`Flexible` 只拿到一半宽，
          // 数值就停在行的中间偏右，标签长短不同时右边缘还各差一点。改成 `Expanded`
          // 占满剩余宽度、文字右对齐，三条数值统一贴行尾。
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: display == '-' ? null : () => _copyValue(display),
              child: Text(
                display,
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.firmwareScreenValue,
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.regular,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressSection() {
    final messages = _messages;
    final percent = _progressValue.clamp(0, 100);
    // 2026-11-10 用户口径（逐字）：「进度条应该是一个从 0% 到 100% 的不断有炫光效果
    // 刷新的进度条，而不是现在这种左右来回刷新的进度条」「后端接口返回 0% 就显示
    // 0%」——不再有"不确定型 + 已下发，等待设备回报"那一档：进度永远按服务端
    // `progressPercent` 确定型填充，设备还没回报时就是 0%，炫光照样在填充段里走。
    final statusLabel = '${_progressStatusText()} $percent%';
    // 5 分钟到点只改文案，不本地判失败；服务端 sweeper 最多可能再慢 ~10 秒。
    final hint = _otaDeadlineReached
        ? messages.firmwareConfirmingStatusLabel
        : (_pollRetryNotice.isNotEmpty
              ? _pollRetryNotice
              : messages.firmwareEstimatedTimeLabel);
    return Column(
      key: const ValueKey('firmware-upgrade-progress-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FirmwareProgressCapsule(
          value: percent,
          shineActive: _progressShineActive,
        ),
        const SizedBox(height: 14),
        Text(
          statusLabel,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.firmwareScreenValue,
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.medium,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hint,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.firmwareScreenHint,
            fontSize: PetTextSize.caption,
            fontWeight: PetTextWeight.regular,
          ),
        ),
      ],
    );
  }

  /// 底部那**一枚**主操作（2026-10-29 用户口径，逐字：「应该就一个按钮，最新版本
  /// 就是检查版本按钮，等到有新版本了，按钮就是红色的，然后显示开始升级」）：
  ///
  /// * 已是最新 / 还没检查 → 白卡 **「检查版本」**；
  /// * 查到新版本 → 红色 **「开始升级」**；
  /// * 升级中 → 红色 **「开始升级中… / 正在升级…」**（淡到 55%、不可点）；
  /// * 5/6 失败且检查更新仍返回 needs_upgrade → **「开始升级」**；否则 **「重试」**。
  Widget _buildButtonRow() {
    final messages = _messages;
    final upgrading =
        _dispatching || _demoUpgrading || _phase == _FirmwarePhase.running;
    final String label;
    final VoidCallback? onTap;
    if (upgrading) {
      label = _dispatching
          ? messages.firmwareStartingLabel
          : messages.firmwareUpdatingTitle;
      onTap = null;
    } else if (_canStartUpgrade) {
      // 5/6 之后只要检查更新仍返回 needs_upgrade，就直接给「开始升级」。
      label = messages.firmwareStartLabel;
      onTap = _startUpgrade;
    } else if (_phase == _FirmwarePhase.failed) {
      label = _checking
          ? messages.firmwareCheckingLabel
          : messages.firmwareRetryLabel;
      onTap = _checking ? null : _retryFlow;
    } else {
      label = _checking
          ? messages.firmwareCheckingLabel
          : messages.firmwareCheckVersionLabel;
      onTap = _checking || _demoUpgradeSuccess ? null : _checkVersion;
    }

    final enabled = onTap != null;
    final button = PetPrimaryActionButton(
      label: label,
      // 2026-10-29 用户口径（逐字）：「检查版本按钮应该也是红色的」——不再按档位切
      // 白卡，恒用珊瑚主行动面（3D 实体键）；不可用时也传一个空回调保持红色 / 白字，
      // 点击由外层 `IgnorePointer` 拦住，并淡到 55% 表示不可用。
      onTap: enabled ? onTap : () {},
      tone: PetSolidActionTone.primary,
      // 2026-11-12 用户口径（逐字）：「检查版本的按钮怎么高度那么小」——44 → 50dp，
      // 与设备族其它主按钮同档。
      height: 50,
      radius: PetRadius.glassControl,
      fontSize: PetTextSize.body,
      fontWeight: PetTextWeight.bold,
    );
    return SizedBox(
      width: double.infinity,
      child: enabled
          ? button
          : Opacity(opacity: 0.55, child: IgnorePointer(child: button)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final showProgress = _showProgress;
    final initialChecking = !_initialAutoCheckDone && _checking;
    // 终态失败（5/6）用 _failureMessage；下发/离线等瞬时错误用 _statusText。
    final notice = _failureMessage.isNotEmpty ? _failureMessage : _statusText;
    // 2026-10-08（第二轮口径）：本页并入全 App 极光底——设备设置族其余 6 个页面
    // 早已走共享极光底，只有固件升级页还停在暖白纯色上；这里换成 `PetAuroraScaffold`
    // （极光铺在 Scaffold 之下、Scaffold 透明）。`DeviceSettingsAppBar` 本来就是透明顶栏，
    // 内容与版式一行未动。
    return PopScope(
      // 2026-10-29 用户口径（逐字）：「怎么从固件升级页面返回，就直接返回到设备页面了，
      // 应该设备设置页面呀」——固件升级是设备设置页里的**内嵌视图**，系统返回键 /
      // 侧滑返回要先退回设置页，不能直接把整个设置路由 pop 掉。
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        widget.onBack();
      },
      child: PetAuroraScaffold(
        key: const ValueKey('firmware-upgrade-page'),
        appBar: DeviceSettingsAppBar(
          title: messages.firmwarePageTitle,
          onBack: widget.onBack,
        ),
        body: initialChecking
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox.square(
                      dimension: 34,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: PetColors.likeHeart,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      messages.firmwareCheckingProgress,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.body,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      key: const ValueKey('firmware-upgrade-scroll'),
                      // 2026-11-17 吸底适配复核：底栏 `PetDetailBottomBar` 自己
                      // 已经让过 `safeBottom`（且它在 `Column` 里另占一行，不压列表），
                      // 列表底部再补一次安全区会多出一条空带，这里只留 15。
                      padding: const EdgeInsets.fromLTRB(15, 15, 15, 15),
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(15, 25, 15, 20),
                          decoration: BoxDecoration(
                            color: PetColors.firmwareScreenSurface,
                            border: Border.all(
                              color: PetColors.firmwareScreenBorder,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: PetShadows.xs,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(child: _buildStatusIcon()),
                              const SizedBox(height: 16),
                              Text(
                                _pageTitle,
                                textAlign: TextAlign.center,
                                textScaler: deviceTextScaler,
                                style: const TextStyle(
                                  color: PetColors.firmwareScreenText,
                                  fontSize: PetTextSize.section,
                                  fontWeight: PetTextWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              _buildInfoRow(
                                label: messages.firmwareCurrentVersionLabel,
                                value: _currentVersion,
                              ),
                              _buildInfoRow(
                                label: messages.firmwareLatestVersionLabel,
                                value: _latestVersion ?? '-',
                                last: true,
                              ),
                              if (notice != null && !showProgress) ...[
                                const SizedBox(height: 12),
                                Text(
                                  notice,
                                  textAlign: TextAlign.center,
                                  textScaler: deviceTextScaler,
                                  style: const TextStyle(
                                    color: PetColors.firmwareScreenDanger,
                                    fontSize: PetTextSize.label,
                                    height: PetTextHeight.title,
                                    fontWeight: PetTextWeight.medium,
                                  ),
                                ),
                              ],
                              if (showProgress) ...[
                                const SizedBox(height: 20),
                                // 演示进度 12.5Hz 推进时只重建进度区块（进度条 + 百分比
                                // 文案），不再重建整页。
                                ValueListenableBuilder<double>(
                                  valueListenable: _demoProgress,
                                  builder: (context, _, _) =>
                                      _buildProgressSection(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  PetDetailBottomBar(child: _buildButtonRow()),
                ],
              ),
      ),
    );
  }
}

/// 胶囊式复合进度条：底部 9h 满宽轨道 + 珊瑚填充条 + 右端白字珊瑚胶囊。
///
/// 2026-11-10 用户口径（逐字）：「这里的进度条应该是一个从 0% 到 100% 的不断有炫光
/// 效果刷新的进度条，而不是现在这种左右来回刷新的进度条」「后端接口返回的进度条是
/// 0% 就显示 0%」——只剩**确定型**一支：进度用 260ms easeOutCubic 平滑推进，
/// 已填充段里叠一层一轮接一轮的炫光（材质与专属形象过程页那条进度条同源，见
/// `widgets/pet_progress_sweep.dart`）；0% 也照常显示「0%」胶囊，不画来回扫的亮块。
class _FirmwareProgressCapsule extends StatefulWidget {
  const _FirmwareProgressCapsule({
    required this.value,
    required this.shineActive,
  });

  final int value;

  /// 炫光是否运行（前台 + 系统未关闭动画）；为假时停在静止的一帧。
  final bool shineActive;

  @override
  State<_FirmwareProgressCapsule> createState() =>
      _FirmwareProgressCapsuleState();
}

class _FirmwareProgressCapsuleState extends State<_FirmwareProgressCapsule>
    with SingleTickerProviderStateMixin {
  /// 扫光相位：0 = 光带刚到填充左端外，1 = 已走出填充右端外。
  late final AnimationController _sweep;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: PetProgressBarStyle.sweepHighlightCycle,
      // 平台「关闭动画」开关不接管启停，由 [shineActive] 统一负责
      //（与 `GeneratingProgressBar` 同一口径）。
      animationBehavior: AnimationBehavior.preserve,
    );
    _syncRunState();
  }

  @override
  void didUpdateWidget(covariant _FirmwareProgressCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRunState();
  }

  void _syncRunState() {
    if (!mounted) return;
    if (widget.shineActive) {
      if (!_sweep.isAnimating) unawaited(_sweep.repeat());
    } else {
      // 静止的那一帧取「光已走出填充段」的位置：条上不留一条假的亮带。
      _sweep
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: widget.value.toDouble()),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) {
        final percent = animated.clamp(0, 100);
        return LayoutBuilder(
          builder: (context, constraints) {
            const pillMinWidth = 42.0;
            const pillGap = 4.0;
            final width = constraints.maxWidth;
            final fillable = math.max(0.0, width - pillMinWidth - pillGap);
            final fillWidth = fillable * percent / 100;
            final showFill = fillWidth > 0;
            return SizedBox(
              key: const ValueKey('firmware-upgrade-progress'),
              height: 19,
              width: double.infinity,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: AlignmentDirectional.centerStart,
                children: [
                  // 底部 9h 满宽轨道。
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 5,
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(
                        color: PetColors.firmwareScreenAccentSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  // 珊瑚填充条。
                  if (showFill)
                    Positioned(
                      left: 0,
                      top: 5,
                      width: fillWidth,
                      child: Container(
                        height: 9,
                        decoration: BoxDecoration(
                          color: PetColors.firmwareScreenAccent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  // 已填充段里的炫光：跟着已完成的量一轮接一轮地走。
                  if (showFill)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _sweep,
                          builder: (context, _) => CustomPaint(
                            painter: _FirmwareProgressShinePainter(
                              barWidth: width,
                              fillWidth: fillWidth,
                              sweep: _sweep.value,
                              active: widget.shineActive,
                            ),
                          ),
                        ),
                      ),
                    ),
                  // 填充条右端的百分比胶囊（0% 也照常显示）。
                  Positioned(
                    left: fillWidth,
                    top: 0,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 42),
                      height: 19,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: PetColors.firmwareScreenAccent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${percent.round()}%',
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.onCoral,
                          fontSize: PetTextSize.label,
                          fontWeight: PetTextWeight.medium,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// 已填充段上的炫光绘制：只负责把光带落到胶囊这条 9h 填充段上，光带本身
/// （宽度、周期、光色、强度）走 `paintProgressFillShimmer` 那一份共享口径
/// （AGENTS §56–§59），与专属形象过程页的进度条同源。
class _FirmwareProgressShinePainter extends CustomPainter {
  const _FirmwareProgressShinePainter({
    required this.barWidth,
    required this.fillWidth,
    required this.sweep,
    required this.active,
  });

  /// 整条胶囊（轨道）宽：光带宽度按它的比例取，两条进度条同一口径。
  final double barWidth;

  /// 当前填充段宽；为 0 时没有可发光的段，直接不画。
  final double fillWidth;

  /// 扫光相位 0~1。
  final double sweep;

  /// 为假（退后台 / 系统关闭动画）时不绘制。
  final bool active;

  static const _barTop = 5.0;
  static const _barHeight = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (!active || fillWidth <= 0.5) return;
    canvas.save();
    canvas.translate(0, _barTop);
    paintProgressFillShimmer(
      canvas,
      size: Size(barWidth, _barHeight),
      fill: Rect.fromLTWH(0, 0, fillWidth, _barHeight),
      sweep: sweep,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FirmwareProgressShinePainter oldDelegate) =>
      oldDelegate.sweep != sweep ||
      oldDelegate.fillWidth != fillWidth ||
      oldDelegate.barWidth != barWidth ||
      oldDelegate.active != active;
}
