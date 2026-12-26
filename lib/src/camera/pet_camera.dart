import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../config/app_config.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_toast.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_flat_button.dart';
import 'camera_messages.dart';
import 'camera_permission.dart';

import '../theme/pet_typography.dart';

/// 打开系统设置里本 App 的权限页。
///
/// 相机插件本身不提供「跳系统设置」能力，这里**复用工程已有的 geolocator**
/// （`Geolocator.openAppSettings()` 在 iOS/Android 都是打开本 App 的系统设置页，
/// 没有新增依赖）。通道不可用（预览 / 桌面）或系统拒绝时返回 false。
typedef PetCameraSystemSettingsOpener = Future<bool> Function();

Future<bool> openPetCameraSystemSettings() async {
  try {
    return await Geolocator.openAppSettings().timeout(
      const Duration(seconds: 3),
      onTimeout: () => false,
    );
  } on Object {
    return false;
  }
}

typedef PetCameraDriverFactory = PetCameraDriver Function();

enum PetCameraFailureKind {
  permissionDenied,
  restricted,
  unavailable,
  captureFailed,
}

/// 拍照时的闪光灯档位。
///
/// [on] 只作用于按下快门的那一张照片（[FlashMode.always]），不把补光灯常亮成手电筒。
enum PetCameraFlashMode { off, auto, on }

final class PetCameraFailure implements Exception {
  const PetCameraFailure(this.kind);

  final PetCameraFailureKind kind;
}

abstract interface class PetCameraDriver {
  Size? get previewSize;

  Future<void> initialize();

  Widget buildPreview();

  Future<Uint8List> takePicture();

  /// 设置拍照闪光灯档位；返回当前设备是否接受这一档。
  ///
  /// 闪光灯是可选能力：设备不支持时返回 `false`，不能让它把整个相机初始化拖失败。
  Future<bool> setFlashMode(PetCameraFlashMode mode);

  Future<void> pausePreview();

  Future<void> resumePreview();

  Future<void> dispose();
}

PetCameraDriver createDevicePetCameraDriver() => DevicePetCameraDriver();

PetCameraDriver createPreviewPetCameraDriver() =>
    AssetPetCameraDriver(PetAssets.petSamoyed);

final class DevicePetCameraDriver implements PetCameraDriver {
  CameraController? _controller;
  bool _disposed = false;

  CameraController get _initializedController {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      throw const PetCameraFailure(PetCameraFailureKind.unavailable);
    }
    return controller;
  }

  @override
  Size? get previewSize => _controller?.value.previewSize;

  @override
  Future<void> initialize() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw const PetCameraFailure(PetCameraFailureKind.unavailable);
      }
      final description = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        description,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      _controller = controller;
      await controller.initialize();
      if (_disposed) await controller.dispose();
    } on PetCameraFailure {
      rethrow;
    } on CameraException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        PetCameraFailure(_failureKindForCameraCode(error.code)),
        stackTrace,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        const PetCameraFailure(PetCameraFailureKind.unavailable),
        stackTrace,
      );
    }
  }

  @override
  Widget buildPreview() => CameraPreview(_initializedController);

  @override
  Future<Uint8List> takePicture() async {
    try {
      final file = await _initializedController.takePicture();
      return await file.readAsBytes();
    } on CameraException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        PetCameraFailure(
          _failureKindForCameraCode(error.code, capturing: true),
        ),
        stackTrace,
      );
    } catch (error, stackTrace) {
      Error.throwWithStackTrace(
        const PetCameraFailure(PetCameraFailureKind.captureFailed),
        stackTrace,
      );
    }
  }

  @override
  Future<bool> setFlashMode(PetCameraFlashMode mode) async {
    try {
      await _initializedController.setFlashMode(switch (mode) {
        PetCameraFlashMode.off => FlashMode.off,
        PetCameraFlashMode.auto => FlashMode.auto,
        PetCameraFlashMode.on => FlashMode.always,
      });
      return true;
    } on Object {
      // 有些机型/模拟器没有补光灯，或当前镜头不接受该档位；这只是可选能力，
      // 不应把已经打开的取景判成不可用。调用方按 `false` 隐藏/禁用闪光灯。
      return false;
    }
  }

  @override
  Future<void> pausePreview() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.pausePreview();
    } on CameraException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        PetCameraFailure(
          _failureKindForCameraCode(error.code, capturing: true),
        ),
        stackTrace,
      );
    }
  }

  @override
  Future<void> resumePreview() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      await controller.resumePreview();
    } on CameraException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        PetCameraFailure(_failureKindForCameraCode(error.code)),
        stackTrace,
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}

