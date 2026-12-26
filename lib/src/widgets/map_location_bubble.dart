import 'dart:async';

import 'package:flutter/material.dart';

import '../native_amap/native_amap_controller.dart';
import '../native_amap/native_amap_models.dart';
import '../theme/pet_tokens.dart';
import 'pet_accent_capsule.dart';

import '../theme/pet_typography.dart';

/// 地图坐标大头针上方的信息气泡数据。
///
/// [position] 是与大头针一致的高德 GCJ-02 坐标；气泡通过
/// [NativeAmapController.toScreenLocation] 投影后贴在针体正上方，相机移动时
/// 跟随重投影（与 [MapPulseHalo] 同一机制）。
final class MapLocationBubbleData {
  const MapLocationBubbleData({
    required this.markerId,
    required this.position,
    required this.text,
    required this.color,
    this.offsetAboveAnchor = 6,
    this.showNavigate = true,
  });

  /// 对应原生 marker 的自定义 id（用于追踪、校验与测试）。
  final String markerId;

  /// 大头针锚点（GCJ-02）。
  final NativeLatLng position;

  /// 气泡展示的中文位置描述。
  final String text;

  /// 气泡描边与图标的主题色（与对应大头针配色一致）。
  final Color color;

  /// 气泡底部相对 marker 锚点向上抬高的逻辑像素距离；
  /// 宠物大头针锚点在针尖，我的定位圆点锚点在圆心，两者取值不同。
  final double offsetAboveAnchor;

  /// 是否展示气泡右侧的导航按钮（需同时传入 [MapLocationBubble.onNavigate]）。
  /// 默认开启；个别不希望出现导航入口的气泡（如「我的」定位）可显式关闭。
  final bool showNavigate;

  MapLocationBubbleData copyWith({
    String? markerId,
    NativeLatLng? position,
    String? text,
    Color? color,
    double? offsetAboveAnchor,
    bool? showNavigate,
  }) {
    return MapLocationBubbleData(
      markerId: markerId ?? this.markerId,
      position: position ?? this.position,
      text: text ?? this.text,
      color: color ?? this.color,
      offsetAboveAnchor: offsetAboveAnchor ?? this.offsetAboveAnchor,
      showNavigate: showNavigate ?? this.showNavigate,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MapLocationBubbleData &&
        other.markerId == markerId &&
        other.position.latitude == position.latitude &&
        other.position.longitude == position.longitude &&
        other.text == text &&
        other.color == color &&
        other.offsetAboveAnchor == offsetAboveAnchor &&
        other.showNavigate == showNavigate;
  }

  @override
  int get hashCode => Object.hash(
    markerId,
    position.latitude,
    position.longitude,
    text,
    color,
    offsetAboveAnchor,
    showNavigate,
  );
}

/// 地图坐标大头针上方的可爱风格信息气泡。
///
/// 通过 [NativeAmapController.toScreenLocation] 把 [MapLocationBubbleData.position]
/// 投影为地图视图内的逻辑像素坐标，气泡底边中心对齐针尖上方；相机移动时
/// 跟随重新投影。本组件作为 [Stack] 的直接子级渲染（无数据或地图未就绪时
/// 渲染为空，不参与布局）。
class MapLocationBubble extends StatefulWidget {
  const MapLocationBubble({
    super.key,
    required this.controller,
    required this.data,
    this.onTap,
    this.onNavigate,
  });

  /// 地图创建后由地图组件注入；为空时（测试环境或地图尚未就绪）不投影。
  final NativeAmapController? controller;

  /// 气泡数据；为 null 时不展示。
  final MapLocationBubbleData? data;

  /// 点击气泡回调（通常与地图空白点击一致，用于收起气泡）。
  final VoidCallback? onTap;

  /// 导航按钮回调（携带当前气泡数据）；为 null 时不展示导航按钮。
  final ValueChanged<MapLocationBubbleData>? onNavigate;

  @override
  State<MapLocationBubble> createState() => _MapLocationBubbleState();
}

class _MapLocationBubbleState extends State<MapLocationBubble> {
  Offset? _anchor;
  StreamSubscription<void>? _cameraSubscription;
  bool _projectionScheduled = false;
  bool _dirty = false;
  int _epoch = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant MapLocationBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _syncController();
      return;
    }
    final oldData = oldWidget.data;
    final data = widget.data;
    if (oldData?.markerId != data?.markerId ||
        oldData?.position.latitude != data?.position.latitude ||
        oldData?.position.longitude != data?.position.longitude) {
      _markDirty();
    }
  }

  void _syncController() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    _anchor = null;
    final controller = widget.controller;
    if (controller == null) return;
    _cameraSubscription = controller.onCameraMoved.listen((_) => _markDirty());
    _markDirty();
  }

  /// 相机移动或数据变化后按帧合并重投影，避免高频相机事件反复触发异步调用。
  void _markDirty() {
    _dirty = true;
    if (_projectionScheduled) return;
    _projectionScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _projectionScheduled = false;
      if (!mounted || !_dirty) return;
      _dirty = false;
      unawaited(_project());
    });
  }

  Future<void> _project() async {
    final data = widget.data;
    final controller = widget.controller;
    if (data == null || controller == null) return;
    final epoch = ++_epoch;
    final offset = await controller.toScreenLocation(data.position);
    if (!mounted || epoch != _epoch) {
      // 投影期间相机又动了：丢弃本次结果，等新的一轮投影。
      if (_dirty) _markDirty();
      return;
    }
    setState(() => _anchor = offset);
  }

  @override
  void dispose() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    _epoch++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final anchor = _anchor;
    if (data == null || anchor == null) return const SizedBox.shrink();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Positioned(
      left: anchor.dx,
      top: anchor.dy - data.offsetAboveAnchor,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -1),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.72, end: 1),
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: _BubbleBody(data: data, onNavigate: widget.onNavigate),
          ),
        ),
      ),
    );
  }
}

