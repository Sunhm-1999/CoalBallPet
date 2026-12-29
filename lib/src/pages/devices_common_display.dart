// 设备页共享仪表、实况图、指标与信息展示组件。

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/decode_size.dart';
import '../widgets/pet_chevron.dart';
import 'devices_common_actions.dart';
import 'devices_common_constants.dart';
import 'devices_common_painters.dart';
import 'devices_common_tap.dart';
import 'devices_common_types.dart';

import '../theme/pet_typography.dart';

class CircularDeviceGauge extends StatelessWidget {
  const CircularDeviceGauge({
    super.key,
    required this.size,
    required this.inset,
    required this.progress,
    required this.progressColor,
    required this.trackColor,
    required this.value,
    required this.valueColor,
    required this.valueSize,
    this.label,
    this.labelColor = const Color(0xFFA58677),
    this.labelSize = PetTextSize.caption,
    this.showSurface = true,
    this.showTrack = true,
  });

  final double size;
  final double inset;

  /// 0~1 的进度；接口未提供总量/占比时传 `null`：
  /// 该情况下只画一圈轨道、不画任何进度弧，避免暗示具体百分比。
  final double? progress;

  final Color progressColor;
  final Color trackColor;
  final String value;
  final Color valueColor;
  final double valueSize;
  final String? label;
  final Color labelColor;
  final double labelSize;

  /// 是否绘制圆内的白色底与描边（默认 true，其余页面沿用）。
  ///
  /// 2026-11-12 用户口径（逐字）：「当前余粮和今日喂食的圆形不要灰色的卡片背景」——
  /// 无摄像头喂食器详情顶部传 false：只保留进度/轨道环与文字，去掉圆内那块白色
  /// 卡片面，圆形直接坐在页面背景上。
  final bool showSurface;

