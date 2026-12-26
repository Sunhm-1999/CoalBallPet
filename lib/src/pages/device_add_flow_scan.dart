import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../analytics/analytics_sampler.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/camera_providers.dart';
import '../camera/album_photo_picker.dart';
import '../camera/camera_messages.dart';
import '../camera/camera_permission.dart';
import '../camera/pet_camera.dart';
import '../camera/qr_scanner.dart';
import '../config/app_config.dart';
import '../config/app_log.dart';
import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_sticker_icon.dart';
import 'device_add_flow_painters.dart';
import 'device_add_flow_types.dart';

import '../theme/pet_typography.dart';

class DeviceAddScanHomePanel extends ConsumerStatefulWidget {
  const DeviceAddScanHomePanel({
    required this.scanAnimation,
    required this.safeBottom,
    required this.otherMethodsExpanded,
    required this.onToggleOtherMethods,
    required this.onBluetooth,
    required this.onPhoneQr,
    required this.onLicenseDetected,
    required this.onContinue,
    this.onCameraPermissionDeniedChanged,
    super.key,
  });

  final Animation<double> scanAnimation;
  final double safeBottom;

  /// 底部「其他添加方式」面板是否展开（由流程状态持有，见
  /// `DeviceAddFlowState.scanHomeMethodsExpanded`）。
  final bool otherMethodsExpanded;

  /// 点展开 / 收起时切换（写回流程状态）。
  final VoidCallback onToggleOtherMethods;

  final VoidCallback onBluetooth;
  final VoidCallback onPhoneQr;
  final ValueChanged<String> onLicenseDetected;
  final VoidCallback onContinue;

  /// 相机权限状态变化（`true` = 没权限、正在显示无权限版面）：父页面据此切换
  /// 透明页头 / 状态栏的深色档——有权限时页头压在相机上要暖白，没权限时压在
  /// 页面背景上要深墨。
  final ValueChanged<bool>? onCameraPermissionDeniedChanged;

  @override
  ConsumerState<DeviceAddScanHomePanel> createState() =>
      _DeviceAddScanHomePanelState();
}

