import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'pet_action_button.dart';
import 'pet_bottom_sheet_surface.dart';
import 'pet_chevron.dart';
import 'prototype_dialog_close_button.dart';

import '../theme/pet_typography.dart';

/// 日历网格的公共计算：当月天数、周日开头的月首前导空白、同日判断。
int calendarDaysInMonth(int year, int month) =>
    DateTime(year, month + 1, 0).day;

int calendarLeadingBlanks(int year, int month) =>
    DateTime(year, month, 1).weekday % 7;

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// 全项目统一的底部日历弹层组件（快乐时光右上角日历同款）。
///
/// 高保真还原原型 `memory-sheet.diary-calendar-sheet`：底部面板、
/// 「选择日期」标题、月份切换、星期栏、40px 高日期格；
/// 今天只把数字染成主色（2026-11-23 起：不铺浅珊瑚底、也不画描边），
/// 选中日期主色填充并带深红描边。
///
/// [overlay] 为 true 时（快乐时光 / 宠物日记等页内浮层）自带全屏遮罩，
/// 面板由 [Align] 贴底；为 false 时只渲染面板本体（底部对齐、无遮罩），
/// 供 `showModalBottomSheet` / `showInstantScrimBottomSheet` 等既有弹层容器使用，
/// 外部点击关闭等交互不变。**走底部弹层的调用方必须传 `overlay: false`**：
/// 弹层容器自己已经提供遮罩，若此处再叠一层整屏 [Material] 遮罩，那层遮罩会
/// 作为弹层内容跟着面板一起从下往上滑入（用户口径 2026-10-13）。
///
/// 面板内容高度固定（标题/月份切换/星期栏/6 行日期格 ≈ 400+dp）。手机横屏
/// 等可用高度不足时，面板内部整体可纵向滚动，避免 RenderFlex 溢出；
/// 高度充足时滚动范围为 0，面板尺寸与竖屏既有版本一致。
///
/// 视觉差异（左侧附加按钮、加载/重试、日期格圆点/锁定/禁用态）通过参数传入，
/// 避免各页面逐份复制；标题行右侧关闭钮统一为共享的
/// [PrototypeDialogCloseButton]，不再逐页自备图标。
class PetCalendarSheet extends StatelessWidget {
  const PetCalendarSheet({
    super.key,
    required this.keyPrefix,
    required this.year,
    required this.month,
    required this.title,
    this.titleColor,
    this.subtitle,
    required this.monthTitle,
    required this.weekdays,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onClose,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.dayCellBuilder,
    this.leading,
    this.closeSemanticLabel,
    this.overlay = true,
    this.loading = false,
    this.legend,
    this.failureLabel,
    this.onRetry,
    this.confirmLabel,
    this.onConfirm,
  });

  /// 用于生成各 ValueKey 的前缀，如 `happy-time` / `device`。
  final String keyPrefix;
  final int year;
  final int month;
  final String title;

  /// 标题文字颜色；不传时沿用全族默认的暖墨色（`#65564F`）。
  ///
  /// 只给「标题要按页面口径换色」的调用换档（快乐时光：用户 2026-11-12 口径
  /// 「选择日期弹窗的标题应该是黑色的」），其余页面的标题色不受影响。
  final Color? titleColor;

  /// 标题下方的补充说明，用于解释所选日期代表的业务含义。
  final String? subtitle;
  final String monthTitle;
  final List<String> weekdays;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onClose;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  /// 构建日期格；只对当月自然日调用。
  final Widget Function(BuildContext context, DateTime date) dayCellBuilder;

  /// 标题行左侧 44 宽槽位；为 null 时空置。
  final Widget? leading;

  /// 标题行右侧关闭钮的读屏文案；为空时用共享关闭钮的通用「关闭」
  /// （`CommonMessageCatalog`），调用方有自己目录文案时按语言传入。
  final String? closeSemanticLabel;

  /// 是否自带全屏遮罩并贴底展示（页内浮层用）；false 时仅渲染面板本体，
  /// 由调用方的底部弹层（遮罩 / 点击外部关闭）负责呈现。
  final bool overlay;

  /// 月份数据加载中：月份标题右侧展示小加载圈。
  final bool loading;

  /// 日期格下方的一行图例（如护理日历的「已记录 ● 洗澡 ● 梳毛」）：解释日期格
  /// 底部的圆点代表什么。为 null 时**不渲染**，既有调用方的面板高度与几何完全不变。
  final Widget? legend;

