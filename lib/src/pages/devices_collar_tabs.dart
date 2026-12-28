import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/pet_tokens.dart';
import '../app/providers/app_providers.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../widgets/pet_sticker_icon.dart';
import 'devices_common_tap.dart';
import 'devices_common_types.dart';
import 'devices_collar_function.dart';
import 'devices_collar_pages.dart';
import 'devices_detail_menu.dart';

/// 项圈详情页 tab 容器：底部固定导航切换「地图 / 运动轨迹 / 安全围栏 / 功能」。
///
/// 进入详情默认落在「地图」；各功能页按需首次构建并保活，切换 tab 不丢状态。
/// 顶栏（返回按钮 + 标题）由本容器统一渲染，属于「项圈详情」这一层级，
/// 4 个 tab 切换时返回按钮位置与行为保持一致。
class CollarDetailTabs extends ConsumerStatefulWidget {
  const CollarDetailTabs({
    super.key,
    required this.device,
    required this.petId,
    required this.onBack,
    required this.onSettings,
    required this.onBindPet,
    required this.onNotice,
    this.initialIndex = 0,
    this.initialLocation,
    this.initialLocationFailure,
  });

  final DeviceSummary? device;
  final String petId;
  final VoidCallback onBack;
  final VoidCallback onSettings;

  /// 地图空态「去绑定宠物」：弹出与设置页同一张「选择宠物」弹层（账号还没有任何
  /// 自己管理的宠物时落回「添加宠物」二选一并自动绑定）；分享成员 / 没有设备快照
  /// 时才落回设置页（见 [openCollarPetBindingEntry]）。
  final VoidCallback onBindPet;
  final ValueChanged<String> onNotice;

  /// 进入详情默认展示的 tab（0 地图 / 1 运动轨迹 / 2 安全围栏 / 3 功能），
  /// 由项圈卡片按钮入口决定；点卡片本身仍默认 0（地图）。
  final int initialIndex;

  /// 项圈卡片「地图」按钮预取的实时位置/失败，透传给地图 tab，
  /// 避免进入详情后重复请求实时定位。
  final DeviceLocation? initialLocation;
  final DeviceFailure? initialLocationFailure;

  @override
  ConsumerState<CollarDetailTabs> createState() => _CollarDetailTabsState();
}

class _CollarDetailTabsState extends ConsumerState<CollarDetailTabs> {
  /// tab 的**值**表：`DeviceKind.collar.detailActions`（图标映射、`ValueKey`、
  /// `DeviceFeatureKind.fromLabel` 与 `_select` 匹配都用这串中文值）。
  static final List<String> _labels = DeviceKind.collar.detailActions;

  final List<Widget?> _pages = List<Widget?>.filled(_labels.length, null);
  late final Object _routeScopeKey = Object();
  late int _index;