/// 气泡主体：奶油白圆角卡片 + 主题色细描边 + 强调色小圆徽章 + 两行地址
/// 文案 + 右侧导航按钮（可选），底部带指向针尖的三角尾巴。
class _BubbleBody extends StatelessWidget {
  const _BubbleBody({required this.data, this.onNavigate});

  final MapLocationBubbleData data;
  final ValueChanged<MapLocationBubbleData>? onNavigate;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 236),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.control),
            border: Border.all(
              color: data.color.withValues(alpha: 0.5),
              width: 1.4,
            ),
            boxShadow: PetShadows.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 地图「地点」左边那枚定位图标。
              //
              // 用户口径 2026-10-28：「更换地图页面的，地点左边的定位图标」——
              // 原先是 26dp 强调色圆底 + 14dp 的 `LucideIcons.mapPin`（旧的圆底
              // 徽章与内置图标已一并删除）；现在整枚位换成用户给的 3D 贴纸
              // （蓝环 + 珊瑚爪印定位针 + 黄标记），素材自带圆形轮廓，**不能再垫圆底**，
              // 否则会读成"圆套圆"。
              //
              // 同日第二轮「大一些」：显示尺寸 26 → 32dp（贴纸自带的透明呼吸位会让
              // 26dp 读起来比原来的 14dp 图标大不了多少），素材仍是 128×128（32dp 下
              // 仍有 4x 解码余量）。与右侧文案的 8dp 间距不动。
              Image.asset(
                PetAssets.mapLocationPinIcon,
                width: 32,
                height: 32,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  data.text,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                    // 气泡会出现在**没有 `Material` 祖先**的整屏地图页上（独立地图页
                    // 由 `petSlideRoute` 推入）：不显式钉死时，`Text` 只给了颜色/字号/
                    // 字重，会把 `MaterialApp` 兜底的 `_errorTextStyle`（纯黄 `#FFFF00` +
                    // `TextDecorationStyle.double`）一起继承下来，地址下面漏出两条黄线
                    // （用户 2026-10-19 截图）。与 `network_offline_gate` 同口径钉死。
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              if (onNavigate != null && data.showNavigate) ...[
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: '导航到毛球位置',
                  child: GestureDetector(
                    key: const ValueKey('map-bubble-navigate'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onNavigate == null ? null : () => onNavigate!(data),
                    // 2026-10-29 用户口径（逐字）：「地图页面的导航图标改为文字按钮，
                    // 就是导航两个字」→「按钮要是跟通用的那种红色带投影的一样」——
                    // 这枚导航贴纸整枚下线，换成**文字按钮「导航」**，材质与全 App
                    // 通用红色按钮同一套：珊瑚渐变面 + 柔影（`PetAccentCapsuleFace`
                    // 默认 `primaryShadow`、depth 0，不带 3D 厚度）。
                    // 高度 32 与左侧定位贴纸同档，圆角 14（32 高留 4dp 直边，是方的）。
                    // 2026-10-29 用户口径（逐字）：「你的按钮不一样好吧，不是跟专属
                    // 形象一样的」——首页「专属形象」入口那枚是珊瑚面 + **4dp 底座**
                    // 的实体按键（`HomeCardEntryButton`），这里补齐同一档厚度：
                    // 32 高主面让出 3dp 做底座，圆角 14、柔影不变。
                    child: const PetAccentCapsuleFace(
                      height: 32,
                      depth: 3,
                      radius: PetRadius.glassControl,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '导航',
                        maxLines: 1,
                        textScaler: PetType.fixedTextScaler,
                        style: TextStyle(
                          color: PetColors.onCoral,
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.fixed,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -5,
          child: Center(
            child: CustomPaint(
              size: const Size(12, 6),
              painter: _BubbleTailPainter(color: data.color),
            ),
          ),
        ),
      ],
    );
  }
}

/// 指向针尖的向下小尾巴：奶油白填充 + 两侧主题色细描边。
class _BubbleTailPainter extends CustomPainter {
  _BubbleTailPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = PetColors.surface);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = color.withValues(alpha: 0.55);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height),
      stroke,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width, 0)
        ..lineTo(size.width / 2, size.height),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.color != color;
}