PetCameraFailureKind _failureKindForCameraCode(
  String code, {
  bool capturing = false,
}) {
  return switch (code) {
    'CameraAccessDenied' ||
    'CameraAccessDeniedWithoutPrompt' => PetCameraFailureKind.permissionDenied,
    'CameraAccessRestricted' => PetCameraFailureKind.restricted,
    _ when capturing => PetCameraFailureKind.captureFailed,
    _ => PetCameraFailureKind.unavailable,
  };
}

/// Asset-backed camera used only by explicit previews and widget tests.
final class AssetPetCameraDriver implements PetCameraDriver {
  AssetPetCameraDriver(this.assetName);

  final String assetName;

  @override
  Size get previewSize => const Size(1300, 1000);

  @override
  Future<void> initialize() async {}

  @override
  Widget buildPreview() => Image.asset(assetName, fit: BoxFit.cover);

  @override
  Future<Uint8List> takePicture() async {
    final data = await rootBundle.load(assetName);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Future<bool> setFlashMode(PetCameraFlashMode mode) async => true;

  @override
  Future<void> pausePreview() async {}

  @override
  Future<void> resumePreview() async {}

  @override
  Future<void> dispose() async {}
}

class PetCameraViewportController {
  _PetCameraViewportState? _state;

  /// 当前取景失败原因（null = 正常取景）。
  ///
  /// 页面可监听它来收起快门 / 引导文案：权限未开启时取景框会给出「去系统设置 /
  /// 重试」两个恢复入口，底下那枚按不动的快门就不该继续留在屏幕上。
  final ValueNotifier<PetCameraFailureKind?> failure =
      ValueNotifier<PetCameraFailureKind?>(null);

  /// 相机权限预检是否还没结果（页面**首帧**就是 true）。
  ///
  /// 页面的 build 早于取景组件的 `initState`：如果这里默认 false，首帧会把底部控制带、
  /// 快门等「压相机」的浮层照常画出来，等取景组件置位后再收起 —— 那一下就是用户看到的
  /// 黑闪（2026-11-20 用户口径：「点击创建宠物进入还是不对……还是会闪一下」）。
  /// 默认 `true`（=. 还不知道），预检拿到结果 / 确认态直接拍照时再置 false。
  final ValueNotifier<bool> permissionPending = ValueNotifier<bool>(true);

  /// 当前相机是否接受闪光灯档位（默认 true，初始化完成后由取景组件更新）。
  final ValueNotifier<bool> flashAvailable = ValueNotifier<bool>(true);

  Future<Uint8List?> takePicture() async => _state?.takePicture();

  void _attach(_PetCameraViewportState state) => _state = state;

  void _detach(_PetCameraViewportState state) {
    if (identical(_state, state)) _state = null;
  }
}

class PetCameraViewport extends StatefulWidget {
  const PetCameraViewport({
    required this.controller,
    required this.driverFactory,
    required this.capturedPhoto,
    this.failureMessageBuilder,
    this.language = AppLanguage.chinese,
    this.openSystemSettings = openPetCameraSystemSettings,
    this.flashMode = PetCameraFlashMode.off,
    super.key,
  });

  final PetCameraViewportController controller;
  final PetCameraDriverFactory driverFactory;
  final Uint8List? capturedPhoto;
  final String Function(PetCameraFailureKind)? failureMessageBuilder;

  /// 失败提示语言；缺省中文，与既有口径一致。
  final AppLanguage language;

  /// 拍照闪光灯档位；取景重建（例如从后台回来）后也会重新应用。
  final PetCameraFlashMode flashMode;

  /// 权限失败时「去系统设置开启」的落地动作；测试 / 预览可注入。
  final PetCameraSystemSettingsOpener openSystemSettings;

