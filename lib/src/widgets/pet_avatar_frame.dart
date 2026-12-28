// 宠物头像框：全 App **唯一**一份实现（AGENTS §56/§58）。
//
// 服务两处（2026-10-13 用户口径「外框普通、廉价，要高级/精美/有质感/不花哨」）：
// - 首页顶栏左上角头像（56dp，`home_header.dart` 的 `home-header-avatar-box`）；
// - 底部导航跟随头像（36dp，`pet_bottom_nav.dart` 的 `_PairAvatar` / `_SinglePetAvatar`）。
//
// 两条设计口径（见 `theme/pet_tokens.dart` 的「宠物头像框」一组）：
// 1. **给它一条真正的边**：框面是「上白下暖」的**瓷白环** + 1dp 暖棕发丝边——纯白框面
//    压在暖白页面 / 白玻璃栏上时轮廓会整条消失（2026-10-13 实测：只加一条白高光边
//    反而比改造前更没边）；边光再分两档：标准档复用首页模块卡的液态玻璃边
//    （高光边 + 内缘厚度带 + 四角高光晕），紧凑档换成发丝受光弧 + 底缘贴身内暗；
// 2. **投影从「一层彩色大偏移影」改成「贴地 + 环境」两级**，性别色退成 ≤14% 的环境光。
//
// **几何一个字都不换算**：外框边长 [size]、外框圆角 [radius]、图位内衬 [inset]、
// 图裁切圆角 [imageRadius] 全由调用方给（一律保持改造前的数值），组件只负责材质与光，
// 于是既有版式、触控几何与测试钉住的矩形（`home-nav-pet-frame` 等）逐像素不变。
//
// 尺寸分档由 [size] 自动选（[tierFor]）：≥ [standardTierMinSize] 走标准档，否则走紧凑档
// ——44dp 以下只有三十几个像素可以画画，模块卡那套「厚度带 12 + 角晕 5」会糊满整枚。
//
// 2026-10-13 第四轮（用户口径「iPhone 那种高级感：磨砂玻璃 / 抛光金属倒角 / 蓝宝石边缘，
// 光只走两段，其余边几乎透明」）：在这些之上再加一档 [PetAvatarFrameStyle.polished]，
// 两个真实调用点（顶栏 56dp / 底栏 36dp）改走这一档。三条不可越界的口径：
// 1. **色相一个都不新增**：环带仍是原 [PetColors.avatarFrameRingGradient]（蜜金→珊瑚→
//    深珊瑚），高光 / 霜面 / 暗边全部由它派生（只动明度与透明度，见 [highlightOf] /
//    [shadeOf]），不掺白、不改饱和度；
// 2. **光只出现在两段**：顶部靠右（从右上角附近向左渐隐）+ 左侧上段（从左上角附近向下
//    渐隐），两段各自一条 1dp 发丝渐变描边（独立 Path + 独立 LinearGradient shader），
//    其余边只留极弱暗边——**没有整圈发光**；
// 3. **几何一个字不动**：外框 / 内衬 / 图位 / 裁切圆角仍由调用方给，与第三轮逐像素一致。

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'home_liquid_glass_rim.dart';
import 'pet_directed_edge_light.dart';

/// 头像框材质档位（由 [PetAvatarFrame.tierFor] 按边长选）。
enum PetAvatarFrameTier {
  /// 标准档（≥ [PetAvatarFrame.standardTierMinSize]）：液态玻璃边三件套 + 两级落影。
  standard,

  /// 紧凑档（< [PetAvatarFrame.standardTierMinSize]）：玻璃扣（受光弧 + 底缘内暗）
  /// + 单层贴身影。
  compact,
}

/// 头像框**观感档位**。
///
/// 用户口径演进：第一轮「精致、有质感、不花哨」→ 做出 [porcelain]（瓷白环），
/// 但用户看完实机评价「整体看着没什么变化，要一眼惊艳」→ 第二轮出三档候选对照，
/// 用户选定 **[enamel]（明亮珐琅）**，两个真实调用点（顶栏 56dp / 底栏 36dp）自
/// 2026-10-13 起都走这一档。
///
/// [porcelain] 保留为「上一版口径」（出图目标的对照行与聚焦用例仍在用，也便于回退）；
/// [quietGold] / [game] 是当时落选的两档，同样只在对照出图里出现。
enum PetAvatarFrameStyle {
  /// **上一版（已下线）**：瓷白环 + 发丝边 + 边光。克制、耐看，但实机「看不出变化」。
  porcelain,

  /// 候选① 克制金（落选）：珊瑚单色渐变细环（无金）+ 轻珊瑚光晕。
  quietGold,

  /// **✅ 已采用：明亮珐琅**——蜜金→珊瑚渐变环 + 外白金线 + 内暖深接缝 +
  /// 珊瑚/蜜金双色光晕 + 照片玻璃（顶高光 / 底暗）+ 切换时高光扫过。
  enamel,

  /// 候选③ 游戏化（落选）：更粗的金环 + 左上切角高光 + 底部挂件扣 + 金辉光最重。
  game,

  /// **✅ 已采用（2026-10-13 第四轮）：抛光定向光边**——环带保持原色渐变不动，
  /// 外沿不再整圈发白：光收成两段独立 Path（顶部靠右向左渐隐 / 左侧上段向下渐隐），
  /// 每段一条 1dp 发丝渐变描边 + 一层同源内发光，其余边只留一条极弱暗边，
  /// 外面挂一层压低一档的双色柔光。
  ///
  /// 顶栏 56dp 与底栏 36dp 两个真实调用点走这一档（[enamel] 保留为上一轮口径，
  /// 候选对照出图与聚焦用例仍在用）。
  polished,

