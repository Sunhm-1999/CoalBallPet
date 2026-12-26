// 毛球摄像机「消息」详情页（独立路由页）。
//
// 对应 xiaohe 的 MessageDetailScreen：媒体区 + AI 摘要面板（未开通走基础
// 摘要 + 云回看提示）+ 升级活动面板/底部升级条 + 反馈/举报 + 分享。
// 升级目标：云回看 → 云存储开通页（毛球余额）；全能 AI / AI+云回看 →
// 全能 AI 购买落地页。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/navigation_providers.dart';
import '../app/providers/app_providers.dart';
import '../camera/camera_messages.dart';
import '../device/camera_message_upgrade_config.dart';
import '../device/camera_ai_models.dart';
import '../device/camera_preview_sources.dart';
import '../happy_time/happy_time_compose_page.dart';
import '../happy_time/happy_time_memory_models.dart';
import '../happy_time/happy_time_models.dart';
import '../home/home_models.dart';
import '../orders/device_service_package_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_page_transitions.dart';
import '../widgets/comic_icon.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_pressable.dart';
import 'camera_ai_common.dart';
import 'camera_ai_upgrade_page.dart';
import 'camera_message_feedback_sheet.dart';
import 'cloud_service_page.dart';
import 'devices_common.dart';
import 'devices_message_detail_widgets.dart';
import 'dart:async';

import '../theme/pet_typography.dart';

class CameraMessageDetailPage extends ConsumerStatefulWidget {
  const CameraMessageDetailPage({
    required this.event,
    required this.license,
    required this.deviceId,
    required this.deviceName,
    required this.hasCloudPlayback,
    required this.hasAi,
    this.supportsAiUpgrade = true,
    this.onCloudActivated,
    this.preview,
    super.key,
  });

  final AiMessageEvent event;
  final String license;
  final String deviceId;
  final String deviceName;

  /// 设备是否已开通云回看（云存储权益）。
  final bool hasCloudPlayback;

  /// 设备是否已开通全能 AI（含组合包）。
  final bool hasAi;

  /// 设备是否支持全能 AI 升级。
  ///
  /// 喂食器等没有全能 AI 权益的设备传 false：消息详情只按云回看开通状态
  /// 展示「升级云回看」营销位，已开通云回看后不再出现升级入口。
  final bool supportsAiUpgrade;

  /// 云回看开通成功回调（设备页据此刷新套餐台账）。
  final ValueChanged<int>? onCloudActivated;

  /// 「虚拟体验」预览数据源：反馈/举报走它，不请求真实接口。
  final CameraPreviewSources? preview;

  /// 当前毛球余额（升级购买用）。

  @override
  ConsumerState<CameraMessageDetailPage> createState() =>
      _CameraMessageDetailPageState();
}

