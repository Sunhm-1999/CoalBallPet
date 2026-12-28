// 喂食器通用控件、页面壳层与输入组件。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_solid_action_face.dart';
import 'devices_common.dart';
import 'devices_feeder_detail.dart';
import 'devices_feeder_storage_controller_notifier.dart';

import '../theme/pet_typography.dart';

class FeederFixedPageShell extends StatelessWidget {
  const FeederFixedPageShell({
    super.key,
    required this.title,
    required this.onBack,
    required this.safeBottom,
    required this.child,
    this.footer,
    this.contentTopInset = 0,
    this.safeTop = 0,
    this.showHeader = true,
    this.showBackground = true,
  });

  final String title;
  final VoidCallback onBack;
  final double safeBottom;
  final Widget child;
  final Widget? footer;

  /// 内容区相对页头下沿的**上移量**（dp），默认 0。
  ///
  /// 2026-11-10 计划页传 12：页头高 76、标题文字只占中间 24，下沿自带约 26dp
  /// 空白；删掉顶部两段说明后，周几切换器与标题栏之间的呼吸仍偏大
  /// （用户口径「还是有点远」），内容整体上提一档即可（标题文字下沿到内容仍有
  /// 余量，不会压住标题）。
  final double contentTopInset;

  /// 页头与正文相对**系统顶部**再让出的高度（dp），默认 0。
  ///
  /// 2026-11-19 用户口径（逐字）：「从喂食记录进入喂养统计界面之后，顶部的 Action Bar
  /// 的高度就不对了，要和喂食记录界面顶部 Action Bar 保持一致」——喂食记录 / 喂食计划
  /// 是设备页的**功能层**，外层已经把整层排到 `safeTop` 之下（状态栏之外），本壳层默认
  /// 0 就对齐；而「喂养统计」是 `petSlideRoute` 推入的**独立整页路由**，从系统顶部起排，
  /// 不传本值页头会顶进状态栏（标题离顶部过近）。整页路由传
  /// `MediaQuery.paddingOf(context).top`，功能层里的页面保持默认 0，避免叠加。
  final double safeTop;

  /// 是否渲染页头（返回 + 标题）与页底背景。
  ///
  /// 2026-11-12：喂食记录视图嵌进喂食器详情页（无摄像头那支）时传 false——详情页
  /// 自己有顶栏与背景，这里只留内容（分段筛选 + 记录列表）。
  final bool showHeader;
  final bool showBackground;

  @override
  Widget build(BuildContext context) {
    // 键盘弹起时底栏要跟着抬（2026-11-17 适配复核）：本壳层是 `Material` + `Stack`
    // 的独立整页（喂食计划编辑页），没有 `Scaffold.resizeToAvoidBottomInset` 可依赖，
    // 不自己读 `viewInsets` 的话「保存」会被键盘整条压住——与清理计划编辑页
    // （`devices_litter_plan.dart` 的 `_buildEditor`，同样 `bottom: keyboardBottom`）
    // 是同一口径。无输入框的计划页 / 记录页 `viewInsets` 恒为 0，行为不变。
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    // 底栏在 iOS 上只折算一半安全区（见 `petFooterSafeBottom`）；正文预留必须
    // 与底栏实高同一个值，否则滚到底会多出 / 少掉一条。
    final footerSafeBottom = footer == null
        ? 0.0
        : petFooterSafeBottom(context, safeBottom: safeBottom);
    // 正文底部预留**精确等于**底栏高度（`FeederBottomBar.barHeight + 页脚安全区`），
    // 不再多让 8dp（改前硬编码 88，比真实的 80 多一截，滚到底会多出一条空带）。
    final footerSlotHeight = footer == null
        ? 0.0
        : FeederBottomBar.barHeight + footerSafeBottom + keyboardInset;
    return Stack(
      children: [
        if (showBackground) const Positioned.fill(child: PetAppBackground()),
        Positioned(
          top:
              safeTop +
              (showHeader ? PetSizes.pageHeaderHeight - contentTopInset : 0),
          right: 0,
          bottom: footerSlotHeight,
          left: 0,
          child: ClipRect(child: child),
        ),
        if (showHeader)
          Positioned(
            top: safeTop,
            right: 0,
            left: 0,
            child: SizedBox(
              height: PetSizes.pageHeaderHeight,
              child: Padding(
                padding: devicePageHeaderPadding(context),
                child: Row(
                  children: [
                    DevicePrototypeBackButton(onTap: onBack),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.single,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox.square(dimension: 42),
                  ],
                ),
              ),
            ),
          ),
        if (footer != null)
          Positioned(right: 0, bottom: keyboardInset, left: 0, child: footer!),
      ],
    );
  }
}

