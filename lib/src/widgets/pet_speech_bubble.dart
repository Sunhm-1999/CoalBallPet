import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../home/pet_speech_lines.dart';
import '../theme/pet_tokens.dart';

import '../theme/pet_typography.dart';

/// 动作台词与护理提醒共用的宠物说话气泡：**矢量底 + 运行时文字**。
///
/// 2026-11-05 用户口径（附手绘描边气泡参考图）：「红圈的气泡质感太差了，可以用我发的
/// 这种气泡试试」。原实现是九宫格位图底（`assets/pet_app/pet-speech-bubble-base.webp`），
/// 位图底有三处改不掉的硬伤（顶边断缝 / 描边左右粗上下细 / 边缘灰阶发脏），所以本轮换成
/// [PetSpeechBubblePainter] 现画：手绘骨架 + 等宽描边 + 干净尖尾。
///
/// 2026-11-05 **第三轮**用户口径（附首页截图红框）：「很明显，文字超出框体了呀，框体需要
/// 做适当的优化，让文字不要超出框体」——护理提醒那句要换两行、下面还压着一行「查看记录」，
/// 内容比参考图那枚单行气泡**高**，而当时的矢量底仍按 `PetSpeechBubbleSpec.bodyHeight`
/// 这个**写死的本体高**现画，于是「查看记录」整行漏在下边线之外（实测内容 42.67dp、
/// 本体 31.67dp，溢出 11dp）。现在框体高度改为 **`max(本体高下限, 内容高)`**：
/// 底由 [CustomPaint] 画在内容**背后**（带 child 的 `CustomPaint` 尺寸 = 子节点尺寸），
/// `PetSpeechBubbleSpec.bodyHeight` 从「本体高」降级成「本体高的**下限**」——
/// 单行台词（舞台短句）内容更矮，框体仍是参考图那 95 画布像素，那些锚点几何一字未变。
///
/// 对外接口只多了一个可选 [scale]（默认 1，等于放大前的口径；其余 [line] /
/// [mirrored] / [softWrap] / [actionLabel] / [actionTrailing] 一字未改）；钉锚点、
/// 铺开方向、纵向摆位三处口径不变——框体只**向下**长高，顶边恒在本盒顶边。
class PetSpeechBubble extends StatelessWidget {
  const PetSpeechBubble({
    required this.line,
    this.mirrored = false,
    this.softWrap = false,
    this.actionLabel,
    this.actionTrailing,
    this.actionEmphasis = false,
    this.scale = 1,
    super.key,
  });

  final String line;
  final bool mirrored;

  /// 日期提醒按可用宽度换行；舞台短句沿用原来的单行布局。
  final bool softWrap;

  /// 操作文案与提示图标放在同一气泡内，点击热区由调用方统一包裹。
  final String? actionLabel;
  final Widget? actionTrailing;

  /// [actionLabel] 是否走**链接档**（品牌珊瑚，见 [PetSpeechBubbleSpec.actionColor]）。
  ///
  /// 默认 `false` = 沿用正文那套「同色同号」口径，舞台短句旁的「加载中… / 点击重试 /
  /// 敬请期待」等**纯状态播报**保持原样；只有真正带跳转的护理提醒（「查看记录」）
  /// 才点亮——用户口径 2026-10-20：「查看记录四个字，需要额外突出一下」，样式照
  /// `deliverables/首页任务中心-改版方案/index.html` 气泡里那条 `.link`。
  final bool actionEmphasis;

  /// 整枚气泡（框体 / 字号 / 描边 / 投影 / 尾巴 / 图标 / 留白）的**等比放大倍数**。
  ///
  /// 默认 1 = 沿用 [PetSpeechBubbleSpec] 那把「待机狗体」的尺子；小屋「你回来啦」
  /// 这类要读得更清楚的台词由调用方给一个 > 1 的值（见
  /// `PetRoomEntryStyle.welcomeBubbleScale`）。
  ///
  /// ⚠ 放大的是**渲染口径**而不是布局盒之外的一层缩放：字号仍由
  /// [PetSpeechBubbleSpec.fontSizeCanvas] 乘同一把 dp 尺子，这里只是把尺子乘上本值，
  /// 所以 1 倍时逐像素与放大前一致；尾巴 / 尾尖偏移 / 描边 / 投影同步放大，形状比例
  /// 不因放大而变细或变形（见 [PetSpeechBubblePainter.scale]）。
  final double scale;