  /// 是否绘制外圈灰色轨道（默认 true，其余页面沿用）。
  ///
  /// 2026-11-12 用户口径（逐字）：「圆形卡片只要白色，不要一周的灰色背景卡片」——
  /// 无摄像头喂食器详情顶部传 false：只保留白色圆面（及余粮的彩色进度弧），
  /// 圆外那圈灰色底不再出现。
  final bool showTrack;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        // 2026-11-12 用户口径（逐字）：「当前余额的外面的橙色的一圈，应该是内部的一圈，
        // 不然圆形不一样大了」——进度环原先画在圆的最外缘，有进度的圆看起来比无进度
        // 的圆大一圈；现在圆的外径统一交给白面，进度环内缩到白面内侧（距外缘 2dp），
        // 三个圆的外径因此一致。
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: showSurface ? const Color(0xFFFFFFFF) : Colors.transparent,
          // 2026-11-12 用户口径（逐字）：「当前余额的内圆怎么都漏出了后面的白色卡片」
          // ——白面描边由偏绿的 `0xB8E6D0C0` 换成暖灰，任何白底/照片背景上都能看到
          // 圆的边界，不再和背后的白色卡片融成一片。
          border: showSurface
              ? Border.all(color: const Color(0xFFE8DBD2))
              : null,
          boxShadow: showSurface
              ? const [
                  BoxShadow(
                    color: Color(0x29915B3A),
                    offset: Offset(0, 8),
                    blurRadius: 18,
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: switch (progress) {
                null =>
                  showTrack
                      ? SweepGradient(colors: [trackColor, trackColor])
                      : null,
                final double progress => SweepGradient(
                  transform: const GradientRotation(-math.pi / 2),
                  colors: showTrack
                      ? [progressColor, progressColor, trackColor, trackColor]
                      : [
                          progressColor,
                          progressColor,
                          Colors.transparent,
                          Colors.transparent,
                        ],
                  stops: [0, progress, progress, 1],
                ),
              },
            ),
            child: Padding(
              padding: EdgeInsets.all(inset),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: showSurface
                      ? const Color(0xFFFFFFFF)
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 余量等较长的数值在窄屏/大字缩放下按需缩小，
                      // 不改变原有字号取值，也不裁切文字。
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          maxLines: 1,
                          textScaler: deviceTextScaler,
                          style: TextStyle(
                            color: valueColor,
                            fontSize: valueSize,
                            height: PetTextHeight.fixed,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      if (label case final label?) ...[
                        const SizedBox(height: 5),
                        Text(
                          label,
                          maxLines: 1,
                          textScaler: deviceTextScaler,
                          style: TextStyle(
                            color: labelColor,
                            fontSize: labelSize,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceLiveImage extends StatelessWidget {
  const DeviceLiveImage({
    super.key,
    required this.type,
    this.detail = false,
    this.cameraQuality = CameraQuality.hd,
  });

  final DeviceKind type;
  final bool detail;
  final CameraQuality cameraQuality;

  static const _saturationMatrix = <double>[
    0.88982,
    0.1001,
    0.01008,
    0,
    0,
    0.02982,
    0.9601,
    0.01008,
    0,
    0,
    0.02982,
    0.1001,
    0.87008,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  static const _contrastMatrix = <double>[
    0.95,
    0,
    0,
    0,
    6.375,
    0,
    0.95,
    0,
    0,
    6.375,
    0,
    0,
    0.95,
    0,
    6.375,
    0,
    0,
    0,
    1,
    0,
  ];

  static const _smoothSaturationMatrix = <double>[
    0.9213,
    0.0715,
    0.0072,
    0,
    0,
    0.0213,
    0.9715,
    0.0072,
    0,
    0,
    0.0213,
    0.0715,
    0.9072,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  static const _smoothContrastMatrix = <double>[
    0.96,
    0,
    0,
    0,
    5.1,
    0,
    0.96,
    0,
    0,
    5.1,
    0,
    0,
    0.96,
    0,
    5.1,
    0,
    0,
    0,
    1,
    0,
  ];

  static const _ultraSaturationMatrix = <double>[
    1.04722,
    -0.0429,
    -0.00432,
    0,
    0,
    -0.01278,
    1.0171,
    -0.00432,
    0,
    0,
    -0.01278,
    -0.0429,
    1.05568,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  static const _ultraContrastMatrix = <double>[
    1.05,
    0,
    0,
    0,
    -6.375,
    0,
    1.05,
    0,
    0,
    -6.375,
    0,
    0,
    1.05,
    0,
    -6.375,
    0,
    0,
    0,
    1,
    0,
  ];

  @override
  Widget build(BuildContext context) {
    final productAsset = switch ((type, detail)) {
      (DeviceKind.camera, false) => PetAssets.deviceCamera,
      (DeviceKind.litter, false) => PetAssets.deviceLitter,
      (DeviceKind.water, _) => PetAssets.deviceWater,
      _ => null,
    };
    if (productAsset != null) {
      final isCameraCard = type == DeviceKind.camera;
      return DeviceProductBackdrop(
        asset: productAsset,
        tintColors: switch (type) {
          DeviceKind.camera => const [
            Color(0xFFEEF4FF),
            Color(0xFFFFFFFF),
            Color(0xFFF6F1EA),
          ],
          DeviceKind.litter => const [
            Color(0xFFF3F4F6),
            Color(0xFFFFFFFF),
            Color(0xFFEDF4EC),
          ],
          _ => const [Color(0xFFEAF7F7), Color(0xFFFFFFFF), Color(0xFFE9F3EC)],
        },
        tintStops: const [0, 0.54, 1],
        imageAlignment: isCameraCard ? Alignment.centerLeft : Alignment.center,
        imageWidthFactor: isCameraCard ? 0.4 : 0.6,
      );
    }
    final asset = switch ((type, detail)) {
      (DeviceKind.feeder, true) => deviceFeederLiveAsset,
      (DeviceKind.camera, true) => PetAssets.homeSamoyedIdle,
      (DeviceKind.litter, true) => deviceLitterDetailAsset,
      _ => PetAssets.petSamoyed,
    };
    final alignment = switch (type) {
      DeviceKind.camera when detail => Alignment.center,
      DeviceKind.feeder when detail => Alignment.center,
      DeviceKind.litter when detail => Alignment.center,
      DeviceKind.collar => const Alignment(0.3, -0.45),
      _ => Alignment.center,
    };
    final image = Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      // 立绘素材（300×300）按统一口径压到 300：900/700 与 300 解码逐像素
      // 相同（`ResizeImage` allowUpscaling=false），只是少两份缓存 key；
      // 其余素材（实况图等）保持原有 700/900 档（§6 P2-6）。
      cacheWidth: petIdleDecodeWidth(asset, detail ? 900 : 700),
    );
    if (detail || type == DeviceKind.collar) {
      final supportsQuality =
          type == DeviceKind.camera || type == DeviceKind.feeder;
      if (!supportsQuality || cameraQuality == CameraQuality.hd) {
        return image;
      }
      final saturation = cameraQuality == CameraQuality.smooth
          ? _smoothSaturationMatrix
          : _ultraSaturationMatrix;
      final contrast = cameraQuality == CameraQuality.smooth
          ? _smoothContrastMatrix
          : _ultraContrastMatrix;
      return ColorFiltered(
        colorFilter: ColorFilter.matrix(contrast),
        child: ColorFiltered(
          colorFilter: ColorFilter.matrix(saturation),
          child: image,
        ),
      );
    }
    final framed = ClipRect(
      child: Transform.scale(
        scale: type == DeviceKind.camera ? 1.04 : 1.12,
        child: image,
      ),
    );
    // 摄像头占位图保持原样色彩（不套饱和度/对比度滤镜），其余设备卡片保留既有风格。
    if (type == DeviceKind.camera) return framed;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(_contrastMatrix),
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(_saturationMatrix),
        child: framed,
      ),
    );
  }
}

class DeviceDetailValueMetric extends StatelessWidget {
  const DeviceDetailValueMetric({
    super.key,
    required this.value,
    required this.label,
    this.showDivider = false,
  });

  final String value;
  final String label;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(left: BorderSide(color: Color(0xFFE5E7EB)))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 四列摘要里「当前余粮」可能出现 `1492.5 g` 这类长值：按自然宽度排版，
            // 超出列宽时只等比缩小这一行，不截断、不改字号档位（窄屏 320dp）。
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xFF374151),
                  fontSize: PetTextSize.body,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 4),
            // 指标名同样按列宽收敛：英文 `Remaining food` / `Today's intake` 在
            // 320dp 的四列里比中文长，等比缩小比截断或换行更稳。
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.body,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceDetailCardMetric extends StatelessWidget {
  const DeviceDetailCardMetric({
    super.key,
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFEEF0F4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            maxLines: 1,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF374151),
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class DeviceVideoControl extends StatelessWidget {
  const DeviceVideoControl({
    required this.index,
    required this.label,
    required this.onTap,
    this.active = false,
    this.soundEnabled = true,
    this.busy = false,
    this.activeColor = const Color(0xFFFFE2D6),
    super.key,
  });

  final int index;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool soundEnabled;
  final bool busy;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        borderRadius: 0,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 20,
              child: CustomPaint(
                painter: DeviceVideoControlPainter(
                  index,
                  color: active ? activeColor : Colors.white,
                  soundEnabled: soundEnabled,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: active || busy ? activeColor : Colors.white,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
                shadows: const [
                  Shadow(color: Color(0xCC1F1916), blurRadius: 5),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 设备产品图舞台：浅色渐变底 + 透明底产品主体。
///
/// 喂食器 / 饮水机 / 猫砂盆卡片、摄像机占位图与智能喂食服务头图共用。
/// 产品图按 `BoxFit.contain` 绘制，不裁切、不拉伸；主体靠左时数据面板在右侧。
class DeviceProductBackdrop extends StatelessWidget {
  const DeviceProductBackdrop({
    super.key,
    required this.asset,
    required this.tintColors,
    this.tintStops,
    this.imageAlignment = Alignment.centerLeft,
    this.imageWidthFactor = 0.4,
    this.cacheWidth = 640,
  });

  /// 透明底产品图资源。
  final String asset;

  /// 背景渐变颜色。
  final List<Color> tintColors;

  /// 背景渐变停点。
  final List<double>? tintStops;

  /// 产品图在舞台内的对齐方式。
  final Alignment imageAlignment;

  /// 产品图占舞台宽度的比例。
  final double imageWidthFactor;

  /// 产品图解码宽度。
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: tintColors,
                stops: tintStops,
              ),
            ),
          ),
          FractionallySizedBox(
            alignment: imageAlignment,
            widthFactor: imageWidthFactor,
            heightFactor: 0.92,
            child: Image.asset(
              asset,
              fit: BoxFit.contain,
              cacheWidth: cacheWidth,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// 设备卡片右侧数据区骨架：产品图主体在左侧，右侧用于展示数据。
///
/// 面板宽度按卡片内容宽度取比例（宽屏封顶），并整块靠右对齐；面板内部由
/// [builder] 按面板宽度自行排布。喂食器 / 猫砂盆 / 饮水机卡片共用这一层几何，
/// 保证三张卡片的数据区落在同一列上对齐。
class DeviceOverviewRightPanel extends StatelessWidget {
  const DeviceOverviewRightPanel({super.key, required this.builder});

  /// 面板内容构建器；入参为该面板的实际宽度。
  final Widget Function(double panelWidth) builder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final panelWidth = math.min(
          constraints.maxWidth * deviceOverviewPanelFactor,
          deviceOverviewPanelMaxWidth,
        );
        return Row(
          children: [
            const Expanded(child: SizedBox.shrink()),
            SizedBox(width: panelWidth, child: builder(panelWidth)),
          ],
        );
      },
    );
  }
}

/// 单仪表环版数据面板：仪表环 + 环右侧指标列（+ 可选整行补充文案）。
///
/// 仪表环直径随面板宽度等比缩小，窄屏优先保住环右侧的文字列；
/// 饮水机卡片使用这一版式（多枚仪表环的猫砂盆卡片直接用
/// [DeviceOverviewRightPanel] 自行排布）。
class DeviceOverviewDataPanel extends StatelessWidget {
  const DeviceOverviewDataPanel({
    super.key,
    required this.gaugeBuilder,
    required this.metrics,
    this.footnote,
  });

  /// 仪表环：直径由面板宽度推导，颜色、数值与文案由各卡片自行传入。
  final Widget Function(double ringSize) gaugeBuilder;

  /// 环右侧的指标列。
  final Widget metrics;

  /// 面板底部整行补充文案（如数据新鲜度）；为 null 时不占位。
  final Widget? footnote;

  @override
  Widget build(BuildContext context) {
    return DeviceOverviewRightPanel(
      builder: (panelWidth) {
        final ringSize = (panelWidth * 0.5).clamp(
          deviceOverviewRingMinSize,
          deviceOverviewRingSize,
        );
        final row = Row(
          children: [
            gaugeBuilder(ringSize),
            const SizedBox(width: 12),
            Expanded(child: metrics),
          ],
        );
        if (footnote == null) {
          return row;
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [row, const SizedBox(height: 6), footnote!],
        );
      },
    );
  }
}

/// 设备设置行右侧那枚箭头（统一款）。
///
/// 用户口径 2026-11-20（逐字）：「右边的箭头要统一样式并且右对齐」——出粮语音 /
/// 分享设备 / 固件版本这几行原来各用一套：`Icon(chevron_right_rounded)`、
/// 13dp `PetChevron`、16dp `DeviceTinyChevronPainter`，粗细 / 高度 / 右缘留白都不同。
/// 现在统一成设置页那枚共享 [PetChevron]（13dp / 笔宽 1.1 / 三级墨 + 1dp 视觉下移），
/// 由设置行在 Row 末尾直接放，右缘一律贴齐卡片内容区。
class DeviceSettingsChevron extends StatelessWidget {
  const DeviceSettingsChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.translate(
        offset: const Offset(0, 1),
        child: const PetChevron(
          height: PetProfileSettingsStyle.chevronHeight,
          color: PetColors.textNeutralTertiary,
        ),
      ),
    );
  }
}

class DeviceInfoRow extends StatelessWidget {
  const DeviceInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.last = false,
    this.copyable = false,
    this.onTap,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String label;
  final String value;
  final bool last;
  final bool copyable;
  final VoidCallback? onTap;

  /// 设备词表：仅用于「复制成功」提示；缺省中文目录，不传时输出与改造前逐字一致。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Text(
          label,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            // 与「产品型号」那行（`PetTextSize.label` 13dp）同一档：同一张设置卡里
            // 的标题文案不再有大有小（用户口径 2026-11-20）。
            fontSize: PetTextSize.label,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        const SizedBox(width: 8),
        if (copyable)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: () => copyValue(context, value, messages: messages),
            onTap: () => copyValue(context, value, messages: messages),
            child: Text(
              value,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
              ),
            ),
          )
        else
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
              ),
            ),
          ),
        if (onTap != null) ...[
          const SizedBox(width: PetProfileSettingsStyle.rowTrailingGap),
          const DeviceSettingsChevron(),
        ],
      ],
    );
    return Container(
      // 与设备设置页其它行同一档行高（用户口径 2026-10-14：设备设置里除顶部设备模块外
      // 的选项高度都要一致；喂食器页的固件 / 最近同步两行走的就是这一支）。
      constraints: const BoxConstraints(minHeight: 64),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: onTap == null
          ? row
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: row,
            ),
    );
  }
}