  /// **紧凑白边档**：只保留一圈细白边 + 发丝轮廓 + 两级柔和落影，不叠彩色环、
  /// 扫光或玻璃边。主页 / 健康页与设备页顶栏头像走这一档。
  whiteRim,
}

class PetAvatarFrame extends StatelessWidget {
  const PetAvatarFrame({
    required this.size,
    required this.radius,
    required this.inset,
    required this.imageRadius,
    required this.child,
    this.tint,
    this.badge,
    this.edgeLight = 1,
    this.style = PetAvatarFrameStyle.enamel,
    this.circle = false,
    this.sweep = 0,
    this.topHighlightLength = polishTopLightLength,
    this.leftHighlightLength = polishLeftLightLength,
    this.highlightBase,
    this.highlightGlow = true,
    this.highlightBlur = polishHairlineBlur,
    this.highlightGlowBlur = polishInnerGlowBlur,
    super.key,
  });

  /// 标准档的最小边长（逻辑像素）：≥ 它走液态玻璃边，< 它走玻璃扣。
  ///
  /// 取 `PetSizes.touchTarget`（44）：这一档是「一眼看得出边与厚度」的最小尺寸，
  /// 再小就只能靠一条 1dp 的受光弧勾轮廓了。
  static const double standardTierMinSize = PetSizes.touchTarget;

  /// 标准档**内缘厚度带**的扩散半径。
  ///
  /// 模块卡是 12（卡面大），56dp 的头像框上必须收到 3：再宽就糊满整枚，
  /// 瓷白环会读成「一圈脏边」而不是「玻璃有厚度」。
  static const double standardInnerSpread = 3;

  /// 标准档**四角高光晕**的扩散半径（模块卡是 5，小框收到 2.5）。
  static const double standardCornerBloomSpread = 2.5;

  /// 紧凑档受光弧的线宽（1dp：再细会被抗锯齿吃掉，读出来是「没有边」）。
  static const double compactArcWidth = 1;

  /// 紧凑档受光弧的柔化半径（打磨过的湿边，不是硬描边）。
  static const double compactArcSoftness = 0.3;

  /// 紧凑档底缘内暗的线宽 / 柔化半径。
  static const double compactShadeWidth = 1.6;
  static const double compactShadeSoftness = 1.2;

  // —— 抛光档（[PetAvatarFrameStyle.polished]）的可调参数默认值 ——

  /// 抛光档**发丝描边**的线宽（用户口径「发丝级 1px 渐变描边」）。
  static const double polishHairlineWidth = 1;

  /// 抛光档发丝描边的柔化半径：打磨过的边，不是硬描边。
  static const double polishHairlineBlur = 0.3;

  /// 抛光档**内发光**的线宽（贴在发丝内侧的一层柔光）与模糊半径。
  static const double polishInnerGlowWidth = 2.6;
  static const double polishInnerGlowBlur = 1.8;

  /// 抛光档**顶部高光**占上边长的比例（用户口径 35%~45%）。
  static const double polishTopLightLength = 0.42;

  /// 抛光档**左侧高光**占左边高的比例（用户口径 30%~40%）。
  static const double polishLeftLightLength = 0.38;

  /// 抛光档高光**至少**要占到的直边长度（dp）。
  ///
  /// 小尺寸上圆角会吃掉大半段高光：36dp 的外框圆角就有 12dp，没有这条下限时
  /// 左侧高光会整段落在倒角上、读不出「一条光顺着边走下去」。
  static const double polishMinStraightRun = 3;

  /// 抛光档**倒角绕光**比例：两段光各绕过圆角多少（× 90°）。
  ///
  /// 0.26 ≈ 47°：只绕一点点才有「抛光倒角接住一下光」的质感；绕满 90° 就变成
  /// 包住半圈，又回到整圈发光的观感。
  static const double polishCornerWrap = 0.26;

  /// 抛光档高光的**明度提升量**（原色 → 亮端）：顶部主光 / 左侧肩光两档。
  static const double polishLightnessBoost = 0.20;
  static const double polishLeftLightnessBoost = 0.15;

  /// 抛光档暗边的**明度压降**与透明度。
  ///
  /// 透明度取 46/255：token 是 8bit 常量（`Color(0x2E……)` = 46/255），写成同一个数
  /// 才能让「token == 由原色派生出来的颜色」逐位成立（聚焦用例就是这么反算的）。
  static const double polishShadeLightnessDrop = 0.12;
  static const double polishShadeAlpha = 46 / 255;

  /// 由**元素原色**派生一条高光：只提明度，**不动色相与饱和度**（不掺白、不换色相）。
  ///
  /// 这就是颜色规则的落点：原色偏暗就靠提明度 + 透明度做出反光，而不是换成白色；
  /// 原色偏亮就靠降低透明度做边缘光，而不是换成冷色。抛光档两个亮端 token
  /// （[PetColors.avatarFramePolishTopLight] / [PetColors.avatarFramePolishLeftLight]）
  /// 就是它按 [+polishLightnessBoost] / [+polishLeftLightnessBoost] 算出来的，
  /// 聚焦用例会拿本函数反算 token。
  static Color highlightOf(
    Color base, {
    double lightnessBoost = polishLightnessBoost,
  }) {
    final hsl = HSLColor.fromColor(base);
    return hsl
        .withLightness(math.min(hsl.lightness + lightnessBoost, 1.0))
        .toColor();
  }