class _CameraMessageDetailPageState
    extends ConsumerState<CameraMessageDetailPage> {
  bool _playing = false;

  /// 云回看开通状态（事件回调口径）：优先取设备套餐台账，台账未就绪时回退
  /// 入口传入的状态。事件回调里不能用 `watch`，所以单独走 `read`。
  bool _readCloudPlayback() {
    final ledger = ref.read(deviceServicePackageStateProvider(widget.license));
    return ledger.ledger?.hasCloudPlayback ?? widget.hasCloudPlayback;
  }

  /// 云回看开通状态（build 口径）：watch 套餐台账，开通成功后本页立即生效
  /// （媒体区从抓图换成播放器、营销位消失），不需要退出重进。
  bool _watchCloudPlayback() {
    final ledger = ref.watch(deviceServicePackageStateProvider(widget.license));
    return ledger.ledger?.hasCloudPlayback ?? widget.hasCloudPlayback;
  }

  /// 是否允许直接使用云回看视频。
  ///
  /// 2026-11-17 用户口径（逐字）：「如果没有开启云回看，就算能拿到云回看视频
  /// 也不应该有播放器，而是就是一张图片。」——媒体区未开通时只展示抓图，
  /// 这里同口径（未开通只能取抓图），避免绕过权益直接拿云视频文件。
  bool get _canUseCloudVideo =>
      _readCloudPlayback() && widget.event.hasCloudVideo;

  /// 当前设备应展示的升级入口：支持全能 AI 时沿用四态规则；不支持 AI 的设备
  /// （喂食器）只推云回看，已开通后不再展示营销位。
  CameraMessageUpgradeConfig? _resolveUpgradeConfig(
    CameraMessageCatalog messages, {
    required bool hasCloudPlayback,
  }) {
    if (!widget.supportsAiUpgrade) {
      return CameraMessageUpgradeConfig.forCloudOnly(
        hasCloud: hasCloudPlayback,
        language: messages.language,
      );
    }
    return CameraMessageUpgradeConfig.forDevice(
      hasAi: widget.hasAi,
      hasCloud: hasCloudPlayback,
      language: messages.language,
    );
  }

  void _openCloudUpgrade() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CloudServicePage(
            preferredLicense: widget.license,
            onCloudActivated: widget.onCloudActivated ?? (cost) {},
            onNotice: (message) => cameraAiToast(context, message),
            onBack: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }

  void _openAiUpgrade({bool aiCloudCombo = false}) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CameraAiUpgradePage(
            license: widget.license,
            deviceId: widget.deviceId,
            deviceName: widget.deviceName,
            initialServiceId: aiCloudCombo ? 2 : null,
          ),
        ),
      ),
    );
  }

  void _openUpgrade() {
    final config = _resolveUpgradeConfig(
      ref.read(cameraMessagesProvider),
      hasCloudPlayback: _readCloudPlayback(),
    );
    if (config == null) return;
    switch (config.kind) {
      case CameraMessageUpgradeKind.cloud:
        _openCloudUpgrade();
      case CameraMessageUpgradeKind.ai:
        _openAiUpgrade();
      case CameraMessageUpgradeKind.aiCloud:
        _openAiUpgrade(aiCloudCombo: true);
    }
  }

  void _share() {
    cameraAiToast(
      context,
      ref.read(cameraMessagesProvider).shareComingSoonHint,
    );
  }

  /// 把当前事件画面存入自己的快乐时光；它不是自动成片，而是一条可配文的
  /// 私人回忆。未开通云回看时沿用页面同一口径，只保存抓拍图片。
  Future<void> _saveToHappyTime() async {
    final happyMessages = ref.read(happyTimeMessagesProvider);
    final homePets = ref.read(homePetsProvider);
    if (homePets.isEmpty) {
      showFurballToast(
        context,
        message: happyMessages.noPetsToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    final event = widget.event;
    final imageUrl = event.imageUrl.trim();
    final videoUrl = event.videoUrl.trim();
    final useVideo = _canUseCloudVideo && videoUrl.isNotEmpty;
    if (!useVideo && imageUrl.isEmpty) {
      showFurballToast(
        context,
        message: happyMessages.noMediaToast,
        variant: FurballToastVariant.error,
      );
      return;
    }
    final media = HappyTimeMemoryMediaSource(
      sourceId:
          'camera-message-${event.eventId}-${useVideo ? 'video' : 'image'}',
      kind: useVideo
          ? HappyTimeMemoryMediaKind.video
          : HappyTimeMemoryMediaKind.photo,
      capturedAt: event.startUtc.toLocal(),
      remoteUrl: useVideo ? videoUrl : imageUrl,
      thumbnailUrl: imageUrl.isEmpty ? null : imageUrl,
      deviceName: widget.deviceName,
    );
    final pets = <HappyTimePetOption>[
      for (final pet in homePets)
        HappyTimePetOption(
          id: pet.petId,
          name: pet.name,
          imageAsset: pet.species == HomePetSpecies.cat
              ? PetAssets.petCatIcon
              : PetAssets.petDogIcon,
          imageUrl: pet.avatarUrl,
        ),
    ];
    final saved = await Navigator.of(context).push<bool>(
      petSlideRoute<bool>(
        pageBuilder: (_) => HappyTimeComposePage(pets: pets, media: [media]),
      ),
    );
    if (!mounted || saved != true) return;
    showFurballToast(context, message: happyMessages.savedToast);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    final happyTimeMessages = ref.watch(happyTimeMessagesProvider);
    final hasCloudPlayback = _watchCloudPlayback();
    final upgradeConfig = _resolveUpgradeConfig(
      messages,
      hasCloudPlayback: hasCloudPlayback,
    );
    return CameraAiPageScaffold(
      // 未开通云回看时底部挂着贴底的「开通全能 AI」条，底部安全区交由它自己补。
      bodyOwnsBottomInset: upgradeConfig != null,
      child: Column(
        children: [
          CameraAiHeader(
            title: messages.messagesTitle,
            backLabel: messages.backLabel,
            onBack: () => Navigator.of(context).maybePop(),
            actions: [
              _HeaderAction(
                icon: LucideIcons.share,
                tooltip: messages.shareLabel,
                onTap: _share,
              ),
            ],
          ),
          Expanded(
            child: ListView(
              // 2026-11-17 用户口径（逐字）：「消息详情的底部按钮和营销卡片有个
              // 间距」——升级营销卡到吸底开通条之间原来还隔着滚动区尾部留白
              // 28dp，滚到底时是一条明显的空带；这里收到 0，卡片底边直接压住
              // 底栏上沿，只剩底栏自己的 8dp 上内距（见 `_UpgradeBottomBar`）。
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              children: [
                _MediaHeader(
                  event: widget.event,
                  canPlayCloudVideo:
                      hasCloudPlayback && widget.event.hasCloudVideo,
                  playing: _playing,
                  messages: messages,
                  onToggle: () => setState(() => _playing = !_playing),
                ),
                const SizedBox(height: 10),
                PetPrimaryActionButton(
                  label: happyTimeMessages.saveMomentLabel,
                  semanticLabel: happyTimeMessages.saveMomentLabel,
                  height: 44,
                  quiet: true,
                  onTap: () => unawaited(_saveToHappyTime()),
                ),
                if (widget.hasAi)
                  _AiSummaryPanel(
                    event: widget.event,
                    messages: messages,
                    onFeedback: () => showCameraMessageFeedbackSheet(
                      context,
                      messageId: widget.event.eventId,
                      preview: widget.preview,
                      messages: messages,
                    ),
                  )
                else
                  _BaseSummaryPanel(event: widget.event, messages: messages),
                if (upgradeConfig != null)
                  _UpgradeActivityPanel(
                    config: upgradeConfig,
                    messages: messages,
                    onTap: _openUpgrade,
                  ),
              ],
            ),
          ),
          if (upgradeConfig != null)
            _UpgradeBottomBar(
              text: upgradeConfig.buttonText,
              onTap: _openUpgrade,
            ),
        ],
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: tooltip,
        borderRadius: 12,
        color: const Color(0xE6FFFCF9),
        pressedColor: const Color(0xFFFFF3EE),
        child: SizedBox.square(
          dimension: 40,
          child: ComicIcon(icon, size: 20, color: const Color(0xFF1978E4)),
        ),
      ),
    );
  }
}

class _MediaHeader extends StatelessWidget {
  const _MediaHeader({
    required this.event,
    required this.canPlayCloudVideo,
    required this.playing,
    required this.messages,
    required this.onToggle,
  });

  final AiMessageEvent event;

  /// 是否允许播放云回看视频（设备已开通云回看且事件带云视频）。
  final bool canPlayCloudVideo;
  final bool playing;
  final CameraMessageCatalog messages;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final videoUrl = event.videoUrl.trim();
    final hasCloudVideo = event.hasCloudVideo;
    // 未开通云回看：媒体区只保留事件抓图，不建播放器、也不挂「可播放」的
    // 播放键 / 云回看角标（下方营销位负责引导开通）。
    if (!canPlayCloudVideo) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 210,
          width: double.infinity,
          child: _CoverImage(url: event.imageUrl),
        ),
      );
    }
    if (hasCloudVideo && videoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 210,
          width: double.infinity,
          child: DeviceMessageCloudVideoPreview(
            type: DeviceKind.camera,
            videoUrl: videoUrl,
            imageUrl: event.imageUrl.isEmpty ? null : event.imageUrl,
            playing: playing,
            onToggle: onToggle,
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 210,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _CoverImage(url: event.imageUrl),
            if (hasCloudVideo)
              Center(
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: Color(0x7A0F172A),
                    shape: BoxShape.circle,
                  ),
                  child: const ComicIcon(
                    LucideIcons.play,
                    size: 28,
                    color: PetColors.onCoral,
                  ),
                ),
              ),
            if (hasCloudVideo)
              Positioned(
                left: 12,
                top: 12,
                child: _CloudBadge(label: messages.cloudPlaybackLabel),
              ),
          ],
        ),
      ),
    );
  }
}

