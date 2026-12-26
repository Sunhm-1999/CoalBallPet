// 设备页共享按钮、开关、分段控件与输入组件。

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/pet_switch.dart';
import 'devices_common_constants.dart';
import 'devices_common_tap.dart';

import '../theme/pet_typography.dart';

class DevicePrototypePillButton extends StatelessWidget {
  const DevicePrototypePillButton({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      color: selected ? PetFlatButtons.washFace : PetFlatButtons.softFace,
      pressedColor: PetColors.peach,
      borderRadius: PetRadius.glassControl,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          label,
          textScaler: deviceTextScaler,
          style: TextStyle(
            color: selected ? PetFlatButtons.washInk : PetFlatButtons.softInk,
            fontSize: PetTextSize.caption,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 设备族页头的左右内距：统一 **12dp**，横屏再叠加左右安全区。
///
/// 2026-11-12 用户口径（逐字）：「设备设置页面的返回按钮和喂食器详情页的返回按钮在
/// 页面中的位置不一样，统一所有的这种返回按钮在页面中的位置哦，横屏的也要单独统一」
/// ——此前详情页 / 消息详情 / 卡片回看 / 分享页用 14，功能页外壳与设置页用 12，返回键
/// 左缘差 2dp；现在所有设备族页头共用这一条（横屏刘海屏按 `MediaQuery` 左右安全区
/// 各自内缩，避免按钮贴到挖孔）。
EdgeInsets devicePageHeaderPadding(BuildContext context) {
  final safe = MediaQuery.paddingOf(context);
  return EdgeInsets.only(left: 12 + safe.left, right: 12 + safe.right);
}

/// 与 [devicePageHeaderPadding] 同源的左内距，供 `AppBar.leading` 槽位使用。
double devicePageHeaderLeadingInset(BuildContext context) =>
    12 + MediaQuery.paddingOf(context).left;

class DevicePrototypeBackButton extends StatelessWidget {
  const DevicePrototypeBackButton({super.key, required this.onTap});

  /// 可见玻璃面边长（设计稿口径的 42dp 圆角玻璃卡）。
  ///
  /// 这个尺寸必须由**内层**的固定盒钉住，不能只靠最外层 `SizedBox`：本控件有两类
  /// 父级——设备详情 / 功能页自绘顶栏的 `Row` 给的是松约束，而
  /// [DeviceSettingsAppBar] 所在的 `AppBar.leading` 槽位给的是**紧约束**
  /// （宽 `leadingWidth`、高 `kToolbarHeight`）。紧约束下最外层 `SizedBox.square`
  /// 会被父级直接撑成槽位大小（设备设置页 / 固件升级页因此渲染成 48 × 56 的大圆角
  /// 块，2026-10-13 用户口径「返回按钮怎么那么大」），所以这里采用
  /// 「外层定尺寸占位 + `Center` 吸收多余空间 + 内层定尺寸画玻璃面」两层结构：
  /// 松约束下仍是 42 × 42，紧约束下玻璃面也保持 42 × 42 并在槽位内居中。
  static const double visibleSize = 42;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 可见方块恒为 42×42 —— 与二级页统一的 `ProfileBackButton`（44 触控 /
    // 42 可见）同一尺寸口径；面片 / 白边 / 暖影全部由 [BackArrowIcon] 整枚绘制
    //（2026-10 用户口径「app所有的返回按钮都用这个」），本控件只负责触控与版位。
    return SizedBox.square(
      key: const ValueKey('devices-layer-back'),
      dimension: visibleSize,
      child: Center(
        child: SizedBox.square(
          dimension: visibleSize,
          child: DeviceTapTarget(
            onTap: onTap,
            semanticLabel: '返回',
            child: const BackArrowIcon(),
          ),
        ),
      ),
    );
  }
}

class DeviceFeaturePrimaryButton extends StatelessWidget {
  const DeviceFeaturePrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: DeviceTapTarget(
          onTap: onTap,
          semanticLabel: label,
          gradient: onTap == null ? null : PetFlatButtons.primaryFace,
          color: onTap == null ? PetFlatButtons.disabledFace : PetColors.coral,
          pressedColor: onTap == null
              ? PetFlatButtons.disabledFace
              : PetFlatButtons.pressedFace,
          borderRadius: PetFlatButtons.radius,
          child: Center(
            child: Text(
              label,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: onTap == null
                    ? PetFlatButtons.disabledInk
                    : PetColors.onCoral,
                fontSize: PetTextSize.body,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceFeatureSecondaryButton extends StatelessWidget {
  const DeviceFeatureSecondaryButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        color: PetFlatButtons.secondaryFace,
        pressedColor: PetColors.peach,
        borderRadius: PetRadius.sm,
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
                fontSize: PetTextSize.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceFeatureNeutralButton extends StatelessWidget {
  const DeviceFeatureNeutralButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        color: PetFlatButtons.secondaryFace,
        pressedColor: PetColors.peach,
        borderRadius: PetFlatButtons.radius,
        border: Border.all(
          color: PetFlatButtons.secondaryBorder,
          width: PetFlatButtons.borderWidth,
        ),
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetFlatButtons.secondaryInk,
              fontSize: PetTextSize.body,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceFeatureOutlineButton extends StatelessWidget {
  const DeviceFeatureOutlineButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        color: PetFlatButtons.washFace,
        pressedColor: PetColors.peach,
        borderRadius: PetFlatButtons.radius,
        border: Border.all(
          color: PetFlatButtons.washBorder,
          width: PetFlatButtons.borderWidth,
        ),
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetFlatButtons.washInk,
              fontSize: PetTextSize.body,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class DevicePrototypeSwitch extends StatelessWidget {
  const DevicePrototypeSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // 2026-10-30 用户口径：「app 内，所有的跟…任务右边的那个开关按钮，也要使用
    // 统一的那种红色带投影的」——设备页原来这套独立开关（纯色轨道 + 无投影）
    // 收回全 App 唯一的 [PetSwitch]：珊瑚渐变 + 3D 底座 + 红色柔影，几何 / 时长 /
    // 手感与全 App 其它开关保持一致。
    return PetSwitch(value: value, onChanged: onChanged);
  }
}

class DeviceRecordFilterButton extends StatelessWidget {
  const DeviceRecordFilterButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      color: selected ? PetFlatButtons.washFace : PetFlatButtons.softFace,
      pressedColor: PetColors.peach,
      borderRadius: PetRadius.sm,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: TextStyle(
              color: selected ? PetFlatButtons.washInk : PetFlatButtons.softInk,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceFeatureSegmentedControl extends StatelessWidget {
  const DeviceFeatureSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF5E9E2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: DeviceSegmentButton(
                label: labels[i],
                selected: selectedIndex == i,
                onTap: () => onSelected(i),
              ),
            ),
        ],
      ),
    );
  }
}

class DeviceSegmentButton extends StatelessWidget {
  const DeviceSegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      color: selected ? PetFlatButtons.secondaryFace : Colors.transparent,
      pressedColor: PetColors.peach,
      borderRadius: PetRadius.sm,
      child: Center(
        child: Text(
          label,
          textScaler: deviceTextScaler,
          style: TextStyle(
            color: selected
                ? PetFlatButtons.secondaryInk
                : PetFlatButtons.softInk,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

class DeviceChoiceButton extends StatelessWidget {
  const DeviceChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        color: selected
            ? PetOptionSelectStyle.face
            : PetFlatButtons.secondaryFace,
        pressedColor: PetColors.peach,
        borderRadius: PetFlatButtons.radius,
        border: selected
            ? PetOptionSelectStyle.border
            : Border.all(
                color: PetFlatButtons.secondaryBorder,
                width: PetFlatButtons.borderWidth,
              ),
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetFlatButtons.secondaryInk,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceFeatureTextField extends StatelessWidget {
  const DeviceFeatureTextField({
    super.key,
    required this.controller,
    required this.label,
  });

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: deviceTextScaler),
        child: TextField(
          controller: controller,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.heavy,
          ),
          decoration: InputDecoration(
            isCollapsed: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            hintText: label,
          ),
        ),
      ),
    );
  }
}

/// 设备家族**表单输入框**的唯一装饰（喂食计划 / 喂食器分享 / 分享设备…）。
///
/// 收敛来源（AGENTS §56 / §58）：本函数原在 `devices_feeder_controls.dart`
/// （`feederInputDecoration`），分享设备页的账号输入框要用同一套字段口径时已出现第 4 处
/// 引用，按 `devices_common.dart` 的约定（「各设备模块从这里引用公共符号，避免模块之间
/// 互相依赖」）搬到设备家族共享控件里。几何 / 颜色 / 内边距逐项沿用原值，**喂食侧可见
/// 几何一行未变**：白底实心、圆角 15、描边 `#EADED7`、横向 13 / 纵向 15 内边距、
/// 13 号 `#B3A7A1` 占位文案。
///
/// **触控高度由纵向 15 内边距撑出**（实渲约 54dp）：改前分享设备页那处自己写的装饰只给了
/// 横向内边距，输入框实渲不足 30dp，低于 AGENTS §22 的 44dp 触控下限——本函数把纵向内边距
/// 收进规范，调用方不再各自给内边距。
///
/// [focusedBorderColor] 为空时聚焦态与常态同色（喂食侧原口径：不换描边）；分享设备页的
/// 账号输入框传它原有的珊瑚聚焦描边色，保留「点进去有聚焦反馈」。
InputDecoration deviceInputDecoration({
  String? hintText,
  Color? focusedBorderColor,
}) {
  const enabledBorder = OutlineInputBorder(
    borderSide: BorderSide(color: Color(0xFFE5E7EB)),
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  return InputDecoration(
    hintText: hintText,
    hintStyle: const TextStyle(
      color: Color(0xFFB3A7A1),
      fontSize: PetTextSize.label,
    ),
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 15),
    border: enabledBorder,
    enabledBorder: enabledBorder,
    focusedBorder: focusedBorderColor == null
        ? enabledBorder
        : enabledBorder.copyWith(
            borderSide: BorderSide(color: focusedBorderColor),
          ),
  );
}

class DeviceSettingsLabel extends StatelessWidget {
  const DeviceSettingsLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: Color(0xFF66544C),
        fontSize: PetTextSize.micro,
        height: PetTextHeight.single,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}
