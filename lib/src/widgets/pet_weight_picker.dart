/// 体重滚轮的**档位、展示口径与弹层面板**：创建宠物档案页与「我的」宠物详情页共用。
///
/// 用户口径 2026-10-23：「创建宠物档案页面增加一个体重的选项，点击体重底部弹出弹窗里面是
/// 上下滑动选择体重」；随后补「我的宠物页面没有对应加体重选项」；再确认「两处体重弹窗
/// 要一样」——所以两处都用这里的 [PetWeightPickerPanel]，外观与档位只有一份实现。
///
/// 范围 0.5–150.0 kg、步长 0.5 kg（300 档）：覆盖幼猫到超大型犬，一位小数与宠物医院 /
/// 家用体重秤的口径一致。
///
/// 2026-10-27 用户口径（逐字）：「选择体重的弹窗里，改为每0.5kg差距一个值，现在是每0.1kg」
/// ——步长由 0.1 改成 **0.5**，最小值随之从 0.1 抬到 0.5（0.5 的整数倍）；与下面 150 kg
/// 的上限合并后共 **300** 档。展示口径仍是一位小数（`5.0 kg` / `12.5 kg`）；旧存档里 0.1
/// 精度的值打开弹窗时四舍五入到最近的 0.5 档。
///
/// 上限 150 kg 是 2026-10-27 用户口径：「很多大狗不止 60kg，最大值调大点」——马士提夫 /
/// 大丹 / 圣伯纳常见 60–100 kg，60 kg 会把它们挡在滚轮外面。
///
/// ⚠ 体重自 2026-10-27 起**已上服务端**（`pet.weight_kg`，经 `HomePet.weightKg` 下发，
/// 建档与「能不能吃」页保存都走真实接口），本文件只负责滚轮档位与展示口径。
library;

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_action_button.dart';
import 'pet_birth_month_picker.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_pressable.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

const double petWeightMinKg = 0.5;
const double petWeightMaxKg = 150.0;
const double petWeightStepKg = 0.5;

/// 档位数 = (150.0 - 0.5) / 0.5 + 1 = **300**（字面量：`const` 表达式里不能调 `round()`）。
const int petWeightOptionCount = 300;

/// 还没选过体重时滚轮停在这一档（猫狗都常见的中间值），避免一打开就停在 0.5 kg。
const double petWeightDefaultKg = 5.0;

/// 第 [index] 档的千克数。
double petWeightOptionValue(int index) {
  final kilograms = petWeightMinKg + index * petWeightStepKg;
  return kilograms > petWeightMaxKg ? petWeightMaxKg : kilograms;
}

/// 千克数对应的档位下标（越界钳到两端）。
int petWeightOptionIndex(double kilograms) =>
    ((kilograms - petWeightMinKg) / petWeightStepKg).round().clamp(
      0,
      petWeightOptionCount - 1,
    );

/// 体重值的展示口径：一位小数 + `kg`（中英文同一格式；滚轮项与表单那一格共用）。
String petWeightLabel(double kilograms) => '${kilograms.toStringAsFixed(1)} kg';

/// 体重弹窗打开时的**默认档**（还没选过时）：猫 4 kg / 其余 10 kg。
///
/// 用户口径 2026-10-23：「体重默认设置一个」；同日再收口「创建宠物档案页面不要默认选择
/// 体重为 10kg」——**创建页不再预填**（那一格显示「未填写」，弹窗停在 [petWeightDefaultKg]
/// 的 5.0 kg），这一档只留给「我的」宠物详情页：点开弹窗时用同一档起步（表单那一格仍
/// 显示「未填写」，不拿默认值冒充已有宠物的真实体重）。
double petDefaultWeightKg({required bool isCat}) => isCat ? 4.0 : 10.0;

