// 毛球摄像机「AI 总结报告」列表页（独立路由页）。
//
// 结构对齐 xiaohe 的 AiSummaryReportListScreen：顶部返回 + 居中「AI 今日总结 /
// 更多报告」双 Tab（选中带下划线）；已开通时底部生成栏（可用次数并入按钮文案），
// 未开通展示体验介绍 + 底部升级按钮。今日总结内容顺序：总结报告标题（含生成时间）
// → 今日重点关注条目（含关联消息数与「查看」按钮）→ 总结报告正文（diary）→
// 「识别不准?」反馈入口 → 免责声明。视觉样式沿用本项目摄像机 AI 页面组件。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_preview_sources.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/comic_icon.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_footer_safe_area.dart';
import 'camera_ai_common.dart';
import 'camera_ai_summary_controller_notifier.dart';
import 'camera_ai_summary_detail_page.dart';
import 'camera_ai_summary_primary_page.dart';
import 'camera_ai_upgrade_page.dart';
import 'camera_message_feedback_sheet.dart';
import 'devices_common.dart';
import 'devices_page_layers.dart';

import '../theme/pet_typography.dart';

class CameraAiSummaryPage extends ConsumerStatefulWidget {
  const CameraAiSummaryPage({
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.hasAi,
    this.preview,
    this.cloudPlaybackActive = false,
    super.key,
  });

  final String license;
  final String deviceId;
  final String deviceName;
  final bool hasAi;

  /// 「虚拟体验」预览数据源：非空时报告列表与其二级页（关键事件/报告详情）
  /// 全部走它，不请求真实接口（口径见 `camera_preview_sources.dart`）。
  final CameraPreviewSources? preview;

  /// 设备云回看开通态（消息页带下来）；仅预览态透传给二级页。
  final bool cloudPlaybackActive;

  @override
  ConsumerState<CameraAiSummaryPage> createState() =>
      _CameraAiSummaryPageState();
}

class _CameraAiSummaryPageState extends ConsumerState<CameraAiSummaryPage> {
  bool _summaryTab = true;

  /// 报告状态 provider 参数：同一页内多处读取共享同一实例。
  CameraAiSummaryArgs get _args =>
      (license: widget.license, preview: widget.preview);