class _DeviceAddScanHomePanelState extends ConsumerState<DeviceAddScanHomePanel>
    with WidgetsBindingObserver {
  /// 相机权限被拒 / 扫码器起不来：整块相机版面卸掉，改渲染无权限版面。
  ///
  /// 2026-11-20 用户口径（逐字）：「如果没有权限，此时进入会一直闪，改为进入后应该就
  /// 是没有扫码页，就是纯页面背景，然后有毛小球和需要相机权限的提示和下面的去开启的
  /// 按钮和相册按钮和下面的其他添加方式模块」。
  bool _cameraDenied = false;

  /// 相机权限预检结果：`null` = 还没查完（渲染中性占位，别先挂相机）。
  bool? _cameraGranted;

  /// 是否正在等系统授权框的回包。
  ///
  /// 系统授权框会让 App 短暂 `inactive → resumed`；不挡住这次 resumed，就会被
  /// 当成「从系统设置回来」再预检一遍，和仍在等待回包的申请抢跑，先闪一帧
  /// 无权限版面。
  bool _permissionRequestActive = false;

  String? _detectedLicense;
  bool _showSuccess = false;
  Timer? _successAdvanceTimer;

  /// 刷新状态后**刚刚失败过的那个码**：不立刻重新触发，避免相机还停在码上时
  /// 一返回就被再次推进同一个子页面（分享二维码失效 → 返回 → 又被推进去）。
  ///
  /// iOS 的扫码回调只在**有码**时上报，没有「码离开画面」事件，所以这里用
  /// 「最后一次看到它的时间」判定：只要它还持续出现在画面里，每次回调都会把
  /// 时间往后推，就一直不重复触发；把手机移开超过 [_staleLicenseWindow] 再对准
  /// 同一个码，按全新的扫码处理。
  String? _staleLicense;
  DateTime? _staleLicenseSeenAt;

  /// 同一个码「移开多久」之后才允许再次自动触发。
  static const Duration _staleLicenseWindow = Duration(seconds: 3);

  /// 当前正在跑的扫码驱动（[QrScannerView] 就绪后交出来、销毁时收回 `null`）。
  ///
  /// 「相册选图扫描」必须复用这台驱动（原因见 `QrImageScanner` 的注释），
  /// 这里只记引用、不 setState：它只在点击事件里被读取。
  QrScannerDriver? _scannerDriver;

  /// 相册选择 + 图片分析期间为 true：期间再点不重复拉起。
  bool _albumPickActive = false;

  /// 取景框边长：取景框在页面上垂直居中，半高 = 它的一半；取景框上下两侧的浮层
  /// （毛球 / 文案、相册按钮）都按它定位，避免两处各写一个 `126`。
  static const double _scanFrameSize = 252;

  /// 生产扫码驱动按语言缓存：**工厂身份必须稳定**，否则 [QrScannerView]
  /// 每次重建（识别到码之后 setState）都会重建驱动、重开相机
  /// （`_QrScannerViewState.didUpdateWidget` 比较的就是工厂身份）。
  QrScannerDriverFactory? _productionDriverFactory;

  /// 相机这条默认入口只上报一次 `method_select`（重新授权不再重复计数）。
  bool _cameraMethodReported = false;
  AppLanguage? _productionDriverFactoryLanguage;

  QrScannerDriverFactory _driverFactoryFor(AppLanguage language) {
    final cached = _productionDriverFactory;
    if (cached != null && _productionDriverFactoryLanguage == language) {
      return cached;
    }
    QrScannerDriver createDriver() => createDeviceQrScannerDriver(
      language: language,
      onError: (code) {
        // 按枚举名比较，避免本文件直接依赖扫码插件类型（类型由 QrScannerDriver 回调签名给出）。
        if (!'$code'.endsWith('permissionDenied')) return;
        if (_cameraDenied) return;
        // `errorBuilder` 在 build 期间调用，这里延后一帧再 setState。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _cameraDenied) return;
          setState(() {
            _cameraDenied = true;
            _cameraGranted = false;
          });
          _notifyPermissionDenied(true);
        });
      },
    );
    _productionDriverFactory = createDriver;
    _productionDriverFactoryLanguage = language;
    return createDriver;
  }

  void _handleQrDetected(String license, {String source = 'camera'}) {
    // 刚从子页面返回：同一个码还对着相机时先不重复推进（见 [_staleLicense]）。
    if (_staleLicense == license) {
      final seenAt = _staleLicenseSeenAt;
      final now = DateTime.now();
      if (seenAt != null && now.difference(seenAt) < _staleLicenseWindow) {
        _staleLicenseSeenAt = now;
        return;
      }
      _staleLicense = null;
      _staleLicenseSeenAt = null;
    }
    if (_detectedLicense == license) return;
    appLog('[DEVICE_QR_SCAN] 识别到设备二维码：$license');
    _trackScanResult(ok: true, source: source, rawKind: 'license');
    _successAdvanceTimer?.cancel();
    setState(() {
      _detectedLicense = license;
      _showSuccess = true;
    });
    widget.onLicenseDetected(license);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 750);
    _successAdvanceTimer = Timer(duration, () {
      if (!mounted) return;
      widget.onContinue();
    });
  }

  void _handleDriverChanged(QrScannerDriver? driver) {
    _scannerDriver = driver;
  }

  /// 「相册」入口：从相册选一张图 → 交给**同一台**扫码器分析 → 命中后走既有的
  /// 识别处理（设备 license 与分享邀请码的分支都在 [_handleQrDetected] 里）。
  ///
  /// 复用相机侧那台驱动是硬要求而不是省事：`mobile_scanner` 的图片分析在
  /// Android 端直接用当前 `MobileScanner` 实例（见 `QrImageScanner`）。
  Future<void> _scanFromAlbum() async {
    if (_albumPickActive) return;
    _trackMethodSelect('album');
    final messages = ref.read(firstUseMessagesProvider);
    setState(() => _albumPickActive = true);
    try {
      final file = await pickAlbumPhotoFile(
        context,
        language: messages.language,
      );
      // 用户取消选择（`file == null`）不提示：他没选任何图，不是失败。
      if (!mounted || file == null) return;
      // 显式标注成可选能力类型：`driver is QrImageScanner ? driver : null`
      // 会让推断落到基础接口上，后面的调用就拿不到 `scanImage`。
      final QrImageScanner? scanner = _scannerDriver is QrImageScanner
          ? _scannerDriver as QrImageScanner
          : null;
      if (scanner == null) {
        // 相机没起来（未授权 / 初始化失败）时驱动不在手上：图片分析必须借它，
        // 只能请用户回到「对准二维码扫描」这条主路径。
        _trackScanResult(
          ok: false,
          source: 'album',
          code: AnalyticsClientCodes.unsupported,
        );
        _showAlbumScanFailure(messages.albumScanUnavailable);
        return;
      }
      final license = await scanner.scanImage(file.path);
      if (!mounted) return;
      if (license == null) {
        _trackScanResult(
          ok: false,
          source: 'album',
          code: AnalyticsClientCodes.contract,
        );
        _showAlbumScanFailure(messages.albumScanNoCode);
        return;
      }
      appLog('[DEVICE_QR_SCAN] 相册图片识别到设备二维码：$license');
      _handleQrDetected(license, source: 'album');
    } on Object {
      // 读不出文件 / 平台不支持图片分析（如 iOS 模拟器）都按「这张图不行」提示。
      _trackScanResult(
        ok: false,
        source: 'album',
        code: AnalyticsClientCodes.unknown,
      );
      if (mounted) _showAlbumScanFailure(messages.photoSelectionFailed);
    } finally {
      if (mounted) {
        setState(() => _albumPickActive = false);
      } else {
        _albumPickActive = false;
      }
    }
  }

  void _showAlbumScanFailure(String message) {
    showFurballToast(
      context,
      message: message,
      variant: FurballToastVariant.error,
    );
  }

  /// 扫码/相册识别结果（04-A §14 `scan_result`；不传码值本身）。
  void _trackScanResult({
    required bool ok,
    required String source,
    String? rawKind,
    String? code,
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.scanResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.deviceAddFlow,
          flowId: AnalyticsFlowId.deviceAdd,
          params: <String, Object?>{
            'ok': ok,
            'source': source,
            'rawKind': ?rawKind,
            'code': ?code,
          },
        );
  }

  /// 添加方式（04-A §14 `method_select`）：相机与相册两条入口都在本面板。
  void _trackMethodSelect(String method) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.methodSelect,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.deviceAddFlow,
          flowId: AnalyticsFlowId.deviceAdd,
          params: <String, Object?>{'method': method},
        );
  }

  /// 相机权限结果（04-A §14 `permission_result`）。
  void _trackCameraPermission({
    required bool granted,
    bool deniedForever = false,
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.permissionResult,
          etype: AnalyticsEtype.result,
          pageId: AnalyticsPageId.deviceAddFlow,
          flowId: AnalyticsFlowId.deviceAdd,
          params: <String, Object?>{
            'permission': 'camera',
            'ok': granted,
            'deniedForever': deniedForever,
          },
        );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkCameraPermission());
  }

  /// 申请相机权限（挡住生命周期重入，见 [_permissionRequestActive]）。
  Future<CameraPermissionRequestResult> _requestCameraPermission() async {
    _permissionRequestActive = true;
    try {
      return await requestCameraPermission();
    } finally {
      _permissionRequestActive = false;
    }
  }

  /// 进入前先问一次相机权限：没授权就完全不挂相机（见 [checkCameraPermission]）。
  ///
  /// 「从未申请过」（[CameraPermissionState.notDetermined]）必须先主动申请一次：
  /// 只有走过系统授权请求，Android / iOS 才会真的弹出那张系统框；iOS 还只有走过
  /// `requestAccess` 才会在系统设置里生成「相机」开关，不申请的话「去开启」就是
  /// 死路（2026-11-24 用户口径（逐字）：「我现在 IOS 跳转系统设置后没有相机，
  /// 感觉像是 IOS 的本地权限没有开通相机」）。请求弹窗期间继续渲染毛球占位、
  /// 不挂相机，「不闪」的口径不变。
  Future<void> _checkCameraPermission() async {
    var state = await checkCameraPermission();
    if (!mounted) return;
    var granted = state == CameraPermissionState.granted;
    if (state == CameraPermissionState.notDetermined) {
      final result = await _requestCameraPermission();
      if (!mounted) return;
      state = result.state;
      granted = result.granted;
    }
    _trackCameraPermission(
      granted: granted,
      deniedForever:
          !granted &&
          (state == CameraPermissionState.deniedForever ||
              state == CameraPermissionState.restricted),
    );
    if (granted && !_cameraMethodReported) {
      // 扫码首页的相机是默认添加方式：授权成功即算选中（04-A §14 分流分母）。
      _cameraMethodReported = true;
      _trackMethodSelect('camera_scan');
    }
    setState(() {
      _cameraGranted = granted;
      // 相机曾因权限失败报错时，授权成功后要把失败态一起清掉，否则无权限版面
      // 会一直挂在屏幕上。
      if (granted) _cameraDenied = false;
    });
    _notifyPermissionDenied(!granted);
  }

  /// 把「是否无权限」通知给父页面（build 期间不能直接 setState，延后一帧）。
  void _notifyPermissionDenied(bool denied) {
    final notify = widget.onCameraPermissionDeniedChanged;
    if (notify == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      notify(denied);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 系统授权框自己的 inactive → resumed 不算「从系统设置回来」。
    if (_permissionRequestActive) return;
    // 从系统设置回来：把相机视图重新挂上，让扫码器再试一次（权限已开启就会成功）。
    if (state == AppLifecycleState.resumed &&
        (_cameraDenied || _cameraGranted == false)) {
      // 从系统设置回来：清掉失败态、重新预检一次，授权了就重新挂相机。
      setState(() {
        _cameraDenied = false;
        _cameraGranted = null;
      });
      _notifyPermissionDenied(false);
      unawaited(_checkCameraPermission());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _successAdvanceTimer?.cancel();
    super.dispose();
  }

  /// 相机权限缺失时的整页版面：纯页面背景（父页面铺的页底透出）+ 毛小球 +
  /// 权限提示 + 「去开启」+ 底部「其他添加方式」面板。
  ///
  /// 2026-11-20 用户口径（逐字）：「若没有相机权限，添加设备页面就不要显示出相册
  /// 订单图标和文案」——无权限时相册入口整块不渲染（没有相机也扫不了相册里的码，
  /// 留着只会把版面撑乱）。
  ///
  /// 2026-11-20 用户口径（逐字）：「如果没有权限，此时进入会一直闪，改为进入后应该就是
  /// 没有扫码页，就是纯页面背景，然后有毛小球和需要相机权限的提示和下面的去开启的按钮
  /// 和相册按钮和下面的其他添加方式模块」。
  Widget _permissionDeniedHome({
    required FirstUseMessageCatalog firstUse,
    required CameraMessageCatalog cameraMessages,
    required double viewportHeight,
  }) {
    // 相册按钮回到**有权限时**那条基线（原取景框下方 20dp）；上面的毛球 / 提示 /
    // 「去开启」贴着它上方 24dp 排，不再沿用「框上方 28」的锚点——那一版因为整组
    // 变高、又向上生长，毛球反而顶到了页面上半部（2026-11-20 用户口径（逐字）：
    // 「怎么上面的部分反而上移了」）。
    const frameHalf = _scanFrameSize / 2;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 24,
          right: 24,
          // 组底 = 相册按钮上沿 - 24dp：整组跟着相册按钮往下落，不再向上长。
          bottom: viewportHeight / 2 - frameHalf + 24,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MaoqiuButlerOrb(
                size: 96,
                animationKeyPrefix: 'device-add-scan-orb-denied',
              ),
              // 与「提示文案 → 去开启按钮」同一个间距（用户口径 2026-11-20：
              // 「需要相机权限的提示文案距离上面毛小球和下面的按钮的间距相同」）。
              const SizedBox(height: 16),
              Text(
                cameraMessages.scanPermissionRequiredHint,
                textAlign: TextAlign.center,
                textScaler: deviceAddTextScaler,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              // 按钮再单独往下让一档（用户口径 2026-11-20：「需要把去开启按钮单独
              // 下移动一些」）——文案离毛球仍是 16dp，按钮离文案 24dp。
              const SizedBox(height: 24),
              // 固定 160dp 胶囊：既不撑满整行，也不至于只剩「文案 + 内衬」那么窄。
              SizedBox(
                width: 160,
                child: PetFlatButton(
                  key: const ValueKey('device-add-scan-open-settings'),
                  label: cameraMessages.cameraPermissionOpenAction,
                  onTap: () => unawaited(_enableCameraPermission()),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DeviceAddOtherMethodsSheet(
            safeBottom: widget.safeBottom,
            messages: firstUse,
            expanded: widget.otherMethodsExpanded,
            onToggle: widget.onToggleOtherMethods,
            onBluetooth: widget.onBluetooth,
            onPhoneQr: widget.onPhoneQr,
          ),
        ),
      ],
    );
  }

  /// 「去开启」：系统还能弹授权框时先弹框（Android 底部那张「仅此次允许 /
  /// 使用应用时允许 / 不允许」），系统已经不再弹（iOS 拒绝过 / Android「禁止后
  /// 不再询问」）才跳系统设置里本 App 的权限页；跳转失败用 toast 兜底指路。
  ///
  /// 这样「去开启」永远不会在用户刚点完系统框「不允许」之后立刻把人丢进设置页：
  /// 是否弹框以原生返回的 `dialogShown` 为准，而不是靠猜。
  Future<void> _enableCameraPermission() async {
    final result = await _requestCameraPermission();
    if (!mounted) return;
    if (result.granted) {
      // 系统框里授权成功：重新预检一次，直接把相机挂回来。
      await _checkCameraPermission();
      return;
    }
    if (result.dialogShown) return;
    final opened = await openPetCameraSystemSettings();
    if (!mounted) return;
    if (opened) return;
    showFurballToast(
      context,
      message: ref.read(cameraMessagesProvider).cameraOpenSettingsFailedHint,
      variant: FurballToastVariant.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final firstUse = ref.watch(firstUseMessagesProvider);
    // 取景框与相机错误提示走摄像头目录：语言与 App 语言一致。
    final cameraMessages = ref.watch(cameraMessagesProvider);
    final driverFactory =
        ref.read(qrScannerDriverFactoryProvider) ??
        _driverFactoryFor(cameraMessages.language);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight = constraints.maxHeight;
        if (_cameraDenied || _cameraGranted == false) {
          return _permissionDeniedHome(
            firstUse: firstUse,
            cameraMessages: cameraMessages,
            viewportHeight: viewportHeight,
          );
        }
        if (_cameraGranted == null) {
          // 预检通常一两帧就回来：中性占位，避免先挂相机再拆。
          return const Center(
            child: MaoqiuButlerOrb(
              size: 96,
              animationKeyPrefix: 'device-add-scan-orb-checking',
            ),
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            QrScannerView(
              key: const ValueKey('device-add-camera-preview'),
              driverFactory: driverFactory,
              onDetected: _handleQrDetected,
              onDriverChanged: _handleDriverChanged,
            ),
            QrScannerViewfinder(
              animation: widget.scanAnimation,
              frameSize: _scanFrameSize,
              frameKey: const ValueKey('device-add-scan-visual'),
              license: _detectedLicense,
              showSuccess: _showSuccess,
              keyPrefix: 'device-add-scan',
              messages: cameraMessages,
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: viewportHeight / 2 + _scanFrameSize / 2 + 28,
              // 取景框上方：毛小球在上、提示文案在它下面（毛球与「帮助与反馈」同一枚
              // `MaoqiuButlerOrb`，全 App 只有这一个毛球形象）。
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MaoqiuButlerOrb(
                    size: 96,
                    animationKeyPrefix: 'device-add-scan-orb',
                  ),
                  const SizedBox(height: 10),
                  Text(
                    firstUse.aimAtDeviceQr,
                    textScaler: deviceAddTextScaler,
                    style: const TextStyle(
                      color: Color(0xFFF5F8FC),
                      fontSize: PetTextSize.section,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
            ),
            // 相册入口紧贴**取景框下面** 20dp：它是「瞄准二维码扫描」之外的第二条
            // 入口，放在取景框正下方一眼可见（用户口径 2026-10-14：「相册入口最好
            // 在扫描框的下面」）。展开「其他添加方式」时它**不隐藏、也不移动**
            // （用户口径 2026-10-14：「按钮位置不变，展开时也不隐藏」）——面板从底部
            // 升起后盖住它这一段是接受的；面板在同一 Stack 里更靠上层，并且面板
            // 自己吸收落在它范围内的点击，按钮被盖住的部分点不到、也不会穿透触发。
            Positioned(
              left: 0,
              right: 0,
              top: viewportHeight / 2 + _scanFrameSize / 2 + 20,
              child: Center(
                child: DeviceAddAlbumButton(
                  label: firstUse.albumPickLabel,
                  busy: _albumPickActive,
                  onTap: _scanFromAlbum,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: DeviceAddOtherMethodsSheet(
                safeBottom: widget.safeBottom,
                messages: firstUse,
                expanded: widget.otherMethodsExpanded,
                onToggle: widget.onToggleOtherMethods,
                onBluetooth: widget.onBluetooth,
                onPhoneQr: widget.onPhoneQr,
              ),
            ),
          ],
        );
      },
    );
  }
}

class DeviceAddOtherMethodsSheet extends StatelessWidget {
  const DeviceAddOtherMethodsSheet({
    required this.safeBottom,
    required this.expanded,
    required this.onToggle,
    required this.onBluetooth,
    required this.onPhoneQr,
    this.messages = const FirstUseMessageCatalog.chinese(),
    super.key,
  });

  final double safeBottom;

  /// 是否展开（受控）：2026-10-27 用户口径「从选择联网方式页面返回，应该是展开底部的
  /// 弹窗的状态，而不是自动关闭」——展开态由流程状态持有（
  /// `DeviceAddFlowState.scanHomeMethodsExpanded`），离开扫码首页再回来仍然原样展开。
  final bool expanded;

  /// 点「其他添加方式 / 选择添加方式」那一行时切换展开态。
  final VoidCallback onToggle;

  final VoidCallback onBluetooth;
  final VoidCallback onPhoneQr;

  /// 面板文案；缺省中文，由调用方传当前语言目录。
  final FirstUseMessageCatalog messages;

  /// 收起态 / 展开态的**可见高度**（都不含 `safeBottom`）。
  static const double collapsedHeight = 68;
  static const double expandedHeight = 199;

  @override
  Widget build(BuildContext context) {
    final expanded = this.expanded;
    // 面板整块**吸收点击**：它从底部升起时会盖住取景框下方那枚「相册」按钮的
    // 一部分（用户口径 2026-10-14：按钮不隐藏、位置不变），而面板根部的
    // `Container` 只画不拦——不拦的话，落在面板空白处的点击会穿透到下面那枚
    // 按钮上，变成「点面板把相册拉开了」。面板内自己的控件（方式卡片 / 展开
    // 开关）在更内层，命中优先，行为不变。
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {},
      child: Container(
        key: const ValueKey('device-add-method-sheet'),
        height:
            (expanded
                ? DeviceAddOtherMethodsSheet.expandedHeight
                : DeviceAddOtherMethodsSheet.collapsedHeight) +
            safeBottom,
        padding: EdgeInsets.fromLTRB(
          20,
          9,
          20,
          (expanded ? 18 : 13) + safeBottom,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F8FC),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          boxShadow: [
            BoxShadow(
              color: expanded
                  ? const Color(0x29493025)
                  : const Color(0x2E0C0908),
              offset: Offset(0, expanded ? -14 : -10),
              blurRadius: expanded ? 32 : 28,
            ),
          ],
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 46,
              child: GestureDetector(
                key: const ValueKey('device-add-method-toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      // 展开后换成「选择添加方式」：此时下面已经是可选的方式卡片。
                      expanded
                          ? messages.selectAddMethod
                          : messages.otherAddMethods,
                      textScaler: deviceAddTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.bodyLarge,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Transform.rotate(
                      angle: expanded ? math.pi : 0,
                      child: const SizedBox(
                        width: 14,
                        height: 14,
                        child: CustomPaint(
                          painter: DeviceAddChevronUpPainter(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (expanded)
              Positioned(
                left: 0,
                right: 0,
                top: 52,
                height: 56,
                child: DeviceAddMethodCard(
                  key: const ValueKey('device-add-method-bluetooth'),
                  label: messages.addViaBluetooth,
                  iconKind: 0,
                  onTap: onBluetooth,
                ),
              ),
            if (expanded)
              Positioned(
                left: 0,
                right: 0,
                top: 116,
                height: 56,
                child: DeviceAddMethodCard(
                  key: const ValueKey('device-add-method-phone-qr'),
                  label: messages.addViaPhoneQr,
                  iconKind: 1,
                  onTap: onPhoneQr,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class DeviceAddMethodCard extends StatelessWidget {
  const DeviceAddMethodCard({
    required this.label,
    required this.iconKind,
    required this.onTap,
    super.key,
  });

  final String label;
  final int iconKind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        // 次行动档（扁平口径）：白底 + 一条发丝描边 + 深墨字，落影下线。
        // 56 高、18 圆角、横 10 / 竖 8 内距与 38dp 图标块未动。
        decoration: BoxDecoration(
          color: PetFlatButtons.secondaryFace,
          border: Border.all(
            color: PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            // 2026-10-27 用户口径（附素材）：左边这枚图标换成 3D 贴纸
            //（蓝牙 + 加号 / 手机 + 宠物设备），贴纸自带底色，不再垫 38dp 的色块。
            // 2026-10-28 两轮：先「蓝牙图标小一些」38 → 32，同日「统一添加设备流程
            // 里面的图片图标」再收到全 App 那一档 **36**。
            SizedBox.square(
              dimension: 36,
              child: PetStickerIcon(
                iconKind == 0
                    ? PetAssets.deviceAddBluetoothIcon
                    : PetAssets.deviceAddPhoneQrIcon,
                size: 36,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                textScaler: deviceAddTextScaler,
                style: const TextStyle(
                  color: PetFlatButtons.secondaryInk,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 扫描页取景框下方的「相册」入口：从相册选一张图交给同一台扫码器分析。
///
/// 浮在相机预览上，故与同页的 `DeviceAddHeader(dark: true)` 走同一套暖白前景
/// 口径（§29 token 约束下的既有浮层配色，不新造一套）；按压反馈复用共享的
/// [PetPressable]（§57）。
///
/// **没有按钮外形**（用户口径 2026-10-14：「去掉外描边……也不要按钮，只要图标和
/// 文案」）：半透明底、发丝描边、圆角整块去掉，只剩图标与文案本身；两者各放大一档，
/// 让它们自己承担入口的可点感知。点击热区仍由内衬留白撑住，不因去掉底色而变小。
class DeviceAddAlbumButton extends StatelessWidget {
  const DeviceAddAlbumButton({
    required this.label,
    required this.onTap,
    this.busy = false,
    this.labelColor = const Color(0xFFF5F8FC),
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  /// 相册选择 / 图片分析进行中：置灰并忽略重复点击（避免连开两个相册）。
  final bool busy;

  /// 文案墨色：默认暖白（压在相机预览上）；无权限版面是浅色页底，传深墨。
  final Color labelColor;

  /// 图标盒边长 / 字号：**只有图标与文案**，所以两者都比带外形那版再大一档
  /// （24 → 30、15 → 18）；取景框 252 宽下横向仍很宽松。
  static const double iconSize = 30;
  static const double fontSize = 18;

  /// 图标与文案之间的间距。
  static const double _iconGap = 8;

  /// 内容四周的内衬：只为撑住点击热区与呼吸感，不是可见外形
  /// （竖向合计约 45dp，与去掉按钮前的可见高度同档，入口不至于变难点）。
  static const EdgeInsets _tapPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 10,
  );

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: busy ? 0.6 : 1,
      child: PetPressable(
        key: const ValueKey('device-add-album-button'),
        onTap: busy ? null : onTap,
        semanticLabel: label,
        child: Padding(
          padding: _tapPadding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 2026-10-27 用户口径（附素材）：「添加设备页，相册的图标也换一下」
              // ——自绘的相册线稿换成 3D 贴纸（青绿相纸 + 奶油相框 + 珊瑚爪印），
              // 尺寸沿用原来的 30dp，压在相机预览上仍清晰。
              const SizedBox.square(
                dimension: iconSize,
                child: PetStickerIcon(
                  PetAssets.deviceAddAlbumIcon,
                  size: iconSize,
                ),
              ),
              const SizedBox(width: _iconGap),
              Text(
                label,
                maxLines: 1,
                textScaler: deviceAddTextScaler,
                style: TextStyle(
                  color: labelColor,
                  fontSize: fontSize,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
