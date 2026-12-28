import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_birth_month_picker.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_weight_picker.dart';
import '../widgets/prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

String petAgeText(
  PetBirthMonth birthMonth,
  DateTime now,
  AppLanguage language,
) {
  final totalMonths = birthMonth.ageInMonthsAt(now);
  return FirstUseMessageCatalog(
    language,
  ).petAge(totalMonths ~/ 12, totalMonths % 12);
}

class NewUserPhotoSourceOverlay extends StatelessWidget {
  const NewUserPhotoSourceOverlay({
    required this.messages,
    required this.safeBottom,
    required this.onClose,
    required this.onSelect,
    super.key,
  });

  final FirstUseMessageCatalog messages;
  final double safeBottom;
  final VoidCallback onClose;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: const ColoredBox(color: Color(0x4D111827)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PetBottomSheetSurface(
              key: const ValueKey('new-user-photo-source-sheet'),
              constraints: BoxConstraints.tightFor(height: 259.64 + safeBottom),
              child: Stack(
                children: [
                  // 标题高度不再写死（原 24.64 是 `17 × 1.45` 的旧口径；文字走
                  // `PetType.fixedTextScaler`（1.04）后行高是 `17 × 1.04 × 1.5 ≈ 26.5`，
                  // 固定盒会把标题压在盒外）。改由文字自己定高。
                  Positioned(
                    left: 20,
                    right: 20,
                    top: 14,
                    child: Center(
                      child: Text(
                        messages.setPetAvatarTitle,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.section,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    top: 61.64,
                    child: NewUserSheetAction(
                      label: messages.takePhotoAction,
                      onTap: onSelect,
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    top: 123.64,
                    child: NewUserSheetAction(
                      label: messages.chooseFromAlbum,
                      onTap: onSelect,
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    top: 185.64,
                    child: NewUserSheetAction(
                      label: messages.cancelAction,
                      muted: true,
                      onTap: onClose,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NewUserAgePickerOverlay extends StatefulWidget {
  const NewUserAgePickerOverlay({
    required this.messages,
    required this.safeBottom,
    required this.selected,
    required this.currentDate,
    required this.onClose,
    required this.onSelected,
    super.key,
  });

  final FirstUseMessageCatalog messages;
  final double safeBottom;
  final PetBirthMonth selected;
  final DateTime currentDate;
  final VoidCallback onClose;
  final ValueChanged<PetBirthMonth> onSelected;

  @override
  State<NewUserAgePickerOverlay> createState() => _AgePickerOverlayState();
}

class _AgePickerOverlayState extends State<NewUserAgePickerOverlay> {
  late final PetBirthMonthPicker _picker;

  @override
  void initState() {
    super.initState();
    _picker = PetBirthMonthPicker(
      now: widget.currentDate,
      initial: widget.selected,
    );
  }

  @override
  void dispose() {
    _picker.dispose();
    super.dispose();
  }

  void _selectYear(int index) {
    setState(() => _picker.selectYear(index));
    if (_picker.monthController.selectedItem >= _picker.monthLimit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _picker.monthController.hasClients) {
          _picker.monthController.jumpToItem(_picker.monthLimit - 1);
        }
      });
    }
  }

  Widget _wheel({
    required Key key,
    required String label,
    required FixedExtentScrollController controller,
    required int itemCount,
    required int selectedIndex,
    required String Function(int index) itemLabel,
    required ValueChanged<int> onSelectedItemChanged,
  }) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          SizedBox(
            key: key,
            height: 210,
            // 用户口径 2026-10-23：「弹窗里不要灰色的卡片」——滚轮不再垫那层灰底，
            // 直接落在弹层的暖白面上。
            child: PetListWheel(
              controller: controller,
              itemCount: itemCount,
              selectedIndex: selectedIndex,
              diameterRatio: 2.6,
              perspective: 0.002,
              onSelectedItemChanged: onSelectedItemChanged,
              itemBuilder: (context, index, selected) => Center(
                child: Text(
                  itemLabel(index),
                  textScaler: PetType.fixedTextScaler,
                  style: TextStyle(
                    // 2026-11-23 用户口径（逐字）：「为啥你的选中的年、月的数值没有变为
                    // 红色呢」——选中读数恢复成滚轮专用的品牌红
                    // `PetColors.pickerSelectedText`（#C94A33），未选中仍是暖灰。
                    // 2026-11-19 字号收敛时这一行被一并改成 `PetColors.text`，选中项
                    // 因此和未选中只差字重，看不出「选中」。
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    return _PickerScrim(
      onClose: widget.onClose,
      child: PetBottomSheetSurface(
        key: const ValueKey('new-user-age-picker'),
        constraints: BoxConstraints.tightFor(height: 430 + widget.safeBottom),
        child: Stack(
          children: [
            // 标题高度同理不再写死（见上：1.04 缩放后行高约 26.5dp）。
            Positioned(
              left: 20,
              right: 20,
              top: 18,
              child: Center(
                child: Text(
                  messages.birthMonthPickerTitle,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: PetSizes.pageGutter,
              child: PrototypeDialogCloseButton(
                key: const ValueKey('new-user-birth-close'),
                semanticLabel: messages.closeBirthMonthPickerSemantic,
                onPressed: widget.onClose,
              ),
            ),
            // 2026-11-23：右侧两颗滚轮下方报「BOTTOM OVERFLOWED BY 1.00 PIXELS」——
            // 滚轮列 = 标签（`12 × 1.04 × 1.5 ≈ 18.7`）+ 7 + 210 ≈ 235.7，而这里只给了
            // 235。放到 **240**（下方还有 9.36 的空档，预览条在 307），滚轮位置不动，
            // 只是把列底那点不足的余量补上。
            Positioned(
              left: 20,
              right: 20,
              top: 62.64,
              height: 240,
              child: Row(
                children: [
                  _wheel(
                    key: const ValueKey('new-user-birth-year-wheel'),
                    label: messages.yearWheelLabel,
                    controller: _picker.yearController,
                    itemCount: 31,
                    selectedIndex: _picker.now.year - _picker.year,
                    itemLabel: (index) =>
                        messages.yearOption(_picker.now.year - index),
                    onSelectedItemChanged: _selectYear,
                  ),
                  const SizedBox(width: 10),
                  _wheel(
                    key: const ValueKey('new-user-birth-month-wheel'),
                    label: messages.monthWheelLabel,
                    controller: _picker.monthController,
                    itemCount: _picker.monthLimit,
                    selectedIndex: _picker.month - 1,
                    itemLabel: (index) => messages.monthOption(index + 1),
                    onSelectedItemChanged: (index) =>
                        setState(() => _picker.selectMonth(index)),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              top: 307,
              height: 38,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0EB),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: Text(
                    messages.currentAgeLabel(
                      petAgeText(
                        _picker.selected,
                        widget.currentDate,
                        messages.language,
                      ),
                    ),
                    key: const ValueKey('new-user-birth-age-preview'),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF8A5A50),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              // 2026-11-23 用户口径（逐字）：「确定按钮离当前年龄太近了」——按钮顶边
              // 355 → **363**：与「当前年龄」那条（底边 345）的间距 10 → **18dp**；
              // 弹层总高 430 不变，按钮底边 409、下面仍留 21dp（再往下是安全区）。
              top: 363,
              height: 46,
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户
              // 口径 2026-10-15）：几何沿用原值（可见高 46dp、字号 13 / 白字 w800），
              // 圆角并入规范的 [PetRadius.control]；原实现是裸 `GestureDetector`
              // （没有按压缩放），故 `feedback: none` 保留手感。
              child: PetPrimaryActionButton(
                key: const ValueKey('new-user-birth-confirm'),
                label: messages.confirmAction,
                onTap: () => widget.onSelected(_picker.selected),
                height: 46,
                fontSize: PetTextSize.label,
                feedback: PetPressFeedback.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 「体重」选择弹层（创建宠物档案页）：自绘遮罩 + 共享面板 [PetWeightPickerPanel]。
///
/// 用户口径 2026-10-23：「点击体重底部弹出弹窗里面是上下滑动选择体重」；面板与「我的」
/// 宠物详情页的体重弹层**是同一份实现**（档位、滚轮、标题、按钮全一样），这里只负责套上
/// 建档页这套自绘遮罩（点击遮罩关闭）。
class NewUserWeightPickerOverlay extends StatelessWidget {
  const NewUserWeightPickerOverlay({
    required this.messages,
    required this.safeBottom,
    required this.selectedKg,
    required this.onClose,
    required this.onSelected,
    super.key,
  });

  final FirstUseMessageCatalog messages;
  final double safeBottom;

  /// 已选的体重（`null` = 还没选 → 滚轮停在共享默认档 5.0 kg。
  /// 创建档案页不预填（用户口径 2026-10-23：「不要默认选择体重为 10kg」）；
  /// 「我的」宠物详情页会先填当前体重 / 物种默认值）。
  final double? selectedKg;
  final VoidCallback onClose;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    return _PickerScrim(
      onClose: onClose,
      child: PetWeightPickerPanel(
        panelKey: const ValueKey('new-user-weight-picker'),
        closeKey: const ValueKey('new-user-weight-close'),
        confirmKey: const ValueKey('new-user-weight-confirm'),
        selectedKg: selectedKg,
        safeBottom: safeBottom,
        title: messages.petWeightPickerTitle,
        confirmLabel: messages.confirmAction,
        closeSemanticLabel: messages.closeSemantic,
        onClose: onClose,
        onConfirmed: onSelected,
      ),
    );
  }
}

/// 「年龄阶段」选择弹层（**旧入口**）。
///
/// 用户口径 2026-12-02：档案页的年龄阶段只读、只反映识别结果，不再提供手改入口；
/// 这个组件保留只为既有预览 / 测试调用点继续编译，生产流程不会再打开它。
///
/// 选项的**值**就是服务端下发的中文原文（`年幼` / `成年`），展示名走本地化映射
/// （`FirstUseMessageCatalog.petAgeStageLabel`），查不到就原样显示中文。当前值不在
/// 已知档位里时（服务端未来新增档位）把它自身补成第一个选项：不丢值、不崩、也不断言。
class NewUserAgeStagePickerOverlay extends StatelessWidget {
  const NewUserAgeStagePickerOverlay({
    required this.messages,
    required this.safeBottom,
    required this.selected,
    required this.onClose,
    required this.onSelected,
    super.key,
  });

  final FirstUseMessageCatalog messages;
  final double safeBottom;
  final String? selected;
  final VoidCallback onClose;
  final ValueChanged<String> onSelected;

  List<String> get _options {
    final current = selected?.trim() ?? '';
    final known = messages.petAgeStageOptions;
    if (current.isEmpty || known.contains(current)) return known;
    return <String>[current, ...known];
  }

  @override
  Widget build(BuildContext context) {
    return _PickerScrim(
      onClose: onClose,
      child: PetBottomSheetSurface(
        key: const ValueKey('new-user-age-stage-picker'),
        padding: EdgeInsets.fromLTRB(20, 16, 20, 14 + safeBottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 标题行：居中标题 + **右上角叉号**（与出生年月弹层同一枚共享关闭钮
            // [PrototypeDialogCloseButton]）。
            //
            // 用户口径 2026-10-12：整行那枚底部「取消」按钮下线 —— 弹层的关闭语义
            // 交回右上角叉号（点遮罩仍可关闭），底部队列只留选项本身。
            SizedBox(
              height: 44,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    // 44 高阶里居中；24.64 是 `17 × 1.45` 的旧口径，1.04 缩放后
                    // 行高约 26.5，这里收到 27 免得标题被盒沿压住。
                    top: (44 - 27) / 2,
                    height: 27,
                    child: Center(
                      child: Text(
                        messages.petAgeStagePickerTitle,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.section,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    // 关闭键右缘贴内容留白（容器左右各 20dp），与标题垂直居中；
                    // 与出生年月 / 体重弹层同一落点。
                    right: 0,
                    child: PrototypeDialogCloseButton(
                      key: const ValueKey('new-user-age-stage-close'),
                      semanticLabel: messages.closeSemantic,
                      onPressed: onClose,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // 选项行：**左边档位名、右边勾选标记**（用户同一条口径）。
            for (final option in _options) ...[
              _AgeStageOptionRow(
                key: ValueKey('new-user-age-stage-option-$option'),
                label: messages.petAgeStageLabel(option),
                selected: option == selected,
                onTap: () => onSelected(option),
              ),
              if (option != _options.last) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

/// 年龄阶段弹层的一行：左侧档位名（左对齐）+ 右侧勾选标记。
///
/// 与弹层外的 [NewUserSheetAction]（整行居中文字的胶囊）分开实现：这一行要的是
/// 「左边选项、右边勾选」的单选列表形态（用户 2026-10-12 口径）。行高与圆角仍与
/// 弹层内其它行一致（53 / 16），触控区不缩小。
///
/// 2026-11-23 用户口径（逐字）：「选择年龄阶段的弹窗里面不要选中的红色背景，就是有
/// 勾选图标就好了，没有选中就不要有那个灰色与圆圈」——选中态不再铺极浅珊瑚底，
/// **只留右侧那枚实心勾**；未选中不再画灰色空心圈（连它前面那 10dp 间距一起去掉）。
class _AgeStageOptionRow extends StatelessWidget {
  const _AgeStageOptionRow({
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 53,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(color: Colors.transparent),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.left,
                  textScaler: PetType.fixedTextScaler,
                  // 2026-11-23 口径（与 dev_1.3.9 一致）：选中项文字转正文墨色并加粗，
                  // 未选中仍是原来的深暖墨 + 常规字重——选中态不铺底色，只靠右侧实心勾
                  // 与这档字色/字重表达。
                  style: TextStyle(
                    color: selected ? PetColors.text : const Color(0xFF111827),
                    fontSize: PetTextSize.cardTitle,
                    height: PetTextHeight.body,
                    fontWeight: selected
                        ? PetTextWeight.heavy
                        : PetTextWeight.medium,
                  ),
                ),
              ),
              // 未选中：整行只有档位名，没有灰圈也没有占位；
              // 选中：右侧一枚珊瑚实心勾（不再垫底色）。
              if (selected) ...[
                const SizedBox(width: 10),
                const ComicIcon(
                  LucideIcons.circleCheck,
                  size: 22,
                  color: PetColors.coralDeep,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerScrim extends StatelessWidget {
  const _PickerScrim({required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: const ColoredBox(color: Color(0x4D111827)),
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: child),
        ],
      ),
    );
  }
}

class NewUserSheetAction extends StatelessWidget {
  const NewUserSheetAction({
    required this.label,
    required this.onTap,
    this.muted = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 53,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: muted ? const Color(0xFFF0EBE7) : const Color(0xFFFFF0ED),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              color: muted ? const Color(0xFF4B5563) : PetColors.text,
              fontSize: PetTextSize.cardTitle,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}
