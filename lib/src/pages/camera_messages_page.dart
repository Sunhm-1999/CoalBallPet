// 毛球摄像机「消息」列表页（独立路由页，AI 模式）。
//
// 对应 xiaohe 的 MessagesScreen(AI 模式)：AI 总结报告入口卡 + 关注筛选条 +
// 日期/小时分组 + AI 消息卡片 + AI 搜索入口；未开通全能 AI 时保留置顶
// 「AI 识别」引导条与升级弹窗，总结/搜索/自定义关注走锁定体验页。
// 数据：消息列表统一走真实 QueryEvents（`cameraEventsStateProvider`）——
// 事件带全能 AI 图片分析（`aiAnalysis`）时展示 AI 标题/正文，否则展示
// 默认文案；事件标签与关注筛选（`focusId`）走真实 QueryEvents 契约。
// 关注筛选条数据源为自定义关注配置接口（`cameraAiStateProvider.focusConfig`，
// 经 `loadFocus()` 拉取），仅已开通全能 AI 时展示；「编辑关注」入口跳转
// 自定义关注管理页/介绍页。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../theme/pet_tokens.dart';
import '../app/providers/infrastructure_providers.dart';
import '../camera/camera_messages.dart';
import '../device/camera_ai_mock_data.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_message_upgrade_config.dart';
import '../device/camera_preview_sources.dart';
import '../widgets/comic_icon.dart';
import '../widgets/common_messages.dart';
import '../widgets/prototype_pull_to_refresh.dart';
import 'camera_ai_common.dart';
import 'camera_ai_controller_notifier.dart';
import 'camera_ai_focus_intro_page.dart';
import 'camera_ai_focus_page.dart';
import 'camera_ai_search_page.dart';
import 'camera_ai_summary_controller_notifier.dart';
import 'camera_ai_summary_page.dart';
import 'camera_ai_upgrade_page.dart';
import 'camera_message_detail_page.dart';
import 'devices_camera_events_controller_notifier.dart';
import 'devices_common.dart';
import 'devices_page_layers.dart';

import '../theme/pet_typography.dart';

class CameraMessagesPage extends ConsumerStatefulWidget {
  const CameraMessagesPage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.cloudPlaybackActive,
    this.canManage = true,
    this.preview,
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;

  /// 设备是否已开通云回看（云存储权益）。
  final bool cloudPlaybackActive;

  /// 当前毛球余额（升级购买用）。

  /// 是否设备所有者（分享成员只读：自定义关注编辑入口不授予管理权限）。
  final bool canManage;

  /// 「虚拟体验」预览数据源：非空表示本页是未接入摄像机的模拟消息页，
  /// 消息列表 / AI 权益状态 / 关注配置 / 最新总结全部走它，不请求真实接口。
  ///
  /// 只能随构造参数传入，不能靠嵌套 `ProviderScope` 覆盖：Riverpod 3 的嵌套
  /// scope 不会为 family provider 重建实例（见 `camera_preview_sources.dart`）。
  final CameraPreviewSources? preview;

  @override
  ConsumerState<CameraMessagesPage> createState() => _CameraMessagesPageState();
}

class _CameraMessagesPageState extends ConsumerState<CameraMessagesPage> {
  late DateTime _selectedDay;

  /// 当前选中的自定义关注项 id（null 表示全部）；仅已开通 AI 时非空。
  String? _selectedFocusId;
  bool _deviceStateHandled = false;

  /// 事件列表 / AI 状态 / 最新总结三个 family 参数的单一来源，
  /// 保证同一页内多次读取命中同一 provider 实例。
  CameraEventsArgs get _eventsArgs =>
      (license: widget.license, preview: widget.preview);

  CameraAiArgs get _aiArgs =>
      (license: widget.license, preview: widget.preview);

  CameraAiLatestSummaryArgs get _summaryArgs =>
      (license: widget.license, preview: widget.preview);

  CameraAiControllerNotifier get _aiNotifier =>
      ref.read(cameraAiStateProvider(_aiArgs).notifier);