  /// 由元素原色派生**暗边**：只压明度 + 高透明（同样不动色相）。
  static Color shadeOf(Color base) {
    final hsl = HSLColor.fromColor(base);
    return hsl
        .withLightness(math.max(hsl.lightness - polishShadeLightnessDrop, 0.0))
        .toColor()
        .withValues(alpha: polishShadeAlpha);
  }

  /// 按边长选材质档位。
  static PetAvatarFrameTier tierFor(double size) => size >= standardTierMinSize
      ? PetAvatarFrameTier.standard
      : PetAvatarFrameTier.compact;

  /// 外框边长（调用方给，保持改造前的数值）。
  final double size;

  /// 外框圆角（调用方给）。
  final double radius;

  /// 图位内衬（外框与头像图之间的框边宽度，调用方给）。
  final double inset;

  /// 头像图的裁切圆角（调用方给）。
  final double imageRadius;

  /// 头像图（含它自己的底色层）；由调用方提供，本组件只做裁切。
  final Widget child;

  /// 宠物**性别环境光**色（可选）：够看出「这枚框带着宠物的颜色」，又不读成贴纸。
  ///
  /// null = 纯中性暖影（底栏那枚小扣子不传：36dp 上多一层色相只会显脏）。
  final Color? tint;

  /// 压在框上、且**盖过边光**的叠加层（如顶栏头像左下角的性别徽章）。
  ///
  /// 传进来的通常是 `Positioned`（本组件根节点是 `Stack`，`clipBehavior: Clip.none`）。
  final Widget? badge;

  /// 紧凑档**边光强度**：1 = 点亮（选中态），<1 = 休眠（收暗）。
  ///
  /// 标准档不使用（那一档的明暗剖面由 `HomeLiquidGlassRim` 的扫掠渐变给）。
  final double edgeLight;

  /// 观感档位；默认 [PetAvatarFrameStyle.porcelain]（现状档）。
  final PetAvatarFrameStyle style;

  /// **圆形轮廓**（候选档专用）：正圆头像，直径 = [size]。
  ///
  /// 会改变照片裁切（矩形照片两侧被切），且 [imageRadius] 不再参与；
  /// 只在候选对照里用，真实调用点是否切圆等选档后定。
  final bool circle;

  /// **高光扫过**的进度（0~1，0 = 不画）：45° 白高光带扫过环与照片顶面。
  ///
  /// 候选档的「切换时亮一下」由调用方驱动（真实接线复用既有切换时机，
  /// 候选对照出图直接给 0.25 / 0.5 / 0.75 三帧静态值）。
  final double sweep;

  // —— 抛光档（[PetAvatarFrameStyle.polished]）的可调参数 ——
  // 只在这一档被读取；其余档位传了也不影响（既有的 56 / 36 / 27 三处几何与
  // 材质路径一个字没动）。

  /// **顶部高光长度**：占上边长的比例（默认 [polishTopLightLength]）。
  final double topHighlightLength;

  /// **左侧高光长度**：占左边高的比例（默认 [polishLeftLightLength]）。
  final double leftHighlightLength;

  /// 抛光档高光的**原色**（可选）。
  ///
  /// null = 用品牌环自己的那两个原色（顶部走蜜金、左侧走珊瑚，即默认 token）；
  /// 传了它就从这一个色派生全部高光与暗边（见 [highlightOf] / [shadeOf]），
  /// 因此换调用方也只换明暗、不引入新色相。
  final Color? highlightBase;

  /// 抛光档的**内 / 外发光**开关（默认 true）。
  ///
  /// false = 关掉内发光与彩色外发光，只留一层贴地暖影（与 [porcelain] 档同口径）。
  final bool highlightGlow;

  /// 抛光档发丝描边的**模糊半径**（默认 [polishHairlineBlur]）。
  final double highlightBlur;

  /// 抛光档**内发光**的模糊半径（默认 [polishInnerGlowBlur]）。
  final double highlightGlowBlur;

  @override
  Widget build(BuildContext context) {
    if (style == PetAvatarFrameStyle.whiteRim) return _buildWhiteRim();
    if (style != PetAvatarFrameStyle.porcelain) return _buildRing(context);
    return _buildPorcelain(context);
  }

