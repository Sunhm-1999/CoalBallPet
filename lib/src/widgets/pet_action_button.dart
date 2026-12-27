import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_flat_button.dart';
import 'pet_solid_action_face.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 全 App **唯一的扁平主行动按钮**。
///
/// 历史：2026-10-09 曾把「玻璃胶囊」材质推广到全 App；**2026-12 用户口径改回扁平风**
/// （参考 `deliverables/首页任务中心-改版方案/plan-b.html` 与
/// `deliverables/推送机制全场景（case演示）.html`）：一条品牌珊瑚渐变 + 白字
/// + 一层珊瑚柔影，发丝亮边 / 顶缘受光 / 贴底抬亮 / 两端内暗 / 多层落影全部下线。
/// 材质实现在 [PetFlatButtonFace]（[PetAccentCapsuleFace] 是兼容壳）。
///
/// 职责边界：本组件 = 材质（[PetFlatButtonFace]）＋ 交互（[PetPressable]）＋
/// 白字居中，几何由调用方给（[height] / [radius] / [fontSize] /
/// [contentPadding]）。**几何一律沿用
/// 调用方原有取值**，本组件不引入新的尺寸口径（AGENTS §22/§29）：
/// 弹层双列按钮 46dp、福利使用弹层 48dp、AI 试用与页脚 CTA 52dp、
/// 签到提醒弹窗 52dp、赠送到账弹窗 54dp。
///
/// **宽度**：面片内容层是 `Center`，有界宽度的松约束下（典型是直接落在
/// `Column` / `Center` / `Align` 里）它会撑满可用宽度——调用方原来「按内容宽
/// 收缩」的小胶囊必须自己给无界主轴（工程惯例：`Row(mainAxisSize: MainAxisSize.min)`
/// 或固定宽 `SizedBox`），原来就铺满的（`SizedBox(width: double.infinity)` /
/// `Expanded` / `stretch`）不受影响。
///
/// 柔影画在外框之外，所以 [PetPressable.clip] 必须给 `false`。
class PetPrimaryActionButton extends StatelessWidget {
  const PetPrimaryActionButton({
    required this.label,
    required this.onTap,
    this.loading = false,
    this.loadingLabel,
    this.height = 46,
    // 2026-10-28 用户口径（逐字）：「按钮都方一些，跟那个添加按钮一样」——
    // 默认圆角统一对齐顶栏「+」的 `PetRadius.glassControl`（14）。
    this.radius = PetRadius.glassControl,
    this.fontSize = PetType.compactButton,
    this.fontWeight = PetTextWeight.heavy,
    this.contentPadding,
    this.leading,
    this.leadingGap = 6,
    this.semanticLabel,
    this.faceKey,
    this.feedback = PetPressFeedback.subtle,
    this.quiet = false,
    this.keepPrimaryFaceWhenDisabled = false,
    this.tone = PetSolidActionTone.primary,
    this.depth,
    super.key,
  });

  /// 按钮文案；单行，超出省略号（几何固定，不因长文案跳动）。
  final String label;

  /// 为空 = **禁用态**：米白平底 + 次要字色、不响应点击（见 [build] 的说明）；
  /// 非空时渲染珊瑚玻璃胶囊面。
  final VoidCallback? onTap;

  /// 提交/签到**进行中**：面片仍是珊瑚玻璃（不做成禁用态那层米白平底），内容换成
  /// 一颗白圈 loading 并挡住点击，几何与可用态逐项一致。
  ///
  /// 口径来自两处既有实现，不是本次新立的：
  /// - 任务卡行动芯片 `PetTaskActionChip` 的 `busy`——「同一颗白圈 loading 压在玻璃面上」；
  /// - 换成本组件之前签到提醒那颗 `FilledButton` 自己的 loading：20dp 白圈、线宽 2.2
  ///   （这里只把底下那层米白禁用底换成同款玻璃面，圈的大小/线宽/颜色一律不动）。
  ///
  /// [loading] 为真时忽略 [onTap]：进行中不可再点（调用方一般同时把 [onTap] 给成
  /// `null`，两者是同一件事的两个说法），语义读作「按钮 · 不可用」。
  final bool loading;