class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return PetNetworkImage(
      url: url,
      fallback: const DeviceLiveImage(type: DeviceKind.camera, detail: true),
      loadingFallback: const DeviceLiveImage(
        type: DeviceKind.camera,
        detail: true,
      ),
      // 消息头媒体封面盒约屏宽×210dp，按显示宽×DPR 约定降采样。
      decodeWidth: 720,
    );
  }
}

class _CloudBadge extends StatelessWidget {
  const _CloudBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xB3FFFFFF),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: Color(0xFF1F2937),
          fontSize: PetTextSize.micro,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

class _AiSummaryPanel extends StatelessWidget {
  const _AiSummaryPanel({
    required this.event,
    required this.messages,
    required this.onFeedback,
  });

  final AiMessageEvent event;
  final CameraMessageCatalog messages;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context) {
    final focusText = event.focusTitles
        .map((title) => title.startsWith('#') ? title : '#$title')
        .join('  ');
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFFFF),
        borderRadius: BorderRadius.all(Radius.circular(14)),
        border: Border.fromBorderSide(BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  event.title.isEmpty
                      ? messages.sceneChangedLabel
                      : event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.cardTitle,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onFeedback,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ComicIcon(
                      LucideIcons.triangleAlert,
                      size: 15,
                      color: Color(0xFF6B7280),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      messages.wrongDetectionLabel,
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
            ],
          ),
          if (event.content.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              event.content,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
              ),
            ),
          ],
          if (focusText.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              focusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF1978E4),
                fontSize: PetTextSize.label,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BaseSummaryPanel extends StatelessWidget {
  const _BaseSummaryPanel({required this.event, required this.messages});

  final AiMessageEvent event;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final local = event.startUtc.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xFFF5F8FC),
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            event.title.isEmpty
                ? messages.deviceEventDetectedLabel
                : event.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          // 事件带全能 AI 分析（标题与正文都非空）时展示 AI 分析正文，
          // 与 AI 摘要面板的正文样式保持一致。
          if (event.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              event.content,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.body,
                height: PetTextHeight.body,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            messages.eventServiceLine(event.serviceId, time),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
            ),
          ),
        ],
      ),
    );
  }
}