  @override
  void initState() {
    super.initState();
    // 「AI 今日总结」Tab 恒对应今天：进入页面即加载今日报告，
    // 避免消息页传入的历史日期让今日总结显示昨天（如昨晚生成的）报告。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(cameraAiSummaryStateProvider(_args).notifier);
      unawaited(notifier.load(date: DateTime.now()));
      // 日历打点：拉取有总结报告的日期（真实后端接口未落地前由 Mock 提供）。
      unawaited(notifier.loadReportDays());
    });
  }

  /// 切换到「AI 今日总结」Tab：选中日期重置为今天并重新加载（对齐 xiaohe 行为）。
  void _selectTodaySummary() {
    final state = ref.read(cameraAiSummaryStateProvider(_args));
    final today = DateTime.now();
    final alreadyToday =
        state.selectedDate != null &&
        state.selectedDate!.year == today.year &&
        state.selectedDate!.month == today.month &&
        state.selectedDate!.day == today.day;
    if (_summaryTab && alreadyToday) return;
    setState(() => _summaryTab = true);
    if (!alreadyToday) {
      unawaited(
        ref
            .read(cameraAiSummaryStateProvider(_args).notifier)
            .load(date: today),
      );
    }
  }

  void _pickDate() {
    final state = ref.read(cameraAiSummaryStateProvider(_args));
    final selected = state.selectedDate ?? DateTime.now();
    final today = DateTime.now();
    final reportDays = state.reportDaysUtc;
    unawaited(
      showDeviceDateCalendarSheet(
        context: context,
        today: today,
        selectedDate: selected,
        // 只有生成过 AI 总结报告的日期才打点（真实接口未落地前为 Mock 演示数据）。
        hasMessages: (date) =>
            reportDays.contains(DateTime.utc(date.year, date.month, date.day)),
      ).then((picked) {
        if (picked == null || !mounted) return;
        unawaited(
          ref
              .read(cameraAiSummaryStateProvider(_args).notifier)
              .load(date: picked),
        );
      }),
    );
  }

  Future<void> _generate() async {
    final messages = ref.read(cameraMessagesProvider);
    final state = ref.read(cameraAiSummaryStateProvider(_args));
    if (state.generating) return;
    if (state.quota != null && state.quota! < 1) {
      _showQuotaDialog();
      return;
    }
    final outcome = await ref
        .read(cameraAiSummaryStateProvider(_args).notifier)
        .generate();
    if (!mounted || outcome == null) return;
    // 可预期业务失败按分类提示，不进入页面错误块（「报告加载失败」只表示列表加载失败）。
    switch (outcome) {
      case AiSummaryGenerateOutcome.started:
        cameraAiToast(context, messages.reportGeneratingHint);
      case AiSummaryGenerateOutcome.noMessages:
        cameraAiToast(context, messages.noMessagesToSummarizeHint);
      case AiSummaryGenerateOutcome.inProgress:
        cameraAiToast(context, messages.reportInProgressHint);
      case AiSummaryGenerateOutcome.quotaExhausted:
      case AiSummaryGenerateOutcome.notEntitled:
        _showQuotaDialog();
    }
  }

  void _showQuotaDialog() {
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      showDialog<void>(
        context: context,
        barrierColor: const Color(0x450F172A),
        builder: (dialogContext) {
          return CameraAiUpgradePromptDialog(
            title: messages.summaryQuotaTitle,
            subtitle: messages.summaryQuotaSubtitle,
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

  void _openDetail(AiDailySummary summary, {required bool lockedStyle}) {
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraAiSummaryDetailPage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
            hasAi: widget.hasAi,
            summary: summary,
            lockedStyle: lockedStyle,
            preview: widget.preview,
            cloudPlaybackActive: widget.cloudPlaybackActive,
            messages: messages,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    final state = ref.watch(cameraAiSummaryStateProvider(_args));
    return CameraAiPageScaffold(
      // 「今日总结」页签底部有一条贴底的「生成报告 / 升级开通」条，底部安全区由它自己补；
      // 「更多报告」页签没有底条，安全区仍归骨架（2026-11-19 吸底条适配复核）。
      bodyOwnsBottomInset: _summaryTab,
      child: Column(
        children: [
          _SummaryTabsHeader(
            summarySelected: _summaryTab,
            messages: messages,
            onBack: () => Navigator.of(context).maybePop(),
            onSummaryTap: _selectTodaySummary,
            onMoreTap: () => setState(() => _summaryTab = false),
          ),
          Expanded(
            child: _summaryTab
                ? _buildTodaySummary(state, messages)
                : _buildMoreReports(state, messages),
          ),
          if (_summaryTab)
            widget.hasAi
                ? _GenerateBar(
                    generating: state.generating,
                    remaining: state.quota,
                    onTap: _generate,
                    messages: messages,
                  )
                : CameraAiLockedUpgradeBar(
                    onTap: _openUpgrade,
                    messages: messages,
                  ),
        ],
      ),
    );
  }

  Widget _buildTodaySummary(
    CameraAiSummaryState state,
    CameraMessageCatalog messages,
  ) {
    if (state.loading && state.summaries.isEmpty) {
      return CameraAiLoading(copy: messages.reportLoadingLabel);
    }
    if (state.failure != null) {
      return CameraAiErrorBlock(
        message: messages.reportLoadFailedHint,
        retryLabel: messages.reloadLabel,
        onRetry: () {
          unawaited(
            ref
                .read(cameraAiSummaryStateProvider(_args).notifier)
                .load(date: state.selectedDate ?? DateTime.now()),
          );
        },
      );
    }
    if (!widget.hasAi) return _buildLockedIntro(messages);
    final summary = state.summaries.isEmpty ? null : state.summaries.first;
    if (summary == null) {
      return CameraAiEmpty(
        title: messages.noAiSummaryTitle,
        message: messages.noAiSummaryMessage,
      );
    }
    // 对齐 xiaohe 今日总结结构：总结报告标题（含生成时间）→ 今日重点关注
    // （条目卡，含关联消息数与「查看」按钮）→ 总结报告正文（diary）→ 反馈入口 → 免责声明。
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        _SummaryTitle(summary: summary, messages: messages),
        const SizedBox(height: 14),
        CameraAiSectionTitle(title: messages.primaryFocusTitle),
        const SizedBox(height: 10),
        if (summary.primaryList.isEmpty)
          CameraAiCard(child: Text(messages.noPrimaryFocusLabel))
        else
          for (final item in summary.primaryList)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CameraAiPrimaryItemCard(
                item: item,
                onView: () => _openPrimaryMessages(summary, item),
                messages: messages,
              ),
            ),
        const SizedBox(height: 14),
        CameraAiSectionTitle(title: messages.summaryReportTitle),
        const SizedBox(height: 10),
        CameraAiCard(
          child: Text(
            aiSummaryPlainText(summary.diary).isEmpty
                ? messages.noSummaryContentLabel
                : aiSummaryPlainText(summary.diary),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF1F2937),
              fontSize: PetTextSize.body,
              height: PetTextHeight.body,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _ReportFeedbackButton(
          summaryId: summary.summaryId,
          preview: widget.preview,
          messages: messages,
        ),
        const SizedBox(height: 8),
        Text(
          messages.summaryDisclaimer,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.textTertiary,
            fontSize: PetTextSize.caption,
          ),
        ),
      ],
    );
  }

  void _openPrimaryMessages(AiDailySummary summary, AiSummaryPrimaryItem item) {
    final messages = ref.read(cameraMessagesProvider);
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraAiSummaryPrimaryPage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
            hasAi: widget.hasAi,
            summaryId: summary.summaryId,
            paragraph: item.paragraph,
            title: item.title,
            content: item.content,
            lockedStyle: !widget.hasAi,
            preview: widget.preview,
            cloudPlaybackActive: widget.cloudPlaybackActive,
            messages: messages,
          ),
        ),
      ),
    );
  }

  Widget _buildLockedIntro(CameraMessageCatalog messages) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
      children: [
        Text(
          messages.summaryReportTitle,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.textSecondary,
            fontSize: PetTextSize.cardTitle,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        const SizedBox(height: 18),
        CameraAiCard(
          child: Column(
            children: [
              Text(
                messages.summaryLockedIntro,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(height: 18),
              const MaoqiuButlerOrb(size: 96),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          messages.summaryDisclaimer,
          textAlign: TextAlign.center,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.textTertiary,
            fontSize: PetTextSize.caption,
          ),
        ),
      ],
    );
  }

  Widget _buildMoreReports(
    CameraAiSummaryState state,
    CameraMessageCatalog messages,
  ) {
    if (state.loading && state.summaries.isEmpty) {
      return CameraAiLoading(copy: messages.reportLoadingLabel);
    }
    if (state.failure != null) {
      return CameraAiErrorBlock(
        message: messages.reportLoadFailedHint,
        retryLabel: messages.reloadLabel,
        onRetry: () {
          unawaited(
            ref
                .read(cameraAiSummaryStateProvider(_args).notifier)
                .load(date: state.selectedDate ?? DateTime.now()),
          );
        },
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 28),
      children: [
        Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _pickDate,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatDate(state.selectedDate ?? DateTime.now(), messages),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const ComicIcon(
                  LucideIcons.chevronDown,
                  size: 24,
                  color: Color(0xFF6B7280),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (state.summaries.isEmpty)
          CameraAiEmpty(
            title: messages.noMoreReportsTitle,
            message: messages.noReportForDateMessage,
          )
        else
          for (final summary in state.summaries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ReportCard(
                summary: summary,
                messages: messages,
                onTap: () => _openDetail(summary, lockedStyle: !widget.hasAi),
              ),
            ),
      ],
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

/// 顶部导航：返回 + 居中「AI 今日总结 / 更多报告」双 Tab（选中带下划线），
/// 结构对齐 xiaohe 的 _LockedSummaryTabsHeader，样式沿用本项目顶栏。
class _SummaryTabsHeader extends StatelessWidget {
  const _SummaryTabsHeader({
    required this.summarySelected,
    required this.messages,
    required this.onBack,
    required this.onSummaryTap,
    required this.onMoreTap,
  });

  final bool summarySelected;
  final CameraMessageCatalog messages;
  final VoidCallback onBack;
  final VoidCallback onSummaryTap;
  final VoidCallback onMoreTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
      // ——这一行是「AI 今日总结 / 更多报告」双 Tab 的页面抬头，原先 58dp 高，
      // 抬头中心比全 App 统一的 76dp 页头高 9dp；改为统一页头高，与其它 AI 页 /
      // 二级页同一条 38dp 中线（Tab 文字与返回键仍在行内垂直居中）。
      height: PetSizes.pageHeaderHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 42,
              // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App 统一口径）。
              child: DeviceTapTarget(
                onTap: onBack,
                semanticLabel: messages.backLabel,
                child: const BackArrowIcon(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SummaryTabItem(
                    label: messages.todaySummaryTabLabel,
                    selected: summarySelected,
                    onTap: onSummaryTap,
                  ),
                  const SizedBox(width: 46),
                  _SummaryTabItem(
                    label: messages.moreReportsTabLabel,
                    selected: !summarySelected,
                    onTap: onMoreTap,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // 与左侧返回键等宽的占位，保证双 Tab 相对屏幕居中。
            const SizedBox.square(dimension: 42),
          ],
        ),
      ),
    );
  }
}

/// 单个居中 Tab：文字 + 选中下划线（对齐 xiaohe 的 _GradientUnderlineTitle 结构）。
class _SummaryTabItem extends StatelessWidget {
  const _SummaryTabItem({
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
      borderRadius: 12,
      color: Colors.transparent,
      pressedColor: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              textScaler: deviceTextScaler,
              style: TextStyle(
                color: selected ? PetColors.text : const Color(0xFF6B7280),
                fontSize: PetTextSize.bodyLarge,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              width: 34,
              height: 4,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF1978E4) : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 总结报告小节标题（含生成时间），对齐 xiaohe 的 _AiSummarySectionTitle。
class _SummaryTitle extends StatelessWidget {
  const _SummaryTitle({required this.summary, required this.messages});

  final AiDailySummary summary;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final local = summary.createdAtUtc.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    return Text(
      messages.summaryTitleWithTime(time),
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: PetColors.textSecondary,
        fontSize: PetTextSize.cardTitle,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}

/// 「更多报告」历史报告卡片（对齐 xiaohe 的 _LockedSummaryReportCard）：
/// 「👏今日重点关注：」标题 + 摘要（最多 3 行）+ 生成时间 + 右侧箭头。
class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.summary,
    required this.messages,
    required this.onTap,
  });

  final AiDailySummary summary;
  final CameraMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final local = summary.createdAtUtc.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    return CameraAiCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  messages.reportCardPrimaryTitle,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.cardTitle,
                    fontWeight: PetTextWeight.heavy,
                    height: PetTextHeight.title,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary.shortContent,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  messages.aiGeneratedAtLabel(time),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const ComicIcon(
            LucideIcons.chevronRight,
            color: Color(0xFF6B7280),
            size: 20,
          ),
        ],
      ),
    );
  }
}

