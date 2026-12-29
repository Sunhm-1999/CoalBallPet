// 设备二级页共用标题栏与「解绑设备 / 退出共享」确认弹窗。

import 'package:flutter/material.dart';

import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_pressable.dart';
import 'devices_common.dart';

const deviceSettingsTextColor = Color(0xFF111827);
const deviceSettingsMutedColor = Color(0xFF4B5563);

/// 设备二级页的统一 AppBar 标题栏。
///
/// 使用标准 `AppBar`：透明背景、无分隔线与阴影，标题居中，左侧为设备页返回按钮。
/// 标题由 `AppBar` 按系统状态栏自动留出安全区，紧贴系统顶部下方，避免此前自定义
/// 标题栏与页面父层 `top` 偏移叠加导致标题离顶部过远。
class DeviceSettingsAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const DeviceSettingsAppBar({
    super.key,
    required this.title,
    required this.onBack,
  });

  final String title;
  final VoidCallback onBack;

  @override
  Size get preferredSize => const Size.fromHeight(PetSizes.pageHeaderHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: PetSizes.pageHeaderHeight,
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      automaticallyImplyLeading: false,
      // 2026-11-12：返回键左缘与设备族其它页头统一（12dp + 横屏安全区），
      // 槽位宽度同步加上安全区，避免横屏时按钮被裁。
      leadingWidth: 60 + MediaQuery.paddingOf(context).left,
      leading: Padding(
        padding: EdgeInsets.only(left: devicePageHeaderLeadingInset(context)),
        // `AppBar.leading` 给的是**紧约束**（`leadingWidth` 宽 × 统一页头高）：
        // 按钮自己已用内层固定盒把玻璃面钉在 42 × 42
        // （见 `DevicePrototypeBackButton.visibleSize`），这里的 `Align` 只负责让它
        // 贴左缘 12（与设备族自绘顶栏的返回键同一列），而不是在剩余槽位里居中。
        child: Align(
          alignment: Alignment.centerLeft,
          child: DevicePrototypeBackButton(onTap: onBack),
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        textScaler: deviceTextScaler,
        style: PetTypography.pageTitle.copyWith(
          decoration: TextDecoration.none,
        ),
      ),
      titleSpacing: 0,
    );
  }
}

class DeviceUnbindDialog extends StatefulWidget {
  const DeviceUnbindDialog({
    super.key,
    required this.deviceName,
    required this.safeBottom,
    required this.onCancel,
    required this.onConfirm,
    this.leave = false,
    this.keyPrefix = 'collar',
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String deviceName;
  final double safeBottom;
  final VoidCallback onCancel;
  final Future<bool> Function() onConfirm;
  final bool leave;
  final String keyPrefix;
  final DeviceMessageCatalog messages;

  @override
  State<DeviceUnbindDialog> createState() => DeviceUnbindDialogState();
}

class DeviceUnbindDialogState extends State<DeviceUnbindDialog> {
  bool _busy = false;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    // 点击即关弹窗 + 页面中转圈，不再在按钮里等接口（650ms 人为延迟一并去掉）。
    await runUnbindWithLoadingOverlay(
      context,
      closeDialog: widget.onCancel,
      action: widget.onConfirm,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: ValueKey('${widget.keyPrefix}-device-unbind-dialog'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _busy ? null : widget.onCancel,
            child: const ColoredBox(color: Color(0x6B111827)),
          ),
        ),
        DeviceUnbindBoardCard(
          deviceName: widget.deviceName,
          leave: widget.leave,
          messages: widget.messages,
          busy: _busy,
          onCancel: widget.onCancel,
          onConfirm: _confirm,
        ),
      ],
    );
  }
}

/// 点击「确认解绑」后的统一交互：**先关弹窗**，页面中间转圈，等请求回来
/// 再收起遮罩（用户口径 2026-11-25：「点击后立马就关闭弹窗，页面中间转圈
/// 加载」）。失败提示由调用方 toast；成功后调用方自行返回 / 刷新列表。
Future<bool> runUnbindWithLoadingOverlay(
  BuildContext context, {
  required VoidCallback closeDialog,
  required Future<bool> Function() action,
}) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final entry = OverlayEntry(builder: (_) => const _UnbindLoadingOverlay());
  overlay.insert(entry);
  closeDialog();
  try {
    return await action();
  } finally {
    entry.remove();
  }
}

/// 解绑请求期间的加载提示：**不铺遮罩**，只在页面正中一颗珊瑚色转圈；
/// 用 [AbsorbPointer] 拦住请求期间的误触（视觉上仍是透空的）。
class _UnbindLoadingOverlay extends StatelessWidget {
  const _UnbindLoadingOverlay();