/// 升级活动横幅（未开通对应权益时展示）：暖金→珊瑚渐变外壳 + 套餐对比表。
///
/// 参照 xiaohe 消息详情页的升级活动横幅（标题 + 升级标签 + 升级/当前两列
/// 对比表），用毛球暖风视觉重绘：标题与标签落在渐变横幅上，对比表为白色
/// 圆角卡，升级列以主珊瑚色突出。
class _UpgradeActivityPanel extends StatelessWidget {
  const _UpgradeActivityPanel({
    required this.config,
    required this.messages,
    required this.onTap,
  });

  final CameraMessageUpgradeConfig config;
  final CameraMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // 与上方「消息介绍」面板保持 15px 间距。
      margin: const EdgeInsets.only(top: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22D26C4D),
            offset: Offset(0, 8),
            blurRadius: 18,
          ),
        ],
      ),
      child: PetPressable(
        onTap: onTap,
        borderRadius: 20,
        semanticLabel: config.activityTitle,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                PetColors.cloudActivityGradientStart,
                PetColors.cloudActivityGradientEnd,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        config.activityTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.onCoral,
                          fontSize: PetTextSize.cardTitle,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _UpgradeBadge(label: messages.upgradeLabel),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: _UpgradeCompareCard(config: config, messages: messages),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 升级标签（白底半透明胶囊）。
class _UpgradeBadge extends StatelessWidget {
  const _UpgradeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(PetRadius.round),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.micro,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 升级/当前套餐对比卡（白色圆角卡，升级列珊瑚突出）。
class _UpgradeCompareCard extends StatelessWidget {
  const _UpgradeCompareCard({required this.config, required this.messages});

  final CameraMessageUpgradeConfig config;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PetColors.cloudTableBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Column(
          children: [
            _UpgradeCompareHeader(config: config, messages: messages),
            for (var index = 0; index < config.rows.length; index++) ...[
              if (index > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 14,
                  endIndent: 14,
                  color: PetColors.cloudTableDivider,
                ),
              _UpgradeCompareRow(row: config.rows[index]),
            ],
          ],
        ),
      ),
    );
  }
}

