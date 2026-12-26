import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../theme/pet_tokens.dart';

/// 实色行动按钮的**3D 实体按键面片**（全 App 唯一一份）。
///
/// 2026-10-28 用户口径（逐字）：「将 app 内所有的这种红色按钮都改为这种 3d 的」——
/// 把登录 / 注册链路上先落地的那套「主面 + 底座 + 落影」提成通用实现，供三处共用：
///
/// * 登录 / 注册欢迎页的两枚入口（珊瑚 + 白卡）；
/// * 登录 / 注册 / 忘记密码三个表单页的提交按钮、获取验证码按钮；
/// * 全 App 的主行动按钮 [PetPrimaryActionButton] 与弹层双列主按钮
///   [PetDialogActionButton] 的 primary 档。
///
/// 结构：
/// ```
/// ┌──────────────────────┐  ← 主面：渐变 + 细边框
/// └──────────────────────┘
///  ▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔    ← 底座：比主面暗一档的同色块，露出 [depth]
///   ╲__________________╱      ← 落影
/// ```
///
/// **几何口径**：`height` 是**总高（含底座）**，组件内部主面 = `height - depth`。
/// 这样原地替换一个已有的扁平按钮时，调用方只加一句 `depth: 4`，占位高度不变、
/// 布局零影响。
///
/// 只负责**材料与几何**：按压反馈、loading / 禁用内容、无障碍语义都留在调用方。
class PetSolidActionFace extends StatelessWidget {
  const PetSolidActionFace({
    required this.height,
    required this.radius,
    this.depth = 4,
    this.tone = PetSolidActionTone.primary,
    this.shadowed = true,
    this.boxShadow,
    this.centerChild = true,
    this.faceKey,
    this.child,
    super.key,
  });

  /// **总高**（dp，含底座）。组件内部主面高度 = `height - depth`。
  ///
  /// 为什么按总高收：原地替换一个已有的扁平按钮时，调用方只要加一句 `depth: 4`，
  /// 占位高度不变、布局零影响（`PetPrimaryActionButton` 那一百多处就是这样换的）。
  final double height;

  /// 主面圆角半径（dp）。
  final double radius;

  /// 底座在主体下方露出的厚度（dp）；传 0 = 不加底座（退回平面）。
  final double depth;

  final PetSolidActionTone tone;

  /// 是否画底座那层落影；默认 true。
  ///
  /// 2026-10-28 用户口径（逐字）：「删除能吃的切换按钮右下角的红色阴影」——
  /// 分段控件的选中胶囊共用本面片，但它要的是"贴在页面上的实体键"，不能带主行动
  /// 那层珊瑚柔影（在无轨道的页面上读成一圈红光）。这类调用方传 `false`。
  final bool shadowed;

  /// 覆盖默认落影；`null` = 按 [tone] / [height] 走既有口径（默认行为）。
  ///
  /// 2026-11-11 设备卡片「全能 AI」键用它把主行动的大档 `(0,13)/26` 换成与
  /// 喂食圆钮同档的紧凑影 `PetShadows.deviceCardOrb`：AI 键底边距卡片底只有
  /// 22.5dp，大档光晕会在右下被卡片裁出硬边。传了本参数时，[shadowed] 不再
  /// 参与计算——覆盖列表直接作为最终落影（含白卡档的底影）。
  ///
  /// 只影响绘制，不影响几何；所有未传本参数的既有调用点逐像素不变。
  final List<BoxShadow>? boxShadow;

  /// 主面里的内容是否**居中**（默认 true，与扁平面片 `PetFlatButtonFace` 的
  /// `alignment: Alignment.center` 同口径）。
  ///
  /// 2026-10-28 用户口径（逐字）：「怎么切换网络的按钮里面的文案不居中」——抽出本组件
  /// 时漏了这条对齐，于是所有 3D 按钮的文案都掉到了左上角。
  ///
  /// 传 false 只给**内容自己接管整块主面**的调用方（欢迎页那两枚：主面里是
  /// `Stack` + `Positioned.fill`，需要紧约束才能铺满，套上 Center 会塌成 0 尺寸）。
  final bool centerChild;

  /// 主面那层的 key（几何回归按它量主面高度 / 宽度）。
  final Key? faceKey;

  /// 主面里的内容（文案、爪印、loading 圈…）。
  final Widget? child;

