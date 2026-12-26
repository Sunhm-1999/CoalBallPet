import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/pet_walk_progress_providers.dart';
import '../camera/camera_messages.dart';
import '../config/app_config.dart';
import '../device/camera_ptz_models.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/camera_offline_stage.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_sticker_icon.dart';
import 'devices_camera_pages.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 实时视频页底部 Tab。
enum CameraLiveTab {
  device('设备', 'Device'),
  talk('语音对讲', 'Talk'),
  ptz('云台', 'PTZ'),
  feature('功能', 'Features');

  const CameraLiveTab(this.label, this.englishLabel);

  /// 中文展示名（默认语言下的既有口径，逐字不变）。
  final String label;

  /// 英文展示名；只用于英文界面展示。
  final String englishLabel;

  /// 按语言取展示名。
  String displayLabel(AppLanguage language) =>
      language == AppLanguage.english ? englishLabel : label;
}

/// 摄像头实时视频页主体：视频区 + 内容区 + 底部四 Tab。
///
/// 只承载页面 UI 与本地 mock 交互；直播、声音、对讲、云台等真实链路
/// 全部通过回调复用设备页既有 controller/repository，不改变后端行为。
/// 后端未提供的功能（翻转/灯光/指示灯/报警等）为本地演示态，
/// 见 docs/camera_live_ui_redesign.md。
class CameraLivePage extends ConsumerStatefulWidget {
  const CameraLivePage({
    super.key,
    required this.stage,
    required this.cameraDevice,
    required this.talkActive,
    required this.onTalkToggle,
    required this.onCardReview,
    required this.onMessagesTap,
    required this.onShareLive,
    required this.onPtzStart,
    required this.onPtzStop,
    required this.onQualitySelected,
    required this.cameraQuality,
    required this.onNotice,
  });

  /// 视频区内容（真实播放器或原型占位画面）。
  final Widget stage;

  /// 当前摄像头设备摘要；预览/无设备数据时为 null。
  final DeviceSummary? cameraDevice;

  final bool talkActive;
  final VoidCallback onTalkToggle;
  final VoidCallback onCardReview;
  final VoidCallback onMessagesTap;

  /// 直播分享入口：房主把设备身份封装成分享链接（relay 观看）。
  final VoidCallback onShareLive;

  final ValueChanged<CameraPtzDirection> onPtzStart;
  final VoidCallback onPtzStop;
  final ValueChanged<CameraQuality> onQualitySelected;
  final CameraQuality cameraQuality;
  final ValueChanged<String> onNotice;

  @override
  ConsumerState<CameraLivePage> createState() => _CameraLivePageState();
}

class _CameraLivePageState extends ConsumerState<CameraLivePage> {
  final PageController _pageController = PageController();
  CameraLiveTab _tab = CameraLiveTab.device;