  /// 进行中时**显示在圈右侧**的文案；为空则保持「只有一颗白圈」的原样。
  ///
  /// 2026-11-11 用户口径（逐字）：「点在点击后，整个按钮都变为灰色了，应该就是还是红色，
  /// 然后文案变为出粮中，左边是转圈」——主行动面片照旧是珊瑚玻璃，内容变成
  /// 「左侧转圈 + 文案」，而不是只剩一颗居中的圈。
  final String? loadingLabel;

  /// 可见高度（含上下各一条发丝亮边）。
  final double height;

  final double radius;
  final double fontSize;
  final FontWeight fontWeight;

  /// 面片内的内容内边距（沿用调用方原有的横向留白口径）。
  ///
  /// 与 [height] / [radius] / [fontSize] 同属**几何**：默认无内边距（按内容宽收缩），
  /// 只有调用方原来给按钮留了横向 padding 时才传入，保证换成玻璃胶囊后宽度不变
  /// （可用态与禁用态一并生效，两态几何不跳）。
  final EdgeInsetsGeometry? contentPadding;

  /// 文案左侧的可选图形（如 AI 试用的星芒）；为 null 时只有文案，居中。
  final Widget? leading;

  /// [leading] 与文案的间距。
  final double leadingGap;

  /// 无障碍语义；默认取 [label]。
  final String? semanticLabel;

  /// 面片（内收一条发丝亮边之后的珊瑚玻璃）的 key，供几何回归测量。
  final Key? faceKey;

  /// 按压反馈强度；默认 [PetPressFeedback.subtle]，与会话内其余按钮一致。
  final PetPressFeedback feedback;

  /// **弱化档**：可用态的面片从珊瑚玻璃整档降到「浅桃底（[PetColors.peach]）+
  /// 珊瑚字（[PetColors.coralDeep]）+ 一条发丝描边」，没有实心玻璃面与落影。
  ///
  /// 用户口径 2026-10-13：「分享设备的按钮有点太突出了，但是也不要那么朴素」——
  /// 它落在设备设置页的概览卡里，珊瑚玻璃主行动会把注意力从卡片本身抢走；退回次行动的
  /// 米白平底又正是 2026-11-04 抱怨过的「灰白小胶囊」。这一档夹在两者之间：仍是品牌
  /// 珊瑚色系、有描边，但没有整片实色与投影。几何（高 / 圆角 / 字号 / 留白）与主行动
  /// 逐项一致，只有材质与字色换档。
  final bool quiet;

  /// 禁用态也保持主行动（珊瑚）面片，只把点击关掉。
  ///
  /// 用户口径 2026-11-12：「自定义制作的按钮，点击后的页面底部的下一步不要是白色的呀，
  /// 一直是红色」——多步向导的底部主按钮在条件未满足时仍要是红色主行动，不能退成米白
  /// 禁用底；几何、字色（白字）与可用态一致，只是点不动。
  final bool keepPrimaryFaceWhenDisabled;

  /// 3D 底座厚度覆盖值；`null` = 按 [height] 的默认规则（≥40dp 才给 4dp）。
  ///
  /// 只给「矮但需要投影」的调用点用（如 32dp 的补签按钮传 3）；总占位高度仍是
  /// [height]（主面 = height − depth），不影响布局。
  final double? depth;

  /// 面片的色调：默认珊瑚主行动；传 [PetSolidActionTone.white] 得到**白卡按键**
  /// （与欢迎页「注册」同一枚：白面 + 浅灰底座 + 黑字）。
  ///
  /// 用户口径 2026-10-28：「申请注销账号按钮和白色的行动都改为跟登录注册欢迎页的注册
  /// 按钮一样的，特别是申请注销账号的按钮文案，应该要是黑色」——注销这类"要不要继续"
  /// 的次级决定不再用珊瑚主行动，与注册按钮同一档，文案取正文墨色。
  final PetSolidActionTone tone;

  /// 进行中那颗 loading 圈的边长 / 线宽（沿用签到提醒原按钮的取值）。
  static const double _busyIndicatorSize = 20;
  static const double _busyIndicatorStroke = 2.2;