class FeederBottomBar extends StatelessWidget {
  const FeederBottomBar({
    super.key,
    required this.safeBottom,
    required this.child,
    this.showBackground = true,
  });

  /// 底栏的固定几何（**不含** [safeBottom] 与键盘高度）：上 12 + 主按钮 52 + 下 16。
  ///
  /// `FeederFixedPageShell` 的正文底部预留直接引用它——两处必须是同一个数，
  /// 否则滚到底会多出 / 少掉一条空带（改前那边硬编码 88，比真实的 80 多 8dp）。
  static const double barHeight = 80;

  final double safeBottom;
  final Widget child;

  /// 是否铺白色底卡（+ 顶圆角 + 上抛落影）。
  ///
  /// 2026-11-12 用户口径（逐字）：「新增喂食计划不要带白色卡片背景」——计划页的
  /// 「新增喂食计划」按钮去掉白底，按钮直接坐在页面背景上。
  final bool showBackground;

  @override
  Widget build(BuildContext context) {
    // iOS 上安全区只折算一半（见 `petFooterSafeBottom`）；Android 的 safeBottom
    // 通常为 0，几何不变。
    final footerSafeBottom = petFooterSafeBottom(
      context,
      safeBottom: safeBottom,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 16 + footerSafeBottom),
      decoration: showBackground
          ? const BoxDecoration(
              color: Color(0xF5FFFAF6),
              borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x0C0F172A),
                  offset: Offset(0, -8),
                  blurRadius: 22,
                ),
              ],
            )
          : null,
      child: child,
    );
  }
}

class FeederDeviceStatusRow extends ConsumerWidget {
  const FeederDeviceStatusRow({
    super.key,
    required this.name,
    this.license = '',
  });

  final String name;

