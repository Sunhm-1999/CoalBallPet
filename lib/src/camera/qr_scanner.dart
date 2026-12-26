import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../config/app_config.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_accent_capsule.dart';
import 'camera_messages.dart';

import '../theme/pet_typography.dart';

typedef QrScannerDriverFactory = QrScannerDriver Function();

/// A camera-backed driver that decodes QR codes from the live preview.
abstract interface class QrScannerDriver {
  Future<void> initialize();

  Widget buildView();

  /// Raw payloads decoded from the camera preview.
  Stream<String> get barcodes;

  Future<void> pause();

  Future<void> resume();

  Future<void> dispose();
}

/// 扫码驱动的**可选能力**：把一张**相册图片**交给同一台扫码器分析。
///
/// 为什么单独一个接口（AGENTS §56/§58）：`mobile_scanner` 的
/// `analyzeImage(path)` 不是纯 Dart 解码 —— Android 端它直接用**当前已启动的**
/// `MobileScanner` 实例（`MobileScannerHandler.analyzeImage` 里对 `mobileScanner!!`
/// 解引用）做 MLKit 分析，所以「相册选图扫描」不能另起一台扫码器，必须复用
/// 预览中那台正在跑的驱动。这里声明成独立接口而不是给 [QrScannerDriver] 加成员：
/// 预览/测试用的 [AssetQrScannerDriver] 与既有注入的 fake 只需实现基础接口，
/// 调用方按 `is QrImageScanner` 判断这台驱动是否支持图片分析。
abstract interface class QrImageScanner {
  /// 分析 [path] 指向的图片，返回第一个二维码内容；图里没有二维码返回 `null`。
  ///
  /// 平台不支持（如 iOS 模拟器）或分析失败时抛异常，由调用方决定提示口径。
  Future<String?> scanImage(String path);
}

/// 生产扫码驱动；[language] 决定相机错误提示语言（缺省中文）。
///
/// [onError] 把 `MobileScanner` 的失败码透出给宿主页（在 `errorBuilder` 里调用，
/// 也就是 **build 期间**——宿主必须延后一帧再 setState）。2026-11-20：没有相机权限
/// 时扫码页原先会在「黑底 ↔ 错误文案」之间反复重建（用户口径：「进入会一直闪」），
/// 宿主收到 [MobileScannerErrorCode.permissionDenied] 后改渲染无权限版面、直接
/// 卸掉相机视图，闪烁即停止。
QrScannerDriver createDeviceQrScannerDriver({
  AppLanguage language = AppLanguage.chinese,
  void Function(MobileScannerErrorCode code)? onError,
}) => MobileScannerQrScannerDriver(language: language, onError: onError);

/// Asset-backed scanner used only by explicit previews and widget tests.
QrScannerDriver createPreviewQrScannerDriver() =>
    AssetQrScannerDriver(PetAssets.petSamoyed);