  /// 月份数据加载失败提示文案；非空时与 [onRetry] 一起在日期格下方
  /// 展示可点击的重试行。
  final String? failureLabel;
  final VoidCallback? onRetry;

  /// 面板底部的确认按钮文案；为 null 时**不渲染**（既有调用方的面板高度、
  /// 点选即回传的行为完全不变）。
  ///
  /// 传入后本弹层改为「点日期只改选中态、按它才提交」的两步交互——护理详情
  /// 的手动记录需要这层确认（用户口径 2026-10-14：日历只选日期，另给一颗确认
  /// 按钮），日期格由调用方决定点击后做什么。
  final String? confirmLabel;

  /// 确认按钮回调；[confirmLabel] 非空时为 null 即渲染禁用态。
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final panel = _buildPanel(context);
    if (!overlay) {
      return Align(
        key: ValueKey('$keyPrefix-calendar'),
        alignment: Alignment.bottomCenter,
        heightFactor: 1.0,
        child: panel,
      );
    }
    return Material(
      key: ValueKey('$keyPrefix-calendar'),
      color: const Color(0xB8302723),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: GestureDetector(
          key: ValueKey('$keyPrefix-calendar-panel'),
          behavior: HitTestBehavior.translucent,
          onTap: () {},
          child: panel,
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final daysInMonth = calendarDaysInMonth(year, month);
    final leadingBlanks = calendarLeadingBlanks(year, month);

    return PetBottomSheetSurface(
      constraints: const BoxConstraints(maxWidth: 600),
      padding: EdgeInsets.fromLTRB(18, 16, 18, 20 + bottom),
      // 面板内容整体可滚动：横屏/矮视口可用高度不足时内容纵向滚动，
      // 避免固定高度内容撑出视口产生 RenderFlex 溢出；高度充足时
      // 滚动范围为 0，不产生滚动条或偏移，竖屏视觉与交互不变。
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                leading ?? const SizedBox(width: 44),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: titleColor ?? const Color(0xFF4B5563),
                      fontSize: PetTextSize.section,
                      fontWeight: PetTextWeight.heavy,
                      height: PetTextHeight.title,
                    ),
                  ),
                ),
                // 关闭钮用全 App 唯一的共享关闭钮（透明底 + 自绘叉 + 按压缩放）：
                // 仍是 40×40 槽位，标题行几何与既有版本逐像素不变（AGENTS §56/§60）。
                PrototypeDialogCloseButton(
                  key: ValueKey('$keyPrefix-calendar-close'),
                  semanticLabel: closeSemanticLabel,
                  onPressed: onClose,
                ),
              ],
            ),
            if (subtitle case final value?) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 44),
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.medium,
                    height: PetTextHeight.title,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 7),
            Row(
              children: [
                _CalendarMonthNavButton(
                  key: ValueKey('$keyPrefix-calendar-prev'),
                  direction: PetChevronDirection.left,
                  enabled: canGoPrevious,
                  onTap: onPreviousMonth,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        monthTitle,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: PetTextSize.body,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                      if (loading) ...[
                        const SizedBox(width: 8),
                        const SizedBox.square(
                          dimension: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: Color(0xFF4397F7),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _CalendarMonthNavButton(
                  key: ValueKey('$keyPrefix-calendar-next'),
                  direction: PetChevronDirection.right,
                  enabled: canGoNext,
                  onTap: onNextMonth,
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                for (final label in weekdays)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: PetTextSize.micro,
                        fontWeight: PetTextWeight.heavy,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
                mainAxisExtent: 40,
              ),
              itemCount: 42,
              itemBuilder: (context, index) {
                final day = index - leadingBlanks + 1;
                if (day < 1 || day > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date = DateTime(year, month, day);
                return KeyedSubtree(
                  key: ValueKey('$keyPrefix-calendar-day-$year-$month-$day'),
                  child: dayCellBuilder(context, date),
                );
              },
            ),
            if (legend case final value?) ...[
              const SizedBox(height: PetSpacing.s1),
              value,
            ],
            if (failureLabel != null && onRetry != null) ...[
              const SizedBox(height: 6),
              GestureDetector(
                key: ValueKey('$keyPrefix-calendar-retry'),
                behavior: HitTestBehavior.opaque,
                onTap: onRetry,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    failureLabel!,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF4397F7),
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
            // 两步交互的确认按钮（显式传入才渲染）：几何沿用全 App 唯一的主行动
            // 胶囊（46dp / control 圆角 / compactButton 字号），不新增尺寸口径。
            if (confirmLabel case final label?) ...[
              const SizedBox(height: PetSpacing.s4),
              SizedBox(
                width: double.infinity,
                child: PetPrimaryActionButton(
                  key: ValueKey('$keyPrefix-calendar-confirm'),
                  label: label,
                  onTap: onConfirm,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CalendarMonthNavButton extends StatelessWidget {
  const _CalendarMonthNavButton({
    required this.direction,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final PetChevronDirection direction;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: 44,
        height: 40,
        child: Center(
          // 翻月箭头是共享的 [PetChevron]（原来是「‹ / ›」字形，墨迹同样偏低）；
          // 44×40 触控区与启用/禁用配色逐项不变。
          child: PetChevron(
            direction: direction,
            color: enabled ? const Color(0xFF4B5563) : const Color(0xFFD4CAC5),
          ),
        ),
      ),
    );
  }
}

/// 标准日期格：选中填充主色并带深红描边、今天**只染红字**（不铺浅珊瑚底、不画描边）、
/// 可选底部圆点、锁定角标与禁用态。
class PetCalendarDayCell extends StatelessWidget {
  const PetCalendarDayCell({
    super.key,
    required this.date,
    required this.selected,
    required this.today,
    required this.label,
    required this.onTap,
    this.hasPosts = false,
    this.dotColors = const <Color>[],
    this.hideDotsWhenSelected = false,
    this.locked = false,
    this.disabled = false,
    this.textScaler = TextScaler.noScaling,
  });

  final DateTime date;
  final bool selected;
  final bool today;

  /// 是否有动态/记录：渲染一枚主色底部圆点（选中时反白）。
  final bool hasPosts;

  /// 追加的底部圆点颜色（如回看页录像点 + 事件点）；圆点 4×4、间距 2。
  final List<Color> dotColors;

  /// 选中时是否隐藏全部圆点（默认显示并反白）。
  final bool hideDotsWhenSelected;

  /// 历史锁定态：文字变锁定棕并在右上角展示小锁图标（仍可点击，
  /// 由调用方决定点击后的提示）。
  final bool locked;

  /// 不可选：置灰且不可点击。
  final bool disabled;

  /// 无障碍标签（如「8月19日」「4日，历史轨迹未开通」）。
  final String label;
  final VoidCallback? onTap;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context) {
    // 手机日历的三档口径：今天、选中、有记录。
    // * 今天（未选中、不可点时为否）：**只把数字染成主色**——用户口径 2026-11-23
    //   （逐字）「所有的日期选择器，今天的日期显示红色就好了，不要再带一个浅红色的
    //   卡片背景」。此前是「浅珊瑚填充 + 珊瑚描边」，再往前只有描边；两版都会在日期
    //   格里多出一块色卡，和选中日的实心珊瑚抢层级，现在一律下线（不铺底色、不画描边）。
    // * 选中：实心珊瑚 + 深珊瑚描边 + 白字（保持不变）。
    // * 有记录：底部圆点（选中时反白）。
    final todayInk = today && !selected && !disabled;
    final foreground = selected
        ? Colors.white
        : disabled
        ? const Color(0xFFD4CAC5)
        : todayInk
        ? const Color(0xFF4397F7)
        : locked
        ? const Color(0xFF4B5563)
        : const Color(0xFF4B5563);
    final dotList = <Color>[
      if (hasPosts) const Color(0xFF4397F7),
      ...dotColors,
    ];
    final showDots = dotList.isNotEmpty && !(hideDotsWhenSelected && selected);
    return Semantics(
      button: true,
      selected: selected,
      enabled: !disabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: disabled ? null : onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            // 只有选中态铺实心底 + 深红描边；今天与普通日期都是透明面——
            // 今天的标识只剩数字颜色（见上一段 foreground）。
            color: selected ? const Color(0xFF4397F7) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(color: const Color(0xFF1978E4), width: 1)
                : null,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Text(
                  '${date.day}',
                  textScaler: textScaler,
                  style: TextStyle(
                    color: foreground,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              if (locked)
                const Positioned(
                  top: 5,
                  right: 5,
                  child: ComicIcon(
                    LucideIcons.lock,
                    size: 11,
                    color: Color(0xFFB39F95),
                  ),
                ),
              if (showDots)
                Positioned(
                  bottom: 4,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < dotList.length; i++) ...[
                        if (i > 0) const SizedBox(width: 2),
                        _PetCalendarDot(
                          color: selected ? Colors.white : dotList[i],
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetCalendarDot extends StatelessWidget {
  const _PetCalendarDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 4,
      height: 4,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