  /// 3D 底座厚度（2026-10-28「所有红色按钮改 3D」）。
  ///
  /// **总占位高度不变**：[PetSolidActionFace] 收的是总高（主面 = 总高 − depth），
  /// 所以全 App 一百多处调用点的布局一行都不用改。矮于 40dp 的小芯片
  /// （任务卡行动芯片等）不加底座——4dp 的厚度会把它压得只剩骨头，也读不出"按键"。
  /// 白卡档（[PetSolidActionTone.white]）恒为 0：用户口径 2026-10-28
  /// 「行动和申请注销按钮的白色状态不要3d效果」——白卡只保留材质与落影，
  /// 不做厚度；珊瑚档仍是实体按键。总占位高度两种档位一致，切换不跳。
  ///
  /// 2026-10-29 用户口径（逐字）：「每日签到的补签按钮没有投影呢，而且按钮不方」——
  /// 32dp 的矮芯片按上面的规则拿不到厚度，也就没有落影；这类调用点可以显式传
  /// [depth]（补签传 3）把阳光投影要回来。
  ///
  /// 白卡档同样给 3dp：2026-10-29 用户口径「申请注销按钮白色状态的风格不对吧，是跟
  /// 那个登录注册欢迎页的注册按钮一样的吗」——注册按钮的白色面片之所以有投影，正是
  /// 因为 `PetSolidActionFace` 用 `height − depth` 让出了 3dp 再画阳光投影；白卡原先
  /// 恒 0 会把这一步整段跳过，结果成了「一张没有影子的白纸」。白卡档在本组件里仍
  /// 不加**实色底座**（`PetSolidActionFace` 的白卡分支没有侧带），只有阳光投影。
  double get _depth =>
      depth ?? (tone == PetSolidActionTone.white ? 3 : (height >= 40 ? 4 : 0));