final class MobileScannerQrScannerDriver
    implements QrScannerDriver, QrImageScanner {
  MobileScannerQrScannerDriver({
    this.language = AppLanguage.chinese,
    this.onError,
  });

  /// 相机错误提示语言。
  final AppLanguage language;

  /// 扫码器失败码回调（见 [createDeviceQrScannerDriver] 的说明）。
  final void Function(MobileScannerErrorCode code)? onError;

  MobileScannerController? _controller;
  StreamSubscription<BarcodeCapture>? _subscription;
  final _barcodes = StreamController<String>.broadcast();

  @override
  Stream<String> get barcodes => _barcodes.stream;

  @override
  Future<void> initialize() async {
    if (_controller != null) return;
    final controller = MobileScannerController(
      facing: CameraFacing.back,
      // Use `normal` (not `noDuplicates`): on Android, `noDuplicates` only
      // reports a given payload once for the whole camera session, so tapping
      // "重新扫描" on the same license could never re-detect it. Repeated
      // payloads are de-duplicated by the consuming UI instead.
      detectionSpeed: DetectionSpeed.normal,
      // The Android default is 1920x1080; a lower analysis resolution keeps
      // MediaTek/MIUI devices from starving the preview buffer queue.
      cameraResolution: const Size(1280, 720),
      // Disabled: the suggestion-based auto zoom keeps zooming on a held QR
      // (1.0 -> 1.7+), pushing it out of frame and stalling re-scans.
      formats: const [BarcodeFormat.qrCode],
    );
    _controller = controller;
    _subscription = controller.barcodes.listen((capture) {
      for (final barcode in capture.barcodes) {
        final value = barcode.rawValue?.trim();
        if (value == null || value.isEmpty) continue;
        _barcodes.add(value);
      }
    });
  }

  @override
  Widget buildView() {
    final controller = _controller;
    if (controller == null) {
      return const ColoredBox(color: Color(0xFF111827));
    }
    return MobileScanner(
      controller: controller,
      fit: BoxFit.cover,
      placeholderBuilder: (context) =>
          const ColoredBox(color: Color(0xFF111827)),
      errorBuilder: (context, error) {
        // build 期间：只通知、不在这里 setState（宿主自行延后一帧）。
        onError?.call(error.errorCode);
        return ColoredBox(
          color: const Color(0xFF111827),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _messageForScannerError(error.errorCode, language),
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: PetColors.onCoral,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Future<void> pause() async {
    try {
      await _controller?.pause();
    } on MobileScannerException {
      // Camera was not running; nothing to pause.
    }
  }

  /// 从相册图片里读二维码：复用相机的这台扫码器（见 [QrImageScanner]）。
  ///
  /// 只扫二维码（与预览同一口径，`formats` 只给 `qrCode`）；`analyzeImage` 在
  /// iOS 模拟器上不受支持，会抛 `UnsupportedError`，由调用方提示。
  @override
  Future<String?> scanImage(String path) async {
    final controller = _controller;
    if (controller == null) return null;
    final capture = await controller.analyzeImage(
      path,
      formats: const [BarcodeFormat.qrCode],
    );
    final barcodes = capture?.barcodes ?? const <Barcode>[];
    for (final barcode in barcodes) {
      final value = barcode.rawValue?.trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  @override
  Future<void> resume() async {
    try {
      await _controller?.start();
    } on MobileScannerException {
      // The scanner may have been disposed while the app was in background.
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
    if (!_barcodes.isClosed) await _barcodes.close();
  }
}

String _messageForScannerError(
  MobileScannerErrorCode code,
  AppLanguage language,
) {
  final messages = CameraMessageCatalog(language);
  return switch (code) {
    MobileScannerErrorCode.permissionDenied =>
      messages.scanPermissionDeniedHint,
    MobileScannerErrorCode.unsupported => messages.scanUnsupportedHint,
    _ => messages.scanOpenFailedHint,
  };
}

final class AssetQrScannerDriver implements QrScannerDriver {
  AssetQrScannerDriver(this.assetName);

  final String assetName;

  @override
  Future<void> initialize() async {}

  @override
  Widget buildView() => Image.asset(assetName, fit: BoxFit.cover);

  @override
  Stream<String> get barcodes => const Stream.empty();

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> dispose() async {}
}

class QrScannerView extends StatefulWidget {
  const QrScannerView({
    required this.driverFactory,
    required this.onDetected,
    this.onDriverChanged,
    super.key,
  });

  final QrScannerDriverFactory driverFactory;

  final ValueChanged<String> onDetected;

  /// 驱动创建 / 就绪 / 销毁的通知（就绪时给出实例，销毁或被替换时给出 `null`）。
  ///
  /// 供调用方在**预览之外**复用同一台扫码器：`mobile_scanner` 的
  /// `analyzeImage` 要求相机侧那台扫码器已经启动，所以「相册选图扫描」必须
  /// 拿到这台实例（见 [QrImageScanner]）。缺省不通知，既有调用方行为不变。
  final ValueChanged<QrScannerDriver?>? onDriverChanged;

  @override
  State<QrScannerView> createState() => _QrScannerViewState();
}

class _QrScannerViewState extends State<QrScannerView>
    with WidgetsBindingObserver {
  QrScannerDriver? _driver;
  StreamSubscription<String>? _barcodesSubscription;
  bool _ready = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  @override
  void didUpdateWidget(QrScannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.driverFactory != widget.driverFactory ||
        oldWidget.onDetected != widget.onDetected) {
      unawaited(_initialize());
      return;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        final driver = _driver;
        if (_ready && driver != null) unawaited(driver.resume());
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        unawaited(_driver?.pause());
        break;
      case AppLifecycleState.inactive:
        break;
    }
  }

  Future<void> _initialize() async {
    final generation = ++_generation;
    final oldDriver = _driver;
    _driver = null;
    _ready = false;
    widget.onDriverChanged?.call(null);
    if (mounted) setState(() {});
    await _barcodesSubscription?.cancel();
    _barcodesSubscription = null;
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
      _barcodesSubscription = driver.barcodes.listen(widget.onDetected);
      setState(() => _ready = true);
      widget.onDriverChanged?.call(driver);
    } on Object catch (error, stackTrace) {
      if (!mounted || generation != _generation) return;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'qr_scanner',
          context: ErrorDescription('initializing the QR scanner'),
        ),
      );
      setState(() => _ready = false);
      widget.onDriverChanged?.call(null);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _generation += 1;
    unawaited(_barcodesSubscription?.cancel());
    _barcodesSubscription = null;
    final driver = _driver;
    _driver = null;
    widget.onDriverChanged?.call(null);
    if (driver != null) unawaited(driver.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final driver = _driver;
    if (_ready && driver != null) return driver.buildView();
    return const ColoredBox(color: Color(0xFF111827));
  }
}

/// Full-screen viewfinder chrome: dims everything except the centered scan
/// frame, draws the moving scan line, and overlays the decoded result.
class QrScannerViewfinder extends StatelessWidget {
  const QrScannerViewfinder({
    required this.animation,
    required this.frameSize,
    required this.license,
    this.onRescan,
    this.onCopy,
    this.onContinue,
    this.showSuccess = false,
    this.keyPrefix = 'qr-scan',
    this.frameKey,
    this.messages = const CameraMessageCatalog.chinese(),
    this.showScrim = true,
    super.key,
  });

  final Animation<double> animation;
  final double frameSize;
  final String? license;
  final VoidCallback? onRescan;
  final VoidCallback? onCopy;
  final VoidCallback? onContinue;

  /// Renders a brief scan-success flash (green frame + check mark) instead of
  /// the decoded-result card. Callers usually flip this on for a moment and
  /// then advance to the next step.
  final bool showSuccess;

  final String keyPrefix;
  final Key? frameKey;

  /// 识别结果弹层的文案目录；缺省中文，与既有口径一致。
  final CameraMessageCatalog messages;

  /// 是否绘制「框外压暗 + 上下渐变」的扫码遮罩（[_QrScannerScrim]）。
  ///
  /// 2026-11-20 用户口径（逐字）：「怎么感觉添加设备页的全屏相机跟你改的页面不一样，
  /// 好像有层黑色的遮罩」并确认「去掉添加设备页的黑遮罩」——添加设备与新手引导的
  /// 扫码页传 false，相机保持原本亮度；门店核销等其它调用方不传，保持原遮罩不变。
  final bool showScrim;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showScrim)
          IgnorePointer(child: _QrScannerScrim(frameSize: frameSize)),
        Center(
          child: SizedBox(
            key: frameKey,
            width: frameSize,
            height: frameSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) => CustomPaint(
                      painter: _QrFramePainter(progress: animation.value),
                    ),
                  ),
                ),
                if (license case final license?)
                  if (showSuccess)
                    QrScanSuccessOverlay(
                      key: ValueKey('$keyPrefix-success'),
                      license: license,
                      keyPrefix: keyPrefix,
                      messages: messages,
                    )
                  else
                    QrScanResultOverlay(
                      license: license,
                      onRescan: onRescan ?? () {},
                      onCopy: onCopy ?? () {},
                      onContinue: onContinue,
                      keyPrefix: keyPrefix,
                      messages: messages,
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Brief green-flash feedback shown in the scan frame after a successful
/// decode, before the flow advances to the device-connection progress page.
class QrScanSuccessOverlay extends StatefulWidget {
  const QrScanSuccessOverlay({
    required this.license,
    required this.keyPrefix,
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final String license;
  final String keyPrefix;
  final CameraMessageCatalog messages;

  @override
  State<QrScanSuccessOverlay> createState() => _QrScanSuccessOverlayState();
}

class _QrScanSuccessOverlayState extends State<QrScanSuccessOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) {
      _controller.value = 1;
    } else {
      unawaited(_controller.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = _reducedMotion;
    return Semantics(
      label: widget.messages.scanSucceededLabel,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = _controller.value;
          final eased = Curves.easeOutBack.transform(progress);
          return Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(
                    0xCC1F4D2E,
                  ).withValues(alpha: 0.72 * progress),
                  borderRadius: BorderRadius.circular(27),
                  border: Border.all(
                    color: const Color(
                      0xFF7ED6A1,
                    ).withValues(alpha: 0.9 * progress),
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(
                        0xFF4FC87F,
                      ).withValues(alpha: 0.45 * progress),
                      blurRadius: 26 * progress,
                      spreadRadius: 4 * progress,
                    ),
                  ],
                ),
              ),
              Center(
                child: Transform.scale(
                  key: ValueKey('${widget.keyPrefix}-success-check'),
                  scale: reducedMotion ? 1 : eased.clamp(0.0, 1.15),
                  child: Container(
                    width: 66,
                    height: 66,
                    decoration: const BoxDecoration(
                      color: Color(0xFF4FC87F),
                      shape: BoxShape.circle,
                    ),
                    child: const ComicIcon(
                      LucideIcons.check,
                      color: PetColors.onCoral,
                      size: 40,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 18,
                child: Opacity(
                  opacity: progress.clamp(0.0, 1.0),
                  child: Text(
                    widget.messages.scanSucceededLabel,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xE6FFFFFF),
                      fontSize: PetTextSize.label,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QrScannerScrim extends StatelessWidget {
  const _QrScannerScrim({required this.frameSize});

  /// 取景框版位（[QrScannerViewfinder.frameSize]）。
  final double frameSize;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _QrScannerScrimPainter(frameSize: frameSize),
      child: const SizedBox.expand(),
    );
  }
}

class _QrScannerScrimPainter extends CustomPainter {
  const _QrScannerScrimPainter({required this.frameSize});

  final double frameSize;

  @override
  void paint(Canvas canvas, Size size) {
    // 洞必须与 [QrFramePainter] 的**可见框**同尺寸：那里是
    // `size.shortestSide - 6`（252 版位 → 246），原来这里按 252 开洞，
    // 于是框外多出 3dp 没被压暗的相机画面，读起来就是「框外一圈白边」
    //（2026-11-20 用户口径：「遮罩和扫码的红框没有弄好」）。
    final visible = frameSize - 6;
    final frame = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: visible,
      height: visible,
    );
    final hole = Path()
      ..addRRect(RRect.fromRectAndRadius(frame, const Radius.circular(27)));
    final overlay = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      hole,
    );
    canvas.drawPath(overlay, Paint()..color = const Color(0x59000000));

    final gradient = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x59000000), Colors.transparent, Color(0x4D000000)],
        stops: [0, 0.55, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, gradient);
  }

  @override
  bool shouldRepaint(covariant _QrScannerScrimPainter oldDelegate) =>
      oldDelegate.frameSize != frameSize;
}

class _QrFramePainter extends CustomPainter {
  const _QrFramePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final frameSize = size.shortestSide - 6;
    final frame = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: frameSize,
      height: frameSize,
    );
    final frameRRect = RRect.fromRectAndRadius(
      frame,
      const Radius.circular(27),
    );
    canvas.drawRRect(frameRRect, Paint()..color = const Color(0x09FFF9F4));
    canvas.drawRRect(
      frameRRect,
      Paint()
        ..color = const Color(0xFFFFB1A7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final eased = Curves.easeInOut.transform(progress);
    final lineY = ui.lerpDouble(frame.top + 67, frame.top + 164, eased)!;
    final lineLeft = frame.left + 15;
    final lineRight = frame.right - 15;
    canvas.drawLine(
      Offset(lineLeft, lineY),
      Offset(lineRight, lineY),
      Paint()
        ..color = const Color(0x99FA8B6D)
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawLine(
      Offset(lineLeft, lineY),
      Offset(lineRight, lineY),
      Paint()
        ..color = const Color(0xFFFA8B6D)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _QrFramePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Overlay shown inside the scan viewport once a QR code is decoded.
class QrScanResultOverlay extends StatelessWidget {
  const QrScanResultOverlay({
    required this.license,
    required this.onRescan,
    required this.onCopy,
    this.onContinue,
    this.keyPrefix = 'qr-scan',
    this.messages = const CameraMessageCatalog.chinese(),
    super.key,
  });

  final String license;
  final VoidCallback onRescan;
  final VoidCallback onCopy;

  /// Optional primary action, e.g. continue with the add-device flow.
  final VoidCallback? onContinue;

  final String keyPrefix;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xCC39312E),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ComicIcon(
                LucideIcons.circleCheck,
                color: Color(0xFF8FD6A8),
                size: 30,
              ),
              const SizedBox(height: 6),
              Text(
                messages.scanSucceededLabel,
                key: ValueKey('$keyPrefix-success-title'),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: PetColors.onCoral,
                  fontSize: PetTextSize.cardTitle,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                license,
                key: ValueKey('$keyPrefix-license'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xD9FFFFFF),
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _QrScanResultAction(
                    key: ValueKey('$keyPrefix-rescan'),
                    label: messages.rescanLabel,
                    onTap: onRescan,
                  ),
                  const SizedBox(width: 10),
                  _QrScanResultAction(
                    key: ValueKey('$keyPrefix-copy'),
                    label: messages.copyLicenseLabel,
                    onTap: onCopy,
                  ),
                ],
              ),
              if (onContinue != null) ...[
                const SizedBox(height: 8),
                _QrScanResultContinue(
                  key: ValueKey('$keyPrefix-continue'),
                  label: messages.continueLabel,
                  onTap: onContinue!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _QrScanResultContinue extends StatelessWidget {
  const _QrScanResultContinue({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 材质换成全 App 唯一的珊瑚玻璃胶囊（`PetAccentCapsuleFace`，用户口径
    // 2026-10-15）：保留外层手势，只把珊瑚平底换成玻璃面片。几何（`double.infinity`
    // 宽、36dp 可见高、字号 13 / w800、`TextScaler.noScaling`）与点击行为一行未动，
    // 圆角由 18 统一到 `PetRadius.control`(16)。原来这颗裸 `GestureDetector`
    // 不带按压缩放，故不另包一层按压组件。
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: PetAccentCapsuleFace(
        height: 36,
        radius: PetRadius.control,
        child: SizedBox(
          width: double.infinity,
          child: Text(
            label,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class _QrScanResultAction extends StatelessWidget {
  const _QrScanResultAction({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.title,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}
