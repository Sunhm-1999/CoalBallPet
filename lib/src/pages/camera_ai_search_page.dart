// 毛球摄像机「AI 搜索」页（独立路由页）。
//
// 对应 xiaohe 的 AiSearchPage：搜索框 + 猜你想搜 + 日期筛选 + 结果列表
// （相关度角标）；未开通全能 AI 时展示升级引导（输入/搜索均触发升级弹窗）。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/camera_message_upgrade_config.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_preview_sources.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import 'camera_ai_common.dart';
import 'camera_message_detail_page.dart';
import 'camera_ai_search_controller_notifier.dart';
import 'camera_ai_upgrade_page.dart';
import 'devices_common.dart';
import 'devices_page_layers.dart';

import '../theme/pet_typography.dart';
import '../theme/pet_tokens.dart';

class CameraAiSearchPage extends ConsumerStatefulWidget {
  const CameraAiSearchPage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.hasAi,
    this.initialDate,
    this.preview,
    this.cloudPlaybackActive = false,
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;
  final bool hasAi;
  final DateTime? initialDate;

  /// 「虚拟体验」预览数据源：搜索、日历打点与消息详情走它，不请求真实接口。
  final CameraPreviewSources? preview;

  /// 设备云回看开通态（消息页带下来）；仅预览态使用。
  final bool cloudPlaybackActive;

  @override
  ConsumerState<CameraAiSearchPage> createState() => _CameraAiSearchPageState();
}

class _CameraAiSearchPageState extends ConsumerState<CameraAiSearchPage> {
  /// 「猜你想搜」检索关键词（接口入参值，两种语言下都是中文）。
  static const _suggestions = CameraMessageCatalog.aiSearchSuggestionKeywords;

  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  late DateTime _selectedDate;
  bool _upgradeDialogShowing = false;

  /// 搜索状态 provider 参数：同页多处读取共享同一实例。
  CameraAiSearchArgs get _args =>
      (license: widget.license, preview: widget.preview);