  /// 主面里的内容：按调用方给的 [contentPadding] 包一层（与扁平面片的留白口径一致）。
  Widget _padded(Widget content) => contentPadding == null
      ? content
      : Padding(padding: contentPadding!, child: content);

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: TextStyle(
        // `white` 档两态都是黑字：它就是「欢迎页注册」那枚白卡，禁用与否不该换字色
        // （2026-10-28 用户口径：「申请注销按钮…勾选了还是白色」——白卡是**未勾选**那
        // 一态的样子，勾上之后整枚要变成珊瑚主行动）。
        color: tone == PetSolidActionTone.white
            ? PetColors.text
            : !enabled
            ? (keepPrimaryFaceWhenDisabled
                  ? PetColors.onCoral
                  : PetColors.textTertiary)
            : quiet
            ? PetColors.coralDeep
            : PetColors.onCoral,
        fontSize: fontSize,
        height: PetTextHeight.fixed,
        fontWeight: fontWeight,
        // 显式关掉下划线（用户 2026-10-12：「收下奖励」下面有两条黄线）。
        //
        // 根因：本组件会落在**没有 Material 祖先**的弹层里——签到提醒/成功弹层走的是
        // `showGeneralDialog`（`RawDialogRoute` 不提供 Material），`MaterialApp` 于是把它
        // 自己的兜底 `DefaultTextStyle`（`_errorTextStyle`：纯黄 #FFFF00 +
        // `TextDecorationStyle.double`）继承下来。调用方给了颜色/字号/字重，唯独没给
        // `decoration`，那条黄双下划线就漏了出来。这里钉死，按钮不再依赖祖先补 Material。
        decoration: TextDecoration.none,
      ),
    );
    final content = leading == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              leading!,
              SizedBox(width: leadingGap),
              text,
            ],
          );
    final semantic = semanticLabel ?? label;
    // 进行中：主行动面片照旧，只把内容换成白圈 loading。根节点仍保留
    // [PetPressable]（禁用新点击），这样松手后已经起播的回弹不会因为按钮切到
    // loading 态而被整棵替换掉；`enabled: false` 同时挡住重复点击。
    if (loading) {
      return PetPressable(
        onTap: null,
        enabled: false,
        borderRadius: radius,
        semanticLabel: semantic,
        feedback: feedback,
        clip: false,
        child: PetSolidActionFace(
          height: height,
          radius: radius,
          depth: _depth,
          tone: tone,
          faceKey: faceKey,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: _busyIndicatorSize,
                  height: _busyIndicatorSize,
                  child: CircularProgressIndicator(
                    strokeWidth: _busyIndicatorStroke,
                    // 白卡上白圈看不见，改用珊瑚圈。
                    color: tone == PetSolidActionTone.white
                        ? PetColors.coral
                        : PetColors.onCoral,
                  ),
                ),
                if (loadingLabel != null &&
                    loadingLabel!.trim().isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    loadingLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      color: tone == PetSolidActionTone.white
                          ? PetColors.coral
                          : PetColors.onCoral,
                      fontSize: fontSize,
                      height: PetTextHeight.fixed,
                      fontWeight: fontWeight,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    // 禁用态（[onTap] 为空）：米白平底 + 次要字色，与工程既有的按钮禁用口径一致
    // （`PetScriptPrimaryButton`：`controlSecondary` 底 + `textTertiary` 字、无落影），
    // 可见高度与圆角沿用调用方给的值，只有材质换档。
    //
    // 用户口径 2026-10-13（附 `pet_action_buttons` 档位板）：每日记录页的「保存记录」
    // 从 M3 `FilledButton` 换成这颗共享按钮；那颗原按钮在「保存中 / 当天清单还没就绪」
    // 时是**置灰不可点**的，换材质时必须把这层禁用观感留下（AGENTS §38 状态显式建模）。
    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: semantic,
        child: PetSolidActionFace(
          height: height,
          radius: radius,
          depth: _depth,
          // 白卡档的"不可点"不换成米白平底：它要跟欢迎页「注册」按钮长得一模一样。
          tone: keepPrimaryFaceWhenDisabled
              ? tone
              : tone == PetSolidActionTone.white
              ? PetSolidActionTone.white
              : PetSolidActionTone.disabled,
          child: Center(child: _padded(content)),
        ),
      );
    }
    // 弱化档：同一套几何，材质换成极淡珊瑚水洗底 + 珊瑚字 + 发丝描边
    // （不铺渐变、不落影）——两页里的 `.plan.on` / `.slot.on` 同一档。
    if (quiet) {
      return PetPressable(
        onTap: onTap,
        borderRadius: radius,
        semanticLabel: semantic,
        feedback: feedback,
        clip: false,
        child: PetFlatButtonFace(
          height: height,
          tone: PetFlatButtonTone.wash,
          radius: radius,
          contentPadding: contentPadding,
          child: content,
        ),
      );
    }
    return PetPressable(
      onTap: onTap,
      borderRadius: radius,
      semanticLabel: semantic,
      feedback: feedback,
      // 柔影画在面片之外，裁掉就没影了。
      clip: false,
      child: PetSolidActionFace(
        height: height,
        radius: radius,
        depth: _depth,
        tone: tone,
        faceKey: faceKey,
        child: Center(child: _padded(content)),
      ),
    );
  }
}

/// 对话 / 弹层的双列行动按钮：**主行动**用 [PetPrimaryActionButton] 的玻璃胶囊，
/// **次行动**是米白平底（[PetColors.controlSecondary]）。
///
/// 全 App 只有这一份实现（AGENTS §56/§58）：收敛前 `furball_confirm_dialog` /
/// `furball_insufficient_dialog` / `agreement_prompt_dialog` / `checkin_page_widgets` /
/// `welfare_mall_widgets` / `furball_benefits_page` / `devices_cloud_service_widgets`
/// 各自复制了一份「46~48dp 圆角容器 + 对角两段渐变」，差异只在高度、字号与
/// primary 的底色写法（渐变 / 实色）。
///
/// 几何、字号、间距由调用方显式传入，逐项与旧实现对齐；主行动从「平按钮」换成
/// 玻璃胶囊是本次唯一视觉变化（用户口径 2026-10-09）。
class PetDialogActionButton extends StatelessWidget {
  const PetDialogActionButton({
    required this.label,
    required this.onTap,
    this.primary = false,
    this.loading = false,
    this.height = 46,
    this.fontSize = PetType.compactButton,
    this.contentPadding,
    this.semanticLabel,
    this.inkColor,
    this.borderColor,
    this.fontWeight = PetTextWeight.heavy,
    this.elevated = false,
    this.depth,
    this.feedback = PetPressFeedback.subtle,
    this.leading,
    this.leadingGap = 7,
    super.key,
  });