  @override
  State<PetCameraViewport> createState() => _PetCameraViewportState();
}

class _PetCameraViewportState extends State<PetCameraViewport>
    with WidgetsBindingObserver {
  PetCameraDriver? _driver;
  PetCameraFailureKind? _failure;
  bool _ready = false;

  /// 权限预检是否已有结论（true = 已确认有权限、相机正在启动 / 已就绪）。
  ///
  /// 只影响「还没就绪」那几帧的占位：预检中保持浅色（无权限时不会先闪黑底），
  /// 预检通过后换成纯黑底（2026-11-20 用户口径：与「添加分享宠物」扫码页一致——
  /// 先黑底，再打开相机）。
  bool _permissionCheckResolved = false;
  bool _capturing = false;
  bool _initializing = false;

  /// 是否真的进过后台 / 被系统打断过。
  bool _paused = false;

  /// 是否刚刚从「去系统设置开启」跳到系统设置、等用户回来。
  ///
  /// 只在**我们自己发起**的跳设置之后才自动重试一次。Android / MIUI 在录屏、
  /// 刷新率切换等场景会把 `inactive → resumed` 连续补发成高频事件（见
  /// 2026-10-28 日志），若每个 `resumed` 都重试，重试按钮的 loading 会跟着
  /// 反复出现，表现为爆闪。普通回前台不再自动重试，交给面板上的「重试」。
  bool _retryAfterSettings = false;

  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);
    WidgetsBinding.instance.addObserver(this);
    if (widget.capturedPhoto == null) {
      widget.controller.permissionPending.value = true;
      unawaited(_initializeWithPermissionCheck());
    } else {
      // 确认态直接展示已拍照片：没有预检，别把浮层一直藏着。
      widget.controller.permissionPending.value = false;
    }
  }

  /// 先预检相机权限、再起相机。
  ///
  /// 2026-11-20 用户口径（逐字）：「为啥进入，先显示了带有拍摄按钮的页面，然后再显示
  /// 没有权限的页面」——原先直接 `_initialize()`，权限被拒时要等相机启动失败才切到
  /// 权限版面，中间那几秒快门与引导文案都还在。预检不过就**根本不挂相机**，直接进
  /// 权限版面（毛球 + 一行提示 + 去开启；相册入口已按 2026-11-20 口径下线）。
  Future<void> _initializeWithPermissionCheck() async {
    var state = await checkCameraPermission();
    if (!mounted) return;
    // 「从未申请过」（Android / iOS 全新安装）必须先主动申请一次：只有走过系统
    // 授权请求，Android 才会弹出「仅此次允许 / 使用应用时允许」那张系统框，iOS
    // 也才会在系统设置里生成「相机」开关，否则「去开启」是死路（2026-11-24 用户
    // 口径（逐字）：「我现在 IOS 跳转系统设置后没有相机，感觉像是 IOS 的本地权限
    // 没有开通相机」）。请求弹窗期间仍按 pending 藏着快门与引导文案。
    if (state == CameraPermissionState.notDetermined) {
      final result = await requestCameraPermission();
      if (!mounted) return;
      state = result.state;
    }
    final granted = state == CameraPermissionState.granted;
    // 预检（含首次系统弹窗）有结论了：无权限走权限版面；有权限进入「黑底 + 起相机」。
    _permissionCheckResolved = true;
    if (!granted) {
      _setFailure(
        state == CameraPermissionState.restricted
            ? PetCameraFailureKind.restricted
            : PetCameraFailureKind.permissionDenied,
      );
      return;
    }
    setState(() {});
    // 有权限：相机就绪（或失败）时才把 pending 收掉，别在初始化那几帧又把
    // 底部控制带 / 快门露出来。
    await _initialize();
  }

  @override
  void didUpdateWidget(PetCameraViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
      _publishFailure(_failure);
    }
    if (oldWidget.driverFactory != widget.driverFactory) {
      // 失败态下不因工厂变化再自动重试：重试入口在面板上，避免失败 ↔ 重建来回抖。
      if (_failure == null) unawaited(_initialize());
      return;
    }
    if (oldWidget.flashMode != widget.flashMode) {
      final driver = _driver;
      if (_ready && driver != null) {
        unawaited(_syncFlashMode(driver, _generation));
      }
    }
    if (oldWidget.capturedPhoto != null && widget.capturedPhoto == null) {
      final driver = _driver;
      if (_ready && driver != null) {
        widget.controller.permissionPending.value = false;
        unawaited(_resumePreview(driver));
      } else {
        widget.controller.permissionPending.value = true;
        unawaited(_initializeWithPermissionCheck());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // 普通回前台（后台释放过取景、此前没有失败）照旧重建；
        // **权限 / 相机失败态只认「去系统设置」回来后的一次重试**。
        // Android / MIUI 录屏或刷新率切换时会把 inactive → resumed 连续补发成
        // 高频事件，失败态若每个 resumed 都重试，重试按钮的 loading 会反复出现。
        final failure = _failure;
        final ordinaryResume =
            failure == null || failure == PetCameraFailureKind.captureFailed;
        // 首次授权弹窗会先打断前台：那次 resumed 不能自己起相机，否则会和仍在等待
        // `requestAccess` 回包的预检抢跑（先失败一次、再被预检掀掉）。授权流程的
        // 收尾统一交给 [_initializeWithPermissionCheck]。
        final shouldRetry =
            _paused &&
            _permissionCheckResolved &&
            (ordinaryResume || _retryAfterSettings);
        _paused = false;
        _retryAfterSettings = false;
        if (shouldRetry &&
            widget.capturedPhoto == null &&
            !_ready &&
            (_driver == null || failure != null)) {
          unawaited(_initialize());
        }
        break;
      case AppLifecycleState.inactive ||
          AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _paused = true;
        if (_ready) _releaseDriver();
    }
  }

  Future<void> _initialize() async {
    if (_initializing) return;
    _initializing = true;
    try {
      final generation = ++_generation;
      final oldDriver = _driver;
      _driver = null;
      _ready = false;
      if (mounted) setState(() {});
      await oldDriver?.dispose();
      if (!mounted || generation != _generation) return;

      final driver = widget.driverFactory();
      _driver = driver;
      try {
        await driver.initialize();
        if (!mounted || generation != _generation) {
          await driver.dispose();
          return;
        }
        // 成功才清失败态：重试期间面板保持可见，不出现「面板 → 黑屏 → 面板」的爆闪。
        _setFailure(null);
        widget.controller.permissionPending.value = false;
        setState(() => _ready = true);
        // 设置闪光灯要等相机就绪；它是可选能力，失败不回滚已经可用的取景。
        unawaited(_syncFlashMode(driver, generation));
      } on PetCameraFailure catch (failure) {
        if (!mounted || generation != _generation) return;
        _setFailure(failure.kind);
      } on Object catch (error, stackTrace) {
        if (!mounted || generation != _generation) return;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'pet_camera',
            context: ErrorDescription('initializing the camera'),
          ),
        );
        _setFailure(PetCameraFailureKind.unavailable);
      }
    } finally {
      _initializing = false;
      // 同一失败重试时 `_setFailure` 不会再触发重建：这里补一次，让「重试」的
      // loading 收回去，别转圈转到下一次进入。
      if (mounted) setState(() {});
    }
  }

  Future<void> _syncFlashMode(PetCameraDriver driver, int generation) async {
    final mode = widget.flashMode;
    final available = await driver.setFlashMode(mode);
    if (!mounted ||
        generation != _generation ||
        !identical(_driver, driver) ||
        widget.flashMode != mode) {
      return;
    }
    widget.controller.flashAvailable.value = available;
  }

  Future<void> _resumePreview(PetCameraDriver driver) async {
    try {
      await driver.resumePreview();
    } on PetCameraFailure catch (failure) {
      _setFailure(failure.kind);
    } on Object catch (error, stackTrace) {
      if (!mounted) return;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'pet_camera',
          context: ErrorDescription('resuming the camera preview'),
        ),
      );
      _setFailure(PetCameraFailureKind.unavailable);
    }
  }

  Future<Uint8List?> takePicture() async {
    final driver = _driver;
    if (!_ready || _capturing || driver == null) return null;
    _capturing = true;
    try {
      final photo = await driver.takePicture();
      await driver.pausePreview();
      return photo;
    } on PetCameraFailure catch (failure) {
      _setFailure(failure.kind);
      return null;
    } finally {
      _capturing = false;
    }
  }

  void _setFailure(PetCameraFailureKind? failure) {
    if (!mounted) return;
    // 已有结论（失败 / 恢复）：页面可以恢复自己的浮层。
    widget.controller.permissionPending.value = false;
    if (_failure != failure) {
      setState(() => _failure = failure);
    }
    _publishFailure(failure);
  }

  /// 把失败原因同步给持有 controller 的页面（页面据此收起快门 / 引导文案）。
  ///
  /// **延到帧后**再改 ValueNotifier：失败与重试也可能发生在 `didUpdateWidget`
  /// 这类构建阶段，直接通知会让正在构建的父级 `ValueListenableBuilder` 触发
  /// “setState() called during build”。
  void _publishFailure(PetCameraFailureKind? failure) {
    final notifier = widget.controller.failure;
    if (notifier.value == failure) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = widget.controller.failure;
      if (current.value != failure) current.value = failure;
    });
  }

  void _releaseDriver() {
    _generation += 1;
    final driver = _driver;
    _driver = null;
    _ready = false;
    if (driver != null) unawaited(driver.dispose());
  }

  @override
  void dispose() {
    if (widget.controller.permissionPending.value) {
      widget.controller.permissionPending.value = false;
    }
    widget.controller._detach(this);
    WidgetsBinding.instance.removeObserver(this);
    _releaseDriver();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final capturedPhoto = widget.capturedPhoto;
    if (capturedPhoto != null) {
      return Image.memory(
        capturedPhoto,
        fit: BoxFit.cover,
        cacheWidth: 720,
        gaplessPlayback: true,
      );
    }
    final driver = _driver;
    if (_ready && driver != null) return _cameraPreview(driver);
    final failure = _failure;
    // 相机还没就绪且没有失败：分两段占位。
    //
    // 1) **权限预检还没结论**：保持浅色占位（页面背景 + 毛球）。无权限时预检失败会
    //    直接切到权限版面（也是浅色页底），这一段不会让用户看到「黑 → 浅」的闪。
    // 2) **已确认有权限、相机正在启动**：纯黑底，与「添加分享宠物」扫码页一致
    //    （2026-11-20 用户口径（逐字）：「有权限时，点击创建宠物进入的页面，怎么是层
    //    白底，应该跟添加分享宠物一样，先是一个黑底，然后打开相机」）。
    if (!_ready && failure == null) {
      if (!_permissionCheckResolved) {
        return const Stack(
          fit: StackFit.expand,
          children: [
            PetAppBackground(),
            Center(
              child: MaoqiuButlerOrb(
                size: 96,
                animationKeyPrefix: 'pet-camera-permission-orb',
              ),
            ),
          ],
        );
      }
      return const ColoredBox(color: Colors.black);
    }
    return ColoredBox(
      color: const Color(0xFF111827),
      child: failure == null ? const SizedBox.expand() : _failurePanel(failure),
    );
  }

  /// 权限 / 不可用时的恢复面板：文案下面直接给「去系统设置开启」与「重试」。
  ///
  /// 2026-11-20 用户口径（逐字）：「创建宠物页面也是，没有权限的时候不显示相册入口」
  /// （与当天「添加设备页面」同一条规则）——权限版面不再渲染任何相册入口，只留
  /// 毛球 + 权限提示 + 「去开启」。
  ///
  /// 用户口径 2026-10-28：相机权限被关掉后，再进来不能只剩两行字——要能重新拉起
  /// 授权（部分 Android 首次拒绝后仍可再弹）或一键跳到系统设置改权限。
  Widget _failurePanel(PetCameraFailureKind failure) {
    final messages = CameraMessageCatalog(widget.language);
    // 相机权限被拒：换成与「添加设备」扫码页同一套版面——毛小球 + 一行权限提示 +
    // 「去开启」。2026-11-20 用户口径（逐字）：「没有开启权限的创建宠物的页面的提示
    // 需要改一下，就是一个毛小球形象，下面是跟添加设备一样的权限提示，然后下面加一个
    // 一样的去开启的按钮」。
    if (failure == PetCameraFailureKind.permissionDenied &&
        widget.failureMessageBuilder == null) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final copy = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MaoqiuButlerOrb(
                size: 96,
                animationKeyPrefix: 'pet-camera-permission-orb',
              ),
              // 与「提示文案 → 去开启按钮」同一个间距（用户口径 2026-11-20：
              // 「需要相机权限的提示文案距离上面毛小球和下面的按钮的间距相同」）。
              const SizedBox(height: 16),
              Text(
                messages.cameraPermissionRequiredHint,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  // 浅色草坪页底：与「我的」等浅色页同一支深墨。
                  color: Color(0xFF111827),
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              // 按钮再单独往下让一档（用户口径 2026-11-20：「需要把去开启按钮单独
              // 下移动一些」）——文案离毛球仍是 16dp，按钮离文案 24dp。
              const SizedBox(height: 24),
              SizedBox(
                width: 160,
                child: PetFlatButton(
                  key: const ValueKey('pet-camera-open-settings'),
                  label: messages.cameraPermissionOpenAction,
                  height: PetSizes.controlSmall,
                  fontSize: PetTextSize.label,
                  onTap: () => unawaited(_openSystemSettings()),
                ),
              ),
            ],
          );
          // 全屏取景页：与「添加设备」扫码页**同一套锚点**——文案组贴着虚拟取景框
          // （252，与扫码页同尺寸）上方 24dp。相册入口已按 2026-11-20 口径从权限版面
          // 下线，这里只剩文案组。
          if (height >= 520) {
            const frameHalf = 126.0;
            return Stack(
              fit: StackFit.expand,
              children: [
                // 权限版面整块换成页面背景（2026-11-20 用户口径：「创建宠物的页面
                // 背景在没有权限的时候也要改为使用页面背景」），并把状态栏图标转深。
                const Positioned.fill(child: PetAppBackground()),
                const Positioned.fill(
                  child: IgnorePointer(
                    child: AnnotatedRegion<SystemUiOverlayStyle>(
                      value: SystemUiOverlayStyle(
                        statusBarColor: Colors.transparent,
                        statusBarIconBrightness: Brightness.dark,
                        statusBarBrightness: Brightness.light,
                        systemNavigationBarColor: Color(0xFFF5F8FC),
                        systemNavigationBarIconBrightness: Brightness.dark,
                      ),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
                Positioned(
                  left: PetSpacing.s6,
                  right: PetSpacing.s6,
                  bottom: height / 2 - frameHalf + 24,
                  child: copy,
                ),
              ],
            );
          }
          // 弹窗档（我的 → 添加宠物 的 1.3 取景框）：高度不够摆两段锚点，收成一列。
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSpacing.s6,
                vertical: PetSpacing.s4,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [...copy.children],
              ),
            ),
          );
        },
      );
    }
    final canOpenSettings = failure == PetCameraFailureKind.permissionDenied;
    final canRetry =
        canOpenSettings || failure == PetCameraFailureKind.unavailable;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s6,
          vertical: PetSpacing.s4,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.failureMessageBuilder?.call(failure) ??
                      _messageForFailure(failure, widget.language),
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                if (canOpenSettings || canRetry)
                  const SizedBox(height: PetSpacing.s3),
                if (canOpenSettings)
                  PetFlatButton(
                    key: const ValueKey('pet-camera-open-settings'),
                    label: messages.cameraOpenSettingsLabel,
                    height: PetSizes.controlSmall,
                    fontSize: PetTextSize.label,
                    expand: true,
                    onTap: () => unawaited(_openSystemSettings()),
                  ),
                if (canOpenSettings && canRetry)
                  const SizedBox(height: PetSpacing.s2),
                if (canRetry)
                  PetFlatButton(
                    key: const ValueKey('pet-camera-retry'),
                    label: messages.retryLabel,
                    tone: canOpenSettings
                        ? PetFlatButtonTone.secondary
                        : PetFlatButtonTone.primary,
                    height: PetSizes.controlSmall,
                    fontSize: PetTextSize.label,
                    expand: true,
                    loading: _initializing,
                    onTap: () => unawaited(_initialize()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 跳系统设置里本 App 的权限页；失败时用 toast 兜底指路。
  Future<void> _openSystemSettings() async {
    // 先挂牌再跳：Android 的开设置是异步的，resumed 可能先于本方法返回。
    _retryAfterSettings = true;
    final opened = await widget.openSystemSettings();
    if (!mounted) return;
    if (opened) return;
    _retryAfterSettings = false;
    showFurballToast(
      context,
      message: CameraMessageCatalog(
        widget.language,
      ).cameraOpenSettingsFailedHint,
      variant: FurballToastVariant.error,
    );
  }

  Widget _cameraPreview(PetCameraDriver driver) {
    final previewSize = driver.previewSize;
    if (previewSize == null || previewSize.isEmpty) {
      return driver.buildPreview();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: previewSize.height,
              height: previewSize.width,
              child: driver.buildPreview(),
            ),
          ),
        );
      },
    );
  }
}

String _messageForFailure(PetCameraFailureKind failure, AppLanguage language) {
  final messages = CameraMessageCatalog(language);
  return switch (failure) {
    PetCameraFailureKind.permissionDenied =>
      messages.cameraPermissionDeniedHint,
    PetCameraFailureKind.restricted => messages.cameraRestrictedHint,
    PetCameraFailureKind.unavailable => messages.cameraUnavailableHint,
    PetCameraFailureKind.captureFailed => messages.cameraCaptureFailedHint,
  };
}