  CameraEventsControllerNotifier get _eventsNotifier =>
      ref.read(cameraEventsStateProvider(_eventsArgs).notifier);

  @override
  void initState() {
    super.initState();
    // 统一走注入时钟：事件加载与日历标记用的都是 `appClockProvider`，
    // 若这里用 `DateTime.now()`，「今天」可能与事件口径不一致而漏展示消息。
    final now = ref.read(appClockProvider)();
    _selectedDay = DateTime(now.year, now.month, now.day);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_aiNotifier.loadDeviceState());
      _eventsNotifier.initialize();
      final aiState = ref.read(cameraAiStateProvider(_aiArgs));
      if (aiState.deviceState != null || !aiState.deviceStateLoading) {
        // 进入时权益状态已确定（已被设备卡片等预加载，或拉取失败）：
        // 立即加载消息列表，不依赖 deviceState 的 null→非 null 转换；
        // 仍在加载中则由 ref.listen 在状态落地后触发加载。
        _reloadForMode();
      }
    });
  }

  void _onDeviceState() {
    if (_deviceStateHandled) return;
    _deviceStateHandled = true;
    _reloadForMode();
  }

  void _reloadForMode() {
    final hasAi = ref.read(cameraAiStateProvider(_aiArgs)).hasAi;
    if (hasAi) {
      // 关注筛选条数据源：自定义关注配置接口。
      unawaited(_aiNotifier.loadFocus());
    }
    // 置顶「AI 识别」引导条（未开通设备的升级引导）仍取 Mock AI 事件首条；
    // 消息列表本身统一使用真实 QueryEvents（支持 focusId 关注筛选）。
    unawaited(_aiNotifier.loadDay(localDay: _selectedDay));
    unawaited(_eventsNotifier.loadDay(_selectedDay, focusId: _selectedFocusId));
  }

  bool get _hasAi =>
      ref.watch(cameraAiStateProvider(_aiArgs).select((s) => s.hasAi));

  CameraAiState get _aiState => ref.watch(cameraAiStateProvider(_aiArgs));

  CameraEventsState get _eventsState =>
      ref.watch(cameraEventsStateProvider(_eventsArgs));

  /// 消息列表：真实事件映射为统一卡片。
  ///
  /// 显示规则：事件带全能 AI 分析（`aiAnalysis` 的标题与正文都非空）时展示
  /// AI 分析文案；否则展示默认文案「宠物出现了」。
  List<AiMessageEvent> get _messages => _messagesWithFallback(
    ref.watch(cameraMessagesProvider).defaultEventTitle,
  );

  List<AiMessageEvent> _messagesWithFallback(String fallbackTitle) {
    final events = _eventsState.events;
    if (events == null || _eventsState.loadedDay != _selectedDay) {
      return const <AiMessageEvent>[];
    }
    return <AiMessageEvent>[
      for (final event in events)
        aiMessageEventFromCameraEvent(event, fallbackTitle: fallbackTitle),
    ];
  }

  bool get _loading => _eventsState.eventsLoading;

  /// 置顶 AI 识别入口条（未开通全能 AI 时展示）的展示数据：
  /// 优先取「今天有消息」时消息列表里最新的一条真实事件（封面用它的抓图，
  /// 文案用它的标题与关注标签），没有真实事件时回退宠物场景演示事件。
  ///
  /// 「升级全能 AI」引导语由 `CameraAiMessageTile.pinned` 独立呈现，不由这里携带。
  AiMessageEvent get _pinnedEntry {
    final messages = _messagesWithFallback(
      ref.read(cameraMessagesProvider).defaultEventTitle,
    );
    if (messages.isNotEmpty) return messages.first;
    final demoDay = _eventsState.loadedDay ?? _selectedDay;
    return mockAiEventsForDate(
      demoDay,
      language: ref.read(appLanguageProvider),
    ).first;
  }

  bool get _hasError => _eventsState.eventsFailure != null;

  void _retry() {
    unawaited(_aiNotifier.loadDeviceState());
    _reloadForMode();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final selected = await showDeviceDateCalendarSheet(
      context: context,
      today: today,
      selectedDate: _selectedDay,
      hasMessages: _hasMessagesOn,
    );
    if (!mounted || selected == null) return;
    setState(() {
      _selectedDay = DateTime(selected.year, selected.month, selected.day);
      _selectedFocusId = null;
    });
    _reloadForMode();
  }

  bool _hasMessagesOn(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    return _eventsState.eventDaysUtc.contains(day);
  }

  /// 关注筛选条切换：更新选中项并重新加载事件列表。
  void _selectFocus(String? focusId) {
    if (_selectedFocusId == focusId) return;
    setState(() => _selectedFocusId = focusId);
    _reloadForMode();
  }

  /// 「自定义关注」编辑入口：已开通进入管理页（分享成员只读展示），未开通进入介绍页。
  void _openFocus() {
    final page = _hasAi
        ? CameraAiFocusPage(
            license: widget.license,
            canManage: widget.canManage,
            preview: widget.preview,
          )
        : CameraAiFocusIntroPage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
          );
    unawaited(
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
    );
  }

  Future<void> _openDetail(AiMessageEvent event) async {
    // 「虚拟体验」预览态没有真实设备权益：直接用进入时的云回看开通态，
    // 不查生产套餐台账。
    final hasCloud = widget.preview != null
        ? widget.cloudPlaybackActive
        : await resolveDeviceCloudPlayback(
            ref,
            license: widget.license,
            fallback: widget.cloudPlaybackActive,
          );
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CameraMessageDetailPage(
          event: event,
          license: widget.license,
          deviceId: widget.deviceId,
          deviceName: widget.deviceName,
          hasCloudPlayback: hasCloud,
          hasAi: _hasAi,
          preview: widget.preview,
        ),
      ),
    );
  }

  void _openSummary() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraAiSummaryPage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
            hasAi: _hasAi,
            preview: widget.preview,
            cloudPlaybackActive: widget.cloudPlaybackActive,
          ),
        ),
      ),
    );
  }

  void _openSearch() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraAiSearchPage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
            hasAi: _hasAi,
            initialDate: _selectedDay,
            preview: widget.preview,
            cloudPlaybackActive: widget.cloudPlaybackActive,
          ),
        ),
      ),
    );
  }

  void _openUpgrade() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraAiUpgradePage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
          ),
        ),
      ),
    );
  }

  void _showUpgradeDialog() {
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      showDialog<void>(
        context: context,
        barrierColor: const Color(0x450F172A),
        builder: (dialogContext) {
          return CameraAiUpgradePromptDialog(
            messages: messages,
            onClose: () => Navigator.of(dialogContext).pop(),
            onUpgrade: () {
              Navigator.of(dialogContext).pop();
              _openUpgrade();
            },
          );
        },
      ),
    );
  }

  void _openPinnedIdentify() {
    if (_hasAi) return;
    _showUpgradeDialog();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(cameraAiStateProvider(_aiArgs), (previous, next) {
      if (previous?.deviceState == null && next.deviceState != null) {
        _onDeviceState();
      } else if (!_deviceStateHandled &&
          previous?.deviceStateLoading == true &&
          next.deviceStateLoading == false &&
          next.deviceState == null) {
        // 权益状态拉取结束但结果不可用：仍按非 AI 模式加载消息列表。
        _onDeviceState();
      }
    });
    final messages = _messages;
    final catalog = ref.watch(cameraMessagesProvider);
    final aiState = _aiState;
    // 未开通全能 AI 时展示置顶 AI 识别入口条；有消息时封面/文案取消息列表
    // 最新一条真实事件，没有消息时回退演示事件（见 `_pinnedEntry`）。
    final pinned = !_hasAi ? _pinnedEntry : null;
    // 消息页顶部 AI 总结报告入口卡：展示当天最新报告的 short_content；
    // 当天还没有生成过总结报告时为空串，卡片展示「暂无AI报告，快去生成吧~」。
    final latestSummary =
        ref.watch(cameraAiLatestSummaryProvider(_summaryArgs)).value ?? '';
    // 消息页固定顶部行（搜索入口/AI 报告卡/筛选/日期/置顶）内容有界，
    // 每行仍是整页 build 时构造（与改造前一致）；只有当日消息区改为
    // ListView.builder 惰性行（每小时标签并入所属消息格，几何不变）。
    final feedTop = <Widget>[
      _AiSearchEntry(hasAi: _hasAi, onTap: _openSearch, messages: catalog),
      const SizedBox(height: 10),
      CameraAiSummaryCard(
        shortContent: latestSummary,
        onTap: _openSummary,
        messages: catalog,
      ),
      const SizedBox(height: 10),
      if (_hasAi)
        _FilterBar(
          focuses: aiState.focusConfig?.items ?? const <AiCustomFocusItem>[],
          selectedFocusId: _selectedFocusId,
          onSelected: _selectFocus,
          onEditFocus: _openFocus,
          messages: catalog,
        ),
      CameraAiDateTitle(date: _selectedDay, messages: catalog),
      if (pinned != null)
        CameraAiMessageTile(
          event: pinned,
          pinned: true,
          onTap: _openPinnedIdentify,
          messages: catalog,
        ),
    ];
    return CameraAiPageScaffold(
      child: Column(
        children: [
          CameraAiHeader(
            title: catalog.messagesTitle,
            backLabel: catalog.backLabel,
            onBack: () => Navigator.of(context).maybePop(),
            actions: [
              DeviceTapTarget(
                onTap: _pickDate,
                semanticLabel: catalog.chooseMessageDateLabel,
                borderRadius: 12,
                color: const Color(0xE6FFFCF9),
                pressedColor: const Color(0xFFFFF3EE),
                border: Border.all(color: const Color(0xD1E6D5CD)),
                child: const SizedBox.square(
                  dimension: 40,
                  child: Center(
                    child: Icon(
                      LucideIcons.calendarDays,
                      size: 24,
                      color: PetColors.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: PrototypePullToRefresh(
              keyPrefix: 'camera-messages-pull-refresh',
              messages: CommonMessageCatalog(catalog.language),
              onRefresh: () async {
                await _aiNotifier.refreshDeviceState();
                _reloadForMode();
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 28),
                // 行数 = 固定顶部行 + （空态 1 行 | 消息行 + 加载更多指示 1 行
                // + 底部搜索入口提示 1 行）。加载中/空/错态与加载更多触发
                // 条件与改造前完全一致。
                itemCount:
                    feedTop.length +
                    (messages.isEmpty
                        ? 1
                        : messages.length +
                              (_eventsState.eventsLoading ? 1 : 0) +
                              1),
                itemBuilder: (context, index) {
                  if (index < feedTop.length) return feedTop[index];
                  final offset = index - feedTop.length;
                  if (messages.isEmpty) return _feedTerminalRow(catalog);
                  if (offset < messages.length) {
                    return _feedMessageCell(offset, messages, catalog);
                  }
                  if (offset == messages.length && _eventsState.eventsLoading) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Center(
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF1978E4),
                          ),
                        ),
                      ),
                    );
                  }
                  return _SearchBottomPrompt(
                    onSearch: _openSearch,
                    messages: catalog,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _dateLabel {
    final now = DateTime.now();
    final catalog = ref.read(cameraMessagesProvider);
    if (_selectedDay.year == now.year &&
        _selectedDay.month == now.month &&
        _selectedDay.day == now.day) {
      return catalog.todayLabel;
    }
    return catalog.monthDayLabel(_selectedDay);
  }

  bool _showHour(int index, List<AiMessageEvent> messages) {
    if (index == 0) return true;
    final current = messages[index].startUtc.toLocal();
    final previous = messages[index - 1].startUtc.toLocal();
    return current.hour != previous.hour ||
        current.year != previous.year ||
        current.month != previous.month ||
        current.day != previous.day;
  }

  String _hourLabel(DateTime time, CameraMessageCatalog messages) {
    final now = DateTime.now();
    final sameDay =
        now.year == time.year && now.month == time.month && now.day == time.day;
    return messages.hourGroupLabel(time, sameDay: sameDay);
  }

  /// 当日消息为空时的末端行（加载中/失败/空态，与改造前同序判定）。
  Widget _feedTerminalRow(CameraMessageCatalog messages) {
    if (_loading && _messages.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 48),
        child: CameraAiLoading(copy: messages.messagesLoadingLabel),
      );
    }
    if (_hasError && _messages.isEmpty) {
      return CameraAiErrorBlock(
        message: messages.messagesLoadFailedHint,
        retryLabel: messages.reloadLabel,
        onRetry: _retry,
      );
    }
    return CameraAiEmpty(
      title: messages.noActivityTitle,
      message: messages.noActivityMessage(_dateLabel),
    );
  }

  /// 惰性行：一条消息一格（需要时其上方拼小时标签），行内几何与
  /// 改造前的 for+Column 序列完全一致。
  Widget _feedMessageCell(
    int index,
    List<AiMessageEvent> messages,
    CameraMessageCatalog catalog,
  ) {
    final event = messages[index];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_showHour(index, messages))
          CameraAiHourLabel(
            text: _hourLabel(event.startUtc.toLocal(), catalog),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CameraAiMessageTile(
            event: event,
            onTap: () => _openDetail(event),
            messages: catalog,
          ),
        ),
      ],
    );
  }
}

/// 顶部常驻「AI 搜索」入口（已开通进入搜索页，未开通进入升级引导）。
class _AiSearchEntry extends StatelessWidget {
  const _AiSearchEntry({
    required this.hasAi,
    required this.onTap,
    required this.messages,
  });

  final bool hasAi;
  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: messages.aiSearchHint,
      borderRadius: 20,
      color: const Color(0xFFF5F2EF),
      pressedColor: const Color(0xFFFFE7DC),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const ComicIcon(
              LucideIcons.search,
              size: 20,
              color: Color(0xFF1978E4),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                messages.aiSearchHint,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF1F2937),
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            Text(
              hasAi
                  ? messages.aiSearchEntryHint
                  : messages.aiSearchEntryLockedHint,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.micro,
              ),
            ),
            const SizedBox(width: 2),
            const ComicIcon(
              LucideIcons.chevronRight,
              size: 18,
              color: Color(0xFF6B7280),
            ),
          ],
        ),
      ),
    );
  }
}