  /// 紧凑白边档：白面外框 + 1dp 发丝轮廓 + 落影，照片按 [inset] 内缩裁切。
  Widget _buildWhiteRim() {
    final standard = tierFor(size) == PetAvatarFrameTier.standard;
    final shadows = standard
        ? PetShadows.avatarFrame
        : PetShadows.avatarFrameCompact;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PetColors.surface,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: PetColors.avatarFrameHairline,
                  width: PetFlatButtons.borderWidth,
                ),
                boxShadow: shadows,
              ),
              child: Padding(
                padding: EdgeInsets.all(inset),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(imageRadius),
                  child: child,
                ),
              ),
            ),
          ),
          ?badge,
        ],
      ),
    );
  }

  /// 现状档：瓷白环 + 发丝边 + 边光（标准档液态玻璃三件套 / 紧凑档受光弧）。
  Widget _buildPorcelain(BuildContext context) {
    final standard = tierFor(size) == PetAvatarFrameTier.standard;
    final tintValue = tint;
    final shadows = <BoxShadow>[
      ...(standard ? PetShadows.avatarFrame : PetShadows.avatarFrameCompact),
      if (tintValue != null) ...PetShadows.avatarFrameTintGlow(tintValue),
    ];
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ① 框面 + 头像图：材质（瓷白环）、落影、内衬与裁切圆角都在这一层。
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                // 框面是**上白下暖**的瓷白环，外沿一条 1dp 发丝边勾轮廓。
                // 不能用纯白：白框压在白页 / 白玻璃栏上时整条边会消失（见 token 注释）。
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    PetColors.avatarFrameFaceTop,
                    PetColors.avatarFrameFaceBottom,
                  ],
                ),
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: PetColors.avatarFrameHairline),
                boxShadow: shadows,
              ),
              child: Padding(
                padding: EdgeInsets.all(inset),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(imageRadius),
                  child: child,
                ),
              ),
            ),
          ),
          // ② 边光：标准档是液态玻璃三件套（画在内容之上，满幅头像也压得住）；
          //    紧凑档是受光弧 + 底缘内暗。
          if (standard)
            Positioned.fill(
              child: HomeLiquidGlassRim(
                radius: radius,
                innerSpread: standardInnerSpread,
                cornerBloomSpread: standardCornerBloomSpread,
              ),
            )
          else
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _PetAvatarFrameEdgePainter(
                    radius: radius,
                    light: edgeLight,
                  ),
                ),
              ),
            ),
          // ③ 徽章压在最上层（边光不许盖住它）。
          ?badge,
        ],
      ),
    );
  }

  /// 候选档（① 克制金 / ② 明亮珐琅 / ③ 游戏化 / ✅ ④ 抛光定向光边）：
  /// **彩色环 + 定向光 / 彩色光晕 + 照片玻璃**。
  ///
  /// 与现状档的差别只在「有没有颜色 / 有没有光 / 照片有没有压玻璃」这三件事上，
  /// 几何（外框 / 内衬 / 图位）与现状档逐值相同——环画在**现有内衬那一圈**里，
  /// 需要时向外溢出 1~2dp（父级 Stack 是 `Clip.none`，不裁）。
  Widget _buildRing(BuildContext context) {
    final spec = _RingSpec.of(style, size: size, inset: inset);
    final outerRadius = radius + spec.overflow;
    // 边光强度（1 = 点亮；<1 = 休眠，例如底栏没停在宠物那一项时）：光晕按它整体收一档，
    // 环体再淡一档——不换色、不换几何，只是「亮着 / 收着」。
    final light = edgeLight.clamp(0.0, 1.0);
    final glowFactor = 0.45 + 0.55 * light;
    // 内 / 外发光开关（抛光档用；其余档位 spec.glow 原样使用，行为不变）：
    // 关掉时退回与现状档同口径的两级**中性暖影**，不留下任何彩色发光。
    final glow = highlightGlow
        ? <BoxShadow>[
            for (final shadow in spec.glow)
              BoxShadow(
                color: shadow.color.withValues(
                  alpha: shadow.color.a * glowFactor,
                ),
                offset: shadow.offset,
                blurRadius: shadow.blurRadius,
                spreadRadius: shadow.spreadRadius,
              ),
          ]
        : (tierFor(size) == PetAvatarFrameTier.standard
              ? PetShadows.avatarFrame
              : PetShadows.avatarFrameCompact);
    // 抛光档的「原色」：默认取品牌环自己的两个原色（顶部主光 / 左侧肩光的 token），
    // 调用方给了 [highlightBase] 就整个从它派生——只换明暗，不引入新色相。
    final base = highlightBase;
    final topLight = base == null
        ? spec.topLight
        : PetAvatarFrame.highlightOf(base);
    final leftLight = base == null
        ? spec.leftLight
        : PetAvatarFrame.highlightOf(
            base,
            lightnessBoost: PetAvatarFrame.polishLeftLightnessBoost,
          );
    final shade = base == null ? spec.shade : PetAvatarFrame.shadeOf(base);
    final photo = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        child,
        if (spec.photoGlass)
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                size: Size.infinite,
                painter: _AvatarPhotoGlassPainter(),
              ),
            ),
          ),
      ],
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                // 环下的暖底：只负责两件事——把落影/光晕挂上去，以及万一
                // 环与照片之间露出半像素缝隙时露的是暖色而不是白线。
                color: PetColors.coralDeep,
                shape: circle ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: circle
                    ? null
                    : BorderRadius.circular(outerRadius),
                boxShadow: glow,
              ),
              child: Padding(
                padding: EdgeInsets.all(inset),
                child: circle
                    ? ClipOval(child: photo)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(imageRadius),
                        child: photo,
                      ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: _dimWhenAsleep(
                light,
                CustomPaint(
                  size: Size.infinite,
                  painter: spec.directedLight
                      // ④ 抛光定向光边：环带 + 两段独立 Path 的定向光（一条自绘路径）。
                      ? _PetAvatarPolishPainter(
                          radius: radius,
                          inset: inset,
                          overflow: spec.overflow,
                          bandGradient: spec.gradient,
                          seam: spec.seam,
                          topLight: topLight,
                          leftLight: leftLight,
                          shade: shade,
                          topLightLength: topHighlightLength,
                          leftLightLength: leftHighlightLength,
                          // 高光强度=边光强度：底栏没停在宠物那一项时，光跟着收一档。
                          strength: light,
                          hairlineWidth: polishHairlineWidth,
                          hairlineBlur: highlightBlur,
                          innerGlowBlur: highlightGlowBlur,
                          glow: highlightGlow,
                        )
                      // ①②③ 候选档：彩色环 + 外白金线 + 内接缝。
                      : _PetAvatarRingPainter(
                          radius: radius,
                          inset: inset,
                          overflow: spec.overflow,
                          outerLine: spec.outerLine,
                          seam: spec.seam,
                          gradient: spec.gradient,
                          circle: circle,
                          sweep: sweep,
                          notch: spec.notch,
                          cornerCut: spec.cornerCut,
                        ),
                ),
              ),
            ),
          ),
          ?badge,
        ],
      ),
    );
  }

  /// 休眠档（[light] < 1）给环体整体收一档；点亮档原样返回，不额外起图层。
  Widget _dimWhenAsleep(double light, Widget child) =>
      light >= 1 ? child : Opacity(opacity: 0.72 + 0.28 * light, child: child);
}