/// 体重选择弹层的**面板本体**：标题 + 单列上下滑动滚轮 + 底部「确定」。
///
/// 创建宠物档案页把它放进自绘遮罩（`_PickerScrim`），「我的」宠物详情页把它交给
/// `showModalBottomSheet`——两处的面板逐字相同，只有外层的遮罩 / 路由不同。
///
/// 点「确定」回传选中的千克数；点叉号调 [onClose]、不改值。
class PetWeightPickerPanel extends StatefulWidget {
  const PetWeightPickerPanel({
    required this.selectedKg,
    required this.safeBottom,
    required this.title,
    required this.confirmLabel,
    required this.onClose,
    required this.onConfirmed,
    this.closeSemanticLabel,
    this.panelKey,
    this.confirmKey,
    this.closeKey,
    super.key,
  });

  /// 已选的体重（`null` = 还没选 → 滚轮停在默认档 5.0 kg）。
  final double? selectedKg;
  final double safeBottom;
  final String title;
  final String confirmLabel;

  /// 关闭钮的读屏文案；不传用通用「关闭」。
  final String? closeSemanticLabel;
  final VoidCallback onClose;
  final ValueChanged<double> onConfirmed;

  /// 面板 / 确定钮 / 关闭钮的 Key：两个宿主各自沿用原来的 key（预览与测试按它们定位）。
  final Key? panelKey;
  final Key? confirmKey;
  final Key? closeKey;

  @override
  State<PetWeightPickerPanel> createState() => _PetWeightPickerPanelState();
}

class _PetWeightPickerPanelState extends State<PetWeightPickerPanel> {
  late final FixedExtentScrollController _controller;
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = petWeightOptionIndex(
      widget.selectedKg ?? petWeightDefaultKg,
    );
    _controller = FixedExtentScrollController(initialItem: _selectedIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      key: widget.panelKey,
      padding: EdgeInsets.fromLTRB(20, 16, 20, 14 + widget.safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 标题行：居中标题 + 右上角叉号（与出生年月 / 年龄阶段弹层同一枚共享关闭钮）。
          SizedBox(
            height: 44,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  // 行盒跟着统一档字号走（20 × 1.45 = 29，仍在 44 行高里居中）：
                  // 用户口径 2026-10-30「底部弹窗居中标题统一成切换宠物那档」。
                  top: (44 - PetTextSize.pageTitle * 1.45) / 2,
                  height: PetTextSize.pageTitle * 1.45,
                  child: Center(
                    child: Text(
                      widget.title,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 2,
                  // 关闭键右缘贴内容留白（容器左右各 20dp），与标题垂直居中。
                  right: 0,
                  child: PrototypeDialogCloseButton(
                    key: widget.closeKey,
                    semanticLabel: widget.closeSemanticLabel,
                    onPressed: widget.onClose,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            child: PetListWheel(
              controller: _controller,
              itemCount: petWeightOptionCount,
              selectedIndex: _selectedIndex,
              diameterRatio: 2.6,
              perspective: 0.002,
              // 选中框与滚轮同宽，不再左右各缩 6dp 显得被挡住
              // （用户口径 2026-10-23：「选择框的左右还被挡住了一些」）。
              highlightInset: 0,
              onSelectedItemChanged: (index) =>
                  setState(() => _selectedIndex = index),
              itemBuilder: (context, index, selected) => Center(
                child: Text(
                  petWeightLabel(petWeightOptionValue(index)),
                  textScaler: PetType.fixedTextScaler,
                  style: TextStyle(
                    // 2026-11-23：与年月滚轮同一口径——选中读数用滚轮专用品牌红
                    // `PetColors.pickerSelectedText`，未选中仍是暖灰（两处滚轮不再
                    // 一个红一个墨）。
                    color: selected
                        ? PetColors.pickerSelectedText
                        : const Color(0xFF9B8D86),
                    fontSize: selected ? PetTextSize.body : PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: selected
                        ? PetTextWeight.heavy
                        : PetTextWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 46,
            child: PetPrimaryActionButton(
              key: widget.confirmKey,
              label: widget.confirmLabel,
              onTap: () =>
                  widget.onConfirmed(petWeightOptionValue(_selectedIndex)),
              height: 46,
              fontSize: PetTextSize.label,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}