/// 对比表头：专属权益 / 升级目标（珊瑚胶囊）/ 当前状态。
class _UpgradeCompareHeader extends StatelessWidget {
  const _UpgradeCompareHeader({required this.config, required this.messages});

  final CameraMessageUpgradeConfig config;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: PetColors.cloudTableHeader,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Center(
                child: Text(
                  messages.exclusiveBenefitsLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: PetColors.cloudBrand,
                    borderRadius: BorderRadius.circular(PetRadius.round),
                  ),
                  child: Text(
                    config.upgradedTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.onCoral,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Center(
                child: Text(
                  config.currentTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.caption,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 对比行：权益名 / 升级表现（或 ✓）/ 当前表现（或 ×）。
class _UpgradeCompareRow extends StatelessWidget {
  const _UpgradeCompareRow({required this.row});

  final CameraMessageUpgradeRow row;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 6, 11),
              child: Text(
                row.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.textSecondary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Center(
                child: _ValueCell(value: row.upgradedValue, highlighted: true),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Center(
                child: _ValueCell(value: row.currentValue, highlighted: false),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 对比单元格：有文案展示文案，无文案用勾/叉表达。
class _ValueCell extends StatelessWidget {
  const _ValueCell({required this.value, required this.highlighted});

  final String? value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    if (value == null) {
      return ComicIcon(
        highlighted ? LucideIcons.check : LucideIcons.x,
        size: highlighted ? 20 : 18,
        color: highlighted ? PetColors.cloudBrand : PetColors.textTertiary,
      );
    }
    return Text(
      value!,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      textScaler: deviceTextScaler,
      style: TextStyle(
        color: highlighted ? PetColors.text : PetColors.textTertiary,
        fontSize: PetTextSize.caption,
        height: PetTextHeight.title,
        fontWeight: highlighted ? PetTextWeight.bold : PetTextWeight.medium,
      ),
    );
  }
}

class _UpgradeBottomBar extends StatelessWidget {
  const _UpgradeBottomBar({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // 上内距 10 → 8：营销卡与按钮之间只留这一档呼吸位（滚动区尾部留白已归 0），
      // 底栏底色、上描边、按钮与文案都不动。
      //
      // 底部安全区折进**底色面之内**的内距：这一条是页面最底一行、骨架已把底部安全区
      // 交给它（见 `CameraAiPageScaffold.bodyOwnsBottomInset`），近白面因此一直铺到
      // 屏幕底，下面不再漏一条极光底（2026-11-19 吸底条适配复核）。
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        14 + petFooterSafeBottom(context),
      ),
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: CameraAiPrimaryButton(label: text, onTap: onTap),
    );
  }
}