  /// 「安全围栏」tab 页的句柄：共享顶栏右上角的预览入口要点回该页自己的
  /// `openPreview`（预览返回后按本页 provider 作用域重拉围栏列表）。
  final GlobalKey<CollarFencePageState> _fencePageKey =
      GlobalKey<CollarFencePageState>();

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _labels.length - 1);
  }

  @override
  void didUpdateWidget(covariant CollarDetailTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 绑定宠物成功后共享设备清单会回写 petId，详情层再把新 petId 透传下来。
    // 四个 tab 的页面都是首次构建后保活的，不清掉缓存就会继续用空 petId 请求；
    // 这里只清缓存，tab 选中态与顶栏保持不动，地图按新宠物重新初始化。
    if (oldWidget.petId != widget.petId ||
        oldWidget.device?.deviceId != widget.device?.deviceId) {
      _pages.fillRange(0, _pages.length, null);
    }
  }

  String get _deviceId => widget.device?.deviceId ?? 'preview-collar';

  String get _license => widget.device?.license ?? '';

  void _select(String label) {
    final index = _labels.indexOf(label);
    if (index < 0 || index == _index) return;
    setState(() => _index = index);
  }

  /// 构建某个 tab 的页面；[bottomBarInset] 是底部那条**浮动**导航栏的实际高度，
  /// 各页面用它把贴底元件挪到栏上方（见各自 `bottomBarInset` 的说明）。
  Widget _buildPage(int index, double bottomBarInset) {
    return switch (index) {
      0 => CollarLocationPage(
        deviceId: _deviceId,
        petId: widget.petId,
        license: _license,
        onBack: widget.onBack,
        onNotice: widget.onNotice,
        initialLocation: widget.initialLocation,
        initialLocationFailure: widget.initialLocationFailure,
        showHeader: false,
        bottomBarInset: bottomBarInset,
        // 地图上的「运动轨迹」按钮：切到底部 bar 的「运动轨迹」tab。
        onOpenTrack: () => _select(_labels[1]),
        // 未绑定宠物：已经有宠物时弹「选择宠物」（与设置页同一张弹层，选中后
        // 二次确认再绑定）；一只都没有时才走「添加宠物」二选一，建完自动绑到
        // 这台项圈。分享成员没有绑定权限，由宿主回退到设置页。
        onBindPet: widget.onBindPet,
      ),
      1 => CollarMovementRoutePage(
        petId: widget.petId,
        license: _license,
        deviceId: _deviceId,
        onBack: widget.onBack,
        providerScopeKey: _routeScopeKey,
        showHeader: false,
        bottomBarInset: bottomBarInset,
      ),
      2 => CollarFencePage(
        key: _fencePageKey,
        deviceId: _deviceId,
        petId: widget.petId,
        license: _license,
        canManage: widget.device?.isOwner ?? true,
        onBack: widget.onBack,
        onNotice: widget.onNotice,
        showHeader: false,
        bottomBarInset: bottomBarInset,
      ),
      _ => CollarFunctionPage(
        device: widget.device,
        onBack: widget.onBack,
        onNotice: widget.onNotice,
        onOpenSettings: widget.onSettings,
        showHeader: false,
        bottomBarInset: bottomBarInset,
      ),
    };
  }

  /// 单个 tab 页的挂载壳：4 个 tab **一律走同一条包装链**
  /// （`IgnorePointer > ExcludeSemantics > TickerMode > page`），只靠参数区分当前 /
  /// 非当前页。
  ///
  /// 为什么必须完全一致：包装链一旦不同（原来非当前页多包了 `IgnorePointer` +
  /// `ExcludeSemantics`），切 tab 时这棵子树的 widget 类型链就变了，Element 只能
  /// 整体重建 —— 页面 State（背景淡入进度、地图与播放位置）全丢，切回来先闪一层
  /// 背景底色、再重新拉数据。用户口径 2026-11-19：「切页面的时候会从一个暖白底色
  /// 切换过来……预期是一点暖白底色都不要有，就只是蓝灰的」。
  ///
  /// z 序仍由「当前页放在 children 最后」保证；`ValueKey` 让元素在重排时按 key 复用。
  Widget _tabPageLayer(int index, Widget page) {
    final bool current = index == _index;
    return Positioned.fill(
      key: ValueKey<String>('collar-tab-page-$index'),
      child: IgnorePointer(
        ignoring: !current,
        child: ExcludeSemantics(
          excluding: !current,
          child: TickerMode(enabled: current, child: page),
        ),
      ),
    );
  }

  /// 共享顶栏右侧操作：「地图」是设备设置入口，「运动轨迹」是日期选择，
  /// 「安全围栏」是预览入口（都是与标题同一行、贴右上角的小方按钮），
  /// 「功能」tab 保持占位。
  Widget _buildTrailing(int index, DeviceMessageCatalog messages) {
    if (index == 0) {
      // 用户口径 2026-12-02：「项圈设备地图界面右上角增加一个设备设置的
      // 图片icon，点击后可以进入设备设置界面」。
      //
      // 与「我的」页、其它设备详情页右上角同一份口径：设置齿轮的 3D 成品
      // 贴纸（[PetAssets.settingsGear]），尺寸沿用本页贴纸档 32dp，槽位是
      // 顶栏固定的 42dp；点击走宿主的 [onSettings]（打开项圈设置页）。
      return DeviceTapTarget(
        key: const ValueKey('collar-map-settings'),
        onTap: widget.onSettings,
        semanticLabel: messages.deviceSettingsEntrySemantics(
          messages.productNameFor(DeviceType.collar),
        ),
        borderRadius: 12,
        color: Colors.transparent,
        pressedColor: PetColors.peach,
        child: const Center(
          child: PetStickerIcon(PetAssets.settingsGear, size: 32),
        ),
      );
    }
    if (index == 2) {
      // 用户口径：安全围栏的预览入口贴在右上角、与标题同一行（原来在标题下方
      // 单独占一行）。同一个按钮控件由围栏页导出，动作委托给该页 State。
      return CollarFencePreviewButton(
        onTap: () => _fencePageKey.currentState?.openPreview(),
        messages: messages,
      );
    }
    if (index != 1) return const SizedBox.square(dimension: 42);
    // 2026-12 图标口径：日期入口不再是「白底小方按钮 + 珊瑚细字形」。
    // 2026-10-27 用户口径「所有页面日期选择器按钮的图标」：换成日历成品贴纸，
    // 贴纸自带底色，直接坐在 42dp 顶栏槽位里，不再套底板 / 白面 / 描边。
    return DeviceTapTarget(
      onTap: () => pickCollarRouteDate(context, ref, (
        _routeScopeKey,
        (petId: widget.petId, license: _license, deviceId: _deviceId),
      )),
      semanticLabel: messages.selectCollarRouteDateSemantics,
      borderRadius: 12,
      color: Colors.transparent,
      pressedColor: PetColors.peach,
      child: const Center(
        // 2026-10-30 与轨迹页顶栏同一档：36 → 28 →（「稍微大一些」）**32dp**。
        child: PetStickerIcon(PetAssets.calendarEntryIcon, size: 32),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 底部那条 4 项导航栏**浮动**在页面之上（用户口径 2026-10-13：「地图和导航栏的
    // 圆角处显示的是页面背景，不是地图」）：页面铺满整屏、地图一直画到屏幕底边，
    // 导航栏叠在最上层 —— 它顶部那圈 24dp 圆角外侧露出的就是地图。
    //
    // 页面因此不再靠布局自动避开这条栏（原来的 `Column[Expanded, 栏]` 会留出 82dp），
    // 页内贴底的元件改由各页面自己的 `bottomBarInset` 躲开它，取值与栏高同源。
    final bottomBarInset = deviceDetailMenuHeight(context);
    _pages[_index] ??= _buildPage(_index, bottomBarInset);
    final messages = ref.watch(deviceMessagesProvider);
    final tabTitles = messages.collarTabTitles;
    final safeTop = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        // 页面底：四个 tab **各自在页内**铺「草坪插画 + 高斯模糊」底
        // （`PetAppBackground(paintBaseWhileLoading: false)`）。本层不再重复铺一份：
        // 宿主的设备页已经铺了同款底，多铺一层既多付一次整屏模糊，又会在切 tab 时
        // 先露一层暖白底色（用户口径 2026-11-19：「一点暖白底色都不要有，就只是
        // 蓝灰的」）。
        Positioned.fill(
          child: Stack(
            // 四个 tab **全部保持绘制**（用户口径 2026-10-13：「点击切换一下，
            // 导航菜单就会闪黑一下」；且实测 `adb shell input tap` 注入点击不复现、
            // 真手指按压必现 —— scrcpy 录屏 759 帧亮度全在 230~246，应用 buffer 里
            // 没有黑帧，说明黑的是**显示合成层**那一帧）。
            //
            // 机制：地图 / 运动轨迹 / 安全围栏三页挂的是高德**原生 PlatformView**
            // （Hybrid Composition / SurfaceView）。`Offstage` 与 `IndexedStack`
            // 都会让非当前页**停止绘制**，原生 Surface 随之被摘掉、切回来再挂上，
            // SurfaceFlinger 重建这一层时屏幕上先黑一帧（应用侧抓不到）。
            //
            // 所以这里不再"隐藏"任何一页：所有已构建的页面都在树里、都参与绘制，
            // 只把交互与语义挡掉（`IgnorePointer` + `ExcludeSemantics`），并把
            // 当前页放在**最上层**保证盖住其余页（子级各带稳定 `ValueKey`，切换时
            // 顺序变化不会重建 Element）。`TickerMode` 照旧只让当前页跑动画。
            //
            // 代价：已访问过的页面（含地图）会一直渲染 —— 高德 MapView 在无变化时
            // 不重绘，主要成本是常驻内存；若中低端机吃紧，可退回到"只让地图页常驻"。
            children: [
              for (var i = 0; i < _labels.length; i++)
                if (i != _index)
                  if (_pages[i] case final page?) _tabPageLayer(i, page),
              if (_pages[_index] case final page?) _tabPageLayer(_index, page),
            ],
          ),
        ),
        // 导航栏浮在页面之上（页面里那张地图从它背后一直画到屏幕底边）。
        Positioned(
          right: 0,
          bottom: 0,
          left: 0,
          child: DeviceDetailMenu(
            // 匹配 / ValueKey / 回调仍走 `_labels` 的中文值；
            // 只有展示文案按当前语言取。
            labels: _labels,
            displayLabels: DeviceKind.collar.detailActionLabels(
              messages.language,
            ),
            selectedLabel: _labels[_index],
            onSelected: _select,
            // 用户口径 2026-10-13：「不要有那个宠物头像的样式了，就文字和图标一起
            // 变色就行了」——这条 tab 栏不再接管宠物头像（一级底栏照旧带）。
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: CollarCareHeader(
            title: tabTitles[_index],
            onBack: widget.onBack,
            topInset: safeTop,
            // 顶栏与毛球小屋同口径：不画独立底色，让下面那层「草坪插画 + 模糊」
            // 背景从标题栏透出来（用户口径 2026-10-23：「四个页面顶部标题栏还是
            // 没变」——原来这块是实色 `collarCareHeaderBackground`）。
            transparent: true,
            trailing: _buildTrailing(_index, messages),
          ),
        ),
      ],
    );
  }
}
