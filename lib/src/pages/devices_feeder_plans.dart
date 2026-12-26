// 喂食计划选择器与计划卡片。

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../device/device_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_segment_tabs.dart';
import 'devices_common.dart';
import 'devices_feeder_types.dart';

import '../theme/pet_typography.dart';

class FeederWeekSelector extends StatelessWidget {
  const FeederWeekSelector({
    super.key,
    required this.selectedDay,
    required this.onSelected,
    this.language = AppLanguage.chinese,
  });

  final String selectedDay;
  final ValueChanged<String> onSelected;

  /// 星期标签语言；缺省中文，不传时输出与改造前逐字一致。
  /// `day.id` 是值（计划落库的星期 id），任何语言下都不变。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    // 2026-11-17 用户口径（逐字）：「喂食计划页面周一到周日的这个 tab 分签有问题，
    // 他需要和整个 App 的分签的 UI 的规范保持一致」——原先这里是一排纯文字 +
    // 珊瑚下划线（2026-11-10 曾按「不要框，就下划线」临时改过），和 App 其它分签的
    // 「轨道 + 实心珊瑚选中片」不是同一套。现整条换成全 App 唯一的分段控件
    // [PetSegmentTabs]，并沿用设备族喂食记录 / 如厕记录 / 任务中心那套
    // `taskCenterSkin`（白轨道 + 浅薄荷描边 + 3D 珊瑚底座），七档等宽、高度 44。
    // 档值仍回传 `day.id`，切换只改选中日，不改计划数据。
    return PetSegmentTabs<String>.taskCenterSkin(
      value: selectedDay,
      height: 44,
      tabs: [
        for (final day in feederWeekDaysFor(language)) (day.id, day.label),
      ],
      onChanged: onSelected,
    );
  }
}

/// 计划卡片：整张卡片就是一个编辑入口（带按压反馈），右侧只留启用开关；
/// 左滑露出红底「删除」，松手弹二次确认。
///
/// 交互口径（用户反馈「删除藏在编辑页里、信息与开关之间那颗铅笔按钮位置奇怪」后定稿）：
/// - 点卡片任意空白处 = 编辑（不再在信息与开关之间塞一颗 40×40 铅笔按钮，
///   原来的小方块既像独立按钮又和开关抢视线）；
/// - 左滑 = 删除（红底 + 白字，松手弹确认弹窗，取消 / 失败滑回原位）；
/// - 编辑页底部原有的「删除计划」保留：只读成员与不习惯左滑的用户仍有同语义入口。
///
/// 卡片右端**不放任何图标**：整张卡片本身就是按钮（按压有反馈），而尾部每多一枚
/// 指示都要吃文案宽度——出图实测 320 宽度下，尾部加一枚 12dp chevron（连两侧间距
/// 32dp）就会把「01 仓 · 约 50 g」挤成两行、把「晚餐 · 10 份」挤成省略号；
/// 改前那套尾部（40dp 铅笔 + 两侧间距）比现在还宽，同档只能更糟。
/// 两个手势都由页头提示行写明（见 `feederPlanIntroWithGestures`）。
class FeederPlanCard extends StatelessWidget {
  const FeederPlanCard({
    super.key,
    required this.plan,
    required this.dayLabel,
    required this.onEdit,
    required this.onToggle,
    this.onDelete,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final FeederPlan plan;
  final String dayLabel;
  final VoidCallback onEdit;
  final VoidCallback onToggle;

  /// 左滑删除回调：返回这条计划**是否真的被移除**（用户取消确认、删除失败或
  /// 只读成员时为 false，卡片滑回原位）。为空时卡片不接管横向手势。
  final Future<bool> Function()? onDelete;

  /// 设备词表；缺省中文目录，不传时输出与改造前逐字一致。
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final card = DeviceTapTarget(
      onTap: onEdit,
      semanticLabel: messages.feederPlanCardSemantics(dayLabel, plan.title),
      color: const Color(0xFFFFFFFF),
      pressedColor: const Color(0xFFFFF4EE),
      borderRadius: 17,
      border: Border.all(color: const Color(0xFFE5E7EB)),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: Text(
                plan.time,
                maxLines: 1,
                softWrap: false,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B403B),
                  fontSize: PetTextSize.pageTitle,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.feederPlanSummary(plan.title, plan.portions),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    messages.feederPlanAmount(plan.portions * 5),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF948179),
                      fontSize: PetTextSize.caption,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            DevicePrototypeSwitch(
              value: plan.enabled,
              onChanged: (_) => onToggle(),
            ),
          ],
        ),
      ),
    );
    final onDelete = this.onDelete;
    if (onDelete == null) return card;
    return ClipRRect(
      // 左滑时卡片会滑出自己在列表里的格子：裁到卡片自己的圆角矩形内，
      // 否则它会盖到「周几计划」那块面板的圆角外面（出图 390@ts1.0 抓到）。
      borderRadius: BorderRadius.circular(14),
      child: Dismissible(
        key: ValueKey('feeder-plan-${plan.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => onDelete(),
        background: _FeederPlanDeleteAction(
          label: messages.planSwipeDeleteLabel,
        ),
        child: card,
      ),
    );
  }
}