  /// 设备物理标识（不是 deviceId）；为空时保持占位，不请求接口。
  final String license;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(feederStorageStateProvider(license));
    final messages = ref.watch(deviceMessagesProvider);
    final view = feederStorageView(state, messages);
    // 单位固定克；接口不返回总容量，不折算百分比、不判定是否充足。
    final String storageLine;
    if (!(state.storage?.hasData ?? false)) {
      storageLine = '${messages.feederStorageLabel} · ${view.statusValue}';
    } else if (state.failure != null) {
      // 2026-11-12 用户口径（逐字）：「当前余粮右边的数据不要同步失败和点击
      // 重试」——刷新失败时只保留上一次余量，不再追加失败提示。
      storageLine = '${messages.feederStorageLabel} ${view.value}';
    } else {
      storageLine =
          '${messages.feederStorageLabel} ${view.value} · '
          '${view.statusValue}';
    }
    return Container(
      height: 74,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFEEF0F4)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F7FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const CustomPaint(
              painter: DeviceProductPainter(DeviceKind.feeder),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  storageLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF8E7C73),
                    fontSize: PetTextSize.caption,
                  ),
                ),
              ],
            ),
          ),
          Text(
            messages.onlineStatus(DeviceOnlineStatus.online),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF16A34A),
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class FeederPortionStepper extends StatelessWidget {
  const FeederPortionStepper({
    required this.portions,
    required this.onChanged,
    this.enabled = true,
    this.showGrams = true,
    this.inModuleCard = false,
    this.messages = const DeviceMessageCatalog.chinese(),
    super.key,
  });

  final int portions;
  final ValueChanged<int> onChanged;
  final bool enabled;

  /// 是否嵌在喂食计划编辑页的「模块卡」里。
  ///
  /// 2026-11-18 用户口径（逐字）：「新增喂食计划页面，填写内容的地方，整体用一个模块
  /// 卡片，里面去分」——卡面本身已经是白色，步进器再套一层白底 + 描边就成了「卡里
  /// 还有一张卡」；传 true 时换成与卡内其它字段同一档的暖白嵌入底
  /// （[PetColors.deviceFormFieldFill]）、12 圆角、横向 12 内边距。
  /// 「立即喂食」弹窗仍用默认白卡，几何一个值不变。
  final bool inModuleCard;

  /// 是否在份数下面再显示一行「约 X g」。
  ///
  /// 2026-11-09 用户口径（逐字）：「不要 2 份下面的约多少 g，只要留确认喂食右边
  /// 括号里面的约多少 g 就好了」——立即喂食弹窗的确认按钮文案里已经带了
  /// 「（约 X g）」，份数下面那行重复，传 `false`；喂食计划编辑弹层的保存按钮不带
  /// 克数，保持默认 `true`。
  final bool showGrams;

  /// 设备词表；缺省中文目录，不传时输出与改造前逐字一致。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 78,
      padding: EdgeInsets.symmetric(
        horizontal: inModuleCard ? 12 : 16,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: inModuleCard ? PetColors.deviceFormFieldFill : Colors.white,
        border: inModuleCard
            ? null
            : Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(inModuleCard ? 12 : 18),
      ),
      child: Row(
        children: [
          FeederStepperButton(
            key: const ValueKey('feeder-portions-decrease'),
            imageAsset: PetAssets.feederPortionDecreaseIcon,
            semanticLabel: messages.decreasePortionSemantics,
            enabled: enabled && portions > 1,
            onTap: () => onChanged(portions - 1),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  messages.portionCountLabel(portions),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Color(0xFF5F4A41),
                    fontSize: PetTextSize.page,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                if (showGrams) ...[
                  const SizedBox(height: 5),
                  Text(
                    messages.portionGramsLabel(portions * 5),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF9B8276),
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          ),
          FeederStepperButton(
            key: const ValueKey('feeder-portions-increase'),
            imageAsset: PetAssets.feederPortionIncreaseIcon,
            semanticLabel: messages.increasePortionSemantics,
            enabled: enabled && portions < 10,
            onTap: () => onChanged(portions + 1),
          ),
        ],
      ),
    );
  }
}