/// 关注筛选条：全部 + 各关注项胶囊 chips，末尾「自定义关注」编辑入口。
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.focuses,
    required this.selectedFocusId,
    required this.onSelected,
    required this.onEditFocus,
    required this.messages,
  });

  final List<AiCustomFocusItem> focuses;
  final String? selectedFocusId;
  final ValueChanged<String?> onSelected;
  final VoidCallback onEditFocus;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                CameraAiPill(
                  label: messages.allFilterLabel,
                  selected: selectedFocusId == null,
                  onTap: () => onSelected(null),
                ),
                for (final focus in focuses)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: CameraAiPill(
                      label: focus.title,
                      selected: selectedFocusId == focus.id,
                      onTap: () => onSelected(focus.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CameraAiPill(
            label: messages.customFocusTitle,
            icon: const ComicIcon(
              LucideIcons.plus,
              size: 16,
              color: Color(0xFF1978E4),
            ),
            onTap: onEditFocus,
          ),
        ],
      ),
    );
  }
}

class _SearchBottomPrompt extends StatelessWidget {
  const _SearchBottomPrompt({required this.onSearch, required this.messages});

  final VoidCallback onSearch;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          Text(
            messages.searchPromptLine1,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.label,
            ),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSearch,
            child: Text(
              messages.searchPromptLine2,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF1978E4),
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
