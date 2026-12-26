// 猫砂盆清理计划页与编辑器。

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../config/app_config.dart';
import '../data/content_safety.dart';
import '../device/device_control_repository.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';
import 'devices_collar_pages.dart';
import 'devices_feeder_litter_providers.dart';
import 'devices_feeder_pages.dart';
import 'devices_litter_painters.dart';
import 'devices_litter_types.dart';
import 'devices_schedule_mapping.dart';
import 'devices_schedules_controller_notifier.dart';

import '../theme/pet_typography.dart';

class LitterCleaningPlanPage extends ConsumerStatefulWidget {
  const LitterCleaningPlanPage({
    super.key,
    required this.onBack,
    required this.onNotice,
    this.device,
  });

  final VoidCallback onBack;
  final ValueChanged<String> onNotice;

  /// 当前猫砂盆设备；原型/预览模式可能为空。
  final DeviceSummary? device;

  @override
  ConsumerState<LitterCleaningPlanPage> createState() =>
      LitterCleaningPlanPageState();
}

class LitterCleaningPlanPageState
    extends ConsumerState<LitterCleaningPlanPage> {
  late final TextEditingController _nameController;
  String _selectedDay = 'wed';
  String? _editingPlanId;
  Set<String> _editorDays = {'wed'};
  String _editorTime = '12:30';
  int _editorDelay = 5;

  /// 编辑态计划是否启用（云端保存时原样回传，避免开关被静默重置）。
  bool _editorEnabled = true;
  bool _showEditor = false;
  bool _showTimePicker = false;

  String get _deviceId => widget.device?.deviceId.trim() ?? '';

  /// 分享成员只能查看计划，新增/编辑/开关/删除入口先禁用。
  bool get _canControlDevice => widget.device?.isOwner ?? true;

  /// 清理计划的云端查询键；无真实设备时不查询，页面回退本地演示状态。
  DeviceScheduleQuery? get _scheduleQuery {
    final deviceId = _deviceId;
    if (deviceId.isEmpty) return null;
    return DeviceScheduleQuery(
      deviceId: deviceId,
      kind: DeviceScheduleKind.litterCleaning,
    );
  }

  /// 新建清理计划的**预填名**：可编辑输入框的默认值，用户所见即所存，
  /// 因此按语言给默认名（英文界面给 `Midday clean`），中文默认名逐字不变。
  ///
  /// 已有计划的 `plan.title` 是服务端 `schedule.name`（用户数据），不在此列。
  String get _newLitterPlanName =>
      ref.read(deviceMessagesProvider).language == AppLanguage.english
      ? 'Midday clean'
      : '午间清理';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _newLitterPlanName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final query = _scheduleQuery;
      if (query == null) return;
      ref.read(deviceSchedulesStateProvider(query).notifier).load();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// 星期表复用喂食计划的共享表（`id` 是计划落库的星期 id，属值；
  /// 只有 `label` 随语言变化），避免两处各维护一份中文星期表。
  List<({String id, String label})> get _weekDays =>
      feederWeekDaysFor(ref.read(deviceMessagesProvider).language);

  String get _selectedDayLabel =>
      _weekDays.firstWhere((day) => day.id == _selectedDay).label;

  void _openEditor([LitterCleaningPlan? plan]) {
    if (plan != null && !_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    setState(() {
      _editingPlanId = plan?.id;
      _editorDays = {...?plan?.days};
      if (_editorDays.isEmpty) _editorDays.add(_selectedDay);
      _editorTime = plan?.time ?? '12:30';
      _editorDelay = plan?.delay ?? 5;
      _editorEnabled = plan?.enabled ?? true;
      _nameController.text = plan?.title ?? _newLitterPlanName;
      _showEditor = true;
      _showTimePicker = false;
    });
  }

  void _closeEditor() {
    setState(() {
      _showEditor = false;
      _showTimePicker = false;
      _editingPlanId = null;
    });
  }

  /// 计划启用开关：云端计划没有独立开关接口，按同类型计划重新保存。
  Future<void> _togglePlan(LitterCleaningPlan plan) async {
    final query = _scheduleQuery;
    final schedulesState = query == null
        ? null
        : ref.read(deviceSchedulesStateProvider(query));
    if (query == null || schedulesState == null || !schedulesState.isLive) {
      ref.read(litterUiStateProvider.notifier).toggleCleaningPlan(plan.id);
      return;
    }
    if (!_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    DeviceSchedule? target;
    for (final schedule in schedulesState.schedules) {
      if (schedule.scheduleId == plan.id) {
        target = schedule;
        break;
      }
    }
    if (target == null) return;
    final failure = await ref
        .read(deviceSchedulesStateProvider(query).notifier)
        .setEnabled(target, enabled: !target.enabled);
    if (!mounted || failure == null) return;
    final message = ref
        .read(deviceMessagesProvider)
        .deviceScheduleFailureMessage(failure, saving: true);
    if (message.isNotEmpty) widget.onNotice(message);
  }

  /// 删除当前编辑中的计划：先确认，再按服务端响应刷新列表。
  Future<void> _deletePlan() async {
    final id = _editingPlanId;
    if (id == null) return;
    if (!_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    final title = _nameController.text.trim();
    final messages = ref.read(deviceMessagesProvider);
    final confirmed = await showFurballConfirmDialog(
      context,
      title: title.isEmpty
          ? messages.deleteUntitledPlanTitle
          : messages.deletePlanTitle(title),
      message: messages.litterDeletePlanHint,
      confirmLabel: messages.confirmDeleteLabel,
      danger: true,
    );
    if (!mounted || !confirmed) return;
    final query = _scheduleQuery;
    final schedulesState = query == null
        ? null
        : ref.read(deviceSchedulesStateProvider(query));
    if (query == null || schedulesState == null || !schedulesState.isLive) {
      ref.read(litterUiStateProvider.notifier).removeCleaningPlan(id);
      _closeEditor();
      widget.onNotice(
        title.isEmpty
            ? messages.litterPlanDeletedNotice
            : messages.planDeletedNotice(title),
      );
      return;
    }
    final failure = await ref
        .read(deviceSchedulesStateProvider(query).notifier)
        .delete(id);
    if (!mounted) return;
    if (failure != null) {
      final message = ref
          .read(deviceMessagesProvider)
          .deviceScheduleFailureMessage(failure, saving: true);
      if (message.isNotEmpty) widget.onNotice(message);
      return;
    }
    _closeEditor();
    widget.onNotice(
      title.isEmpty
          ? messages.litterPlanDeletedNotice
          : messages.planDeletedNotice(title),
    );
  }

  Future<void> _savePlan() async {
    final messages = ref.read(deviceMessagesProvider);
    final title = _nameController.text.trim();
    if (title.isEmpty) {
      widget.onNotice(messages.planNameRequiredNotice);
      return;
    }
    // 计划名称是公开展示的 UGC：命中内容安全词库时不保存（不发请求）。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(title)) {
      widget.onNotice(messages.planNameSensitive);
      return;
    }
    if (_editorDays.isEmpty) {
      widget.onNotice(messages.planDayRequiredNotice);
      return;
    }
    final clippedTitle = title.characters.take(10).toString();
    final query = _scheduleQuery;
    final schedulesState = query == null
        ? null
        : ref.read(deviceSchedulesStateProvider(query));
    if (query != null && schedulesState != null && schedulesState.isLive) {
      if (!_canControlDevice) {
        widget.onNotice(
          ref.read(deviceMessagesProvider).deviceControlOwnerOnly,
        );
        return;
      }
      // 编辑时原样复用列表返回的服务端 scheduleId，新增不本地生成 ID。
      final editingId = _editingPlanId;
      final draft = cleaningScheduleDraft(
        deviceId: query.deviceId,
        scheduleId: editingId ?? '',
        name: clippedTitle,
        dayIds: Set<String>.of(_editorDays),
        clock: _editorTime,
        delayMinutes: _editorDelay,
        enabled: _editorEnabled,
      );
      final failure = await ref
          .read(deviceSchedulesStateProvider(query).notifier)
          .save(draft);
      if (!mounted) return;
      if (failure != null) {
        final message = ref
            .read(deviceMessagesProvider)
            .deviceScheduleFailureMessage(failure, saving: true);
        if (message.isNotEmpty) widget.onNotice(message);
        return;
      }
      setState(() {
        if (!_editorDays.contains(_selectedDay)) {
          _selectedDay = _weekDays
              .firstWhere((day) => _editorDays.contains(day.id))
              .id;
        }
        _showEditor = false;
        _showTimePicker = false;
        _editingPlanId = null;
      });
      widget.onNotice(
        editingId == null
            ? messages.planSavedNotice(clippedTitle, _editorDays.length)
            : messages.planUpdatedNotice(clippedTitle),
      );
      return;
    }
    final editing = _editingPlanId == null
        ? null
        : ref
              .read(litterUiStateProvider)
              .cleaningPlans
              .cast<LitterCleaningPlan?>()
              .firstWhere(
                (plan) => plan?.id == _editingPlanId,
                orElse: () => null,
              );
    ref
        .read(litterUiStateProvider.notifier)
        .saveCleaningPlan(
          id: editing?.id,
          days: Set<String>.of(_editorDays),
          time: _editorTime,
          title: clippedTitle,
          delay: _editorDelay,
        );
    setState(() {
      if (!_editorDays.contains(_selectedDay)) {
        _selectedDay = _weekDays
            .firstWhere((day) => _editorDays.contains(day.id))
            .id;
      }
      _showEditor = false;
      _showTimePicker = false;
      _editingPlanId = null;
    });
    widget.onNotice(
      editing == null
          ? messages.planSavedNotice(clippedTitle, _editorDays.length)
          : messages.planUpdatedNotice(clippedTitle),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final localPlans = ref.watch(
      litterUiStateProvider.select((state) => state.cleaningPlans),
    );
    final scheduleQuery = _scheduleQuery;
    final schedulesState = scheduleQuery == null
        ? null
        : ref.watch(deviceSchedulesStateProvider(scheduleQuery));
    final cloudLive = schedulesState != null && schedulesState.isLive;
    final plans = cloudLive
        ? schedulesState.schedules
              .map(litterCleaningPlanOfSchedule)
              .toList(growable: false)
        : localPlans;
    String? planPlaceholder;
    VoidCallback? planRetry;
    if (cloudLive && schedulesState.schedules.isEmpty) {
      if (schedulesState.phase == DeviceSchedulesPhase.loading) {
        planPlaceholder = messages.plansLoadingLabel;
      } else if (schedulesState.phase == DeviceSchedulesPhase.error) {
        planPlaceholder = messages.plansLoadFailedLabel;
        planRetry = () {
          final query = _scheduleQuery;
          if (query == null) return;
          unawaited(
            ref.read(deviceSchedulesStateProvider(query).notifier).refresh(),
          );
        };
      }
    }
    return Stack(
      key: const ValueKey('litter-cleaning-plan-page'),
      children: [
        const Positioned.fill(child: PetAppBackground()),
        if (_showEditor)
          _buildEditor()
        else
          _buildPlans(plans, placeholder: planPlaceholder, onRetry: planRetry),
        if (_showTimePicker)
          Positioned.fill(
            child: _LitterTimePicker(
              initialTime: _editorTime,
              messages: messages,
              onCancel: () => setState(() => _showTimePicker = false),
              onConfirm: (time) => setState(() {
                _editorTime = time;
                _showTimePicker = false;
              }),
            ),
          ),
      ],
    );
  }

  Widget _buildPlans(
    List<LitterCleaningPlan> plans, {
    String? placeholder,
    VoidCallback? onRetry,
  }) {
    final messages = ref.watch(deviceMessagesProvider);
    final dayPlans =
        plans.where((plan) => plan.days.contains(_selectedDay)).toList()
          ..sort((first, second) => first.time.compareTo(second.time));
    final safeBottom = petFooterSafeBottom(context);
    return Stack(
      children: [
        Positioned(
          top: 58,
          right: 0,
          bottom: 80 + safeBottom,
          left: 0,
          child: ListView(
            key: const ValueKey('litter-cleaning-plan-scroll'),
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
            children: [
              const SizedBox(height: 6),
              Text(
                messages.litterPlanIntro,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
              const SizedBox(height: 19),
              _LitterWeekSelector(
                selectedDay: _selectedDay,
                language: messages.language,
                onSelected: (day) => setState(() => _selectedDay = day),
              ),
              const SizedBox(height: 14),
              _LitterSelectedDayPanel(
                dayLabel: _selectedDayLabel,
                plans: dayPlans,
                messages: messages,
                onEdit: _openEditor,
                onToggle: (plan) => unawaited(_togglePlan(plan)),
                placeholder: placeholder,
                onRetry: onRetry,
              ),
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          left: 0,
          child: CollarCareHeader(
            title: messages.litterPlansTitle,
            onBack: widget.onBack,
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          left: 0,
          child: _LitterBottomActionBar(
            safeBottom: safeBottom,
            label: messages.litterPlanAddLabel(_selectedDayLabel),
            // 分享成员只能查看计划：入口给统一提示，不靠接口 403 兜底。
            onTap: _canControlDevice
                ? _openEditor
                : () => widget.onNotice(messages.deviceControlOwnerOnly),
          ),
        ),
      ],
    );
  }

  Widget _buildEditor() {
    final messages = ref.watch(deviceMessagesProvider);
    final safeBottom = petFooterSafeBottom(context);
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Stack(
      key: const ValueKey('litter-cleaning-plan-editor'),
      children: [
        Positioned(
          top: 58,
          right: 0,
          bottom: 82 + safeBottom + keyboardBottom,
          left: 0,
          child: ListView(
            key: const ValueKey('litter-cleaning-plan-editor-scroll'),
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              Text(
                messages.litterPlanEditorHint,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
              const SizedBox(height: 18),
              FeederFieldLabel(messages.planDaysLabel),
              const SizedBox(height: 7),
              _LitterEditorDays(
                selectedDays: _editorDays,
                language: messages.language,
                onToggle: (day) => setState(() {
                  if (!_editorDays.remove(day)) _editorDays.add(day);
                }),
              ),
              const SizedBox(height: 16),
              FeederFieldLabel(messages.planNameLabel),
              const SizedBox(height: 7),
              SizedBox(
                height: 48,
                child: MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: deviceTextScaler),
                  child: TextField(
                    key: const ValueKey('litter-cleaning-plan-name'),
                    controller: _nameController,
                    maxLength: 10,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Color(0xFF1F2937),
                      fontSize: PetTextSize.label,
                      fontWeight: PetTextWeight.heavy,
                    ),
                    decoration: deviceInputDecoration().copyWith(
                      counterText: '',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FeederFieldLabel(messages.planTimeLabel),
              const SizedBox(height: 7),
              _LitterTimeTrigger(
                time: _editorTime,
                messages: messages,
                onTap: () => setState(() => _showTimePicker = true),
              ),
              const SizedBox(height: 16),
              FeederFieldLabel(messages.litterDelayLabel),
              const SizedBox(height: 7),
              _LitterDelayField(
                value: _editorDelay,
                messages: messages,
                onChanged: (value) => setState(() => _editorDelay = value),
              ),
              // 编辑已存在的计划时才提供删除入口（新增时无可删对象）。
              if (_editingPlanId != null) ...[
                const SizedBox(height: 22),
                FeederDangerButton(
                  key: const ValueKey('litter-cleaning-plan-delete'),
                  label: messages.deletePlanLabel,
                  onTap: _canControlDevice
                      ? () => unawaited(_deletePlan())
                      : null,
                ),
              ],
            ],
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          left: 0,
          child: CollarCareHeader(
            title: _editingPlanId == null
                ? messages.newLitterPlanTitle
                : messages.editLitterPlanTitle,
            onBack: _closeEditor,
          ),
        ),
        Positioned(
          right: 0,
          bottom: keyboardBottom,
          left: 0,
          child: _LitterBottomActionBar(
            safeBottom: safeBottom,
            label: _editingPlanId == null
                ? messages.saveLitterPlanLabel
                : messages.saveChangesLabel,
            onTap: _savePlan,
          ),
        ),
      ],
    );
  }
}

class _LitterWeekSelector extends StatelessWidget {
  const _LitterWeekSelector({
    required this.selectedDay,
    required this.onSelected,
    required this.language,
  });

  final String selectedDay;
  final ValueChanged<String> onSelected;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final weekDays = feederWeekDaysFor(language);
    return Container(
      key: const ValueKey('litter-cleaning-week-selector'),
      height: 56,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xDBF3EDE9),
        border: Border.all(color: const Color(0xFFEEE2DC)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < weekDays.length; index++) ...[
            if (index > 0) const SizedBox(width: 4),
            Expanded(
              child: _LitterDayButton(
                label: weekDays[index].label,
                selected: weekDays[index].id == selectedDay,
                onTap: () => onSelected(weekDays[index].id),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LitterEditorDays extends StatelessWidget {
  const _LitterEditorDays({
    required this.selectedDays,
    required this.onToggle,
    required this.language,
  });

  final Set<String> selectedDays;
  final ValueChanged<String> onToggle;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final weekDays = feederWeekDaysFor(language);
    return SizedBox(
      height: 46,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < weekDays.length; index++) ...[
            if (index > 0) const SizedBox(width: 5),
            Expanded(
              child: _LitterDayButton(
                label: weekDays[index].label,
                selected: selectedDays.contains(weekDays[index].id),
                editor: true,
                onTap: () => onToggle(weekDays[index].id),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LitterDayButton extends StatelessWidget {
  const _LitterDayButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.editor = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool editor;

  @override
  Widget build(BuildContext context) {
    // 选中 = 浅珊瑚水洗档（面 + 发丝描边 + 珊瑚字 + 珊瑚下划线），未选中 = 透明底
    // + 弱行动墨色；按压统一暖桃。原来选中态外面那层落影随扁平口径下线；
    // 14 圆角、12 号 w800 字、下划线位置一概不动。
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: label,
      color: selected ? PetFlatButtons.washFace : Colors.transparent,
      pressedColor: PetColors.peach,
      borderRadius: 14,
      border: selected
          ? Border.all(
              color: PetFlatButtons.washBorder,
              width: PetFlatButtons.borderWidth,
            )
          : null,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          Center(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: selected
                    ? PetFlatButtons.washInk
                    : PetFlatButtons.softInk,
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          if (selected)
            Positioned(
              right: editor ? 13 : 12,
              bottom: 5,
              left: editor ? 13 : 12,
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: PetColors.coral,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LitterSelectedDayPanel extends StatelessWidget {
  const _LitterSelectedDayPanel({
    required this.dayLabel,
    required this.plans,
    required this.onEdit,
    required this.onToggle,
    required this.messages,
    this.placeholder,
    this.onRetry,
  });

  final String dayLabel;
  final List<LitterCleaningPlan> plans;
  final ValueChanged<LitterCleaningPlan> onEdit;
  final ValueChanged<LitterCleaningPlan> onToggle;
  final DeviceMessageCatalog messages;

  /// 加载中 / 加载失败时替换空态文案；为空时按「当天暂无计划」渲染。
  final String? placeholder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('litter-cleaning-selected-day'),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xE6FFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            offset: Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  messages.litterPlanDayTitle(dayLabel),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.bodyLarge,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              Text(
                messages.planCountLabel(plans.length),
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF9A857B),
                  fontSize: PetTextSize.caption,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (plans.isEmpty)
            Container(
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE5E7EB)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: placeholder == null || onRetry == null
                  ? Text(
                      messages.litterPlanEmptyLabel,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: PetTextSize.caption,
                      ),
                    )
                  : DeviceTapTarget(
                      onTap: onRetry,
                      semanticLabel: placeholder!,
                      pressedColor: PetColors.peach,
                      borderRadius: 15,
                      child: Center(
                        child: Text(
                          placeholder!,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: PetTextSize.caption,
                          ),
                        ),
                      ),
                    ),
            )
          else
            for (var index = 0; index < plans.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              _LitterPlanCard(
                plan: plans[index],
                dayLabel: dayLabel,
                messages: messages,
                onEdit: () => onEdit(plans[index]),
                onToggle: () => onToggle(plans[index]),
              ),
            ],
        ],
      ),
    );
  }
}

class _LitterPlanCard extends StatelessWidget {
  const _LitterPlanCard({
    required this.plan,
    required this.dayLabel,
    required this.onEdit,
    required this.onToggle,
    required this.messages,
  });

  final LitterCleaningPlan plan;
  final String dayLabel;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('litter-cleaning-plan-${plan.id}'),
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            height: 28,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                plan.time,
                maxLines: 1,
                softWrap: false,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B403B),
                  fontFamily: 'DMSans',
                  fontSize: PetTextSize.pageTitle,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.title,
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
                  messages.litterPlanDelayDetail(plan.delay),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF948179),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox.square(
            key: ValueKey('litter-cleaning-edit-${plan.id}'),
            dimension: 40,
            child: DeviceTapTarget(
              onTap: onEdit,
              semanticLabel: messages.litterPlanCardSemantics(
                dayLabel,
                plan.title,
              ),
              // 浅珊瑚水洗档（珊瑚墨的铅笔图标压在同色系浅底上）：面 / 描边 / 按压
              // 全部取扁平 token，40dp 方框、13 圆角、18dp 图标一概不动。
              color: PetFlatButtons.washFace,
              pressedColor: PetColors.peach,
              borderRadius: 13,
              border: Border.all(
                color: PetFlatButtons.washBorder,
                width: PetFlatButtons.borderWidth,
              ),
              child: const Center(
                child: SizedBox.square(
                  dimension: 18,
                  child: CustomPaint(painter: FeederEditPainter()),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          DevicePrototypeSwitch(
            value: plan.enabled,
            onChanged: (_) => onToggle(),
          ),
        ],
      ),
    );
  }
}

class _LitterBottomActionBar extends StatelessWidget {
  const _LitterBottomActionBar({
    required this.safeBottom,
    required this.label,
    required this.onTap,
  });

  final double safeBottom;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('litter-cleaning-bottom-action'),
      height: 80 + safeBottom,
      padding: EdgeInsets.fromLTRB(18, 12, 18, 16 + safeBottom),
      decoration: const BoxDecoration(
        color: Color(0xF5FFFAF6),
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0C0F172A),
            offset: Offset(0, -8),
            blurRadius: 22,
          ),
        ],
      ),
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        // 主行动档：一条品牌珊瑚渐变 + 那一层柔影，按压整片换品牌按压色。
        // 17 圆角、14 号 w800 白字、整宽与回调未动。
        gradient: PetFlatButtons.primaryFace,
        pressedColor: PetFlatButtons.pressedFace,
        boxShadow: PetFlatButtons.primaryShadow,
        borderRadius: 17,
        child: Center(
          child: Text(
            label,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetFlatButtons.primaryInk,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ),
    );
  }
}

class _LitterTimeTrigger extends StatelessWidget {
  const _LitterTimeTrigger({
    required this.time,
    required this.onTap,
    required this.messages,
  });

  final String time;
  final VoidCallback onTap;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('litter-cleaning-time-trigger'),
      height: 48,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: messages.planTimeSemantics(time),
        // 次行动档：白底 + 一条发丝描边，按压暖桃；48 高、15 圆角与内距 13 未动。
        color: PetFlatButtons.secondaryFace,
        pressedColor: PetColors.peach,
        borderRadius: 15,
        border: Border.all(
          color: PetFlatButtons.secondaryBorder,
          width: PetFlatButtons.borderWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  time,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: PetTextSize.bodyLarge,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              const SizedBox.square(
                dimension: 20,
                child: CustomPaint(painter: LitterClockPainter()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LitterDelayField extends StatelessWidget {
  const _LitterDelayField({
    required this.value,
    required this.onChanged,
    required this.messages,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final DeviceMessageCatalog messages;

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
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          key: const ValueKey('litter-cleaning-delay'),
          value: value,
          isExpanded: true,
          icon: const SizedBox.square(
            dimension: 18,
            child: CustomPaint(painter: LitterDownPainter()),
          ),
          style: const TextStyle(
            color: Color(0xFF1F2937),
            fontFamily: 'NotoSansSC',
            fontSize: PetTextSize.label,
            fontWeight: PetTextWeight.heavy,
          ),
          items: [
            for (final minutes in const [5, 10, 15])
              DropdownMenuItem(
                value: minutes,
                child: Text(messages.litterPlanDelayOptionLabel(minutes)),
              ),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ),
    );
  }
}

class _LitterTimePicker extends StatefulWidget {
  const _LitterTimePicker({
    required this.initialTime,
    required this.onCancel,
    required this.onConfirm,
    required this.messages,
  });

  final String initialTime;
  final VoidCallback onCancel;
  final ValueChanged<String> onConfirm;
  final DeviceMessageCatalog messages;

  @override
  State<_LitterTimePicker> createState() => _LitterTimePickerState();
}

class _LitterTimePickerState extends State<_LitterTimePicker> {
  late int _hour;
  late int _minute;
  late final FixedExtentScrollController _hourController;
  late final FixedExtentScrollController _minuteController;

  @override
  void initState() {
    super.initState();
    final parts = widget.initialTime.split(':').map(int.parse).toList();
    _hour = parts[0];
    _minute = parts[1];
    _hourController = FixedExtentScrollController(initialItem: _hour);
    _minuteController = FixedExtentScrollController(initialItem: _minute);
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Stack(
      key: const ValueKey('litter-cleaning-time-picker'),
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onCancel,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
              child: const ColoredBox(color: Color(0x66111827)),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: PetBottomSheetSurface(
            padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + safeBottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 40,
                  child: Row(
                    children: [
                      const SizedBox.square(dimension: 40),
                      Expanded(
                        child: Text(
                          widget.messages.pickTimeTitle,
                          textAlign: TextAlign.center,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.pageTitle,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      PrototypeDialogCloseButton(
                        key: const ValueKey('litter-time-picker-close'),
                        semanticLabel: widget.messages.closeTimePickerSemantics,
                        onPressed: widget.onCancel,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: FeederTimeWheel(
                        controller: _hourController,
                        count: 24,
                        selected: _hour,
                        unitLabel: widget.messages.hourWheelLabel,
                        onSelected: (value) => setState(() => _hour = value),
                      ),
                    ),
                    const SizedBox(
                      width: 28,
                      child: Text(
                        ':',
                        textAlign: TextAlign.center,
                        textScaler: deviceTextScaler,
                        style: TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: PetTextSize.page,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    Expanded(
                      child: FeederTimeWheel(
                        controller: _minuteController,
                        count: 60,
                        selected: _minute,
                        unitLabel: widget.messages.minuteWheelLabel,
                        onSelected: (value) => setState(() => _minute = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  key: const ValueKey('litter-time-picker-confirm'),
                  width: double.infinity,
                  height: 50,
                  child: DeviceTapTarget(
                    onTap: () => widget.onConfirm(
                      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}',
                    ),
                    semanticLabel: widget.messages.confirmLabel,
                    // 主行动档（扁平口径）：品牌珊瑚渐变 + 一层柔影，按压整片换按压色。
                    gradient: PetFlatButtons.primaryFace,
                    pressedColor: PetFlatButtons.pressedFace,
                    boxShadow: PetFlatButtons.primaryShadow,
                    borderRadius: 16,
                    child: Center(
                      child: Text(
                        widget.messages.confirmLabel,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetFlatButtons.primaryInk,
                          fontSize: PetTextSize.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