/// 「识别不准?」报告反馈入口（对齐 xiaohe 的 _AiReportFeedbackButton），
/// 复用消息反馈/举报底部弹层，messageId 传报告 ID。
class _ReportFeedbackButton extends StatelessWidget {
  const _ReportFeedbackButton({
    required this.summaryId,
    required this.messages,
    this.preview,
  });

  final String summaryId;

  final CameraMessageCatalog messages;

  /// 预览态反馈同样走注入的 Mock 数据源（不请求真实接口）。
  final CameraPreviewSources? preview;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showCameraMessageFeedbackSheet(
        context,
        messageId: summaryId,
        preview: preview,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ComicIcon(
            LucideIcons.triangleAlert,
            color: Color(0xFF6B7280),
            size: 14,
          ),
          const SizedBox(width: 5),
          Text(
            messages.wrongDetectionLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// 底部生成栏（对齐 xiaohe 的 _AiSummaryGenerateBar）：整宽生成按钮，
/// 可用次数并入按钮文案；生成中禁用并显示「AI报告生成中...」。
class _GenerateBar extends StatelessWidget {
  const _GenerateBar({
    required this.generating,
    required this.remaining,
    required this.onTap,
    required this.messages,
  });

  final bool generating;
  final int? remaining;
  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final countText = remaining == null
        ? ''
        : messages.remainingCountLabel(remaining!);
    final label = generating
        ? messages.reportGeneratingLabel
        : '${messages.generateReportLabel}$countText';
    return Container(
      // 安全区折进**底色面之内**的内距，近白面铺到屏幕底（见 `CameraAiPageScaffold`）。
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        14 + petFooterSafeBottom(context),
      ),
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: CameraAiPrimaryButton(
        label: label,
        height: 46,
        enabled: !generating,
        onTap: onTap,
      ),
    );
  }
}