/// 紧凑档的边光：**上亮下灭的受光弧** + 底缘贴身内暗。
///
/// 与 `HomeLiquidGlassRimPainter` 同一手法（贴外沿一条打磨过的线 + 裁到框内的厚度带），
/// 但分辨率按 36dp 级重排：线宽 1dp、柔化 0.3、厚度带 1.6dp——照搬模块卡的 12dp 会糊满。
class _PetAvatarFrameEdgePainter extends CustomPainter {
  const _PetAvatarFrameEdgePainter({required this.radius, required this.light});

  final double radius;

  /// 边光强度（0~1）：0 不画。
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || light <= 0) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // 底缘贴身内暗：裁到框内、沿「外扩一圈」画模糊描边，只留贴边那一圈；
    // 亮度**上淡下实**（光从上面打下来，下缘的玻璃更厚），这枚小扣子因此有厚度。
    const shade = PetColors.avatarFrameBottomShade;
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.inflate(PetAvatarFrame.compactShadeWidth),
        Radius.circular(radius + PetAvatarFrame.compactShadeWidth),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = PetAvatarFrame.compactShadeWidth * 2
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          PetAvatarFrame.compactShadeSoftness,
        )
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            shade.withValues(alpha: shade.a * light * 0.45),
            shade.withValues(alpha: shade.a * light),
          ],
        ).createShader(rect),
    );
    canvas.restore();

    // 受光弧：贴住外沿的一条线，亮度**从上往下**收干净（上边与两肩最亮、下缘不起线），
    // 于是这一圈边读起来是「光从上面打下来的玻璃/金属」，不是均匀描边。
    const inset = PetAvatarFrame.compactArcWidth / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(inset),
        Radius.circular(math.max(radius - inset, 0)),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = PetAvatarFrame.compactArcWidth
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          PetAvatarFrame.compactArcSoftness,
        )
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            PetColors.avatarFrameArcTop.withValues(
              alpha: PetColors.avatarFrameArcTop.a * light,
            ),
            PetColors.avatarFrameArcBottom,
          ],
          stops: const <double>[0, 0.82],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _PetAvatarFrameEdgePainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.light != light;
}

/// 候选档的**环结构定义**（三档的差别全部收在这里，绘制只有一份实现）。
///
/// 环画在**现有内衬那一圈**里（56dp 档内衬 4dp、36dp 档内衬 2dp），需要时向外
/// 溢出 [overflow]（父级 Stack 是 `Clip.none`，画得出去、不占版面）。三线构造：
/// 外 [outerLine] 白金受光线 → 中间的渐变主体（自动占满剩下的宽度）→ 内 [seam] 暖深接缝。
class _RingSpec {
  const _RingSpec({
    required this.overflow,
    required this.outerLine,
    required this.seam,
    required this.gradient,
    required this.glow,
    required this.photoGlass,
    this.notch = false,
    this.cornerCut = false,
    this.directedLight = false,
    this.topLight = const Color(0x00000000),
    this.leftLight = const Color(0x00000000),
    this.shade = const Color(0x00000000),
  });