  @override
  Widget build(BuildContext context) {
    return const AbsorbPointer(
      child: Center(
        child: SizedBox.square(
          dimension: 30,
          child: CircularProgressIndicator(
            strokeWidth: 2.8,
            color: PetColors.coral,
          ),
        ),
      ),
    );
  }
}

/// 「解绑 / 退出共享」确认弹窗的卡片：标题 / 提示 / 按钮统一落在白色圆角卡面内。
///
/// 2026-11-25 用户口径（逐字）：「使用这个的页面中间的弹窗，然后文案和按钮
/// 你要适配一下位置」——五类设备的解绑弹窗共用这一份，避免各自再画一套底部弹层。
class DeviceUnbindBoardCard extends StatelessWidget {
  const DeviceUnbindBoardCard({
    required this.deviceName,
    required this.leave,
    required this.messages,
    required this.busy,
    required this.onCancel,
    required this.onConfirm,
    super.key,
  });

  final String deviceName;
  final bool leave;
  final DeviceMessageCatalog messages;
  final bool busy;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 290),
        child: Container(
          padding: const EdgeInsets.all(PetSpacing.s5),
          decoration: BoxDecoration(
            color: PetColors.surface,
            borderRadius: BorderRadius.circular(PetRadius.card),
            boxShadow: PetShadows.xs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                leave
                    ? messages.leaveDialogTitle(deviceName)
                    : messages.confirmUnbindTitle,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: deviceSettingsTextColor,
                  fontSize: PetTextSize.section,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              const SizedBox(height: PetSpacing.s3),
              Text(
                leave ? messages.leaveDialogHint : messages.unbindDialogHint,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: deviceSettingsMutedColor,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
              const SizedBox(height: PetSpacing.s5),
              Row(
                children: [
                  Expanded(
                    child: DeviceSettingsDialogButton(
                      label: messages.cancelLabel,
                      onTap: busy ? null : onCancel,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: DeviceSettingsDialogButton(
                      label: leave
                          ? messages.confirmLeaveLabel
                          : messages.confirmUnbindLabel,
                      danger: true,
                      loading: busy,
                      onTap: busy ? null : onConfirm,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DeviceSettingsDialogButton extends StatelessWidget {
  const DeviceSettingsDialogButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.danger = false,
    this.height = 48,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;

  /// 危险动作（解绑 / 退出共享 / 删除）。
  ///
  /// 与 [primary] 同档：**危险语义不由按钮底色承担**——与共享确认弹层
  /// `showFurballConfirmDialog(danger: true)` 完全同口径（危险只体现在弹层图标与
  /// 文案上），按钮一律走全 App 唯一的珊瑚玻璃胶囊。保留本参数是为了不动调用点的
  /// 语义标注，材质上不再有第二种红实底（原来那份 `#C85650` 平按钮已下线）。
  final bool danger;

  final double height;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final emphasized = primary || danger;
    // 可用 / 进行中 / 禁用三态与全部几何交给共享按钮（AGENTS §38/§56/§58）：
    // - 可用 = 珊瑚玻璃胶囊（发射亮边 + 上段受光 + 贴底抬亮 + 两端弧面内暗）；
    // - 进行中 = `loading`（面片仍是玻璃 + 居中白圈），不再把文案换成「正在解绑…」；
    // - 禁用 = `onTap` 为空 ⇒ 共享米白平底 + 次要字色（原来那颗红实底在禁用时
    //   仍画红底，只是点不动）。
    //
    // 几何沿用原值：可见高 48dp、主行动 14 号 / 次行动 12 号 w800、整宽（父级
    // `Expanded`）；唯一几何变化是圆角并入 `PetRadius.control`(16)。
    // 共享按钮钉 `PetType.fixedTextScaler`(1.0)，故字号除以 `PetType.fixedScale`
    // 抵消，实渲字号与改前的 `deviceTextScaler`(不缩放) 逐像素一致。
    // 原实现走 `DeviceTapTarget`（按下换底、无缩放反馈）⇒ 传 [PetPressFeedback.none]。
    if (emphasized) {
      return PetPrimaryActionButton(
        label: label,
        onTap: loading ? null : onTap,
        loading: loading,
        height: height,
        fontSize: PetTextSize.body / PetType.fixedScale,
        semanticLabel: label,
        feedback: PetPressFeedback.none,
      );
    }
    return PetDialogActionButton(
      label: label,
      onTap: loading ? null : onTap,
      height: height,
      fontSize: PetTextSize.caption / PetType.fixedScale,
      semanticLabel: label,
      feedback: PetPressFeedback.none,
    );
  }
}