  @override
  Widget build(BuildContext context) {
    // 倍数为 0 / 负数时回落到 1：气泡不许「放大成没有」或反向绘制。
    final scaleFactor = scale > 0 ? scale : 1.0;
    final dpp = PetSizes.homePetDpPerCanvasPixel * scaleFactor;
    // 图标按**句子文本**查（哈士奇那 112 条 + 通用犬 / 通用猫这 168 条共用一张
    // 24 枚集合图）；护理提醒那类没有登记的文案返回 0，不配图标。
    final iconIndex = speechLineIcon(line);
    final iconAsset =
        iconIndex >= 1 && iconIndex <= PetAssets.petSpeechIcons.length
        ? PetAssets.petSpeechIcons[iconIndex - 1]
        : null;
    return CustomPaint(
      key: const ValueKey('home-play-pet-speech-bubble-image'),
      // 底画在**内容背后**（`CustomPaint` 带 child 时自己的尺寸 = 子节点尺寸）：
      // 画笔拿到的 `size` 就是「框体该有多大」，不必再量一遍，也不会像固定本体高那样
      // 把「查看记录」那一行漏在框外。
      painter: PetSpeechBubblePainter(
        mirrored: mirrored,
        tailHeight: PetSpeechBubbleSpec.tailHeight * scaleFactor,
        scale: scaleFactor,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: PetSpeechBubbleSpec.minWidth * scaleFactor,
          // 本体高是**下限**（内容更高时框体跟着长高，且只**向下**长——顶边恒在本盒
          // 顶边，[PetSpeechBubbleSpec.topSafeLine] 那条避让线不受影响）；带可点动作
          // 的那类沿用原来的「至少一档最小触控高」下限（触控高不参与缩放，它是
          // 可点面积的下限，不是观感口径）。
          minHeight: actionLabel == null
              ? PetSpeechBubbleSpec.bodyHeight * scaleFactor
              : math.max(
                  PetSizes.touchTarget,
                  PetSpeechBubbleSpec.bodyHeight * scaleFactor,
                ),
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: PetSpeechBubbleSpec.innerPadding * scaleFactor,
              // 换行的那类在上下各留一档 8dp：框体现在包着内容，这条留白就是
              // 「字离描边有多远」——和参考图那枚单行气泡的视觉留白同量级
              //（原来是 4dp 留白再被 3dp 出血吃掉，顶上只剩约 1dp，字几乎贴线）。
              vertical: softWrap ? PetSpacing.s2 * scaleFactor : 0,
            ),
            // 小图标（美术那 24 枚）在文字**前面**：像聊天里的表情头像，不压描边，
            // 也不占气泡的纵向空间。舞台短句仍由外层等比缩小，日期提醒允许换行。
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (iconAsset != null) ...[
                      Image.asset(
                        iconAsset,
                        key: const ValueKey('home-play-pet-speech-bubble-icon'),
                        width: PetSpeechBubbleSpec.iconSize * scaleFactor,
                        height: PetSpeechBubbleSpec.iconSize * scaleFactor,
                        cacheWidth: PetSpeechBubbleSpec.iconCacheWidth,
                        filterQuality: FilterQuality.medium,
                        excludeFromSemantics: true,
                        errorBuilder: (context, error, stack) =>
                            const SizedBox.shrink(),
                      ),
                      SizedBox(
                        width: PetSpeechBubbleSpec.iconGap * scaleFactor,
                      ),
                    ],
                    if (softWrap) Flexible(child: _text(dpp)) else _text(dpp),
                  ],
                ),
                if (actionLabel case final label?) ...[
                  SizedBox(height: PetSpacing.s1 * scaleFactor),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: actionEmphasis
                              ? _actionTextStyle(dpp)
                              : _textStyle(dpp),
                        ),
                      ),
                      if (actionTrailing case final trailing?) ...[
                        SizedBox(
                          width: PetSpeechBubbleSpec.iconGap * scaleFactor,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(
                            right: HomeCareReminderStyle.arrowTravel,
                          ),
                          child: trailing,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _textStyle(double dpp) => TextStyle(
    color: PetColors.text,
    fontSize: PetSpeechBubbleSpec.fontSizeCanvas * dpp,
    fontWeight: PetSpeechBubbleSpec.fontWeight,
    height: PetTextHeight.fixed,
  );

  /// 可点动作文案的**链接档**：只换颜色，字号 / 字重 / 行高与正文逐位一致。
  ///
  /// 这是参考稿的口径（`.bubble .link` 只改 `color`，不放大字号）：链接靠**颜色**
  /// 与尾部尖角跟上面两句正文分开，框体高度因此一像素都不长。
  TextStyle _actionTextStyle(double dpp) =>
      _textStyle(dpp).copyWith(color: PetSpeechBubbleSpec.actionColor);

  Widget _text(double dpp) => Text(
    line,
    maxLines: softWrap ? null : 1,
    softWrap: softWrap,
    textAlign: TextAlign.center,
    style: _textStyle(dpp),
  );
}

/// 台词气泡的**手绘矢量底**：圆润的大圆角块 + 一条窄尖尾 + 一条等宽描边。
///
/// 用户口径（2026-11-05，第二轮）：第一版「圆角矩形 + 等宽描边」被判「太规矩了」，
/// 并给了新的参考图（一张手绘圆角块：四角半径各不相同、边线微微鼓起、左下一条弯曲
/// 小尾）。所以这一版**照参考图的骨架**重画：形状是一条 11 段三次贝塞尔的闭合路径，
/// 几何全部按 [PetSpeechBubbleSpec] 的 dp 口径算（本体高 / 尾高 / 尾尖偏移），
/// **摆位、锚点、纵向口径一个字没变**。
///
/// 用户口径（2026-11-05，第四轮）：「气泡不圆润，换一个，用我的参考」——上一版四角只有
/// 约 0.11~0.13 本体高（读起来还是方角矩形），本轮把四角放大到约 0.26~0.29（参考图实测
/// 42/149 ≈ 0.28）、边线鼓起收窄到 2%~3.5%、尾巴收成参考图那种窄尖尾。形状比例全部在
/// [_cornerTopLeft] 一族的私有常量里，改之前先按参考图对一遍。
///
/// 四条口径：
/// 1. **手绘感的来源**是「四角半径略有差异 + 边线微微鼓起 + 尾巴带弯」，不是随机抖动：
///    路径是纯函数（同尺寸必得同形状），所以不会每帧抖、也不会因重建而变形。
/// 2. **尾尖是整条路径的最低点**，恒等于 `(tailTipOffset, bodyHeight + tailHeight)`——
///    锚点换算（`top = anchor.dy − totalHeight`、左端 = 锚点 − tailTipOffset）就靠它，
///    所以底部那条边的鼓起量必须小于尾高（见 `_bowBottom`，只有 2% 本体高）。
/// 3. **镜像只翻图形**：文字是兄弟节点，[mirrored] 只把整条路径绕本盒中线翻一次
///    （尾尖因此落到右端），绝不翻字。
/// 4. 形状按本盒实测（[Size]）现画，所以「窄气泡 / 宽气泡 / 长句换行」都是同一套
///    手绘骨架，不像九宫格位图那样把四角 1:1 固定、只拉中段。
/// 三条补充口径（2026-11-05 第三轮，配合「框体包住内容」）：
/// 5. **本盒就是气泡本体**：画笔拿到的 `size` 直接就是本体（不再自带出血内缩），
///    本体四条边正好落在布局盒四条边上——`topSafeLine`（本体顶边）、`tailTipOffset`
///    （尾尖离本体左端）、`totalHeight`（本体 + 尾高）三处换算与布局盒直接对齐。
/// 6. **尾巴画在本盒之外**（本盒底边往下 [tailHeight]），它仍是整条路径的最低点。
///    画到布局盒外面是允许的：用到它的两处外层都是 `Clip.none`
///    （舞台 `Stack` 与首页卡片 `Stack` 的舞台层），而且本体四周不再需要出血留边。
/// 7. **尾高不跟框体长高联动**：护理提醒那类内容更高的框体只把本体拉长，尾巴仍是
///    [PetSpeechBubbleSpec.tailHeight]，锚点表「尾尖 = 本体底边 + 尾高」才逐位一致。
class PetSpeechBubblePainter extends CustomPainter {
  const PetSpeechBubblePainter({
    required this.mirrored,
    required this.tailHeight,
    this.scale = 1,
  });

  /// `true` = 尾巴在**右端**、本体铺向左（宠物朝右时用它）。
  final bool mirrored;

  /// 尾巴伸出高度（dp）：**不跟框体长高联动**（见类注释第 7 条），但跟着
  /// [scale] 一起放大（由调用方乘好传进来）。
  final double tailHeight;

  /// 描边 / 投影 / 尾尖偏移的等比放大倍数（与 [PetSpeechBubble.scale] 同值）：
  /// 气泡放大后线宽、柔光半径与尾巴的钉锚位置都必须同比例走，否则大号气泡会读成
  /// 「框变大了、线还是细的」，尾尖也会偏离锚点。
  final double scale;

  // —— 手绘骨架的形状比例（全部相对本体高）——
  //
  // 用户口径 2026-11-05（第四轮，附手绘描边气泡参考图）：「气泡不圆润，换一个，用我的参考」
  // ——上一版四角只有约 0.11~0.13 本体高（几乎是个方角矩形），本轮按参考图重画：
  // 四角放大到约 0.26~0.29（参考图实测 42/149 ≈ 0.28，接近正圆角），四条边各朝外
  // 微微鼓起 2%~3.5%（参考图实测 4%~6%，这里按小尺寸观感收窄一档），尾巴收成
  // 参考图那种窄尖尾（右腰近乎垂直、左腰斜着落到尾尖）。
  static const double _cornerTopLeft = 0.28;
  static const double _cornerTopRight = 0.26;
  static const double _cornerBottomRight = 0.27;
  static const double _cornerBottomLeft = 0.29;
  static const double _bowTop = 0.020;
  static const double _bowBottom = 0.020;
  static const double _bowSide = 0.035;

  /// 三次贝塞尔逼近四分之一圆的控制点比例（`4/3 × tan(π/8)`，四角因此是**正圆弧**）。
  static const double _arcTangent = 0.5523;

  /// 尾根两条腰相对尾尖的横向偏移（相对本体高）：右腰近乎垂直、左腰斜着收回底边
  /// （参考图实测 4/149 与 28/149）。
  static const double _tailRightBase = 0.06;
  static const double _tailLeftBase = 0.16;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = PetSpeechBubbleSpec.strokeWidth * scale;
    // 本盒**就是本体**：本体顶边 = 0、本体底边 = 本盒底边 = bodyH，
    // 尾尖在本盒**下面** tailHeight 处（= bodyHeight + tailHeight，见类注释 5/6）。
    final bodyH = size.height;
    final boxWidth = size.width;
    if (boxWidth <= stroke || bodyH <= stroke) return;
    // 镜像只在这里做一次：`_sketchPath` 一律按「尾巴在左」建路径，翻不翻由这层决定。
    // 手写 4×4 列主序矩阵（`x' = boxWidth − x`），不走 `Matrix4.translate/scale`——
    // 那两个方法在新版 vector_math 里已标记 deprecated，手写这份没有版本负担。
    final mirror = Float64List.fromList(<double>[
      -1, 0, 0, 0, //
      0, 1, 0, 0, //
      0, 0, 1, 0, //
      boxWidth, 0, 0, 1, //
    ]);
    Path sketch({
      required double width,
      required double height,
      required double tail,
    }) {
      final path = _sketchPath(
        width: width,
        bodyHeight: height,
        tailHeight: tail,
        tailTipX: PetSpeechBubbleSpec.tailTipOffset * scale,
      );
      return mirrored ? path.transform(mirror) : path;
    }

    final outer = sketch(width: boxWidth, height: bodyH, tail: tailHeight);
    final shadow = Paint()
      ..color = PetSpeechBubbleSpec.shadowColor
      ..maskFilter = MaskFilter.blur(
        BlurStyle.normal,
        PetSpeechBubbleSpec.shadowBlur * scale,
      );
    final fill = Paint()..color = PetSpeechBubbleSpec.fillColor;
    final ink = Paint()
      ..color = PetSpeechBubbleSpec.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    canvas
      ..save()
      // ① 影子：整条形状（含尾巴）一个轮廓，往下沉一点点；柔光会糊到本盒外一点，
      //    不再需要出血留边（没有哪一层裁它，见类注释 6）。
      ..save()
      ..translate(0, PetSpeechBubbleSpec.shadowOffsetY * scale)
      ..drawPath(outer, shadow)
      ..restore()
      // ② **先描边、再填充**：描边居中在路径上，填充盖掉朝里的那半条，露在外面的
      //    只有半个描边宽——所以整条线的**实画粗细 = `strokeWidth / 2`**，读起来
      //    就是参考图那条细手绘线；一次成形、不需要给描边单独造一条内缩路径。
      ..drawPath(outer, ink)
      ..drawPath(outer, fill)
      ..restore();
  }

  /// 手绘骨架的闭合路径（局部坐标：左上角为原点）。
  ///
  /// 顺时针一圈：左上角（起点＝左边上端）→ 顶边 → 右上角 → 右边 → 右下角 →
  /// 底边右段（到尾巴右根）→ **尾巴右腰 → 尾尖 → 尾巴左腰** → 底边左段（到左下角）
  /// → 左下角 → 左边（微微外鼓）→ 回到起点。
  ///
  /// 形状按用户 2026-11-05 的参考图重画（「气泡不圆润，换一个，用我的参考」）：
  /// 四角是**接近正圆**的大圆角（半径 ≈ 0.28 本体高，按 [_arcTangent] 的三次贝塞尔
  /// 逼近四分之一圆），四条边各朝外微微鼓起，尾巴是参考图那种窄尖尾。
  /// [tailTipX] 是尾尖横坐标、[tailHeight] 是尾巴伸出量（尾尖恒在
  /// `bodyHeight + tailHeight`，且**仍是整条路径的最低点**——底边的鼓起量
  /// [_bowBottom] 只有 2% 本体高，远小于尾高）。
  Path _sketchPath({
    required double width,
    required double bodyHeight,
    required double tailHeight,
    required double tailTipX,
  }) {
    final w = width;
    final h = bodyHeight;
    final t = tailHeight;
    // 圆角上限：极端尺寸下（内容很高而气泡很窄）不让两个圆角叠到一起。
    final maxRadius = math.min(w, h) * 0.42;
    final r1 = math.min(h * _cornerTopLeft, maxRadius);
    final r2 = math.min(h * _cornerTopRight, maxRadius);
    final r3 = math.min(h * _cornerBottomRight, maxRadius);
    final r4 = math.min(h * _cornerBottomLeft, maxRadius);
    final bowTop = h * _bowTop;
    final bowBottom = h * _bowBottom;
    final bowSide = h * _bowSide;
    final bottom = h;
    final rightBase = h * _tailRightBase;
    final leftBase = h * _tailLeftBase;
    // 尾尖不许挤到右圆角上：`tailTipOffset` 是**钉锚点**的固定值（23.75dp），气泡窄到
    // 比它还窄时（理论上不会，`minWidth` 72dp）才靠这条兜底，保证尾巴右侧永远留出
    // 一段底边（否则尾巴会长在圆角上、鼓出一块）。
    final tipX = tailTipX.clamp(r4 * 0.4, w - r3 * 1.6);
    const k = _arcTangent;
    // 起点＝左边上端（左上角的切点），所以最后那段左边正好回到这里、由 `close()` 收口，
    // 不会多出一条横跨鼓起弧的弦。
    final path = Path()..moveTo(0, r1);
    void cubic(
      double c1x,
      double c1y,
      double c2x,
      double c2y,
      double x,
      double y,
    ) => path.cubicTo(c1x, c1y, c2x, c2y, x, y);
    // 左上角：左边（向上）→ 顶边
    cubic(0, r1 * (1 - k), r1 * (1 - k), 0, r1, 0);
    // 顶边：中段微微上鼓
    final topSpan = w - r1 - r2;
    cubic(
      r1 + topSpan * 0.45,
      -bowTop,
      r1 + topSpan * 0.55,
      -bowTop,
      w - r2,
      0,
    );
    // 右上角
    cubic(w - r2 + r2 * k, 0, w, r2 * (1 - k), w, r2);
    // 右边：微微外鼓
    final rightSpan = bottom - r3 - r2;
    cubic(
      w + bowSide,
      r2 + rightSpan * 0.45,
      w + bowSide,
      r2 + rightSpan * 0.55,
      w,
      bottom - r3,
    );
    // 右下角
    cubic(w, bottom - r3 * (1 - k), w - r3 * (1 - k), bottom, w - r3, bottom);
    // 底边右段：右下角 → 尾巴右根（微微下鼓）
    final bottomRightSpan = (tipX + rightBase) - (w - r3);
    cubic(
      w - r3 + bottomRightSpan * 0.25,
      bottom + bowBottom,
      tipX + rightBase - bottomRightSpan * 0.25,
      bottom + bowBottom,
      tipX + rightBase,
      bottom,
    );
    // 尾巴右腰 → 尾尖（右腰近乎垂直）
    cubic(
      tipX + rightBase * 0.9,
      bottom + t * 0.5,
      tipX + rightBase * 0.35,
      bottom + t * 0.85,
      tipX,
      bottom + t,
    );
    // 尾尖 → 尾巴左腰（斜着收回本体底边）
    cubic(
      tipX - leftBase * 0.35,
      bottom + t * 0.85,
      tipX - leftBase * 0.85,
      bottom + t * 0.35,
      tipX - leftBase,
      bottom,
    );
    // 底边左段：尾巴左根 → 左下角（微微下鼓）
    final bottomLeftSpan = (tipX - leftBase) - r4;
    cubic(
      tipX - leftBase - bottomLeftSpan * 0.25,
      bottom + bowBottom,
      r4 + bottomLeftSpan * 0.25,
      bottom + bowBottom,
      r4,
      bottom,
    );
    // 左下角
    cubic(r4 * (1 - k), bottom, 0, bottom - r4 * (1 - k), 0, bottom - r4);
    // 左边：微微外鼓，回到起点
    final leftSpan = bottom - r4 - r1;
    cubic(
      -bowSide,
      bottom - r4 - leftSpan * 0.45,
      -bowSide,
      bottom - r4 - leftSpan * 0.55,
      0,
      r1,
    );
    path.close();
    // 这里**只建「尾巴在左」的那一版**，镜像由调用方整体翻一次（见 `paint` 的
    // `sketch()`）——两处都翻就等于没翻。
    return path;
  }

  @override
  bool shouldRepaint(covariant PetSpeechBubblePainter oldDelegate) =>
      oldDelegate.mirrored != mirrored || oldDelegate.tailHeight != tailHeight;
}