  /// 按档位与尺寸取结构（小尺寸上环带更窄，所以线更细、溢出更多）。
  static _RingSpec of(
    PetAvatarFrameStyle style, {
    required double size,
    required double inset,
  }) {
    final large = size >= PetAvatarFrame.standardTierMinSize;
    switch (style) {
      case PetAvatarFrameStyle.porcelain:
        // 现状档不走这条路径（见 [PetAvatarFrame.build]），这里给个等价兜底。
        return const _RingSpec(
          overflow: 0,
          outerLine: 0,
          seam: 0,
          gradient: PetColors.avatarFrameRingGradientCoral,
          glow: PetShadows.avatarFrameQuietGlow,
          photoGlass: false,
        );
      case PetAvatarFrameStyle.quietGold:
        // ① 只把白内衬换成珊瑚细环：一条 0.8dp 白金线 + 主体，不加接缝、不压照片玻璃。
        return _RingSpec(
          overflow: 0,
          outerLine: large ? 0.8 : 0.6,
          seam: 0,
          gradient: PetColors.avatarFrameRingGradientCoral,
          glow: PetShadows.avatarFrameQuietGlow,
          photoGlass: false,
        );
      case PetAvatarFrameStyle.enamel:
        // ② 三线构造 + 照片玻璃 + 扫光：大档环带 4.4dp（1 / 2.4 / 1），小档 3.0dp（0.8 / 1.4 / 0.8）。
        return _RingSpec(
          overflow: large ? 0.4 : 1,
          outerLine: large ? 1 : 0.8,
          seam: large ? 1 : 0.8,
          gradient: PetColors.avatarFrameRingGradient,
          glow: PetShadows.avatarFrameEnamelGlow,
          photoGlass: true,
        );
      case PetAvatarFrameStyle.game:
        // ③ 更粗的金环（大档 5.2dp / 小档 4dp）+ 左上切角高光 + 底部挂件扣 + 最重的金辉光。
        return _RingSpec(
          overflow: large ? 1.2 : 2,
          outerLine: large ? 1.2 : 1,
          seam: large ? 1 : 0.8,
          gradient: PetColors.avatarFrameRingGradient,
          glow: PetShadows.avatarFrameGameGlow,
          photoGlass: true,
          notch: true,
          cornerCut: true,
        );
      case PetAvatarFrameStyle.polished:
        // ④ 抛光定向光边：**环带与几何沿用候选②**（同样的溢出、同样的内接缝、
        //    同样的照片玻璃），只做三件事——把整圈外白金线拿掉（[outerLine] = 0）、
        //    把光收成两段（[directedLight]，绘制见 `_PetAvatarPolishPainter`）、
        //    环带渐变改成**上下**方向（[PetColors.avatarFrameRingGradientVertical]：
        //    对角渐变的深端落在右半边，而右侧没有光压着，读起来就是「右边多了一层
        //    红底」——用户口径 2026-10-14）；外发光换成压低一档的
        //    [PetShadows.avatarFramePolishGlow]。
        //    两段光的亮端 / 暗边全部由环体原色派生（token 见 [topLight] 一组）。
        return _RingSpec(
          overflow: large ? 0.4 : 1,
          outerLine: 0,
          seam: large ? 1 : 0.8,
          gradient: PetColors.avatarFrameRingGradientVertical,
          glow: PetShadows.avatarFramePolishGlow,
          photoGlass: true,
          directedLight: true,
          topLight: PetColors.avatarFramePolishTopLight,
          leftLight: PetColors.avatarFramePolishLeftLight,
          shade: PetColors.avatarFramePolishShade,
        );
      case PetAvatarFrameStyle.whiteRim:
        // 白边档不走环绘制（见 [PetAvatarFrame.build]），这里给个等价兜底。
        return const _RingSpec(
          overflow: 0,
          outerLine: 0,
          seam: 0,
          gradient: PetColors.avatarFrameRingGradientCoral,
          glow: PetShadows.avatarFrame,
          photoGlass: true,
        );
    }
  }

  /// 环外沿超出外框盒子的量（dp）；0 = 完全落在那圈内衬里。
  final double overflow;

  /// 外沿白金受光线的线宽。
  final double outerLine;

  /// 内侧暖深接缝的线宽；0 = 不画。
  final double seam;

  /// 环主体的渐变。
  final Gradient gradient;

  /// 彩色光晕 + 贴地暖影。
  final List<BoxShadow> glow;

  /// 是否给照片压一层玻璃（顶高光 + 底暗）。
  final bool photoGlass;

  /// 是否画底部**挂件扣**（游戏化）。
  final bool notch;

  /// 是否画左上**切角高光**（游戏化）。
  final bool cornerCut;

  /// 是否走**抛光定向光边**那条绘制路径（④）：环带照画，但外沿不再整圈发白，
  /// 改成两段独立 Path 的定向光（见 `_PetAvatarPolishPainter`）。
  final bool directedLight;

  /// 定向光的两个亮端（顶部靠右 / 左侧上段）与那条**极弱暗边**的颜色。
  ///
  /// 由元素原色派生（见 [PetAvatarFrame.highlightOf] / [PetAvatarFrame.shadeOf]）；
  /// 非定向档不读这三个值，默认全透明。
  final Color topLight;
  final Color leftLight;
  final Color shade;
}

/// 候选档的**环绘制**：主体渐变 + 外白金线 + 内接缝 + 可选装饰 + 扫光。
class _PetAvatarRingPainter extends CustomPainter {
  const _PetAvatarRingPainter({
    required this.radius,
    required this.inset,
    required this.overflow,
    required this.outerLine,
    required this.seam,
    required this.gradient,
    required this.circle,
    required this.sweep,
    required this.notch,
    required this.cornerCut,
  });

  /// 外框圆角 / 图位内衬 / 环溢出量。
  final double radius;
  final double inset;
  final double overflow;

  /// 外沿白线 / 内侧接缝的线宽。
  final double outerLine;
  final double seam;

  final Gradient gradient;

  /// 圆形轮廓（候选档专用）。
  final bool circle;

  /// 扫光进度（0 = 不画）。
  final double sweep;

  final bool notch;
  final bool cornerCut;

  /// 受光线的柔化（打磨过的边，不是硬描边）。
  static const double _lineSoftness = 0.3;

  /// 环带宽度 = 内衬 + 溢出。
  double get _bandWidth => inset + overflow;