/// 左滑露出的删除动作面：与卡片同圆角同高，内容贴右对齐——卡片往左让开多少就露出多少。
class _FeederPlanDeleteAction extends StatelessWidget {
  const _FeederPlanDeleteAction({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    // 危险档面片（扁平口径）：浅危险底 + 发丝危险描边 + 危险墨，零落影。
    // 圆角 17 与卡片一致、贴右对齐的内边距 18 未动。
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetFlatButtons.dangerFace,
        border: Border.all(
          color: PetFlatButtons.dangerBorder,
          width: PetFlatButtons.borderWidth,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ComicIcon(
                LucideIcons.trash2,
                size: 18,
                color: PetFlatButtons.dangerInk,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetFlatButtons.dangerInk,
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FeederEditorDays extends StatelessWidget {
  const FeederEditorDays({
    super.key,
    required this.selectedDays,
    required this.onToggle,
    this.language = AppLanguage.chinese,
  });

  final Set<String> selectedDays;
  final ValueChanged<String> onToggle;

  /// 星期标签语言；缺省中文，不传时输出与改造前逐字一致。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    // 2026-11-17 用户口径（逐字）：「新增喂食计划的页面，执行日期，其实也应该有个白底，
    // 这样统一点，然后才有多选的效果」——原来这一行七个星期按钮直接坐在页面暖色背景上，
    // 只有选中项才有浅珊瑚底 + 珊瑚框，未选中是裸文字，读起来既不像一个表单字段，也看不出
    // 「可以多选」。2026-11-17 当时整行包进与计划名称 / 执行时间 / 喂食份数同档的
    // **白底输入框**：纯白实心、15 圆角、`#EADED7` 发丝描边（几何取
    // `deviceInputDecoration` 那一套），行内留 6dp 内边距，选中片压在白色轨道上才有
    // 「多选标签」的对比。
    //
    // 2026-11-18 用户口径（逐字）：「新增喂食计划页面，填写内容的地方，整体用一个模块
    // 卡片，里面去分」——四个字段收进同一张白卡后，这一行不再自己套白底 + 描边，改成
    // 卡内统一嵌入底（[PetColors.deviceFormFieldFill]）+ 12 圆角；行高 58 → 54
    // （内缩 5 后每个星期片仍有 44 高，不低于触控下限），七片在 320 窄屏下仍并排放下。
    return Container(
      key: const ValueKey('feeder-plan-days'),
      height: 54,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: PetColors.deviceFormFieldFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final day in feederWeekDaysFor(language))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1.5),
                child: FeederEditorDayButton(
                  label: day.label,
                  selected: selectedDays.contains(day.id),
                  onTap: () => onToggle(day.id),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FeederEditorDayButton extends StatelessWidget {
  const FeederEditorDayButton({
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
      // 2026-11-17 用户口径（逐字）：「新增喂食计划页面，执行日期，选中只需要一个选中框
      // 就好了，那个勾勾不需要」——上一版给选中项补的右上角珊瑚圆形对勾整颗下线，选中态
      // 只留「浅珊瑚底（[PetColors.coralSoft]）+ 2dp 珊瑚框」这一个框。框仍是 2dp / 珊瑚色
      // （此前用户明确要求「框要粗一点」「框颜色不能太浅」），文字仍是正文黑（「算了，不要
      // 红色」），不找回下划线（「只要框选就好了」）。
      color: selected ? PetColors.coralSoft : Colors.transparent,
      pressedColor: PetColors.peach,
      // 圆角 14 → **11**：选中片嵌在外层 15 圆角的白底框里（内缩 6dp），内外圆角差一档
      // （15 - 6 ≈ 9~11）才不会出现「框里套一个过圆的胶囊」。
      // 2026-11-18 收进模块卡后，外层轨道改成 12 圆角 / 内缩 5，选中片圆角跟着收到 **9**
      // （12 - 5 ≈ 7~9），保持「内片比外框小一档」的同一条关系。
      borderRadius: 9,
      border: selected ? Border.all(color: PetColors.coral, width: 2) : null,
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          textScaler: deviceTextScaler,
          // 2026-11-10 用户口径（逐字）：「每个切换的文字比较小」——字号 12 → **14**
          // （7 项等分，320 窄屏卡内每项仍约 32dp 宽，「周一」两字 14 号放得下）。
          style: const TextStyle(
            // 2026-11-13 用户口径（逐字）：「算了，不要红色」——选中项文字仍用正文黑。
            color: PetColors.text,
            fontSize: PetTextSize.body,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}