  /// 各档色调对应的主面渐变。
  ///
  /// 主行动那三段珊瑚**沿用登录按钮已确认的那一版**（`#FA8D74 → #ED6B52 → #E46048`），
  /// 不再另拉一条渐变：全 App 的红色按钮从此是同一块面。
  ///
  /// 成功档（登录 / 注册 / 重置密码成功）走与珊瑚面完全相同的三段结构，中段仍是
  /// [PetFlatButtons.successFace]，只是亮端与深端从它派生——用户口径 2026-10-28：
  /// 「登录成功、注册成功、重置密码成功的绿色按钮也要是类似 3d 的」。
  static LinearGradient gradientFor(PetSolidActionTone tone) => switch (tone) {
    PetSolidActionTone.primary => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [PetColors.coral, PetColors.coral],
    ),
    PetSolidActionTone.success => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [PetFlatButtons.successFace, PetFlatButtons.successFace],
    ),
    // 白卡档：顶到纯白、底端只压**浅浅一层暖**。参考「申请注销账号」那枚红色按钮的
    // 做法——立体感靠"底座与主面同色相、降明度"，主面别自己压深压黄
    // （用户口径 2026-10-28「不如上次，参考申请注销账号的 3d 按钮」）。
    PetSolidActionTone.white => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
    ),
    // 禁用档用实色（两段同色），与 `PetColors.controlSecondary` 的平底口径一致。
    PetSolidActionTone.disabled => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [PetColors.controlSecondary, PetColors.controlSecondary],
    ),
  };

  /// 底座厚度色：各自比主面最深端再暗一档。
  static Color depthColorFor(PetSolidActionTone tone) => switch (tone) {
    PetSolidActionTone.primary => PetColors.authWelcomeLoginDepth,
    PetSolidActionTone.success => PetFlatButtons.successDepth,
    PetSolidActionTone.white => PetColors.authWelcomeRegisterDepth,
    PetSolidActionTone.disabled => PetColors.controlSecondaryDepth,
  };

  /// 主面那圈细边框色（轮廓，不是高光）；`null` = **不画边**。
  ///
  /// 白卡档返回 null：用户口径 2026-10-28「按钮变白时，一圈不要描边」——白卡在珊瑚粉
  /// 卡面上，任何颜色的边都会读成"套了一圈"；它的轮廓交给下面那层底座与落影去交代。
  static Color? borderColorFor(PetSolidActionTone tone) => switch (tone) {
    PetSolidActionTone.primary => const Color(0x6B1978E4),
    PetSolidActionTone.success => PetFlatButtons.successBorder,
    // 白卡：一圈**中性暖灰**发丝边。用户 2026-10-28 否掉的是"红色描边"，不是不要边——
    // 白按钮落在白页面上时，没有这道边，主面就与页面糊成一片，再多阴影也读不出体积。
    // 描边要**很浅**（用户口径 2026-10-28：「描边浅一点」）：它只是把白面从白底上
    // 轻轻勾出来，再深就回到"套了一圈"的观感。
    PetSolidActionTone.white => const Color(0xFFE5E7EB),
    PetSolidActionTone.disabled => const Color(0xFFE5E7EB),
  };

  @override
  Widget build(BuildContext context) {
    // 2026-12-25：全 App 迁到 HyperOS / Miuix 风格——主行动面片改为平铺实色 +
    // Miuix 的 squircle 圆角，不再画 3D 底座与落影（[depth] / [shadowed] /
    // [boxShadow] 仍保留为历史参数，避免改动一百多处调用方）。
    final colors = MiuixTheme.of(context).colors;
    final fill = switch (tone) {
      PetSolidActionTone.primary => colors.primary,
      PetSolidActionTone.success => PetFlatButtons.successFace,
      PetSolidActionTone.white => colors.surfaceVariant,
      PetSolidActionTone.disabled => colors.surfaceContainerHigh,
    };
    final side = switch (tone) {
      PetSolidActionTone.primary => BorderSide.none,
      PetSolidActionTone.success => const BorderSide(
        color: PetFlatButtons.successBorder,
      ),
      PetSolidActionTone.white => BorderSide(color: colors.outline),
      PetSolidActionTone.disabled => BorderSide.none,
    };
    return Container(
      key: faceKey,
      height: height,
      alignment: centerChild ? Alignment.center : null,
      decoration: ShapeDecoration(
        color: fill,
        shape: MiuixSquircleBorder(cornerRadius: radius, side: side),
      ),
      child: child,
    );
  }
}

/// [PetSolidActionFace] 的色调档。
enum PetSolidActionTone {
  /// 品牌珊瑚主行动（App 内所有「红色按钮」）。
  primary,

  /// 提交成功态（登录 / 注册 / 重置密码成功）：主面绿渐变 + 更深的绿底座 + 绿环境光，
  /// 几何与 [primary] 完全一致，只换色。
  success,

  /// 白卡次行动（欢迎页的注册）。
  white,

  /// 禁用档：暖中性实底 + 更深的底座。
  disabled,
}