  final String label;

  /// 为空 = **禁用态**：米白平底（[PetColors.controlSecondary]）+ 次要字色
  /// （[PetColors.textTertiary]）、不响应点击——与 [PetPrimaryActionButton] 的禁用档
  /// 同一口径（AGENTS §38 状态显式建模）。几何与可用态逐项一致，两态不跳。
  ///
  /// 为什么要这一档：围栏编辑器底部的「重新设置」在只读（`canManage == false`）时
  /// 不可点，用户口径 2026-10-15「app 内所有类似这样的按钮，都重新修改为新的按钮
  /// 规范」要求它也走这颗共享按钮，而不是手写一层米白平底（§56/§58）。
  final VoidCallback? onTap;

  /// 主行动（玻璃胶囊）还是次行动（米白平底）。
  final bool primary;

  /// 请求在途：主行动沿用 [PetPrimaryActionButton] 的白圈 loading，次行动按禁用态
  /// 呈现（米白平底 + 次要字色）；两枚按钮都不再响应点击。
  ///
  /// 默认 `false`，既有弹窗调用点零变化。宠物删除确认弹层用它锁住「取消 / 删除」
  /// 两枚按钮，避免请求在飞时重复提交或半途关掉弹层。
  final bool loading;

  final double height;
  final double fontSize;

  /// 面片内的内容内边距；与 `PetPrimaryActionButton.contentPadding` 同一口径。
  ///
  /// 共享按钮是 `Center`（有界松约束下撑满可用宽度、无界主轴上按内容宽收缩），
  /// 只有调用方原来给按钮留了横向 padding 时才传入，保证换成共享按钮后宽度逐值不变
  /// （可用态与禁用态一并生效，两态几何不跳）。
  final EdgeInsetsGeometry? contentPadding;

  final String? semanticLabel;

  /// 次行动按钮的文字色覆盖；为 null 时用默认的 [PetColors.textSecondary]。
  ///
  /// 2026-10-30 用户口径：「取消按钮文字颜色也不对」——默认的次级字色是**灰绿**
  /// （#5F7568），压在奶油黄卡面上偏冷；奶油卡里的弹窗（登录引导）传
  /// [PetColors.text] 换成暖墨色，其它弹窗仍走默认值。
  final Color? inkColor;

  /// 次行动按钮的描边色覆盖；为空时用 [PetFlatButtons.secondaryBorder]。
  ///
  /// 2026-11-11 用户口径（逐字）：「继续添加的按钮描边也应该是灰色的呀」。
  final Color? borderColor;

  /// 文字字重；默认 [FontWeight.w700]（全 App 弹窗按钮的既有档）。
  ///
  /// 2026-10-30 用户口径：「取消预约弹窗里，暂不取消和取消预约不要加粗」——
  /// 个别弹窗传 w500。
  final FontWeight fontWeight;

  /// 次行动按钮是否用**3D 白卡键**（主面 + 底座 + 投影）而不是扁平米白片。
  ///
  /// 2026-10-30 用户口径：「统一成去登录的高度和宽度，取消按钮」——弹窗里两枚并排时，
  /// 主行动是 3D（主面 42 + 底座 4），扁平次行动只有 46 高的面片、没有底座，并排看着
  /// 不一样大。传 true 后次行动同样按 46 总高画 3D 白卡，两枚可见面与底座一致。
  final bool elevated;

  /// 主行动的 3D 底座厚度覆盖（透传给 [PetPrimaryActionButton.depth]）。
  ///
  /// 2026-11-24 用户口径（逐字）：「按钮高度要和查看商品保持一致」→
  /// 「要向查看商品按钮一致」——传 `0` 时主行动不再叠 4dp 底座，可见面高度与并排的
  /// 次行动（扁平面片）一致。默认 `null` = 走 [PetPrimaryActionButton] 的既有档位。
  final double? depth;

  /// 按压反馈强度；默认 [PetPressFeedback.subtle]。云回看开通成功弹窗原实现
  /// 不带按压缩放，按 AGENTS §60「统一时保持按压反馈不变」传 [PetPressFeedback.none]。
  final PetPressFeedback feedback;