  /// 直播域交互事件入口（04-A §23）。
  void _trackLiveAction(
    String eventKey, {
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    ref
        .read(analyticsClientProvider)
        .track(
          eventKey,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.liveWatch,
          flowId: AnalyticsFlowId.liveWatch,
          params: params,
        );
  }

  // 以下为本地 mock 交互状态（docs/camera_live_ui_redesign.md §4）。
  bool _flip = false;
  bool _light = false;
  bool _indicator = false;
  bool _alarm = false;

  @override
  void initState() {
    super.initState();
    // 摄像头实时页是「马上就要进卡回看」的前置：提前把当前宠物的走姿素材拉到
    // 本地，回看页游标首帧直接有图（失败静默，回看页会再试）。清单进程内只拉
    // 一次、下载按 breedId 去重，重复进入不会重复下载。
    prefetchPetWalkProgress(ref);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// 点击底部 Tab：同步选中态并把内容区滑动（PageView 横向滑动）到对应页。
  void _selectTab(CameraLiveTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(tab.index);
    } else {
      unawaited(
        _pageController.animateToPage(
          tab.index,
          duration: PetMotion.normal,
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  /// 内容区左右滑动切换时反向驱动底部 Tab 选中态。
  void _handlePageChanged(int index) {
    final tab = CameraLiveTab.values[index];
    if (tab != _tab) setState(() => _tab = tab);
  }

  Future<void> _openQualitySheet() async {
    final selected = await showModalBottomSheet<CameraQuality>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _CameraQualitySheet(
        current: widget.cameraQuality,
        messages: ref.read(cameraMessagesProvider),
      ),
    );
    if (selected == null || !mounted) return;
    // 清晰度切换（04-A §23 `quality_click`：当前是 TODO mock，不埋 success）。
    _trackLiveAction(
      AnalyticsEventKey.qualityClick,
      params: <String, Object?>{'target': selected.name, 'isMock': true},
    );
    widget.onQualitySelected(selected);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(cameraMessagesProvider);
    return Column(
      key: const ValueKey('camera-live-page'),
      children: [
        _buildStage(messages),
        Expanded(
          child: PageView(
            key: const ValueKey('camera-live-pages'),
            controller: _pageController,
            onPageChanged: _handlePageChanged,
            children: [
              _buildDeviceTab(messages),
              _buildTalkTab(messages),
              _buildPtzTab(messages),
              _buildFeatureTab(messages),
            ],
          ),
        ),
        PetBottomNavBar(
          navKey: 'camera-live-tab-bar',
          items: [
            for (final tab in CameraLiveTab.values)
              PetNavBarItem(
                label: tab.displayLabel(messages.language),
                // 2026-10-30 用户口径：「更换摄像头设备详情页底部导航栏的四个按钮图标」
                // （附摄像头 / 语音对讲 / 上下左右 / 功能四张 3D 贴纸）——贴纸优先于
                // 线性图标，`PetStickerIcon` 按 32dp 铺在图标位里。
                assetIcon: switch (tab) {
                  CameraLiveTab.device => PetAssets.cameraTabDeviceIcon,
                  CameraLiveTab.talk => PetAssets.cameraTabTalkIcon,
                  CameraLiveTab.ptz => PetAssets.cameraTabPtzIcon,
                  CameraLiveTab.feature => PetAssets.cameraTabFeatureIcon,
                },
                // 贴纸缺失 / 解码失败时的兜底：保留原来的线性图标。
                icon: switch (tab) {
                  CameraLiveTab.device => LucideIcons.clapperboard,
                  CameraLiveTab.talk => LucideIcons.mic,
                  CameraLiveTab.ptz => LucideIcons.switchCamera,
                  CameraLiveTab.feature => LucideIcons.layoutGrid,
                },
                tapKey: switch (tab) {
                  CameraLiveTab.device => 'camera-live-tab-device',
                  CameraLiveTab.talk => 'camera-live-tab-talk',
                  CameraLiveTab.ptz => 'camera-live-tab-ptz',
                  CameraLiveTab.feature => 'camera-live-tab-feature',
                },
              ),
          ],
          selectedIndex: _tab.index,
          onSelected: (index) => _selectTab(CameraLiveTab.values[index]),
          dockedStyle: true,
        ),
      ],
    );
  }

  Widget _buildStage(CameraMessageCatalog messages) {
    final device = widget.cameraDevice;
    final offline = device?.onlineStatus == DeviceOnlineStatus.offline;
    final battery = device?.batteryPercent;
    return SizedBox(
      key: const ValueKey('camera-live-stage'),
      height: 240,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.stage,
          if (battery != null)
            Positioned(
              top: 12,
              right: 12,
              child: _CameraStageBattery(batteryPercent: battery),
            ),
          if (offline)
            Positioned.fill(
              // 设备离线：用不透明离线态整块盖住视频区，底层播放器/信令的
              // 失败详情（含原生英文错误）一律不外露。
              child: CameraOfflineStage(
                key: const ValueKey('camera-live-offline'),
                // 2026-10-30 用户口径：「设备离线文案改为，设备离线，请检查网络」，
                // 并删掉它下面那行小文案。
                title: messages.deviceOfflineCheckNetworkLabel,
                animationKeyPrefix: 'camera-live-offline-mascot',
                textScaler: deviceTextScaler,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDeviceTab(CameraMessageCatalog messages) {
    return ListView(
      key: const ValueKey('camera-live-device-tab'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        _CameraListEntry(
          key: const ValueKey('camera-live-messages-entry'),
          iconAsset: PetAssets.cameraMessagesEntryIcon,
          title: messages.messagesTitle,
          subtitle: messages.messagesEntrySubtitle,
          onTap: widget.onMessagesTap,
        ),
        const SizedBox(height: 12),
        _CameraPlaybackEntry(onTap: widget.onCardReview, messages: messages),
      ],
    );
  }

  Widget _buildTalkTab(CameraMessageCatalog messages) {
    return _CenteredTab(
      key: const ValueKey('camera-live-talk-tab'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CameraTalkButton(
            active: widget.talkActive,
            onTap: widget.onTalkToggle,
            messages: messages,
          ),
          const SizedBox(height: 20),
          Text(
            widget.talkActive ? messages.talkingLabel : messages.tapToTalkLabel,
            textScaler: deviceTextScaler,
            style: TextStyle(
              color: widget.talkActive
                  ? const Color(0xFF1978E4)
                  : const Color(0xFF1F2937),
              fontSize: PetTextSize.section,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            messages.talkSubtitle,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPtzTab(CameraMessageCatalog messages) {
    final battery = widget.cameraDevice?.batteryPercent;
    final lowPower = battery != null && battery <= 35;
    return _CenteredTab(
      key: const ValueKey('camera-live-ptz-tab'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CameraPtzDial(
            onDirectionStart: widget.onPtzStart,
            onDirectionStop: widget.onPtzStop,
          ),
          const SizedBox(height: 16),
          Text(
            lowPower ? messages.ptzLowPowerHint : messages.ptzHoldHint,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureTab(CameraMessageCatalog messages) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = ((constraints.maxWidth - 32 - 20) / 3).clamp(
          84.0,
          140.0,
        );
        return SingleChildScrollView(
          key: const ValueKey('camera-live-feature-tab'),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _FeatureCard(
                key: const ValueKey('camera-feature-quality'),
                width: cardWidth,
                label: messages.qualityLabel,
                caption: widget.cameraQuality.label,
                icon: LucideIcons.badgeCheck,
                onTap: _openQualitySheet,
              ),
              _FeatureCard(
                key: const ValueKey('camera-feature-flip'),
                width: cardWidth,
                label: messages.flipLabel,
                icon: LucideIcons.flipHorizontal,
                active: _flip,
                onTap: () {
                  setState(() => _flip = !_flip);
                  widget.onNotice(
                    _flip ? messages.flipOnHint : messages.flipOffHint,
                  );
                },
              ),
              _FeatureCard(
                key: const ValueKey('camera-feature-light'),
                width: cardWidth,
                label: messages.whiteLightLabel,
                icon: _light ? LucideIcons.lightbulb : LucideIcons.lightbulb,
                active: _light,
                onTap: () {
                  setState(() => _light = !_light);
                  widget.onNotice(
                    _light ? messages.lightOnHint : messages.lightOffHint,
                  );
                },
              ),
              _FeatureCard(
                key: const ValueKey('camera-feature-indicator'),
                width: cardWidth,
                label: messages.indicatorLabel,
                icon: _indicator ? LucideIcons.sun : LucideIcons.sun,
                active: _indicator,
                onTap: () {
                  setState(() => _indicator = !_indicator);
                  widget.onNotice(
                    _indicator
                        ? messages.indicatorOnHint
                        : messages.indicatorOffHint,
                  );
                },
              ),
              _FeatureCard(
                key: const ValueKey('camera-feature-alarm'),
                width: cardWidth,
                label: messages.alarmLabel,
                icon: _alarm ? LucideIcons.bellRing : LucideIcons.bellRing,
                active: _alarm,
                onTap: () {
                  setState(() => _alarm = !_alarm);
                  widget.onNotice(
                    _alarm ? messages.alarmOnHint : messages.alarmOffHint,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 居中可滚动的 Tab 内容容器：小屏/大文本时内部滚动，不溢出。
class _CenteredTab extends StatelessWidget {
  const _CenteredTab({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}

/// 设备 Tab 列表项（对应参考 App：消息 / 回看 两行白卡）。
class _CameraListEntry extends StatelessWidget {
  const _CameraListEntry({
    required this.iconAsset,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  /// 左侧成品贴纸（`assets/pet_app/` 下的透明底 3D 图标）。
  final String iconAsset;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: title,
      borderRadius: 20,
      pressedColor: const Color(0xFFF3F4F6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A0F172A),
              offset: Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          children: [
            // 2026-10-30 用户口径（附「消息气泡.png」/「播放-回看.png」）：
            // 「更换摄像头详情页的消息和回看左边的图标」——原来 44dp 粉底圆 +
            // 24dp 线性图标，换成成品 3D 贴纸；贴纸自带奶油底与橙色描边，不再套
            // 圆底，槽位仍保持 44dp，右侧文案起点不动。
            //
            // 同日再改（「消息、回看太大了，右上角的设置又太小了，统一适配一下这个
            // 页面的图标大小」）：贴纸 40 → **30**，与右上角设置齿轮 / 语音对讲旁的
            // 其它图标视觉同档；槽位仍 44，只缩图形。
            SizedBox.square(
              dimension: 44,
              child: Center(child: PetStickerIcon(iconAsset, size: 30)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.cardTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textTertiary,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.title,
                    ),
                  ),
                ],
              ),
            ),
            const ComicIcon(
              LucideIcons.chevronRight,
              color: Color(0xFFC2B4AC),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}

/// 设备 Tab 卡回看入口（复用真实 `CameraCardReviewPage` 链路）。
class _CameraPlaybackEntry extends StatelessWidget {
  const _CameraPlaybackEntry({required this.onTap, required this.messages});

  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return _CameraListEntry(
      key: const ValueKey('camera-live-playback-entry'),
      iconAsset: PetAssets.cameraPlaybackEntryIcon,
      title: messages.cardReviewTitle,
      subtitle: messages.playbackEntrySubtitle,
      onTap: onTap,
    );
  }
}

/// 语音对讲大圆钮：点按切换，复用真实 `setTalkEnabled` 链路。
class _CameraTalkButton extends StatelessWidget {
  const _CameraTalkButton({
    required this.active,
    required this.onTap,
    required this.messages,
  });

  final bool active;
  final VoidCallback onTap;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: active ? messages.stopTalkLabel : messages.startTalkLabel,
      borderRadius: 66,
      pressedColor: const Color(0xFFF3F4F6),
      child: AnimatedContainer(
        key: const ValueKey('camera-talk-tab-button'),
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        width: 132,
        height: 132,
        // 扁平口径（用户 2026-12）：对讲大圆钮原来压着一层 26dp 大落影，
        // 现在整片不落影；132dp 圆、两档底色与 54dp 图标一行未动。
        decoration: BoxDecoration(
          color: active ? const Color(0xFFF2F8FF) : const Color(0xFFFFFFFF),
          shape: BoxShape.circle,
        ),
        // 对讲钮自己就是一枚 132dp 的实底圆：图标只画图形层，不再套渐变底板。
        child: ComicIcon(
          active ? LucideIcons.mic : LucideIcons.mic,
          size: 54,
          color: active ? const Color(0xFF1978E4) : const Color(0xFF4B5563),
          plate: false,
        ),
      ),
    );
  }
}

/// 功能 Tab 卡片：图标 + 标题，可选副标题与激活态。
class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.width,
    required this.label,
    required this.icon,
    required this.onTap,
    this.caption,
    this.active = false,
    super.key,
  });

  final double width;
  final String label;
  final String? caption;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = active ? const Color(0xFF1978E4) : const Color(0xFF5F4A41);
    return SizedBox(
      width: width,
      height: 112,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: label,
        borderRadius: 16,
        pressedColor: const Color(0xFFF3F4F6),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFF8FAFC) : const Color(0xFFFFFFFF),
            border: Border.all(
              color: active ? const Color(0xFFDAEBFE) : const Color(0xFFE5E7EB),
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A0F172A),
                offset: Offset(0, 6),
                blurRadius: 16,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: active
                      ? const Color(0xFFFFE7DE)
                      : const Color(0xFFFFF4EE),
                  shape: BoxShape.circle,
                ),
                child: ComicIcon(icon, size: 24, color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF1F2937),
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
              if (caption != null) ...[
                const SizedBox(height: 2),
                Text(
                  caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textTertiary,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 清晰度底部弹层：流畅 / 高清 / 超清，选中态高亮。
class _CameraQualitySheet extends StatelessWidget {
  const _CameraQualitySheet({required this.current, required this.messages});

  final CameraQuality current;
  final CameraMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return PetBottomSheetSurface(
      key: const ValueKey('camera-quality-sheet'),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            messages.qualityLabel,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.section,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 10),
          for (final option in CameraQuality.values)
            _CameraQualitySheetOption(
              key: ValueKey('camera-quality-option-${option.name}'),
              option: option,
              selected: option == current,
              messages: messages,
              onTap: () => Navigator.of(context).pop(option),
            ),
        ],
      ),
    );
  }
}

class _CameraQualitySheetOption extends StatelessWidget {
  const _CameraQualitySheetOption({
    required this.option,
    required this.selected,
    required this.messages,
    required this.onTap,
    super.key,
  });

  final CameraQuality option;
  final bool selected;
  final CameraMessageCatalog messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DeviceTapTarget(
      onTap: onTap,
      semanticLabel: messages.switchQualitySemantic(option.label),
      borderRadius: 12,
      pressedColor: const Color(0xFFF3F4F6),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
          // 行尾原有勾选指示器保留，文字保持未选中态。
          color: selected ? PetListSelectStyle.face : Colors.transparent,
          border: selected ? PetListSelectStyle.border : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                option.label,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.medium,
                ),
              ),
            ),
            if (selected)
              const ComicIcon(
                LucideIcons.check,
                size: 20,
                color: Color(0xFF1978E4),
              ),
          ],
        ),
      ),
    );
  }
}

/// 视频区电池角标（真实 `DeviceSummary.batteryPercent`）。
class _CameraStageBattery extends StatelessWidget {
  const _CameraStageBattery({required this.batteryPercent});

  final int batteryPercent;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('camera-stage-battery'),
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0x680F172A),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ComicIcon(
            LucideIcons.battery,
            size: 14,
            color: PetColors.onCoral,
          ),
          const SizedBox(width: 4),
          Text(
            '$batteryPercent%',
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.onCoral,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