  CameraAiSearchState get _state =>
      ref.watch(cameraAiSearchStateProvider(_args));

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _selectedDate = widget.initialDate ?? DateTime.now();
    // AI 事件日历打点（有全能 AI 分析事件的自然日）：仅已开通设备加载；
    // 失败静默不打点，日历仍可自由选择日期（与消息页日历同一交互口径）。
    // 生产装配当前为 Mock（近 3 天打点），时序/向量库就绪后自动走真实接口。
    if (widget.hasAi) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(cameraAiSearchStateProvider(_args).notifier).loadEventDays(),
        );
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _search([String? presetKeyword]) async {
    if (presetKeyword != null) {
      _controller.text = presetKeyword;
    }
    final keyword = _controller.text.trim();
    if (!widget.hasAi) {
      if (keyword.isNotEmpty) _showUpgradeDialog();
      return;
    }
    if (keyword.isEmpty) return;
    _focusNode.unfocus();
    await ref
        .read(cameraAiSearchStateProvider(_args).notifier)
        .search(date: _selectedDate, keyword: keyword);
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final selected = await showDeviceDateCalendarSheet(
      context: context,
      today: today,
      selectedDate: _selectedDate,
      hasMessages: _hasMessagesOn,
    );
    if (!mounted || selected == null) return;
    setState(() => _selectedDate = selected);
    if (_controller.text.trim().isNotEmpty && widget.hasAi) {
      await _search();
    }
  }

  /// 日期单元格是否打点：有 AI 事件的 UTC 自然日集合命中当天即打点。
  bool _hasMessagesOn(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    return _state.eventDaysUtc.contains(day);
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
    if (_upgradeDialogShowing || !mounted) return;
    _upgradeDialogShowing = true;
    _focusNode.unfocus();
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      showDialog<void>(
        context: context,
        barrierColor: const Color(0x450F172A),
        builder: (dialogContext) {
          return CameraAiUpgradePromptDialog(
            title: messages.aiSearchTitle,
            subtitle: messages.aiSearchUpgradeSubtitle,
            messages: messages,
            onClose: () => Navigator.of(dialogContext).pop(),
            onUpgrade: () {
              Navigator.of(dialogContext).pop();
              _openUpgrade();
            },
          );
        },
      ).whenComplete(() => _upgradeDialogShowing = false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final messages = ref.watch(cameraMessagesProvider);
    return CameraAiPageScaffold(
      child: GestureDetector(
        onTap: _focusNode.unfocus,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSearchBar(messages),
            _buildSuggestions(messages),
            _buildFilterRow(messages),
            Expanded(child: _buildContent(state, messages)),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(CameraMessageCatalog messages) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 10),
      child: Row(
        children: [
          const SizedBox(width: 8),
          SizedBox.square(
            dimension: 42,
            // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一口径）。
            child: DeviceTapTarget(
              onTap: () => Navigator.of(context).maybePop(),
              semanticLabel: messages.backLabel,
              child: const BackArrowIcon(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F2EF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                readOnly: !widget.hasAi,
                textInputAction: TextInputAction.search,
                onTap: () {
                  if (!widget.hasAi) _showUpgradeDialog();
                },
                onSubmitted: (_) => unawaited(_search()),
                style: const TextStyle(
                  color: Color(0xFF1F2937),
                  fontSize: PetTextSize.label,
                ),
                decoration: InputDecoration(
                  hintText: messages.aiSearchHint,
                  hintStyle: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.label,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  prefixIcon: const ComicIcon(
                    LucideIcons.search,
                    size: 22,
                    color: Color(0xFF6B7280),
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 42,
                    minHeight: 40,
                  ),
                  suffixIcon: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (widget.hasAi) {
                        unawaited(_search());
                      } else {
                        _showUpgradeDialog();
                      }
                    },
                    child: SizedBox(
                      width: 64,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 15),
                          child: Text(
                            messages.searchLabel,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: Color(0xFF1978E4),
                              fontSize: PetTextSize.label,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 64,
                    minHeight: 40,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions(CameraMessageCatalog messages) {
    final suggestionLabels = messages.aiSearchSuggestionLabels;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            messages.guessedSearchesLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 30,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var index = 0; index < _suggestions.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: CameraAiPill(
                      label: suggestionLabels[index],
                      onTap: () {
                        if (widget.hasAi) {
                          unawaited(_search(_suggestions[index]));
                        } else {
                          _controller.text = _suggestions[index];
                          _showUpgradeDialog();
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(CameraMessageCatalog messages) {
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          const SizedBox(width: 16),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    widget.hasAi
                        ? (widget.deviceName.isEmpty
                              ? widget.license
                              : widget.deviceName)
                        : messages.cloudPlaybackLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textSecondary,
                      fontSize: PetTextSize.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                const ComicIcon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: Color(0xFF6B7280),
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _pickDate,
            child: Row(
              children: [
                Text(
                  _formatDate(_selectedDate, messages),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(width: 2),
                const ComicIcon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: Color(0xFF6B7280),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }

  Widget _buildContent(
    CameraAiSearchState state,
    CameraMessageCatalog messages,
  ) {
    if (!widget.hasAi) return _buildUpgradePromotion(messages);
    if (state.loading) {
      return CameraAiLoading(copy: messages.aiSearchingLabel);
    }
    if (state.failure != null) {
      return CameraAiErrorBlock(
        message: messages.searchFailedHint,
        retryLabel: messages.reloadLabel,
        onRetry: () => unawaited(
          ref
              .read(cameraAiSearchStateProvider(_args).notifier)
              .search(date: _selectedDate, keyword: _controller.text),
        ),
      );
    }
    if (state.results.isEmpty) {
      return state.searched
          ? CameraAiEmpty(
              title: messages.aiSearchEmptyTitle,
              message: messages.aiSearchEmptyMessage,
            )
          : Center(
              child: Text(
                messages.aiSearchPrompt,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.textTertiary,
                  fontSize: PetTextSize.body,
                ),
              ),
            );
    }
    // 搜索结果数不设上限：标题/日期为固定 2 行，结果行用惰性构造。
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
      itemCount: state.results.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Row(
            children: [
              const ComicIcon(
                LucideIcons.search,
                size: 18,
                color: Color(0xFF1978E4),
              ),
              const SizedBox(width: 6),
              Text(
                messages.aiSearchResultsLabel,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF1978E4),
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ],
          );
        }
        if (index == 1) {
          return CameraAiDateTitle(date: _selectedDate, messages: messages);
        }
        final event = state.results[index - 2];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CameraAiMessageTile(
            event: event,
            showScore: true,
            onTap: () => _openDetail(event),
            messages: messages,
          ),
        );
      },
    );
  }

  Widget _buildUpgradePromotion(CameraMessageCatalog messages) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
      child: Column(
        children: [
          const MaoqiuButlerOrb(size: 120),
          const SizedBox(height: 26),
          Text(
            messages.aiSearchUpgradeSubtitle,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF1F2937),
              fontSize: PetTextSize.bodyLarge,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 220,
            child: CameraAiPrimaryButton(
              label: messages.upgradeAiServiceLabel,
              onTap: _openUpgrade,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openDetail(AiMessageEvent event) async {
    // 「虚拟体验」预览态没有真实设备权益：用页面带下来的云回看开通态，
    // 不查生产套餐台账。
    final hasCloud = widget.preview != null
        ? widget.cloudPlaybackActive
        : await resolveDeviceCloudPlayback(
            ref,
            license: widget.license,
            fallback: false,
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
          hasAi: widget.hasAi,
          preview: widget.preview,
        ),
      ),
    );
  }

  static String _formatDate(DateTime date, CameraMessageCatalog messages) {
    final now = DateTime.now();
    final sameDay =
        now.year == date.year && now.month == date.month && now.day == date.day;
    if (sameDay) return messages.todayLabel;
    return messages.dateLabel(date);
  }
}