  /// 文案左侧的可选图形（与 [PetPrimaryActionButton.leading] 同一口径）。
  ///
  /// 2026-11-17 新增：出粮语音面板的两枚次按钮（重新录音 / 选择文件）要带上各自
  /// 的图标，才和主按钮的「图标 + 文案」读成同一套语言。默认 null = 只有文案，
  /// 既有调用点一个参数都没变。
  final Widget? leading;

  /// [leading] 与文案的间距。
  final double leadingGap;

  @override
  Widget build(BuildContext context) {
    if (primary) {
      return PetPrimaryActionButton(
        label: label,
        onTap: loading ? null : onTap,
        loading: loading,
        loadingLabel: loading ? label : null,
        height: height,
        fontSize: fontSize,
        depth: depth,
        // 2026-10-30 用户口径「取消预约按钮也是，文案太粗了」——字重必须继续下传给
        // 主行动面片，否则弹窗里的确认按钮永远吃 `PetPrimaryActionButton` 的默认 w800。
        fontWeight: fontWeight,
        contentPadding: contentPadding,
        semanticLabel: semanticLabel,
        feedback: feedback,
        leading: leading,
        leadingGap: leadingGap,
      );
    }
    final enabled = onTap != null && !loading;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: TextStyle(
        // 2026-11-12 用户口径（逐字）：「怎么取消按钮是绿色的文案和绿色的描边，
        // 应该是黑色字，灰色描边呀」——弹层次按钮默认改回正文黑。
        color: enabled ? (inkColor ?? PetColors.text) : PetColors.textTertiary,
        fontSize: fontSize,
        height: PetTextHeight.fixed,
        fontWeight: fontWeight,
        // 同 [PetPrimaryActionButton]：弹层没有 Material 祖先时，不显式关掉下划线
        // 就会继承 `MaterialApp` 兜底样式的纯黄双下划线（用户 2026-10-12）。
        decoration: TextDecoration.none,
      ),
    );
    // 有图标时把「图标 + 间距 + 文案」当成一个整体交给各档面片（面片本来就是
    // 居中的，所以三档的几何都不会因为这个 Row 而变）。
    final Widget content = leading == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              leading!,
              SizedBox(width: leadingGap),
              text,
            ],
          );
    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: semanticLabel ?? label,
        child: Container(
          height: height,
          padding: contentPadding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PetColors.controlSecondary,
            borderRadius: BorderRadius.circular(PetRadius.glassControl),
          ),
          child: content,
        ),
      );
    }
    if (elevated) {
      // 3D 白卡档：与「去登录」同一套总高语义（主面 = height - 4、下方露底座），
      // 文字色由调用方的 `inkColor` 给（奶油卡弹窗传暖墨）。
      return PetPressable(
        onTap: onTap,
        borderRadius: PetRadius.glassControl,
        semanticLabel: semanticLabel,
        feedback: feedback,
        clip: false,
        child: PetSolidActionFace(
          height: height,
          radius: PetRadius.glassControl,
          tone: PetSolidActionTone.white,
          // 2026-10-30 用户口径：「取消按钮不要加投影」——只保留主面 + 底座，
          // 不画底座那层落影（主行动的珊瑚柔影不动）。
          shadowed: false,
          child: content,
        ),
      );
    }
    return PetPressable(
      onTap: onTap,
      // 2026-10-28 用户口径（逐字）：「补个体重弹窗里面的还不圆」——弹窗底部那两枚
      // 按钮（稍后 / 填写体重）从 `PetRadius.control`（16，圆角方形）改成
      // **`PetRadius.round`**（胶囊），与全 App 其它按钮一致。
      borderRadius: PetRadius.glassControl,
      semanticLabel: semanticLabel ?? label,
      feedback: feedback,
      clip: false,
      child: PetFlatButtonFace(
        height: height,
        tone: PetFlatButtonTone.secondary,
        contentPadding: contentPadding,
        radius: PetRadius.glassControl,
        // 2026-11-12：默认描边从偏绿的 `secondaryBorder` 改成**中性灰**（调用方
        // 显式传 `borderColor` 时仍以调用方为准）。
        borderColor: borderColor ?? const Color(0xFFE1E1E1),
        child: content,
      ),
    );
  }
}