class FeederStepperButton extends StatelessWidget {
  const FeederStepperButton({
    required this.imageAsset,
    required this.semanticLabel,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  /// 加 / 减的成品 3D 贴纸（透明底 PNG）。
  ///
  /// 2026-11-09 用户口径（逐字）：「点击立即喂食的弹窗里面的加减图标换一下」——
  /// 原来按钮里是 28 号字「＋ / −」；换成贴纸后尺寸按 30dp 图标位、禁用态靠
  /// 整体淡化表达（贴纸无法换墨色）。
  final String imageAsset;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 2026-11-17 用户口径（逐字）：「加号和减号做的不像一个按钮，基于当前的图标优化成
    // 像个按钮」——上一版按 2026-11-09 的「不要加减背后的圆形了呀」把底盘整个撤掉，
    // 只剩两枚悬空的 3D 贴纸，压在白色步进器卡上读不出"这里能点"。这次保留贴纸本身
    // （图标不换），把底盘换成全 App 唯一的 3D 实体键面片 [PetSolidActionFace] 的白卡档：
    // 48×48 圆角 14、主面 45 + 3dp 底座、暖白渐变 + 发丝边 + 落地影，与首页「动作 /
    // 专属形象 / 小屋」那排白卡键同一套材质；禁用时切 disabled 档并继续把贴纸淡化到
    // 40%，触控区 48（≥44）与读屏语义不变。用 `clip: false` 让面片的落影画到键外。
    return SizedBox.square(
      dimension: 48,
      child: PetPressable(
        onTap: enabled ? onTap : null,
        semanticLabel: semanticLabel,
        borderRadius: PetRadius.glassControl,
        clip: false,
        child: PetSolidActionFace(
          height: 48,
          depth: 3,
          radius: PetRadius.glassControl,
          tone: enabled
              ? PetSolidActionTone.white
              : PetSolidActionTone.disabled,
          child: Opacity(
            // 贴纸没有"换墨色"这条路径：禁用时整枚淡化到 40%，可点区域与语义不变。
            opacity: enabled ? 1 : 0.4,
            child: Image.asset(
              imageAsset,
              width: 30,
              height: 30,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}

class FeederFieldLabel extends StatelessWidget {
  const FeederFieldLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: Color(0xFF66564F),
        fontSize: PetTextSize.label,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

class FeederTimeWheel extends StatelessWidget {
  const FeederTimeWheel({
    super.key,
    required this.controller,
    required this.count,
    required this.selected,
    required this.onSelected,
    this.unitLabel,
  });

  final FixedExtentScrollController controller;
  final int count;
  final int selected;
  final ValueChanged<int> onSelected;

  /// 选中值右侧的单位文案（「时」/「分」）；`null` = 不显示（旧行为）。
  ///
  /// 2026-11-18 用户口径（逐字）：「选择执行时间的弹窗里面的时、分应该是放在对应
  /// 高亮的数值的右边呀」——单位从滚轮上方的独立一行挪到高亮数字右边，跟数值同组；
  /// 只有选中那一行画单位，滚动时单位跟着高亮走。
  final String? unitLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      child: Stack(
        children: [
          Center(
            child: Container(
              height: 44,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F8FF),
                border: Border.all(color: const Color(0xFFF0C6B9)),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          ListWheelScrollView.useDelegate(
            controller: controller,
            itemExtent: 44,
            physics: const FixedExtentScrollPhysics(),
            diameterRatio: 2.3,
            perspective: 0.002,
            onSelectedItemChanged: onSelected,
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: count,
              builder: (context, index) {
                final isSelected = index == selected;
                final value = Text(
                  index.toString().padLeft(2, '0'),
                  textScaler: deviceTextScaler,
                  style: TextStyle(
                    color: isSelected
                        ? PetColors.text
                        : const Color(0xFF9C8980),
                    fontSize: isSelected
                        ? PetTextSize.number
                        : PetTextSize.numberSmall,
                    fontWeight: isSelected
                        ? PetTextWeight.heavy
                        : PetTextWeight.bold,
                  ),
                );
                final unit = unitLabel;
                if (!isSelected || unit == null) return Center(child: value);
                // 2026-11-18 用户口径（逐字）：「时和分不要把数值顶到右边呀，数值位置
                // 还是一样的」——单位不能改变数字的水平位置。Row 左侧先垫一段与
                // 「间距 + 单位槽」等宽的空白，左右对称 ⇒ 数字仍居中在高亮框正中，
                // 单位只是挂在它右边（单位槽 22dp 足够放下 时/分/hr/min）。
                return Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const SizedBox(width: 26),
                      value,
                      const SizedBox(width: 4),
                      SizedBox(
                        width: 22,
                        child: Padding(
                          // 与数字底边对齐（不是在行盒里垂直居中），单位才会读成
                          // 「12 时」而不是「12 后面浮着一个时」。
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            unit,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.caption,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 喂食器功能面板的**主行动**按钮：整宽珊瑚玻璃胶囊（全 App 唯一的按钮规范）。
///
/// 材质 / 按压 / 三态（可用、进行中、禁用）一律由共享的 [PetPrimaryActionButton]
/// 给出，本组件只钉喂食器面板那套几何：整宽、52dp 可见高、14 号 w800 文案。
///
/// 收敛来源（AGENTS §56 / §58）：这里原是一枚自写的「对角两段渐变 + 圆角 17 + 单层落影」
/// 平按钮——全 App「自写珊瑚按钮统一为珊瑚玻璃胶囊」那一轮漏掉了设备页喂食器面板
/// （用户口径：喂食器「立即喂食」弹窗的「确认喂食」按钮规范不对）。
/// 几何只动圆角（17 → `PetRadius.control`(16)），高度 / 字号（实渲仍 14）/ 字重 /
/// 整宽 / 文案 / key / 回调逐项沿用原值。
///
/// 状态映射：进行中 `loading` = 玻璃面 + 居中白圈（原「图标位转圈 + 保留文案」按
/// 全局口径改走共享 loading）；`onTap` 为空 = 共享米白禁用档（`controlSecondary`
/// + 次要字色），取代原来那层灰底 `#D8CBC4`。
/// 原实现走 [DeviceTapTarget]（按下换底的 120ms 过渡、无缩放反馈），换玻璃面片后
/// 实色覆盖随材质下线，按同一口径传 [PetPressFeedback.none] 保留「不缩放」的手感。
class FeederPrimaryButton extends StatelessWidget {
  const FeederPrimaryButton({
    required this.label,
    required this.onTap,
    super.key,
    this.loading = false,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onTap;
  final bool loading;

  /// 进行中时按钮上显示的文字（左侧转圈 + 这句）；为空则沿用 [label]。
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: PetPrimaryActionButton(
        label: loading ? (loadingLabel ?? label) : label,
        loadingLabel: loading ? (loadingLabel ?? label) : null,
        onTap: loading ? null : onTap,
        loading: loading,
        height: 52,
        // 原字号是 `deviceTextScaler`（不缩放）下的 14；共享按钮钉
        // `PetType.fixedTextScaler`(1.0)，故除以 [PetType.fixedScale] 抵消，
        // 实渲字号与改前逐像素一致。
        fontSize: PetTextSize.button / PetType.fixedScale,
        feedback: PetPressFeedback.none,
      ),
    );
  }
}

class FeederNeutralButton extends StatelessWidget {
  const FeederNeutralButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // 次行动（弹层里的「取消」与其它米白档）收敛到全 App 唯一的双列行动按钮
    // [PetDialogActionButton]（AGENTS §56/§58）：原来是一枚自写小白胶囊
    // （白底 + 暖色发线 `#EADBD3` + 圆角 14 + 文案 `#705D54`）。
    //
    // 几何沿用原值：整宽 / 48dp 可见高 / 14 号 w800；唯一几何变化是圆角并入
    // `PetRadius.control`(16)。共享按钮钉 `PetType.fixedTextScaler`(1.0)，故字号
    // 除以 [PetType.fixedScale] 抵消，实渲字号与改前的 `deviceTextScaler`(不缩放) 一致。
    // 原实现走 [DeviceTapTarget]（按下换底、无缩放反馈）⇒ 传 [PetPressFeedback.none]。
    return SizedBox(
      width: double.infinity,
      child: PetDialogActionButton(
        label: label,
        onTap: onTap,
        height: 48,
        fontSize: PetTextSize.body / PetType.fixedScale,
        semanticLabel: label,
        feedback: PetPressFeedback.none,
      ),
    );
  }
}

class FeederDangerButton extends StatelessWidget {
  const FeederDangerButton({
    super.key,
    required this.label,
    required this.onTap,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onTap;

  /// 进行中：面片仍是珊瑚玻璃 + 居中白圈、且点不动。
  ///
  /// 与 [PetPrimaryActionButton.loading] 同一口径；原来这里的弹层是把文案换成
  /// 「正在解绑…」并置灰（`#D9B5B1` 浅红底），2026-10-15 全量收口后由共享按钮统一
  /// 给「进行中」这一档（AGENTS §38 状态显式建模）。
  final bool loading;

  @override
  Widget build(BuildContext context) {
    // 危险动作（解绑 / 退出共享 / 删除计划 / 移除共享成员）收敛到全 App 唯一的珊瑚
    // 玻璃胶囊（[PetPrimaryActionButton]，AGENTS §56/§58）：危险语义不由按钮底色承担
    // （与 `showFurballConfirmDialog(danger: true)` 同口径），原来那枚自写红实底
    // （`#C85650` / 按下 `#AC4634` / 圆角 14 / 禁用时浅红底）下线。
    //
    // 几何沿用原值：整宽 / 48dp 可见高 / 14 号 w800 白字；唯一几何变化是圆角并入
    // `PetRadius.control`(16)。字号除以 [PetType.fixedScale] 抵消固定缩放，
    // 实渲字号与改前逐像素一致；[DeviceTapTarget] 的「按下换底、无缩放」手感按同一
    // 口径用 [PetPressFeedback.none] 保留。
    return SizedBox(
      width: double.infinity,
      child: PetPrimaryActionButton(
        label: label,
        onTap: loading ? null : onTap,
        loading: loading,
        height: 48,
        fontSize: PetTextSize.body / PetType.fixedScale,
        semanticLabel: label,
        feedback: PetPressFeedback.none,
      ),
    );
  }
}