  Path _pathFor(Size size, double deflate) {
    final rect = (Offset.zero & size).inflate(-deflate);
    if (circle) {
      return Path()..addOval(rect);
    }
    return Path()..addRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(math.max(radius - deflate, 0)),
      ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final outer = _pathFor(size, -overflow);
    final inner = _pathFor(size, inset);
    final band = Path.combine(PathOperation.difference, outer, inner);

    // ① 主体：珊瑚（→蜜金）渐变，左上是受光起点。
    canvas.drawPath(band, Paint()..shader = gradient.createShader(rect));

    // ② 外沿白金受光线（三线构造的第一条）。
    if (outerLine > 0) {
      canvas.drawPath(
        _pathFor(size, -(overflow - outerLine / 2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = outerLine
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _lineSoftness)
          ..color = PetColors.avatarFrameRingLight,
      );
    }

    // ③ 内侧暖深接缝（第三条）：让环与照片之间有一道暗面，环才「立起来」。
    if (seam > 0) {
      canvas.drawPath(
        _pathFor(size, inset - seam / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = seam
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _lineSoftness)
          ..color = PetColors.avatarFrameRingSeam,
      );
    }

    // ④ 游戏化装饰：左上 45° 切角高光 + 底部挂件扣。
    if (cornerCut) {
      final cut = _bandWidth * 1.5;
      final start = Offset(radius * 0.5, radius * 0.5);
      final delta = Offset(cut * 0.7071, -cut * 0.7071);
      canvas.drawLine(
        start - delta,
        start + delta,
        Paint()
          ..strokeWidth = outerLine
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _lineSoftness)
          ..color = PetColors.avatarFrameRingLight,
      );
    }
    if (notch) {
      // 挂件扣：环底那枚小金扣（约环带 2 倍大、白圈 + 金底 + 一点贴地影），
      // 让这枚框读起来是「挂上去的」，而不是「画上去的一圈边」。
      final claspSize = math.max(_bandWidth * 2, 5);
      final center = Offset(
        size.width / 2,
        size.height + overflow - _bandWidth / 2,
      );
      canvas.drawCircle(
        center.translate(0, 0.6),
        claspSize / 2,
        Paint()
          ..color = PetColors.avatarFrameRingSeam
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
      );
      canvas.drawCircle(
        center,
        claspSize / 2,
        Paint()..color = PetColors.honey,
      );
      canvas.drawCircle(
        center,
        claspSize / 2 - 0.4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = PetColors.avatarFrameClaspRim,
      );
    }

    // ⑤ 扫光：45° 白高光带从左上扫到右下，裁在框内（照片顶面一起被扫到）。
    if (sweep > 0) {
      final span = size.width + size.height;
      final center = Offset(-size.height / 2 + span * sweep, size.height / 2);
      final bandRect = Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.34,
        height: span * 1.2,
      );
      canvas.save();
      canvas.clipPath(outer);
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-math.pi / 4);
      canvas.drawRect(
        bandRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[
              Color(0x00FFFFFF),
              PetColors.avatarFrameSweep,
              Color(0x00FFFFFF),
            ],
            stops: <double>[0, 0.5, 1],
          ).createShader(bandRect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PetAvatarRingPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.inset != inset ||
      oldDelegate.overflow != overflow ||
      oldDelegate.outerLine != outerLine ||
      oldDelegate.seam != seam ||
      oldDelegate.gradient != gradient ||
      oldDelegate.circle != circle ||
      oldDelegate.sweep != sweep ||
      oldDelegate.notch != notch ||
      oldDelegate.cornerCut != cornerCut;
}

/// 抛光档（④）的**定向光边**：环带（磨砂玻璃）+ 两段独立 Path 的高光 + 一条极弱暗边。
///
/// 为什么是两段独立 Path、而不是「一条整圈描边 + 首尾透明渐变」：整圈描边在没被光
/// 扫到的那半圈仍然会留下一条**均匀**的线（两侧渐变交汇处还会渗出灰调），而用户口径
/// 是「光只出现在两段，其他边几乎透明，绝不整圈均匀发光」——只有两条各自独立的路径
/// 才能做到「画到哪里亮到哪里，画不到的地方干净」。
///
/// 图层顺序（与 `Stack` 的四层一一对应）：
/// ① 环带 = 原色渐变 + 磨砂霜面（**磨砂玻璃层**，画在内容之下、由 `_buildRing` 的
///    暖底托着）；② 内侧暖深接缝（抛光倒角的暗面，让环「立起来」）；③ 极弱暗边
///    （没被光扫到的下缘 / 右侧）；④ **两段定向光**：1dp 发丝渐变描边 + 同源内发光。
///
/// 每段的渐变方向就是「光往哪走」：顶部那段的亮端在**右上角**、向左渐隐；左侧那段的
/// 亮端在**左上角**、向下渐隐。两段都往各自的圆角里绕 [PetAvatarFrame.polishCornerWrap]
/// × 90°，读起来才是「抛光倒角接住了一下光」，而不是两条贴在边上的直线。
class _PetAvatarPolishPainter extends CustomPainter {
  const _PetAvatarPolishPainter({
    required this.radius,
    required this.inset,
    required this.overflow,
    required this.bandGradient,
    required this.seam,
    required this.topLight,
    required this.leftLight,
    required this.shade,
    required this.topLightLength,
    required this.leftLightLength,
    required this.strength,
    required this.hairlineWidth,
    required this.hairlineBlur,
    required this.innerGlowBlur,
    required this.glow,
  });

  /// 外框圆角 / 图位内衬 / 环外溢量（与候选档同一几何口径）。
  final double radius;
  final double inset;
  final double overflow;

  /// 环带主体渐变（**原色**：品牌环的蜜金 → 珊瑚 → 深珊瑚，色相不动）。
  final Gradient bandGradient;

  /// 内侧暖深接缝的线宽（大档 1dp / 小档 0.8dp，与候选② 同值）。
  final double seam;

  /// 两段光的亮端与那条极弱暗边（都由原色派生）。
  final Color topLight;
  final Color leftLight;
  final Color shade;

  /// 两段光各占对应边的比例。
  final double topLightLength;
  final double leftLightLength;

  /// 高光强度（0~1，取边光强度：底栏没停在宠物那一项时整段光收一档）。
  final double strength;

