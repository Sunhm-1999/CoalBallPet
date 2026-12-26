import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/device_ui_providers.dart';
import '../config/app_config.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../theme/pet_tokens.dart';
import '../theme/pet_typography.dart';
import '../widgets/comic_icon.dart';
import '../widgets/home_liquid_glass_rim.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_header_add_button.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/prototype_dialog_close_button.dart';
import '../widgets/pet_solid_action_face.dart';
import '../widgets/soft_edge_feather.dart';
import 'devices_camera_snapshot_provider.dart';
import 'camera_ai_controller_notifier.dart';
import 'devices_collar_avatar.dart';
import 'devices_collar_pages.dart';
import 'devices_common.dart';
import 'devices_feeder_pages.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeding_summary_controller_notifier.dart';
import 'devices_litter_pages.dart';
import 'devices_water_level_controller_notifier.dart';
import 'devices_water_pages.dart';
import 'dart:async';

export 'devices_collar_avatar.dart' show homePetByPetId;

class DevicePageHeader extends StatelessWidget {
  const DevicePageHeader({
    super.key,
    required this.onAdd,
    this.showAdd = true,
    this.onManage,
    this.manageLabel,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final VoidCallback onAdd;

  /// 打开「全部设备」管理面板；为空时不渲染（空态还没有设备可管）。
  final VoidCallback? onManage;

  /// 「管理」按钮的本地化文案。
  final String? manageLabel;

  /// 是否渲染右上角（视觉上的左上角标题同行右侧）那枚「+」添加入口。
  ///
  /// 用户口径 2026-10-14：「没有设备的设备页面应该只有页面中间的添加设备按钮，
  /// 左上角的加号应该没有，应该有设备后才有」。为空态（服务端明确回「这个账号没有
  /// 设备」）时传 `false`：那一屏已经有一枚居中、带引导文案的「添加设备」按钮
  /// （[DeviceEmptyState]），顶栏再挂一枚是同一件事的第二个入口。默认 `true`＝既有
  /// 行为，标题、几何与其余调用点一概不变。
  final bool showAdd;

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('devices-page-header'),
      height: PetSizes.pageHeaderHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  messages.devicesPageTitle,
                  key: const ValueKey('devices-page-title'),
                  textScaler: deviceTextScaler,
                  style: PetTypography.pageTitle,
                ),
              ],
            ),
            // 与毛球小屋顶栏「添加 / 分享宠物」入口共用同一份实现（AGENTS §56/§58）：
            // 40dp 珊瑚 3D 面片 + 白色「+」+ 同一套按压反馈。
            //
            // 2026-10-29 用户口径（逐字）：「设备的右上角按钮怎么跟毛球小屋的添加按钮
            // 不一样，应该一样」——设备页这枚原来传的是 `home-header-add.png` 成品图，
            // 而小屋那枚早已改成「珊瑚面 + depth 4 底座 + 自绘白加号」；这里去掉
            // `imageAsset`、补 `depth: 4`，两处逐像素同一套。
            // 没有可见设备（空态）时整枚不渲染：见 [showAdd]。
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (onManage != null)
                  TextButton(
                    onPressed: onManage,
                    style: TextButton.styleFrom(
                      foregroundColor: PetColors.text,
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(manageLabel ?? '管理'),
                  ),
                if (showAdd)
                  PetHeaderAddButton(
                    key: const ValueKey('devices-add-button'),
                    semanticLabel: messages.addDeviceLabel,
                    depth: 4,
                    onTap: onAdd,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class DeviceEmptyState extends StatelessWidget {
  const DeviceEmptyState({
    super.key,
    required this.onAdd,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  /// 空态整体高度 = 吉祥物 104 + 18 + 标题 39 + 7 + 副标题 20.796875 + 22 + 添加设备卡 68。
  static const height = 278.796875;

  final VoidCallback onAdd;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('devices-empty-state'),
      height: height,
      child: Column(
        children: [
          const RepaintBoundary(
            child: MaoqiuButlerOrb(
              key: ValueKey('devices-empty-mascot'),
              animationKeyPrefix: 'devices-empty-mascot',
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            key: const ValueKey('devices-empty-title'),
            width: 300,
            height: 39,
            child: Center(
              child: Text(
                messages.devicesEmptyGreeting,
                maxLines: 1,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.display,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.bold,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          SizedBox(
            key: const ValueKey('devices-empty-subtitle'),
            width: double.infinity,
            height: 20.796875,
            child: Center(
              child: Text(
                messages.devicesEmptySubtitle,
                maxLines: 1,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.label,
                  height: PetTextHeight.body,
                  fontWeight: PetTextWeight.regular,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            key: const ValueKey('devices-empty-add-card'),
            width: double.infinity,
            // 与毛球小屋的「创建宠物 / 添加分享宠物」动作卡同高同内边距
            // （用户口径 2026-10-12：两张卡的高度要一致）。垂直内边距取 9 而不是
            // 12，是为了让 46dp 的图标容器在 68dp 卡高里不溢出。
            height: 68,
            child: PetPressable(
              onTap: onAdd,
              semanticLabel: messages.addDeviceLabel,
              borderRadius: 22,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xE0FFFFFF),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A0F172A),
                      offset: Offset(0, 9),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // 图标位 46dp 不变（文字起点与卡片几何跟着它），里面换成
                    // 2026-10-26 的成品贴纸（喂食器 + 绿加号）：贴纸自带透明留白与
                    // 立体阴影，所以去掉原来那层浅色底 + 描边容器。
                    SizedBox.square(
                      key: const ValueKey('devices-empty-add-icon'),
                      dimension: 46,
                      child: Center(
                        child: Image.asset(
                          PetAssets.deviceAddEntryIcon,
                          width: 42,
                          height: 42,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            messages.addDeviceLabel,
                            maxLines: 1,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.text,
                              fontSize: PetTextSize.cardTitle,
                              height: PetTextHeight.body,
                              fontWeight: PetTextWeight.bold,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            messages.deviceScanConnectHint,
                            maxLines: 1,
                            textScaler: deviceTextScaler,
                            style: const TextStyle(
                              color: PetColors.textWarmMuted,
                              fontSize: PetTextSize.caption,
                              height: PetTextHeight.body,
                              fontWeight: PetTextWeight.regular,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 与毛球小屋「创建宠物」卡同一枚箭头（用户口径 2026-11-20：
                    // 「添加设备按钮的箭头好像跟创建宠物按钮的箭头不一样」）——
                    // 原先这里是 7×30 的自绘 `EmptyChevronPainter`（笔宽 1.7），
                    // 换成共享 [PetChevron]（16dp / 笔宽 1.1 / 珊瑚深），
                    // 与 `NewUserSetupStep` 的行尾箭头逐项同值。
                    const SizedBox(width: 7, child: PetChevron()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DeviceMonitorCard extends ConsumerStatefulWidget {
  const DeviceMonitorCard({
    super.key,
    required this.cardKey,
    required this.type,
    required this.petId,
    required this.deviceId,
    required this.license,
    required this.displayName,
    required this.onlineStatus,
    this.batteryPercent,
    required this.statusLabel,
    required this.onSettings,
    required this.onOpenDetail,
    required this.onAction,
  });

  final String cardKey;
  final DeviceKind type;
  final String petId;
  final String deviceId;
  final String license;
  final String displayName;
  final DeviceOnlineStatus onlineStatus;
  final int? batteryPercent;
  final String statusLabel;
  final VoidCallback onSettings;
  final VoidCallback onOpenDetail;
  final ValueChanged<String> onAction;

  @override
  ConsumerState<DeviceMonitorCard> createState() => _DeviceMonitorCardState();
}

class _DeviceMonitorCardState extends ConsumerState<DeviceMonitorCard> {
  @override
  void initState() {
    super.initState();
    // 仅在显式装配了 AI 数据源时查询（生产由 main.dart 装配；
    // 测试用 override 注入零延迟 Mock；无装配的预览态保持经典边框，
    // 避免隐式 Mock 的延迟 timer 悬空）。
    if (widget.type == DeviceKind.camera &&
        ref.read(cameraAiRepositoryProvider) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(
                cameraAiStateProvider((
                  license: widget.license,
                  preview: null,
                )).notifier,
              )
              .loadDeviceState(),
        );
      });
    }
    // 喂食器卡片：首次挂载时各拉一次真实值（只读、不轮询）——
    // 「当前余粮」（设备上报克数）与「今日喂食」（服务端自然日汇总）同一时机加载，
    // 卡片两个圆不再等进详情页才有值；下拉刷新与失败重试分别走 devices 页与卡片
    // 余量区域；演示态（无 license）控制器不发请求，卡片保持占位状态。
    if (widget.type == DeviceKind.feeder) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(feederStorageStateProvider(widget.license).notifier).load();
        unawaited(
          ref.read(feedingSummaryStateProvider(widget.license).notifier).load(),
        );
      });
    }
    // 饮水机水位：卡片首次挂载时拉一次真实上报值（只读、不轮询），
    // 下拉刷新与失败重试分别走 devices 页与卡片水位区域；
    // 演示态（无 license）由控制器回退本地 Mock。
    if (widget.type == DeviceKind.water) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(waterLevelStateProvider(widget.license).notifier).load();
      });
    }
  }

  /// 已开通全能 AI（仅摄像头卡片查询；其余设备恒为 false）。
  bool get _aiEnabled => widget.type == DeviceKind.camera
      ? ref.watch(
          cameraAiStateProvider((
            license: widget.license,
            preview: null,
          )).select((state) => state.hasAi),
        )
      : false;

  /// 最终生效的边框样式：自动模式跟随 AI 状态。
  CameraCardBorderStyle get _borderStyle {
    final selected = ref.watch(cameraCardBorderStyleProvider);
    if (selected == CameraCardBorderStyle.auto) {
      return _aiEnabled
          ? CameraCardBorderStyle.techGlow
          : CameraCardBorderStyle.classic;
    }
    return selected;
  }

  /// 长按设备卡片弹出边框样式选择。
  void _showCardStyleSheet() {
    final current = ref.read(cameraCardBorderStyleProvider);
    final messages = ref.read(deviceMessagesProvider);
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFFFFFFFF),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) {
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 2026-11-24 用户口径（逐字）：「长按设备卡片弹出的卡片样式弹窗，
                  // 应该标题居中，去除副标题，然后增加统一的弹窗右上角的叉号的取消
                  // 按钮」——标题整行居中（左右各留出关闭键的宽度），副标题下线，
                  // 右上角挂全 App 唯一的关闭键。
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 40),
                        child: Text(
                          messages.cardStyleTitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.section,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PrototypeDialogCloseButton(
                          key: const ValueKey('device-card-style-close'),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  for (final style in CameraCardBorderStyle.values)
                    _CardStyleOption(
                      style: style,
                      selected: current == style,
                      language: messages.language,
                      onTap: () {
                        ref
                            .read(cameraCardBorderStyleProvider.notifier)
                            .select(style);
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final style = _borderStyle;
    final showAiBadge = _aiEnabled && style != CameraCardBorderStyle.classic;
    final content = Column(
      children: [
        DeviceMonitorHeader(
          type: widget.type,
          displayName: widget.displayName,
          onlineStatus: widget.onlineStatus,
          batteryPercent: widget.batteryPercent,
          statusLabel: widget.statusLabel,
          petId: widget.petId,
          deviceId: widget.deviceId,
          aiEnabled: showAiBadge,
          onSettings: widget.onSettings,
          onOpenDetail: widget.onOpenDetail,
          messages: messages,
        ),
        switch (widget.type) {
          DeviceKind.camera || DeviceKind.collar => DeviceMonitorLive(
            type: widget.type,
            license: widget.license,
            deviceId: widget.deviceId,
            petId: widget.petId,
            onOpenDetail: widget.onOpenDetail,
            messages: messages,
          ),
          DeviceKind.feeder => FeederDeviceOverview(
            license: widget.license,
            onTap: widget.onOpenDetail,
          ),
          DeviceKind.litter => LitterDeviceOverview(onTap: widget.onOpenDetail),
          DeviceKind.water => WaterDeviceOverview(
            license: widget.license,
            onTap: widget.onOpenDetail,
          ),
        },
        if (widget.type.listActions.isNotEmpty)
          DeviceMonitorActions(
            type: widget.type,
            onSelected: widget.onAction,
            messages: messages,
          ),
      ],
    );
    return SizedBox(
      key: ValueKey('devices-monitor-card-${widget.cardKey}'),
      height: widget.type.cardHeight,
      child: GestureDetector(
        // 2026-11-12 用户口径（逐字）：「点击除了卡片按钮以外都能够进入」——整张
        // 设备卡片（头部 / 概览区 / 空白处）都进入详情；底部的动作按钮与设置按钮
        // 由各自内层手势优先命中，不会被这里抢走。
        onTap: widget.onOpenDetail,
        behavior: HitTestBehavior.opaque,
        onLongPress: _showCardStyleSheet,
        child: DecoratedBox(
          decoration: _cardBorderDecoration(style),
          // 外壳的层次（用户口径 2026-12-02：「设备卡片对比其他页面整体看着太素了」）：
          // 改造前是「不透明奶白卡面 + 四面同色 1dp 描边 + 单层落影」三件平的东西，
          // 压在设备页那张模糊草坪底上一点也透不上来。本轮只换**材质**，几何逐值不动
          // ——卡盒尺寸、那 1dp 衬圈、圆角 22/21、卡内三段内容全部照旧。
          child: Stack(
            fit: StackFit.expand,
            children: [
              // ① 外圈 1dp **定向底衬**：左上近白（受光）→ 右下暖砂（凝实）。
              //    它替代改造前那圈四面同色的 `#F0E2DA`，并且**只走这一圈**——
              //    卡面要能透出页面底，整卡不能垫一层不透明底（见
              //    `PetColors.deviceCardFace` 的透明度口径）。绘制复用首页模块卡那支
              //    共享玻璃边（AGENTS §57/§59），`innerShading: false` 只要那一条线。
              if (style == CameraCardBorderStyle.classic)
                const HomeLiquidGlassRim(
                  radius: 22,
                  highlight: PetColors.deviceCardBacking,
                  innerShading: false,
                ),
              // ② 卡面 + 底纹 + 内容：整体仍内缩原有那 1dp（`Padding(1)` 一字未动）。
              Padding(
                padding: const EdgeInsets.all(1),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _cardFace(style),
                      // 可爱宠物纹理底纹：爪印 + 蜜糖圆点 + 珊瑚星芒，
                      // 置于所有内容之下，不遮挡触控与可读性。
                      const Positioned.fill(child: DeviceCardPattern()),
                      content,
                      if (style == CameraCardBorderStyle.softFeather)
                        const Positioned.fill(
                          child: SoftEdgeFeather(radius: 21),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 卡面：classic / 羽化两档是**半透暖玻璃**（页面底的模糊草坪透上来一层色相），
  /// 两档渐变描边样式保留改造前那块不透明奶白。
  ///
  /// 为什么后两档不跟着转半透：「升级流光 / 蜜糖渐变」的装饰是**整块铺满卡盒**的
  /// 不透明渐变，改造前靠不透明卡面把色相挡在 1dp 衬圈里；卡面一旦转半透，那层珊瑚 /
  /// 蜜糖会从卡面下透上来把整张卡染色。所以这两档仍取 [PetColors.deviceCardFaceSolid]，
  /// 观感与改造前一致（那两档的观感由各自的渐变边 + 光晕决定）。
  Widget _cardFace(CameraCardBorderStyle style) {
    switch (style) {
      case CameraCardBorderStyle.techGlow:
      case CameraCardBorderStyle.honeyGradient:
        return const ColoredBox(color: PetColors.deviceCardFaceSolid);
      case CameraCardBorderStyle.auto:
      case CameraCardBorderStyle.classic:
      case CameraCardBorderStyle.softFeather:
        // 两层纯叠加面（卡面 + 右上柔光暖晕）录在同一个 RepaintBoundary 里：
        // 两者都是静态的，滚动时只需重放一次缓存。
        return const RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(gradient: PetColors.deviceCardFace),
              ),
              DecoratedBox(
                decoration: BoxDecoration(gradient: PetColors.deviceCardBloom),
              ),
            ],
          ),
        );
    }
  }
}

class DeviceMonitorHeader extends StatelessWidget {
  const DeviceMonitorHeader({
    super.key,
    required this.type,
    required this.displayName,
    required this.onlineStatus,
    required this.batteryPercent,
    required this.statusLabel,
    required this.petId,
    required this.deviceId,
    required this.onSettings,
    required this.onOpenDetail,
    this.aiEnabled = false,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DeviceKind type;
  final String displayName;
  final DeviceOnlineStatus onlineStatus;
  final int? batteryPercent;
  final String statusLabel;
  final String petId;
  final String deviceId;
  final VoidCallback onSettings;
  final VoidCallback onOpenDetail;
  final DeviceMessageCatalog messages;

  /// 已开通全能 AI（升级流光边框时在状态行展示小徽标）。
  final bool aiEnabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: ValueKey('devices-monitor-head-${type.id}'),
      // 顶部信息区与底部动作区共用同一高度 → 卡片上下两块白区等高
      // （用户口径 2026-10-13），口径见 `deviceCardChromeHeight` 的注释。
      height: deviceCardChromeHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: type == DeviceKind.collar
            ? _buildCollarHeader()
            : _buildDefaultHeader(),
      ),
    );
  }

  Widget _buildDefaultHeader() {
    return _wrapDetailTap(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            // 行高与 [DeviceMonitorHead._buildSettingsButton] 的 44dp 命中方框
            // 同高（用户口径 2026-11-05：设置按钮放大到 44）；下面状态行与这段
            // 之间的间距同步由 6 收到 4，白区总高仍是 [deviceCardChromeHeight]。
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DeviceProductThumb(type: type),
                const SizedBox(width: 9),
                Expanded(child: _buildTitleText()),
                const SizedBox(width: 12),
                _buildSettingsButton(),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              DeviceOnlineState(status: onlineStatus, label: statusLabel),
              if (aiEnabled) ...[
                const SizedBox(width: 8),
                _AiEnabledBadge(messages: messages),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCollarHeader() {
    return _wrapDetailTap(
      Column(
        children: [
          SizedBox(
            // 同上：行高跟设置按钮的 44dp 命中方框对齐，间距 6 → 4 把白区总高
            // 留在 [deviceCardChromeHeight] 内。
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DeviceProductThumb(type: type),
                const SizedBox(width: 9),
                Expanded(child: _buildTitleText()),
                const SizedBox(width: 8),
                CollarAssociatedPetAvatar(petId: petId, deviceId: deviceId),
                // 头像与右侧设置按钮**同组**：间距取与「设备名 ↔ 头像」相同的 8dp。
                // 这里原来是两个相邻间距（8 + 12）叠成 20dp，头像与按钮被拉开成
                // 两组（用户口径 2026-10-14：绑定的宠物头像要靠近右边的设置按钮）。
                const SizedBox(width: 8),
                _buildSettingsButton(),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              DeviceOnlineState(status: onlineStatus, label: statusLabel),
              if (batteryPercent case final percent?) ...[
                const SizedBox(width: 9),
                CollarBatteryPercent(percent: percent, messages: messages),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _wrapDetailTap(Widget child) {
    return Semantics(
      button: true,
      label: messages.viewDeviceDetailSemantics(displayName),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpenDetail,
        child: child,
      ),
    );
  }

  Widget _buildTitleText() {
    return Text(
      displayName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: deviceTextScaler,
      style: TextStyle(
        color: PetColors.text,
        fontSize: type == DeviceKind.collar ? 18 : 16,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.bold,
        letterSpacing: 0,
      ),
    );
  }

  Widget _buildSettingsButton() {
    // 用户口径 2026-11-05：「设备卡片上的设置按钮太小了」。命中方框 38 → 44、
    // 齿轮 21 → 24：44 同时是无障碍最小触控边长（AGENTS §22），也与「分享设备」
    // 弹层右上角叉号（44 方框 + 24 图标）同一口径。
    //
    // 2026-10-26 用户口径（附 `icon-gear.png`：「设备卡片右上角的设置也是一样」）：
    // 自绘珊瑚线框齿轮 `SettingsPainter` 换成 3D 成品贴纸（[PetAssets.settingsGear]）。
    // 贴纸自带 4% 透明留白，24 → **26dp** 才与原来 24dp 矢量图形的可见体量对齐；
    // 命中方框仍是 44dp，圆角、按压色与语义一字未改。
    return SizedBox.square(
      key: ValueKey('devices-more-${type.id}'),
      dimension: 44,
      child: DeviceTapTarget(
        onTap: onSettings,
        semanticLabel: messages.deviceMoreActionsSemantics(displayName),
        borderRadius: 12,
        // 按压回执只看色：扁平口径下统一取全 App 那枚暖桃按压色（[PetColors.peach]）。
        pressedColor: PetColors.peach,
        child: Center(
          child: Image.asset(
            PetAssets.settingsGear,
            width: 26,
            height: 26,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

class DeviceProductThumb extends StatelessWidget {
  const DeviceProductThumb({super.key, required this.type});

  final DeviceKind type;

  @override
  Widget build(BuildContext context) {
    final asset = switch (type) {
      DeviceKind.camera => PetAssets.deviceCamera,
      DeviceKind.feeder => deviceFeederProductAsset,
      DeviceKind.litter => deviceLitterProductAsset,
      DeviceKind.collar => deviceCollarProductAsset,
      DeviceKind.water => deviceWaterProductAsset,
    };
    return Container(
      key: ValueKey('devices-product-thumb-${type.id}'),
      width: 42,
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: PetColors.surface,
        // 用户口径 2026-10-13：设备图外圈不要那圈浅色描边（在暖粉卡面上看是浅红），
        // 只留白色描边 —— 只换颜色，宽高 / 圆角 / 内边距全部不动。
        border: Border.all(color: PetColors.surface),
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x125F4337),
            offset: Offset(0, 4),
            blurRadius: 10,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          cacheWidth: 96,
          errorBuilder: (context, error, stackTrace) =>
              CustomPaint(painter: DeviceProductPainter(type)),
        ),
      ),
    );
  }
}

class DeviceMonitorLive extends ConsumerWidget {
  const DeviceMonitorLive({
    super.key,
    required this.type,
    required this.license,
    required this.onOpenDetail,
    this.deviceId = '',
    this.petId = '',
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DeviceKind type;
  final String license;
  final VoidCallback onOpenDetail;
  final String deviceId;
  final String petId;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCamera = type == DeviceKind.camera;
    // 摄像机卡片：若已成功拉过流并抓到真实最后一帧，用真实画面作背景。
    final snapshotBytes = isCamera && deviceId.isNotEmpty
        ? ref.watch(cameraSnapshotProvider(deviceId).select((s) => s.bytes))
        : null;
    return Semantics(
      button: true,
      label: type == DeviceKind.collar
          ? messages.viewCollarLocationSemantics
          : messages.playDeviceLiveSemantics(
              type.displayName(messages.language),
            ),
      child: SizedBox(
        height: type.cardMediaHeight,
        child: type == DeviceKind.collar
            ? CollarMapPreview(
                deviceId: deviceId,
                license: license,
                petId: petId,
                onOpenDetail: onOpenDetail,
              )
            : GestureDetector(
                key: ValueKey('devices-live-${type.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onOpenDetail,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildLiveImage(snapshotBytes),
                    if (isCamera)
                      // 2026-10-30 用户口径：「播放按钮中间带有黑色的阴影，然后中间的
                      // 播放样式不要圆圈，上下左右居中」——去掉半透明深色圆底与白色
                      // 描边，只留白色播放三角（48dp 画布内居中绘制）。
                      Center(
                        child: SizedBox.square(
                          key: ValueKey('devices-play-${type.id}'),
                          dimension: 48,
                          child: const CustomPaint(
                            painter: DevicePlayPainter(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  /// 摄像机卡片背景：优先真实拉流快照，否则占位实况图。
  Widget _buildLiveImage(Uint8List? snapshot) {
    if (snapshot != null && snapshot.isNotEmpty) {
      return Image.memory(
        snapshot,
        key: ValueKey('devices-live-snapshot-${type.id}'),
        fit: BoxFit.cover,
        cacheWidth: 700,
        errorBuilder: (context, error, stackTrace) =>
            DeviceLiveImage(type: type),
      );
    }
    return DeviceLiveImage(type: type);
  }
}

class DeviceMonitorActions extends StatelessWidget {
  const DeviceMonitorActions({
    super.key,
    required this.type,
    required this.onSelected,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final DeviceKind type;
  final ValueChanged<String> onSelected;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // `labels` 是**值**（回调与路由按它匹配）；按钮上显示的走 `displayLabels`。
    final labels = type.listActions;
    final displayLabels = type.listActionLabels(messages.language);
    // 三个分支共用 [deviceCardChromeHeight] 作为白区高度（与顶部信息区等高，
    // 卡片上下留白因此对称，用户口径 2026-10-13）。白区变高只增加留白：
    // 按钮本体 44 / 悬浮圆按钮仍是 64，用 `Center` 在更高的白区里居中。
    if (type == DeviceKind.water) {
      return SizedBox(
        key: ValueKey('devices-monitor-actions-${type.id}'),
        height: deviceCardChromeHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: deviceCardActionInset,
          ),
          child: Center(
            child: SizedBox(
              height: deviceCardActionHeight,
              child: DeviceActionButton(
                key: ValueKey('devices-action-${type.id}-0'),
                label: displayLabels.first,
                onTap: () => onSelected(labels.first),
              ),
            ),
          ),
        ),
      );
    }
    if (type == DeviceKind.feeder || type == DeviceKind.litter) {
      return SizedBox(
        key: ValueKey('devices-monitor-actions-${type.id}'),
        height: deviceCardChromeHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: deviceCardActionInset,
          ),
          // 行高 64 = 悬浮圆按钮直径（与改前一致），整行在更高的白区里居中；
          // 圆钮在 64dp 行内垂直居中，与左右 44dp 键同一中线。
          child: Center(
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: deviceCardActionHeight,
                      child: DeviceActionButton(
                        key: ValueKey('devices-action-${type.id}-1'),
                        label: displayLabels[1],
                        onTap: () => onSelected(labels[1]),
                      ),
                    ),
                  ),
                  const SizedBox(width: deviceCardActionGap),
                  SizedBox(
                    width: 72,
                    child: Align(
                      alignment: Alignment.center,
                      // 2026-11-09 用户口径（逐字）：「按钮要在喂食计划和喂食记录
                      // 按钮居中呀」——原来这枚圆钮整体上移 8dp、压在内容区下沿上，
                      // 与左右两颗 44dp 长条按钮不在同一条水平中线上；这里去掉
                      // 位移，圆钮在 64dp 行内垂直居中，三颗按钮的中线对齐。
                      child: DeviceOrbAction(
                        key: ValueKey('devices-action-${type.id}-0'),
                        type: type,
                        label: type == DeviceKind.feeder
                            ? messages.feedActionLabel
                            : messages.cleanActionLabel,
                        onTap: () => onSelected(labels[0]),
                        messages: messages,
                      ),
                    ),
                  ),
                  const SizedBox(width: deviceCardActionGap),
                  Expanded(
                    child: SizedBox(
                      height: deviceCardActionHeight,
                      child: DeviceActionButton(
                        key: ValueKey('devices-action-${type.id}-2'),
                        label: displayLabels[2],
                        onTap: () => onSelected(labels[2]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return SizedBox(
      key: ValueKey('devices-monitor-actions-${type.id}'),
      height: deviceCardChromeHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: deviceCardActionInset),
        child: Center(
          child: SizedBox(
            height: deviceCardActionHeight,
            child: Row(
              children: [
                for (var index = 0; index < labels.length; index++) ...[
                  if (index > 0) const SizedBox(width: deviceCardActionGap),
                  Expanded(
                    child: labels[index] == '全能AI'
                        ? DeviceAiActionButton(
                            key: ValueKey('devices-action-${type.id}-$index'),
                            onTap: () => onSelected(labels[index]),
                            messages: messages,
                          )
                        : DeviceActionButton(
                            key: ValueKey('devices-action-${type.id}-$index'),
                            label: displayLabels[index],
                            onTap: () => onSelected(labels[index]),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceOrbAction extends StatelessWidget {
  const DeviceOrbAction({
    required this.type,
    required this.label,
    required this.onTap,
    this.messages = const DeviceMessageCatalog.chinese(),
    this.size = 64,
    super.key,
  });

  final DeviceKind type;
  final String label;
  final VoidCallback onTap;
  final DeviceMessageCatalog messages;

  /// 圆钮直径（默认 64，设备卡片入口沿用）；无摄像头喂食器详情顶部与余粮 /
  /// 今日喂食圆同尺寸（92）。
  final double size;

  @override
  Widget build(BuildContext context) {
    final isFeeder = type == DeviceKind.feeder;
    return SizedBox.square(
      dimension: size,
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: deviceActionLabel(
          type.listActions.first,
          messages.language,
        ),
        borderRadius: size / 2,
        // 材质与全 App 主行动按钮**同一份实现**（2026-11-09 用户口径（逐字）：
        // 「按钮不是统一的那种带阴影的红色按钮」）：面片渐变 / 主面描边 / 底座色
        // 全部取自 [PetSolidActionFace]（`gradientFor` / `borderColorFor`），不再用
        // 扁平档那条两段渐变。
        //
        // 落影为什么不用 `PetSolidActionFace` 大按钮那套（13 / 26）：这枚圆钮在设备
        // 卡片里，卡片内容被 `ClipRRect(21)` 裁剪，而圆钮底边距卡片底只有 ~12.5dp，
        // 13+26 的柔影外沿会被整块切掉，看起来就是「没有阴影的平圆」。这里改用同一
        // 色相的紧凑档 `(0,4)/8 + (0,2)/4`（[PetShadows.deviceCardOrb]，全能 AI 键
        // 共用），完整落在卡片内，圆钮因此读得出「带阴影的红色按钮」。
        gradient: PetSolidActionFace.gradientFor(PetSolidActionTone.primary),
        pressedColor: PetFlatButtons.pressedFace,
        border: Border.all(
          color: PetSolidActionFace.borderColorFor(PetSolidActionTone.primary)!,
        ),
        boxShadow: PetShadows.deviceCardOrb,
        // 2026-11-12 用户口径（逐字）：「喂食按钮里面的图标和文案适配大一些」——
        // 内容按圆钮直径等比缩放（64dp 卡片的图标/文案几何不动，92dp 详情圆钮
        // 放大 1.44 倍），避免大圆里内容显得偏小。
        child: Transform.scale(
          // 2026-11-12 用户口径（逐字）：「喂食图标和文案有点太大了也」——
          // 在按尺寸放大的基础上收 0.82（92dp 圆约 1.18 倍），留出圆内边距。
          scale: size / 64 * 0.82,
          child: Stack(
            // `alignment: center` 是**必须显式写的**：`Stack` 的非定位子项默认落在
            // `AlignmentDirectional.topStart`，下面那层内容 `Column`（25dp 图标 + 2 +
            // 10 号字，整块约 25×37）因此被钉在 64dp 圆的**左上角**，读起来就是
            // 「图标和文字不在按钮正中间」（用户口径 2026-12-02：「喂食」的文字和图标
            // 不在按钮正中间）。它只改这一个非定位子项的落位，圆钮尺寸、图标与文案
            // 各自的几何一概不动；喂食器「喂食」与猫砂盆「清理」共用本组件，两枚圆钮
            // 同时回正。
            alignment: Alignment.center,
            children: [
              // 内容块整体上移 **5dp**：2.5dp 是原来的**光学居中**（线条图标在自己那
              // 25dp 盒里贴下缘，布局盒居中时墨迹中心比圆心低 2.5dp，上移同一个值后
              // 落回正中）；2026-11-10 用户口径（逐字）「你文字没有上移呀」——文案
              // 放大到 12 号后内容块仍是 58dp（46 图标 + 12 文字），只删 2dp 间距等于
              // 文字只往上长了 2dp、**底边没动**；再补 2.5dp 让整块（连同文字底边）
              // 一起上提：文字底 58.5 → 56，离圆钮底边 8dp，肉眼能明显看出上移。
              // 图标盒随之上移到 -2dp，但 3D 饭碗贴纸四周自带约 4dp 透明留边，
              // 可见内容仍在圆内，不会越过圆钮轮廓。
              Transform.translate(
                offset: const Offset(0, -5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox.square(
                      // 喂食器图标位 25 → 34 → 40 → 46 → **42dp**（2026-11-09「有点
                      // 太小了」→「还是小」；2026-11-10「图标再大一些」→「图标小一点」）：
                      // 3D 饭碗贴纸自带透明留边，42dp 下碗本体约 35dp，与 12 号文案
                      // 搭配不再顶满圆钮。内容块 42 + 12 = 54dp，居中后叠 5dp 光学上移
                      // → 图标盒 0~42、文字 42~54（文字底距圆底 10dp，底角距圆心约
                      // 25dp，安全落在 32dp 圆角内）。猫砂盆那条铲子线条图标仍是 25dp。
                      dimension: isFeeder ? 42 : 25,
                      // 2026-11-09 用户口径（逐字）：「把喂食器卡片的喂食按钮上面的
                      // 图标换为这个」（附「饭碗-食物.png」）——喂食器圆钮改用成品 3D
                      // 饭碗贴纸；猫砂盆的「清理」圆钮仍是同一 painter 的铲子线条图标。
                      child: isFeeder
                          ? Image.asset(
                              PetAssets.deviceFeedBowlIcon,
                              fit: BoxFit.contain,
                              excludeFromSemantics: true,
                            )
                          : const CustomPaint(
                              painter: QuickActionIconPainter(feeder: false),
                            ),
                    ),
                    // 2026-11-10 用户口径（逐字）：「文案也是，然后文案要往上移动
                    // 一些」——「喂食」字号 10 → **12**；图标与文案之间那 2dp 间距
                    // 归零，等于把文案上提 2dp（紧贴图标、离圆钮底边更远），叠加外层
                    // 那 2.5dp 光学上移后文字底角仍完整落在 32dp 圆角内。
                    Text(
                      label,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetFlatButtons.primaryInk,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.fixed,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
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

class DeviceActionButton extends StatefulWidget {
  const DeviceActionButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final VoidCallback onTap;

  /// 设备卡片动作按钮的**按压时长**：与共享容器 [DeviceTapTarget] 的隐式过渡同一档
  /// （120ms），换手时不改变按压回执的手感。
  static const _pressDuration = Duration(milliseconds: 120);

  @override
  State<DeviceActionButton> createState() => _DeviceActionButtonState();
}

class _DeviceActionButtonState extends State<DeviceActionButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  /// 次行动面片：**奶油渐变平键 + 底缘 1dp 暖砂**（2026-11-11 方案 B）。
  ///
  /// 上一版是纯白平底 + 四面 `#EADFD8` 深描边 + 零落影，在近白卡面上读成
  /// 「嵌进去的一格」；同一行的珊瑚 AI / 喂食圆钮又是实体键，两种材质断层。
  /// 这一版按方案 B 换成暖白 → 暖奶的竖向渐变，最后 1dp 用暖砂收边，再加两层
  /// 轻影；按压态整条渐变压深一档，并整枚下沉 1dp（见 build 里的 `AnimatedSlide`）。
  ///
  /// 为什么底缘不是 `Border(bottom: ...)`：`BoxDecoration` 在带 `borderRadius` 时
  /// 要求 border 是 uniform 的，非 uniform 会断言失败；所以把底缘做成渐变最后一个
  /// 色标（`deviceActionFaceEdge`），44dp 下正好 1dp。
  BoxDecoration get _decoration {
    return BoxDecoration(
      gradient: _pressed
          ? PetColors.deviceActionFacePressed
          : PetColors.deviceActionFace,
      borderRadius: BorderRadius.circular(deviceCardActionRadius),
      boxShadow: _pressed
          ? PetShadows.deviceCardActionCreamPressed
          : PetShadows.deviceCardActionCream,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 为什么本组件没有直接套 [DeviceTapTarget]：那枚共享容器的按压反馈是
    // 「底色一条 `AnimatedContainer` 过渡」，本组件要的也是同一件事，但历史实现
    // 把过渡载体放在整份 `BoxDecoration` 上，两态之间因此不跳。
    //
    // 换掉的是**画什么**，不是**怎么响应**：命中行为（`HitTestBehavior.opaque`
    // 铺满整颗按钮）、无障碍语义（button + label）、120ms 的按压过渡、
    // 滑动取消（`onTapCancel`）与「减弱动态效果」（`duration: Duration.zero`）
    // 五项逐条与 [DeviceTapTarget] 同款。
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pressDuration = reduceMotion
        ? Duration.zero
        : DeviceActionButton._pressDuration;
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap,
        child: RepaintBoundary(
          child: AnimatedSlide(
            // 1 / 44 * 44dp = 1dp：按下时整枚键向卡面里沉 1dp；命中区不动。
            offset: _pressed
                ? const Offset(0, 1 / deviceCardActionHeight)
                : Offset.zero,
            duration: pressDuration,
            curve: Curves.easeOut,
            child: AnimatedContainer(
              duration: pressDuration,
              // 曲线与 [DeviceTapTarget] 的 `AnimatedContainer` 默认曲线一致
              // （`Curves.linear` 不显式给，靠默认值），手感逐帧对齐。
              decoration: _decoration,
              child: Center(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    // 2026-11-10 用户口径（逐字）：「怎么喂食器和项圈的卡片上面的
                    // 按钮的文字是绿色的，要是黑色呀」——上一版用弱行动墨
                    // `softInk`（`PetColors.textSecondary` = `#5F7568`，灰绿），在
                    // 卡片白区上读起来发绿。方案 B 改暖棕 `deviceActionInk`
                    // （`#4A3B33`）：压最深一档 `#FFE3CF` 8.72:1、按压态最深一档
                    // `#FFD9C2` 8.12:1，都远高于 4.5:1。
                    color: PetColors.deviceActionInk,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.heavy,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceOnlineState extends StatelessWidget {
  const DeviceOnlineState({
    super.key,
    required this.status,
    required this.label,
  });

  final DeviceOnlineStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      DeviceOnlineStatus.online => const Color(0xFF16A34A),
      DeviceOnlineStatus.offline => const Color(0xFF9A8D86),
      DeviceOnlineStatus.sleep => const Color(0xFF8CA2C0),
      DeviceOnlineStatus.unknown => const Color(0xFFB39A86),
    };
    return SizedBox(
      height: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 7),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            textScaler: deviceTextScaler,
            style: TextStyle(
              color: color,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class CollarBatteryPercent extends StatelessWidget {
  const CollarBatteryPercent({
    super.key,
    required this.percent,
    this.messages = const DeviceMessageCatalog.chinese(),
  });

  final int percent;
  final DeviceMessageCatalog messages;

  static const _healthy = Color(0xFF16A34A);
  static const _warning = Color(0xFFE8A33D);
  static const _critical = Color(0xFFE5685C);

  @override
  Widget build(BuildContext context) {
    final color = percent >= 20
        ? _healthy
        : percent >= 10
        ? _warning
        : _critical;
    final icon = switch (percent) {
      >= 96 => LucideIcons.batteryFull,
      >= 64 => LucideIcons.batteryMedium,
      >= 32 => LucideIcons.batteryLow,
      _ => LucideIcons.batteryWarning,
    };
    return Semantics(
      label: messages.collarBatterySemantics(percent),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ComicIcon(icon, size: 16, color: color),
          const SizedBox(width: 2),
          Text(
            '$percent%',
            textScaler: deviceTextScaler,
            style: TextStyle(
              color: color,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

class QuickActionIconPainter extends CustomPainter {
  const QuickActionIconPainter({required this.feeder});

  final bool feeder;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (feeder) {
      canvas.drawPath(
        Path()
          ..moveTo(4, 11)
          ..lineTo(20, 11)
          ..lineTo(18, 19)
          ..cubicTo(14.5, 21, 9.5, 21, 6, 19)
          ..close(),
        paint,
      );
      canvas.drawCircle(const Offset(8, 8), 1.15, paint);
      canvas.drawCircle(const Offset(12, 7), 1.15, paint);
      canvas.drawCircle(const Offset(16, 8), 1.15, paint);
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(18.5, 3)
          ..lineTo(11.4, 13.2)
          ..moveTo(10.5, 12.5)
          ..lineTo(13.5, 13.6)
          ..lineTo(12.5, 15.9)
          ..lineTo(9.5, 14.8)
          ..close()
          ..moveTo(9.5, 14.8)
          ..lineTo(5.3, 18.7)
          ..cubicTo(4.6, 19.35, 5.05, 20.5, 6, 20.5)
          ..lineTo(12.8, 20.5)
          ..cubicTo(13.55, 20.5, 14.05, 19.75, 13.7, 19.1)
          ..lineTo(12.3, 15.7),
        paint,
      );
      canvas.drawLine(const Offset(7.8, 17.5), const Offset(6.8, 20.5), paint);
      canvas.drawLine(const Offset(10.2, 17.2), const Offset(10, 20.5), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QuickActionIconPainter oldDelegate) {
    return oldDelegate.feeder != feeder;
  }
}

/// 设备页空态「添加设备」入口那枚**矢量**线框图标（描边加号 + 设备轮廓）。
///
/// 2026-10-26 起生产路径改用成品贴纸 [PetAssets.deviceAddEntryIcon]（喂食器 + 绿加号），
/// 本绘制器不再有调用点，保留供回退到矢量版时使用。
class AddDeviceGuidePainter extends CustomPainter {
  const AddDeviceGuidePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = const Color(0xFFD0634E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 5, 10, 14),
        const Radius.circular(3),
      ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(10, 9)
        ..lineTo(14, 9)
        ..moveTo(10, 13)
        ..lineTo(14, 13)
        ..moveTo(4, 9)
        ..cubicTo(1.8, 10.1, 1.8, 13.9, 4, 15)
        ..moveTo(20, 9)
        ..cubicTo(22.2, 10.1, 22.2, 13.9, 20, 15),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class DevicePlayPainter extends CustomPainter {
  const DevicePlayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(devicePlayPath(size), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

@visibleForTesting
Path devicePlayPath(Size size) {
  final center = size.center(Offset.zero);
  return Path()
    ..moveTo(center.dx - 5.7, center.dy - 7)
    ..lineTo(center.dx - 5.7, center.dy + 6)
    ..lineTo(center.dx + 6.3, center.dy - 0.5)
    ..close();
}

/// 摄像头卡片边框装饰（经典暖白 / 升级流光 / 蜜糖渐变）。
///
/// 经典档（默认档，也是用户看到的那一档）本轮只留**两级落影 + 22 圆角**：
/// 改造前那层不透明奶白底与那圈四面同色 `#F0E2DA` 描边分别下线，换成半透玻璃卡面
/// （`PetColors.deviceCardFace`）与外圈 1dp 定向底衬（`PetColors.deviceCardBacking`，
/// 由 `HomeLiquidGlassRim` 画在卡盒那一圈上）。**卡盒几何、圆角、衬圈宽度一概未动**。
///
/// 「升级流光 / 蜜糖渐变」两档保持原样（渐变描边 + 各自的光晕）：它们的观感由那条
/// 渐变边定，卡面也仍是不透明的（见 `_DeviceMonitorCardState._cardFace`）。
BoxDecoration _cardBorderDecoration(CameraCardBorderStyle style) {
  return switch (style) {
    CameraCardBorderStyle.classic => const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      boxShadow: PetShadows.deviceCardShell,
    ),
    CameraCardBorderStyle.techGlow => BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF5DA4F5), Color(0xFFF59E0B)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x59FA784F),
          offset: Offset(0, 8),
          blurRadius: 24,
        ),
        BoxShadow(
          color: Color(0x33F59E0B),
          offset: Offset(0, 2),
          blurRadius: 10,
        ),
      ],
    ),
    CameraCardBorderStyle.honeyGradient => BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFC76B), Color(0xFFFFE49A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x4DF59E0B),
          offset: Offset(0, 8),
          blurRadius: 22,
        ),
      ],
    ),
    // 羽化柔边：边缘交给 `SoftEdgeFeather`（它自己画一圈化开的边），这里同样不给底、
    // 不给描边，只留卡片自己的两级落影。
    CameraCardBorderStyle.softFeather => const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      boxShadow: PetShadows.deviceCardShell,
    ),
    CameraCardBorderStyle.auto => const BoxDecoration(),
  };
}

/// 样式选择弹层里的小预览块装饰。
BoxDecoration _cardStylePreviewDecoration(CameraCardBorderStyle style) {
  final base = _cardBorderDecoration(style);
  if (style == CameraCardBorderStyle.auto) {
    return const BoxDecoration(
      color: Color(0xFFFFFFFF),
      border: Border.fromBorderSide(BorderSide(color: Color(0xFFE5E7EB))),
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );
  }
  // 经典档的底衬在新材质里由卡盒上那一层定向渐变画（`_cardBorderDecoration` 里已经
  // 没有底了），预览块因此直接把同一支渐变铺成那圈 1dp 衬圈，缩略图与卡面观感一致。
  if (style == CameraCardBorderStyle.classic) {
    return const BoxDecoration(
      gradient: PetColors.deviceCardBacking,
      borderRadius: BorderRadius.all(Radius.circular(10)),
    );
  }
  if (style == CameraCardBorderStyle.softFeather) {
    return const BoxDecoration(
      color: Color(0xFFFFFFFF),
      borderRadius: BorderRadius.all(Radius.circular(10)),
      boxShadow: [
        BoxShadow(color: Color(0x3D684535), blurRadius: 4, spreadRadius: 1),
      ],
    );
  }
  return base.copyWith(
    borderRadius: BorderRadius.circular(10),
    boxShadow: const [],
  );
}

/// 样式选择弹层的一行选项。
class _CardStyleOption extends StatelessWidget {
  const _CardStyleOption({
    required this.style,
    required this.selected,
    required this.language,
    required this.onTap,
  });

  final CameraCardBorderStyle style;
  final bool selected;
  final AppLanguage language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DeviceTapTarget(
        onTap: onTap,
        semanticLabel: style.displayLabel(language),
        borderRadius: 16,
        // 2026-11-24 用户口径（逐字）：「里面的每一条的背景能不能不要是灰色，没有
        // 背景卡片不行吗，有选中就行」——未选中行**不再垫灰底**（透明），只剩内容；
        // 选中行改为白底 + 1.5dp 珊瑚发丝框与行尾勾号。
        color: selected ? PetListSelectStyle.face : Colors.transparent,
        pressedColor: PetColors.peach,
        border: selected ? PetListSelectStyle.border : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 32,
                decoration: _cardStylePreviewDecoration(style),
                padding: EdgeInsets.all(
                  style == CameraCardBorderStyle.classic ? 1 : 2,
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    color: PetColors.deviceCardFaceSolid,
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      style.displayLabel(language),
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      style.displaySubtitle(language),
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.micro,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const ComicIcon(
                  LucideIcons.circleCheck,
                  color: PetFlatButtons.washInk,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 状态行的「全能AI已开启」小徽标。
class _AiEnabledBadge extends StatelessWidget {
  const _AiEnabledBadge({required this.messages});

  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5DA4F5), Color(0xFFF59E0B)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        messages.aiEnabledBadge,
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

/// 设备卡片上「全能AI」快捷按钮：扁平口径的主行动档（一条品牌珊瑚渐变 + 一层柔影）。
class DeviceAiActionButton extends StatelessWidget {
  const DeviceAiActionButton({
    required this.onTap,
    this.messages = const DeviceMessageCatalog.chinese(),
    super.key,
  });

  final VoidCallback onTap;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    // 2026-10-30 用户口径（逐字）：「全能 ai 的按钮没有使用统一的红色投影，就专属形象
    // 按钮那种」——从「扁平珊瑚渐变 + 柔影」换成全 App 统一的 3D 珊瑚实体键
    // （[PetSolidActionFace]：主面 40 + 底座 4 = 44dp，与同排奶油键等高）；
    // 图标 13dp、文案 12 号 w800、圆角 14 逐项未动。
    //
    // 2026-11-11 方案 B：总高随同排奶油键 42 → 44；`clip: false` 让面片的落影
    // 真正画到键外（默认 `ClipRRect` 会把 `PetSolidActionFace` 的 boxShadow 整层
    // 裁掉）；落影换成与喂食圆钮同档的 [PetShadows.deviceCardOrb]，右下不再被
    // 卡片裁出硬边。
    return PetPressable(
      onTap: onTap,
      borderRadius: deviceCardActionRadius,
      clip: false,
      semanticLabel: messages.allRoundAiSemantics,
      child: PetSolidActionFace(
        height: deviceCardActionHeight,
        // 与「专属形象」入口（`PetAccentCapsuleFace(height: 40, depth: 4)`）同一档：
        // 圆角 14、底座 4（主面 40），总高与同排奶油键的 44 一致。
        radius: deviceCardActionRadius,
        depth: 4,
        tone: PetSolidActionTone.primary,
        boxShadow: PetShadows.deviceCardOrb,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ComicIcon(
              LucideIcons.sparkles,
              size: 13,
              color: PetFlatButtons.primaryInk,
            ),
            const SizedBox(width: 3),
            Text(
              messages.allRoundAiLabel,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetFlatButtons.primaryInk,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 设备卡片背景的可爱宠物纹理：爪印 + 蜜糖小圆点 + 珊瑚星芒。
///
/// 只做暖白卡底上的极淡底纹装饰（约 9%~12% 透明度），放在所有内容之下，
/// 不参与命中测试；位置按卡片宽高比例锚定，尺寸变化时构图保持不变。
class DeviceCardPattern extends StatelessWidget {
  const DeviceCardPattern({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: DeviceCardPatternPainter()),
      ),
    );
  }
}

/// 纹理绘制：爪印几何复用 PawMark 的 23×22 单位网格，按 [size] 缩放并旋转；
/// 圆点与四角星芒作为点缀散布在标题区两侧与卡片角落。
///
/// 2026-12-02（「设备卡片太素」那一轮）：色值收进 token 并整体提一档 alpha
/// （爪印 20% → 22%、圆点 12/9% → 14/11%、星芒 10% → 13%），位置**只落在卡片那两条
/// 白区里**——中间那条媒体带是不透明的照片 / 地图，画在那里的纹样一律被盖住。
/// 三条白区里各自的实占位（缩略图 42 / 标题行 / 齿轮 44 / 状态行 / 动作按钮 42 /
/// 悬浮圆钮 64）全部让开，落在留白上，见下面每一枚的落点说明。
class DeviceCardPatternPainter extends CustomPainter {
  const DeviceCardPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;

    // 爪印三枚，各钉在一处留白上：
    // - 右上那枚：状态行**右侧**、齿轮方框**下方**（齿轮方框是顶栏行右侧那 44dp，
    //   y 到 55dp 为止；状态行的文字只占左起 90dp 上下）——两处都不压；
    // - 左下那枚：动作按钮**下缘条带**里（42dp 按钮居中在 89dp 白区里，下缘留出
    //   23dp 以上），因此不压按钮文字；顶部那几 dp 掖在按钮后面。
    // - 右下那枚小的：同一条下缘条带，靠右下角。
    _drawPaw(
      canvas,
      Offset(w * 0.90, h * 0.196),
      24,
      -0.28,
      PetColors.deviceCardPatternPaw,
    );
    _drawPaw(
      canvas,
      Offset(w * 0.085, h * 0.953),
      22,
      0.22,
      PetColors.deviceCardPatternPaw,
    );
    _drawPaw(
      canvas,
      Offset(w * 0.935, h * 0.962),
      18,
      -0.12,
      PetColors.deviceCardPatternPaw,
    );

    // 小圆点：标题与齿轮之间的上方留白、状态行右侧、动作按钮下缘条带。
    final honey = Paint()..color = PetColors.deviceCardPatternDotHoney;
    final clay = Paint()..color = PetColors.deviceCardPatternDotClay;
    void dot(Offset center, double radius, Paint paint) {
      canvas.drawCircle(center, radius, paint);
    }

    dot(Offset(w * 0.645, h * 0.072), 2.2, honey);
    dot(Offset(w * 0.705, h * 0.118), 1.4, clay);
    dot(Offset(w * 0.72, h * 0.20), 1.6, honey);
    dot(Offset(w * 0.30, h * 0.955), 1.6, honey);
    dot(Offset(w * 0.375, h * 0.985), 1.2, clay);
    dot(Offset(w * 0.80, h * 0.955), 1.8, honey);

    // 四角星芒：状态行右侧、动作按钮下缘条带左侧。
    _drawSpark(
      canvas,
      Offset(w * 0.60, h * 0.185),
      5,
      PetColors.deviceCardPatternSpark,
    );
    _drawSpark(
      canvas,
      Offset(w * 0.205, h * 0.965),
      4,
      PetColors.deviceCardPatternSpark,
    );
  }

  /// 爪印（掌心 + 四趾）：几何复用 PawMark 的 23×22 单位网格，按 [size]
  /// 缩放并绕中心旋转 [rotation] 弧度。
  void _drawPaw(
    Canvas canvas,
    Offset center,
    double size,
    double rotation,
    Color color,
  ) {
    final scale = size / 23;
    final paint = Paint()..color = color;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    Rect scaledRect(double left, double top, double width, double height) {
      return Rect.fromLTWH(
        (left - 11.5) * scale,
        (top - 11) * scale,
        width * scale,
        height * scale,
      );
    }

    for (final toe in <Rect>[
      scaledRect(0, 7, 6, 7),
      scaledRect(5, 1, 6, 7),
      scaledRect(12, 1, 6, 7),
      scaledRect(17, 7, 6, 7),
    ]) {
      canvas.drawOval(toe, paint);
    }

    canvas.drawRRect(
      RRect.fromRectAndCorners(
        scaledRect(6, 12, 12, 10),
        topLeft: Radius.elliptical(6.6 * scale, 5.5 * scale),
        topRight: Radius.elliptical(6.6 * scale, 5.5 * scale),
        bottomLeft: Radius.elliptical(5.4 * scale, 4.5 * scale),
        bottomRight: Radius.elliptical(5.4 * scale, 4.5 * scale),
      ),
      paint,
    );
    canvas.restore();
  }

  /// 四角星芒：用两段内凹二次贝塞尔拼出圆润的小星星。
  void _drawSpark(Canvas canvas, Offset center, double size, Color color) {
    final r = size;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(
        center.dx + r * 0.24,
        center.dy - r * 0.24,
        center.dx + r,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + r * 0.24,
        center.dy + r * 0.24,
        center.dx,
        center.dy + r,
      )
      ..quadraticBezierTo(
        center.dx - r * 0.24,
        center.dy + r * 0.24,
        center.dx - r,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - r * 0.24,
        center.dy - r * 0.24,
        center.dx,
        center.dy - r,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant DeviceCardPatternPainter oldDelegate) => false;
}
