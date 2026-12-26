// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';

const deviceSettingsTextColor = Color(0xFF111827);
const deviceSettingsMutedColor = Color(0xFF4B5563);

/// 「设备设置」等二级页的统一 AppBar 标题栏。
///
/// 使用标准 `AppBar`：透明背景、无分隔线与阴影，标题居中，左侧为设备页返回按钮。
/// 标题由 `AppBar` 按系统状态栏自动留出安全区，紧贴系统顶部下方，避免此前自定义
/// 标题栏与页面父层 `top` 偏移叠加导致标题离顶部过远。供各个设备设置二级页统一复用。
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

class DeviceSettingsPanel extends StatelessWidget {
  const DeviceSettingsPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            offset: Offset(0, 9),
            blurRadius: 20,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 概览卡内的一行可复制设备信息（label 在左、值在右、末尾复制按钮）。
final class DeviceSettingsOverviewInfo {
  const DeviceSettingsOverviewInfo({
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  final String label;
  final String value;

  /// 这一行下方是否画分割线；默认 true（行间用发丝线分条）。
  ///
  /// 2026-11-19 用户口径（逐字）：「设备编号和产品型号之间的分割线去掉」——喂食器设置页
  /// 把设备编号这行传 false 即可，其它设备设置页不传、行为不变。
  final bool showDivider;
}

/// 设置页顶部设备概览卡：设备图、名称编辑、在线状态与可复制的设备信息行。
/// 各设备设置页共用，保持与摄像机设置页一致的头部布局。
///
/// 「分享设备」入口**不在这张卡里**：按用户口径 2026-10-14（「分享设备按钮放在设备信息
/// 下面，改为一样的白色卡片样式」）已移到概览卡下面的独立白色卡片
/// [DeviceSettingsShareEntry]，与页面上其它 [DeviceSettingsPanel] 同款。
///
/// [messages] 为设备词表；缺省中文目录，调用点传 `deviceMessagesProvider`
/// 即可跟随语言（不传时输出与改造前逐字一致）。
class DeviceSettingsOverviewCard extends StatelessWidget {
  const DeviceSettingsOverviewCard({
    super.key,
    required this.imageAsset,
    required this.deviceName,
    required this.onlineStatus,
    required this.onEditName,
    required this.onCopy,
    this.infoRows = const [],
    this.keyPrefix = 'camera',
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String imageAsset;
  final String deviceName;
  final DeviceOnlineStatus onlineStatus;
  final VoidCallback onEditName;
  final ValueChanged<String> onCopy;
  final List<DeviceSettingsOverviewInfo> infoRows;
  final String keyPrefix;
  final DeviceMessageCatalog messages;

  String get _statusLabel => messages.onlineStatus(onlineStatus);

  Color get _statusColor => switch (onlineStatus) {
    DeviceOnlineStatus.online => const Color(0xFF16A34A),
    DeviceOnlineStatus.offline => const Color(0xFF9A8D86),
    DeviceOnlineStatus.sleep => const Color(0xFF8CA2C0),
    DeviceOnlineStatus.unknown => const Color(0xFFB39A86),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('$keyPrefix-settings-overview'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x070F172A),
            offset: Offset(0, 8),
            blurRadius: 18,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            // 右侧「名称 + 在线状态」这一列相对 84dp 设备图**垂直居中**（用户口径
            // 2026-10-14：「名称和在线状态应该在图片居中，现在是上对齐」）。这一行里
            // 最高的子项就是图片，列按内容收缩，居中由这一行给。
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x0E0F172A),
                      offset: Offset(0, 8),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    imageAsset,
                    width: 84,
                    height: 84,
                    // 设备图源文件均为 2048²（单张解码约 16MB），这里只画 84dp
                    // 见方：按 3× DPR 上限解码（与设备页其他展示位同口径：
                    // 42dp→126 / 32dp→100 / 38dp→120），避免开一次设置页白解 16MB。
                    cacheWidth: 252,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 与上面那一行的居中口径配套：列被撑到图片高时（紧约束）内容自己
                  // 也居中，列按内容收缩时居中由父行给——两种约束下都读作「贴着
                  // 设备图垂直居中」。
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(
                            deviceName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.section,
                              height: PetTextHeight.single,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        SizedBox.square(
                          dimension: 26,
                          child: DeviceTapTarget(
                            onTap: onEditName,
                            semanticLabel: messages.editDeviceNameSemantics(
                              deviceName,
                            ),
                            // 扁平口径：按压回执统一取暖桃 token（无面片，只有按压色）。
                            pressedColor: PetColors.peach,
                            borderRadius: 10,
                            // 2026-10-28 用户口径（附 `icon-pencil.png`）：「设备设置的
                            // 设备名称右边的修改按钮图标替换」——这里原来是一枚 12dp 的
                            // 自绘线条铅笔（`DeviceEditPencilPainter`，细描边），换成
                            // 成品 3D 贴纸 `deviceNameEditIcon`；贴纸自带透明留白，
                            // 18dp 才与原来那枚线条铅笔的墨迹体量对齐。
                            child: Image.asset(
                              PetAssets.deviceNameEditIcon,
                              width: 18,
                              height: 18,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // 状态行：只有在线状态（分享入口已移到概览卡下面的独立白卡，
                    // 见 [DeviceSettingsShareEntry]）。
                    Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: _statusColor,
                            shape: BoxShape.circle,
                          ),
                          child: const SizedBox.square(dimension: 7),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _statusLabel,
                          textScaler: deviceTextScaler,
                          style: TextStyle(
                            color: _statusColor,
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (infoRows.isNotEmpty) ...[
            const SizedBox(height: 13),
            for (var i = 0; i < infoRows.length; i++)
              _DeviceSettingsCopyRow(
                label: infoRows[i].label,
                value: infoRows[i].value,
                onCopy: onCopy,
                // 最后一行本来就不画线；`showDivider: false` 让中间的某一行也有同样效果。
                last: i == infoRows.length - 1 || !infoRows[i].showDivider,
                messages: messages,
              ),
          ],
        ],
      ),
    );
  }
}

/// 概览卡内的设备信息行：左侧标签、右侧值、末尾复制按钮。
class _DeviceSettingsCopyRow extends StatelessWidget {
  const _DeviceSettingsCopyRow({
    required this.label,
    required this.value,
    required this.onCopy,
    required this.messages,
    this.last = false,
  });

  final String label;
  final String value;
  final ValueChanged<String> onCopy;
  final DeviceMessageCatalog messages;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFF2E7E1))),
      ),
      child: Row(
        children: [
          Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF786A62),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox.square(
            dimension: 28,
            child: DeviceTapTarget(
              onTap: () => onCopy(value),
              semanticLabel: messages.copySemantics(label),
              // 2026-10-29 用户口径（逐字）：「设备设置里面的设备编号和产品型号的
              // 右边的复制按钮不要红色的，就黑色」——图标与按下反馈都换成中性色，
              // 不再用珊瑚 / 蜜桃。
              pressedColor: PetColors.surfaceMuted,
              borderRadius: 10,
              // 用户口径 2026-10-28：「设备设置里面的设备编号和产品型号的复制按钮可爱一点」
              // → 「按钮不要红色的卡片呀」→「还是有浅色的卡片，我只要里面的图案」→
              // 「大一些，然后可爱一点」→「复制按钮出问题了」。
              //
              // 2026-10-28 第四轮：先把上一步加的**双层浅色填充撤掉**（painter 的填充参数
              // 默认全透明），回到纯珊瑚线稿、尺寸保持 24dp——填充叠在 24dp 的小图上容易
              // 读成两块色块；等补到截图再按实际的问题继续调。点击区仍是 28dp。
              child: const Center(
                child: SizedBox.square(
                  dimension: 24,
                  child: CustomPaint(
                    painter: DeviceCopyIconPainter(color: PetColors.text),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DeviceSettingsNameRow extends StatelessWidget {
  const DeviceSettingsNameRow({
    super.key,
    required this.name,
    required this.onTap,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String name;
  final VoidCallback onTap;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: messages.editDeviceNameSemantics(name),
        borderRadius: 12,
        pressedColor: PetColors.peach,
        child: Row(
          children: [
            Text(
              messages.deviceNameLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: deviceSettingsTextColor,
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // 用户口径 2026-10-28（附 `icon-pencil.png`）：「替换设备设置的设备名称的
            // 右边的图标」——原来那枚 18dp 的右箭头（`_SettingsChevronPainter`）换成
            // 铅笔贴纸：这一行点进去就是"改名"，铅笔比箭头更直达。
            //
            // 尺寸 20dp（比原箭头大 2dp，贴纸自带 4% 透明留白），右侧间距仍 12dp；
            // chevron painter 保留给本文件另一处通用可点行（那里仍是箭头）。
            Image.asset(
              PetAssets.deviceNameEditIcon,
              width: 20,
              height: 20,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceSettingsToggleRow extends StatelessWidget {
  const DeviceSettingsToggleRow({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
    this.last = false,
  });

  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SettingsRowCopy(title: title, detail: detail),
          ),
          const SizedBox(width: 12),
          DevicePrototypeSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class DeviceSettingsActionRow extends StatelessWidget {
  const DeviceSettingsActionRow({
    super.key,
    required this.title,
    this.detail = '',
    this.actionLabel,
    this.onTap,
    this.onRowTap,
    this.semanticLabel,
    this.rowSemanticLabel,
    this.trailing,
    this.last = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String title;

  /// 标题下的补充说明；**为空时整行不渲染**（例：项圈「绑定宠物」按用户口径
  /// 2026-10-14「去掉下面的文案」后只留标题与右侧头像）。
  final String detail;
  final String? actionLabel;

  /// 右侧动作胶囊的点击（仅在 [actionLabel] 模式下生效）。
  final VoidCallback? onTap;

  /// **整行**点击。传了它时整行（标题 + 动作区）都可点，按压反馈与其它设备设置行
  /// 一致；用于「绑定宠物」这种右侧只放头像 / 状态文案、没有动作胶囊的行。
  final VoidCallback? onRowTap;

  final String? semanticLabel;

  /// 整行点击时的读屏文案（未传时用 [title]）。
  final String? rowSemanticLabel;

  /// 动作区可选的展示组件（如绑定宠物头像）；传入时替换原有文案胶囊。
  final Widget? trailing;

  /// 是否作为卡片里的最后一行（不画行底分割线）。
  ///
  /// 2026-11-19 用户口径（逐字）：「项圈设备的设备设置也是，删除最近同步，然后所有的
  /// 横线分割线去掉」——项圈页每张卡都只有一行，传 `true` 把行底发丝线去掉；
  /// 其它调用点不传、保持原来的分隔线。
  final bool last;

  /// 未显式传 [semanticLabel] 时，动作胶囊读屏文案用的设备词表。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SettingsRowCopy(title: title, detail: detail),
          ),
          const SizedBox(width: 12),
          trailing ?? _buildChip(),
        ],
      ),
    );
    final onRowTap = this.onRowTap;
    if (onRowTap == null) return content;
    return DeviceTapTarget(
      onTap: onRowTap,
      semanticLabel: rowSemanticLabel ?? title,
      borderRadius: 12,
      pressedColor: PetColors.peach,
      child: content,
    );
  }

  Widget _buildChip() {
    final label = actionLabel!;
    return SizedBox(
      height: 40,
      child: DeviceTapTarget(
        onTap: onTap!,
        semanticLabel:
            semanticLabel ?? messages.locationRefreshFrequencySemantics(label),
        // 次行动档（扁平口径）：白底 + 一条发丝描边 + 深墨字，按压暖桃。
        // 40 高、12 圆角、13 横向内距、12 号 w800 字未动。
        color: PetFlatButtons.secondaryFace,
        pressedColor: PetColors.peach,
        borderRadius: 12,
        border: Border.all(
          color: PetFlatButtons.secondaryBorder,
          width: PetFlatButtons.borderWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Center(
            child: Text(
              label,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetFlatButtons.secondaryInk,
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsRowCopy extends StatelessWidget {
  const _SettingsRowCopy({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: deviceSettingsTextColor,
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        // detail 为空时连那 4dp 间距一起省掉（行高由外层钉死 64，不受影响）。
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            detail,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: deviceSettingsMutedColor,
              fontSize: PetTextSize.caption,
            ),
          ),
        ],
      ],
    );
  }
}

class DeviceSettingsInfoRow extends StatelessWidget {
  const DeviceSettingsInfoRow({
    super.key,
    required this.label,
    this.value = '',
    this.last = false,
    this.copyable = false,
    this.onTap,
    this.semanticLabel,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final String label;

  /// 右侧值；为空时这一行只读作「入口」（左侧文案 + 右侧 chevron），
  /// 例：分享设备 / 其它纯跳转项。
  final String value;
  final bool last;
  final bool copyable;
  final VoidCallback? onTap;

  /// 读屏文案；只在一行读不出动作含义时才传（如「分享设备」入口）。
  final String? semanticLabel;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Text(
          label,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: deviceSettingsTextColor,
            // 与概览卡「产品型号」那行同一档（13dp）：同一张设置卡里标题文案
            // 不再有大有小（用户口径 2026-11-20）。
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        if (copyable) ...[
          const Spacer(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: () => copyValue(context, value, messages: messages),
            onTap: () => copyValue(context, value, messages: messages),
            child: Text(
              value,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: deviceSettingsMutedColor,
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
        ] else ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: deviceSettingsMutedColor,
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
        ],
        if (onTap != null) ...[
          const SizedBox(width: PetProfileSettingsStyle.rowTrailingGap),
          // 统一箭头（`DeviceSettingsChevron`）：与出粮语音 / 固件版本同一枚、同一右缘。
          const DeviceSettingsChevron(),
        ],
      ],
    );
    final content = Container(
      // 行高与设备设置页其它行（动作行 / 开关行 / 喂食器行：minHeight 64）统一 ——
      // 用户口径 2026-10-14：「设备设置里面所有的除了顶部设备模块的其他选项，
      // 高度都要一致」（此前这里是 46，比其它行矮一档，同一页里参差不齐）。
      height: 64,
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
    final semantic = semanticLabel;
    if (semantic == null) return content;
    return Semantics(button: onTap != null, label: semantic, child: content);
  }
}

class DeviceSettingsBottomActions extends StatelessWidget {
  const DeviceSettingsBottomActions({
    super.key,
    required this.onUnbind,
    this.leave = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final VoidCallback onUnbind;
  final bool leave;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final label = leave
        ? messages.leaveShareAction
        : messages.unbindDeviceAction;
    // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，AGENTS §56/§58）。
    //
    // 用户口径 2026-11-02（附项圈「设备设置」截图）：「按钮不符合新的规范」——
    // 这里原是自写的红实底（`#C85650` / 按下 `#B44936` / 圆角 14 / 无落影），
    // 是全 App 唯一还剩的「解绑 / 退出共享」实底按钮。危险语义不由按钮底色承担：
    // 与共享确认弹层 `showFurballConfirmDialog(danger: true)` 同口径（弹层图标 + 文案
    // 读作危险动作），页面这一颗按规范走珊瑚玻璃胶囊。
    //
    // 几何沿用原值（整宽 / 50dp 可见高 / 14 号 w800 白字 / 文案与语义标签逐字不变），
    // 唯一几何变化是圆角并入 `PetRadius.control`(16)。共享按钮钉
    // `PetType.fixedTextScaler`(1.04)，故字号除以 [PetType.fixedScale] 抵消，
    // 实渲字号与改前的 `deviceTextScaler`(不缩放) 逐像素一致。
    //
    // 原实现走 [DeviceTapTarget]（按下换底的 120ms 过渡、无缩放反馈）：实色覆盖随
    // 玻璃面片下线，按 2026-10-15 全量收口那条口径传 [PetPressFeedback.none]
    // 保留「不缩放」的手感。
    return PetPrimaryActionButton(
      label: label,
      onTap: onUnbind,
      height: 50,
      radius: PetRadius.control,
      fontSize: PetTextSize.body / PetType.fixedScale,
      fontWeight: PetTextWeight.heavy,
      feedback: PetPressFeedback.none,
    );
  }
}

class DeviceNameEditor extends StatefulWidget {
  const DeviceNameEditor({
    super.key,
    required this.controller,
    required this.error,
    required this.onCancel,
    required this.onSave,
    this.title,
    this.keyPrefix = 'collar',
    this.saving = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final TextEditingController controller;
  final String? error;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  /// 弹窗标题；为空时用「修改设备名称」。
  ///
  /// 2026-11-12：新增喂食计划页的「计划名称」复用本弹窗，标题传「计划名称」。
  final String? title;
  final String keyPrefix;
  final bool saving;
  final DeviceMessageCatalog messages;

  @override
  State<DeviceNameEditor> createState() => DeviceNameEditorState();
}

class DeviceNameEditorState extends State<DeviceNameEditor> {
  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    // 整个浮层单独成层：键盘弹出、页面其它区域重绘时，弹窗这一层可以直接复用
    // 缓存纹理，不必跟着整页重新合成（配合"弹窗固定顶部、不再随键盘每帧重建"，
    // 这是 2026-10-26「键盘出来很卡」那轮的第二步收口）。
    return RepaintBoundary(
      child: Stack(
        key: ValueKey('${widget.keyPrefix}-device-name-editor'),
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onCancel,
              child: const ColoredBox(color: Color(0x6B111827)),
            ),
          ),
          // 2026-10-26 用户口径（逐字）：「不应该跟着底部移动出来，应该是固定在上方的」——
          // 原来用 `Center` + `viewInsets.bottom` 把整块内容抬到输入法上方，弹窗会跟着键盘
          // 从屏幕下方"移动出来"；现在固定在**顶部安全区下方**，键盘弹出时位置不动
          // （输入框本来就在屏幕上半部分，不会被遮住）。
          Positioned(
            top: MediaQuery.paddingOf(context).top + 76,
            left: 0,
            right: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                margin: const EdgeInsets.all(18),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F8FC),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x290F172A),
                      offset: Offset(0, 18),
                      blurRadius: 46,
                    ),
                  ],
                ),
                // 2026-11-12 用户口径（逐字）：「修改设备名称，输入框应该在弹窗上下
                // 居中」——弹窗固定高度，标题与输入框之间用 Expanded + Center 吸收，
                // 输入框垂直居中。
                child: SizedBox(
                  height: 200,
                  child: Column(
                    mainAxisSize: MainAxisSize.max,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 44,
                        child: Row(
                          children: [
                            const SizedBox.square(dimension: 40),
                            Expanded(
                              child: Text(
                                messages.renameDeviceTitle,
                                textAlign: TextAlign.center,
                                textScaler: deviceTextScaler,
                                style: const TextStyle(
                                  color: deviceSettingsTextColor,
                                  fontSize: PetTextSize.pageTitle,
                                  fontWeight: PetTextWeight.bold,
                                ),
                              ),
                            ),
                            PrototypeDialogCloseButton(
                              semanticLabel:
                                  messages.closeRenameDeviceSemantics,
                              onPressed: widget.onCancel,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // 2026-11-12 用户口径（逐字）：「输入框的左上角还有设备名称的
                      // 标题，删除」——输入框上方那行「设备名称」标签整行下线。
                      Expanded(
                        child: Center(
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.only(left: 14),
                            decoration: BoxDecoration(
                              color: PetColors.surface,
                              border: Border.all(
                                color: const Color(0xFFE5E7EB),
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: PetType.withFixedTextScaling(
                                    context: context,
                                    child: TextField(
                                      key: ValueKey(
                                        '${widget.keyPrefix}-device-name-input',
                                      ),
                                      controller: widget.controller,
                                      // 2026-11-12 用户口径（逐字）：「怎么没有
                                      // 点击输入框自动拉起键盘」——打开弹窗即聚焦、
                                      // 键盘自动弹起。
                                      autofocus: true,
                                      maxLines: 1,
                                      inputFormatters: [
                                        LengthLimitingTextInputFormatter(10),
                                      ],
                                      onSubmitted: (_) => widget.onSave(),
                                      style: const TextStyle(
                                        color: deviceSettingsTextColor,
                                        fontSize: PetTextSize.cardTitle,
                                        fontWeight: PetTextWeight.bold,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // 字数与清空按钮只依赖输入框内容：用 [ValueListenableBuilder]
                                // 局部重建（原先 controller 监听里 `setState(() {})` 会按每次
                                // 按键重建整个重命名弹窗）。
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: widget.controller,
                                  builder: (context, value, _) => Text(
                                    '${value.text.characters.length}/10',
                                    textScaler: deviceTextScaler,
                                    style: const TextStyle(
                                      color: Color(0xFF4B5563),
                                      fontSize: PetTextSize.micro,
                                      fontWeight: PetTextWeight.bold,
                                    ),
                                  ),
                                ),
                                // 2026-11-12 用户口径（逐字）：「输入框右边的一键清除按钮
                                // 删掉」——保留右侧字数的 12dp 呼吸。
                                const SizedBox(width: 12),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 20,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 7, left: 2),
                          child: Text(
                            widget.error ?? '',
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: Color(0xFF135DB3),
                              fontSize: PetTextSize.caption,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          // 2026-11-12 用户口径（逐字）：「取消和保存按钮不一样大」——
                          // 两枚按钮等宽（原 10 : 12）。
                          Expanded(
                            child: DeviceSettingsDialogButton(
                              label: messages.cancelLabel,
                              onTap: widget.onCancel,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: DeviceSettingsDialogButton(
                              label: messages.saveLabel,
                              primary: true,
                              loading: widget.saving,
                              onTap: widget.saving ? null : widget.onSave,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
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

/// 「解绑 / 退出共享」确认弹窗的**告示牌卡**：猫狗探头 + 白色告示牌，
/// 标题 / 提示 / 按钮都落在白色牌面内。
///
/// 2026-11-25 用户口径（逐字）：「使用这个的页面中间的弹窗，然后文案和按钮
/// 你要适配一下位置」——项圈 / 喂食器 / 猫砂盆 / 饮水机 / 摄像机五类设备的
/// 解绑弹窗共用这一份，避免各自再画一套底部弹层。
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
        // 2026-11-25 用户口径（逐字）：「弹窗有点大了，然后里面的标题稍微
        // 单独往下移，取消和确认解绑按钮稍微往上移，然后中间的小文案要在
        // 上下居中」——卡片 320 → 290，文字区上沿下移（标题不再贴猫爪）、
        // 按钮上沿抬高；标题与按钮之间用 `Expanded + Center` 让提示文本
        // 在剩余空档里上下居中。
        constraints: const BoxConstraints(maxWidth: 290),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    PetAssets.deviceUnbindPetsBoard,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    cacheWidth: (width * 3).round(),
                    excludeFromSemantics: true,
                  ),
                  Positioned(
                    left: width * 0.145,
                    right: width * 0.145,
                    top: height * 0.43,
                    bottom: height * 0.105,
                    child: Column(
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
                        Expanded(
                          child: Center(
                            child: Text(
                              leave
                                  ? messages.leaveDialogHint
                                  : messages.unbindDialogHint,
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
                          ),
                        ),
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
                ],
              );
            },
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
    // 共享按钮钉 `PetType.fixedTextScaler`(1.04)，故字号除以 [PetType.fixedScale]
    // 抵消，实渲字号与改前的 `deviceTextScaler`(不缩放) 逐像素一致。
    // 原实现走 [DeviceTapTarget]（按下换底、无缩放反馈）⇒ 传 [PetPressFeedback.none]。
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

class DeviceSettingsClosePainter extends CustomPainter {
  const DeviceSettingsClosePainter({
    this.color = const Color(0xFF1978E4),
    this.strokeWidth = 2.2,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final inset = size.shortestSide * 0.24;
    canvas.drawLine(
      Offset(inset, inset),
      Offset(size.width - inset, size.height - inset),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - inset, inset),
      Offset(inset, size.height - inset),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant DeviceSettingsClosePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class DeviceUnbindPainter extends CustomPainter {
  const DeviceUnbindPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24;
    final sy = size.height / 24;
    final paint = Paint()
      ..color = const Color(0xFF135DB3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * math.min(sx, sy)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRect(Rect.fromLTWH(8 * sx, 8 * sy, 8 * sx, 10 * sy), paint);
    canvas.drawLine(Offset(6 * sx, 8 * sy), Offset(18 * sx, 8 * sy), paint);
    canvas.drawPath(
      Path()
        ..moveTo(10 * sx, 8 * sy)
        ..lineTo(10 * sx, 5 * sy)
        ..lineTo(14 * sx, 5 * sy)
        ..lineTo(14 * sx, 8 * sy),
      paint,
    );
    canvas.drawLine(Offset(4 * sx, 12 * sy), Offset(2 * sx, 12 * sy), paint);
    canvas.drawLine(Offset(22 * sx, 12 * sy), Offset(20 * sx, 12 * sy), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