  /// 发丝描边线宽与柔化半径。
  final double hairlineWidth;
  final double hairlineBlur;

  /// 内发光的模糊半径。
  final double innerGlowBlur;

  /// 内 / 外发光开关（false 时只画发丝光与暗边，不发光）。
  final bool glow;

  /// 内发光占环带的比例（环带只有 2~4dp，光不能比环带还宽）。
  static const double _innerGlowBandRatio = 0.55;

  /// 按 [deflate] 取一条圆角矩形轮廓（正数向内收，负数向外扩）。
  Path _outline(Size size, double deflate) {
    final rect = (Offset.zero & size).inflate(-deflate);
    return Path()..addRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(math.max(radius - deflate, 0)),
      ),
    );
  }

  /// 内发光的线宽：不宽于环带的一多半（2dp 的小扣子上不能比环带还宽）。
  double get _innerGlowWidth => math.min(
    PetAvatarFrame.polishInnerGlowWidth,
    inset * _innerGlowBandRatio,
  );

  /// **两段定向光 + 极弱暗边**交给全 App 唯一那份实现（`pet_directed_edge_light.dart`）：
  /// 本档只负责环带 / 霜面 / 内接缝，光路一行都不重复实现（AGENTS §56/§58）。
  /// 两处口径与改造前逐值相同：外沿 = 环带外溢后的位置（[outerInset] = −overflow），
  /// 内发光裁到环带里，暗边裁在框内只留贴着边的那半条。
  void _paintDirectedLight(Canvas canvas, Size size, Path band, double light) {
    paintDirectedEdgeLight(
      canvas,
      size,
      radius: radius,
      topLight: topLight,
      leftLight: leftLight,
      shade: shade,
      topLightLength: topLightLength,
      leftLightLength: leftLightLength,
      strength: light,
      glow: glow,
      hairlineWidth: hairlineWidth,
      hairlineBlur: hairlineBlur,
      innerGlowWidth: _innerGlowWidth,
      innerGlowBlur: innerGlowBlur,
      outerInset: -overflow,
      glowClip: band,
      minStraightRun: PetAvatarFrame.polishMinStraightRun,
      cornerWrap: PetAvatarFrame.polishCornerWrap,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final light = strength.clamp(0.0, 1.0);
    final rect = Offset.zero & size;
    final outer = _outline(size, -overflow);
    final inner = _outline(size, inset);
    final band = Path.combine(PathOperation.difference, outer, inner);

    // ① 磨砂玻璃层：环带 = 原色渐变 + 一层极淡的上下霜面（蜜金 / 深珊瑚压透明，
    //    色相仍是环体自己的那两个）。裁在外沿内，不向外糊。
    canvas.save();
    canvas.clipPath(outer);
    canvas.drawPath(band, Paint()..shader = bandGradient.createShader(rect));
    canvas.drawPath(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            PetColors.avatarFramePolishFrostTop,
            PetColors.avatarFramePolishFrostTop.withValues(alpha: 0),
            PetColors.avatarFramePolishFrostBottom,
          ],
          stops: const <double>[0, 0.55, 1],
        ).createShader(rect),
    );
    canvas.restore();

    // ② 内侧暖深接缝：抛光倒角的暗面（整圈唯一保留的「线」，让环立起来）。
    canvas.drawPath(
      _outline(size, inset - seam / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = seam
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.3)
        ..color = PetColors.avatarFrameRingSeam,
    );

    // ③④ 极弱暗边 + 两段定向光（共用的「定向光边」实现；高光强度 = 边光强度：
    //      底栏没停在宠物那一项时，两段光与内发光一起收一档）。
    _paintDirectedLight(canvas, size, band, light);
  }

  @override
  bool shouldRepaint(covariant _PetAvatarPolishPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.inset != inset ||
      oldDelegate.overflow != overflow ||
      oldDelegate.bandGradient != bandGradient ||
      oldDelegate.topLight != topLight ||
      oldDelegate.leftLight != leftLight ||
      oldDelegate.shade != shade ||
      oldDelegate.topLightLength != topLightLength ||
      oldDelegate.leftLightLength != leftLightLength ||
      oldDelegate.strength != strength ||
      oldDelegate.hairlineWidth != hairlineWidth ||
      oldDelegate.hairlineBlur != hairlineBlur ||
      oldDelegate.innerGlowBlur != innerGlowBlur ||
      oldDelegate.glow != glow;
}

/// 候选档的**照片玻璃**：顶面一条柔白受光 + 底面一层暖暗（画在照片之上、裁切之内）。
class _AvatarPhotoGlassPainter extends CustomPainter {
  const _AvatarPhotoGlassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final topHeight = math.min(size.height * 0.22, 10.0);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, topHeight),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            PetColors.avatarFramePhotoTopLight,
            Color(0x00FFFFFF),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, topHeight)),
    );
    final bottomHeight = size.height * 0.42;
    final bottomRect = Rect.fromLTWH(
      0,
      size.height - bottomHeight,
      size.width,
      bottomHeight,
    );
    canvas.drawRect(
      bottomRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0x00125098),
            PetColors.avatarFramePhotoBottomShade,
          ],
        ).createShader(bottomRect),
    );
    // 贴住照片上缘的一条 1dp 亮线：玻璃的「湿边」。
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 1),
      Paint()..color = PetColors.avatarFramePhotoTopLight,
    );
  }

  @override
  bool shouldRepaint(covariant _AvatarPhotoGlassPainter oldDelegate) => false;
}
