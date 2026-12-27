import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../first_use/first_use_models.dart';
import '../theme/pet_tokens.dart';

/// 年月选择滚轮原语：统一 `ListWheelScrollView` 配置，样式参数化。
///
/// 除触摸外，还支持鼠标拖拽（桌面/Web 下 Flutter 默认
/// `ScrollBehavior.dragDevices` 不含 mouse）和点击某一项直接选中。
/// 传入 [selectedIndex] 时把选中态传给 [itemBuilder]；[showHighlight] 为
/// true 时再绘制居中的暖色选中条。选中项变化时播放系统点击音与选择触感
/// （iOS 时间选择器式「咔哒」反馈）。
class PetListWheel extends StatelessWidget {
  const PetListWheel({
    super.key,
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    required this.onSelectedItemChanged,
    this.selectedIndex,
    this.itemExtent = 42,
    this.diameterRatio = 1.8,
    this.perspective = 0.003,
    this.highlightInset = 6,
    this.showHighlight = true,
  });

  final FixedExtentScrollController controller;
  final int itemCount;
  final Widget Function(BuildContext context, int index, bool isSelected)
  itemBuilder;
  final ValueChanged<int> onSelectedItemChanged;
  final int? selectedIndex;
  final double itemExtent;
  final double diameterRatio;
  final double perspective;

  /// 选中高亮条左右各缩进多少（0 = 贴满滚轮宽度）。
  ///
  /// 用户口径 2026-10-23：「选择框的左右还被挡住了一些」——体重弹窗传 0，
  /// 让选中框与滚轮同宽；年月滚轮沿用 6dp 的既有观感。
  final double highlightInset;

  /// 是否绘制居中的选中高亮条；默认绘制，纯文字放大的日期滚轮可关闭。
  final bool showHighlight;

  void _selectItem(BuildContext context, int index) {
    if (!controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToItem(index);
    } else {
      unawaited(
        controller.animateToItem(
          index,
          duration: PetMotion.normal,
          curve: Curves.easeOut,
        ),
      );
    }
    // 不手动触发 onSelectedItemChanged：滚动到位后由滚轮选中回调
    // 自然触发（含音效），避免同一项重复反馈。
  }

  void _handleSelectedItemChanged(int index) {
    onSelectedItemChanged(index);
    unawaited(SystemSound.play(SystemSoundType.click));
    unawaited(HapticFeedback.selectionClick());
  }

  @override
  Widget build(BuildContext context) {
    final baseBehavior = ScrollConfiguration.of(context);
    final behavior = baseBehavior.copyWith(
      dragDevices: {...baseBehavior.dragDevices, PointerDeviceKind.mouse},
    );
    final hasHighlight = selectedIndex != null && showHighlight;
    return ScrollConfiguration(
      behavior: behavior,
      child: Stack(
        children: [
          Positioned.fill(
            child: ListWheelScrollView.useDelegate(
              controller: controller,
              itemExtent: itemExtent,
              physics: const FixedExtentScrollPhysics(),
              diameterRatio: diameterRatio,
              perspective: perspective,
              onSelectedItemChanged: _handleSelectedItemChanged,
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: itemCount,
                builder: (context, index) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _selectItem(context, index),
                  child: itemBuilder(context, index, selectedIndex == index),
                ),
              ),
            ),
          ),
          if (hasHighlight)
            Positioned(
              left: highlightInset,
              right: highlightInset,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    key: const ValueKey('pet-wheel-highlight'),
                    height: itemExtent,
                    decoration: BoxDecoration(
                      color: PetColors.pickerHighlightFill,
                      borderRadius: BorderRadius.circular(10),
                      // 以前只画上下两条边（左右靠半透明填充，几乎看不见），选中框左右
                      // 看起来像被裁掉一截（用户口径 2026-10-23：「整个一行的框，左右
                      // 没有显示全」）；改成完整四周描边。
                      border: Border.all(
                        color: PetColors.pickerHighlightBorder,
                      ),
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

/// 年月选择共享状态：持有年/月、滚轮控制器与边界逻辑。
///
/// 我的页与新用户流程的年月选择器复用同一状态机，避免各自维护
/// 年份上限、月份上限和滚轮初始位置。
final class PetBirthMonthPicker {
  PetBirthMonthPicker({required this.now, required PetBirthMonth initial}) {
    final minimumYear = now.year - 30;
    year = initial.year.clamp(minimumYear, now.year);
    final maxMonth = year == now.year ? now.month : 12;
    month = initial.month.clamp(1, maxMonth);
    yearController = FixedExtentScrollController(initialItem: now.year - year);
    monthController = FixedExtentScrollController(initialItem: month - 1);
  }

  final DateTime now;
  late int year;
  late int month;
  late final FixedExtentScrollController yearController;
  late final FixedExtentScrollController monthController;

  int get monthLimit => year == now.year ? now.month : 12;

  PetBirthMonth get selected => PetBirthMonth(year, month);

  void selectYear(int index) {
    final nextYear = now.year - index;
    final limit = nextYear == now.year ? now.month : 12;
    year = nextYear;
    month = month.clamp(1, limit);
  }

  void selectMonth(int index) {
    month = index + 1;
  }

  void dispose() {
    yearController.dispose();
    monthController.dispose();
  }
}
