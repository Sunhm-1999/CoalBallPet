import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 开发期「在 mac 上按手机机型尺寸预览」的显示层，与
/// `macos/Runner/MainFlutterWindow.swift` 的 `FURBALL_MACOS_WINDOW_SIZE` 钩子配套使用
/// （一键启动见 `tool/run_macos_iphone.sh`）。
///
/// 为什么需要两份配合：Swift 那边只能把**窗口内容区**设到目标尺寸；目标机型比屏幕可用
/// 区高时（例：1280×800 的屏幕可用高度约 713pt，装不下 iPhone X 的 812pt），AppKit 会把
/// 窗口夹小，页面就按被夹后的高度重新布局——版式和真机不是一回事。
///
/// 所以这里负责下半段：设置了 `FURBALL_MACOS_WINDOW_SIZE=宽 x 高` 时，
/// **版式一律按该逻辑尺寸计算**（由调用方把 `MediaQuery.size` 换成目标尺寸），整棵子树
/// 再等比缩放到窗口里居中显示。窗口装得下时缩放比是 1，视觉与不加这层完全一致；没设该
/// 环境变量（正式发版）时直接返回 child，零介入。
///
/// 放在 `MaterialApp.builder` 里、包住 MediaQuery / Navigator / 浮层的整棵子树：页面、
/// 弹层、断网接管页、通知横幅共用同一套坐标，指针命中也跟着一起变换。
class MacPhonePreview extends StatelessWidget {
  const MacPhonePreview({
    super.key,
    required this.targetSize,
    required this.child,
  });

  /// 与 `MainFlutterWindow.swift` 共用的环境变量名。
  static const String sizeEnvironmentKey = 'FURBALL_MACOS_WINDOW_SIZE';

  /// 预览目标尺寸；null = 不介入（非 mac / 未设置 / 格式不对）。
  final Size? targetSize;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final target = targetSize;
    if (target == null) {
      return child;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final window = constraints.biggest;
        if (!window.width.isFinite ||
            !window.height.isFinite ||
            window.isEmpty) {
          return child;
        }

        // 只缩小、不放大：窗口比目标机型大时保持 1:1（放大栅格化会让文字发虚）。
        final scale = math.min(
          1.0,
          math.min(window.width / target.width, window.height / target.height),
        );
        _logOneShot(target, window, scale);

        return Center(
          child: SizedBox(
            width: target.width * scale,
            height: target.height * scale,
            child: OverflowBox(
              // 交给子树的是目标尺寸的**紧约束**：页面按 375×812 布局，只是画的时候被
              // `Transform.scale` 缩小，因此版式与真机一致。
              alignment: Alignment.topLeft,
              minWidth: target.width,
              maxWidth: target.width,
              minHeight: target.height,
              maxHeight: target.height,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  /// 解析环境变量里的机型尺寸（`375x812` / `390x844` 这类「宽 x 高」，单位逻辑 pt）。
  ///
  /// 只在 mac 上生效；其它平台、没设变量、格式不对都返回 null（= 不介入）。
  static Size? previewSizeFromEnvironment() {
    if (kIsWeb || !Platform.isMacOS) {
      return null;
    }
    final raw = Platform.environment[sizeEnvironmentKey];
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final parts = raw.toLowerCase().split('x');
    if (parts.length != 2) {
      return null;
    }
    final width = double.tryParse(parts[0].trim());
    final height = double.tryParse(parts[1].trim());
    if (width == null || height == null || width <= 0 || height <= 0) {
      return null;
    }
    return Size(width, height);
  }

  /// 只在「目标尺寸 / 窗口尺寸 / 缩放比」真的变化时打一行日志，避免每帧刷屏。
  /// 调试时用来确认窗口被夹小后是否仍按目标尺寸布局。
  static void _logOneShot(Size target, Size window, double scale) {
    final signature =
        '${target.width}x${target.height}|'
        '${window.width.toStringAsFixed(1)}x'
        '${window.height.toStringAsFixed(1)}|'
        '${scale.toStringAsFixed(4)}';
    if (signature == _lastLoggedSignature) {
      return;
    }
    _lastLoggedSignature = signature;
    debugPrint(
      '[MacPhonePreview] 版式 ${target.width.toStringAsFixed(0)}x'
      '${target.height.toStringAsFixed(0)}pt，窗口 '
      '${window.width.toStringAsFixed(1)}x'
      '${window.height.toStringAsFixed(1)}pt，'
      '缩放 ${scale.toStringAsFixed(3)}x',
    );
  }

  static String? _lastLoggedSignature;
}
