import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/pet_tokens.dart';
import '../widgets/comic_icon.dart';
import '../widgets/nav_pet_avatar.dart';
// 其它设备动作菜单的自绘字形里仍用 `SafetyFencePainter`（§52 不扩散）。
import '../widgets/safety_fence_icon.dart';
import '../widgets/tab_selection_motion.dart';
import 'devices_common.dart';

import '../theme/pet_typography.dart';

/// 底部动作菜单配色：沿用本组件 2026-10-13 之前逐像素验收过的取值，
/// 只是抽成命名常量供选中动画逐帧内插（取值一个未改）。
const _menuSurface = Color(0xFAFFFFFF);
const _menuShadow = Color(0x1256372A);
// 2026-11-12 用户口径（逐字）：「设备页面的底部也要对应改一下」——设备详情底栏
// 选中色与一级底栏一起改为主行动按钮的珊瑚红 `PetColors.coral`（`#FA6247`）。
const _menuSelectedInk = PetColors.coral;
const _menuIdleInk = Color(0xFF4B5563);

/// 栏高与项内容几何：栏高 82、项内的「图标位」固定 36（与跟随头像同高）。
///
/// 2026-10-13 真机复核（用户口径）：「项圈设备底部导航栏大一些，现在头像图标都挡住
/// 文字了，然后另外也不需要那个浅红色的背景切换了」——头像 36dp 比原来的项图标 21dp
/// 高且贴得紧，直接叠上去会压住文字；因此把图标位抬到与头像同高（选中项的头像正好
/// 盖住这一格），并去掉原先那块浅桃选中高亮块（选中态改由跟随头像 + 文字颜色表达，
/// 与一级底栏 docked 态同一语言）。
///
/// 第二轮（同一用户口径）：「底部导航栏大小和毛球小屋那个底部的一样，文字、图标
/// 大小都一样，导航栏顶部也没有灰色的边线」——栏高对齐一级底栏 docked 面
/// （`PetNavSolidSurface`：82 + 安全区 / 2），图标本体 21 → 24、图标与文字间距
/// 4 → 2、文字改走 `PetType.fixedTextScaler`（与一级底栏同一档），并**去掉**面板的
/// top / left / right 三条描边：一级底栏那条栏面本身没有描边，只有落影。
const double _menuHeight = 82;
const double _iconSlotHeight = 36;

/// 中间突起的圆形行动（2026-11-16：带摄像头喂食器的「立即喂食」）几何。
///
/// 参考商户端底栏的「核销」：圆形按钮从栏面向上突起一部分，文字与其它 tab 同一行。
const double _raisedSlotWidth = 86;
const double _raisedOrbSize = 64;
const double _raisedLabelBottom = 5;

/// 底栏的**基础栏高**（不含折算后的底部安全区），供容器算「底部被占据了多高」用。
///
/// 公开出来是为了让项圈详情 tab 容器给页面算底部避让量时用**同一份**栏高口径
/// （§56：这类几何只允许一处定义，容器里不许再写一遍 82）。
const double deviceDetailMenuBaseHeight = _menuHeight;

/// 这条底栏在 [context] 下的**实际高度**（基础栏高 + 折算后的安全区）：
/// 与组件 [DeviceDetailMenu.build] 里的 `height` 同源，容器据此给页面底部避让。
double deviceDetailMenuHeight(BuildContext context) =>
    deviceDetailMenuBaseHeight + MediaQuery.paddingOf(context).bottom / 2;

/// 底栏图标的**字形画布**（所有字形几何都按这个 21 方画布书写）与**视觉尺寸**
/// （对齐一级底栏的 24，用户口径 2026-10-13：「文字、图标大小都一样」）：两者之间
/// 整体等比缩放，五个字形不用逐个改坐标，描边也同比放大（1.8 → 约 2.06）。
const double _iconCanvasSize = 21;
const double _iconVisualScale = 24 / _iconCanvasSize;

/// 项圈详情底栏四格的**扁平图标规格**：一枚 Material 字形 + 一支底板基色。
///
/// 用户口径 2026-12：项圈设备页面「除了返回按钮，所有的图标全部重新做成扁平化的，
/// 参考我的页面和底部导航栏四个按钮的实现」——即与一级底栏、`我的`页菜单同一套
/// 图标材质。
///
/// 图标素材的演进：2026-10-23 起换成需求方给的四枚 3D 成品位图
/// （`PetAssets.collarAction*`，192×192、32dp 展示）；**2026-10-26 又换了一版**
/// （用户口径「替换项圈设备底部的四个按钮为这个里面的」，取 `app资源/图标/` 里的
/// `icon-map` / `icon-route` / `icon-fence` / `icon-grid`，256×256、34dp 展示）。
/// 「实色渐变底板 + 单色负形」的 [ComicIcon] 始终只作为缺图回落，本次不动。
///
/// 为什么是这几个 key：底栏的图标映射按中文字面值匹配（值不翻译）。项圈详情页的
/// 四个 tab（地图 / 运动轨迹 / 安全围栏 / 功能）之外，2026-11-09 起喂食器详情页
/// 的三格（立即喂食 / 喂食计划 / 喂食记录）也走贴纸；其余设备（猫砂盆 / 饮水机 /
/// 摄像机）的动作菜单仍旧走自绘描边字形 [_DetailMenuIconPainter]（§52）。
///
/// 色相与地图 / 围栏页既有的功能色一一对应：地图=天蓝、轨迹=珊瑚、围栏=绿、
/// 功能=蜜金；底板亮端 / 暗端由 `PetGradientIcons` 现算，不另存色号（§51）。
class _FlatGlyphSpec {
  const _FlatGlyphSpec(this.imageAsset, this.face, {this.size});

  /// 位图图标（`PetAssets.collarAction*`：地图 / 运动轨迹 / 安全围栏 / 功能）。
  final String imageAsset;

  /// 底板基色（`PetColors.iconFace*`）：只在位图缺失、回落到 [ComicIcon] 时用。
  final Color face;

  /// 该图标的单独尺寸；为空时用 [DeviceDetailMenu.flatGlyphSize]。
  ///
  /// 2026-11-12：3D 成品图自带透明留白（内容约占 92%），在统一尺寸下看起来比
  /// 满幅位图小，可按图标单独给一档（如喂食器 34）。
  final double? size;
}

const Map<String, _FlatGlyphSpec> _flatGlyphs = <String, _FlatGlyphSpec>{
  '地图': _FlatGlyphSpec(PetAssets.collarActionMap, PetColors.iconFaceSky),
  '运动轨迹': _FlatGlyphSpec(PetAssets.collarActionRoute, PetColors.iconFaceCoral),
  '安全围栏': _FlatGlyphSpec(PetAssets.collarActionFence, PetColors.iconFaceGreen),
  '功能': _FlatGlyphSpec(PetAssets.collarActionSettings, PetColors.iconFaceAmber),
  // 2026-11-09 用户口径（逐字）：「我说进入的详情页底部导航栏」——喂食器详情页底栏
  // 三格（立即喂食 / 喂食计划 / 喂食记录）换成成品 3D 贴纸：饭碗、日历 + 饭碗、
  // 剪贴板 + 爪印。图标位几何沿用 [_flatGlyphSize]（34dp），与项圈四格同档；
  // `face` 只在贴纸缺失、回落 [ComicIcon] 时用。
  // 2026-11-12：无摄像头喂食器详情底栏的「设备」格用需求方给的喂食器 3D 成品图。
  '喂食器': _FlatGlyphSpec(
    PetAssets.feederDeviceEntryIcon,
    PetColors.iconFaceCoral,
    // 2026-11-12 用户口径（逐字）：「底部导航栏喂食器的图标咋那么小，要跟功能
    // 差不多」——3D 成品图放大到 34，与 28 的功能位图视觉体量对齐。
    size: 34,
  ),
  '立即喂食': _FlatGlyphSpec(PetAssets.deviceFeedBowlIcon, PetColors.iconFaceCoral),
  '喂食计划': _FlatGlyphSpec(PetAssets.deviceFeedPlanIcon, PetColors.iconFaceAmber),
  '喂食记录': _FlatGlyphSpec(
    PetAssets.deviceFeedRecordIcon,
    PetColors.iconFaceGreen,
  ),
  // 2026-11-11 用户口径：「给这个摄像头界面增加一个底部 bar 回看的标签页」——
  // 只有 `cameraAbility=1` 的喂食器详情底栏会出现这一格（在「立即喂食」左边）。
  // 贴纸直接复用摄像头直播页「回看」入口那张（`播放-回看.png`：胶片 + 播放三角 +
  // 回环箭头），和同栏三枚喂食器 3D 贴纸是同一套材质；`face` 只在缺图回落时用。
  '回看': _FlatGlyphSpec(
    PetAssets.cameraPlaybackEntryIcon,
    PetColors.iconFaceSky,
  ),
};

/// 图标框边长：2026-10-26 的成品贴纸自带 4% 透明留白（内容约占 92.6%），
/// 32 → **34** 才与上一版 32dp 满幅位图的可见体量对齐；图标位 [_iconSlotHeight]
/// 仍是 36，34 的方框留 1dp 呼吸边，行高与文字位置不动。
const double _flatGlyphSize = 34;

/// 设备详情页底部动作菜单：横向按钮 + 可选的跟随头像选中态。
///
/// 项圈详情页把它作为固定 tab 栏使用（[selectedLabel] 传入当前 tab），
/// 其它设备类型详情页仍作为动作入口使用（不传选中项，则没有选中态、
/// 也没有选中动画，只有按压反馈）。
///
/// 选中反馈（用户口径 2026-10-13）：
/// - 第一轮「底部 tab 点击切换效果很 low」：项内容不再瞬间跳变，图标与文字颜色
///   同步渐变、选中项轻微放大、取消选中项轻微缩暗，节奏取共享的
///   `tabSelectionItemVisual`（`lib/src/widgets/tab_selection_motion.dart`）。
/// - 第二轮「最好跟一级页面一样带有当前宠物头像的图标切换效果」：传 [showAvatar] 后
///   选中那一格的图标位置由**当前宠物头像**接管（36dp，与一级底栏同一枚
///   `NavPetAvatar`），切换时头像从旧格滑到新格并按同一档曲线回弹缩放——几何取共享的
///   `tabAvatarLeft` / `tabAvatarScale`。
/// - 第三轮（真机复核）「大一些 / 头像挡住文字 / 不要浅红色背景」：栏高放到
///   [_menuHeight]，项内图标位抬到 [_iconSlotHeight]（与头像同高，头像正好盖住它、
///   不压文字），并**去掉**原先那块浅桃**选中**高亮块 —— 选中态只由跟随头像与文字颜色
///   表达，与一级底栏 docked 态同一语言。
/// - 第四轮（真机复核）「按压…还是有个浅红色的，要去掉」：**按压**那层浅桃底色
///   （`#FFF0E9`）也去掉 —— 按压不再改变底色，只有选中态动画表达状态。
/// - 第五轮（2026-12 图标口径）：项圈详情那四格（地图 / 运动轨迹 / 安全围栏 / 功能）
///   换成与一级底栏、「我的」页菜单同一套**实色渐变扁平 + 单色负形图形**
///   （见 [_flatGlyphs]）；其它设备的动作菜单仍是 21 画布自绘字形，版位与点击不变。
///
/// 国际化口径（SPEC §1.3「值不翻译」）：[labels] / [selectedLabel] /
/// [onSelected] 全程使用**中文字面值**——图标映射、`ValueKey`
/// (`devices-detail-action-<label>`) 与 `DeviceFeatureKind.fromLabel` 都按值匹配。
/// 展示文案单独走 [displayLabels]（调用方传 `DeviceKind.detailActionLabels(language)`），
/// 不传时回落 [labels]（等价于中文态）。
class DeviceDetailMenu extends StatefulWidget {
  const DeviceDetailMenu({
    super.key,
    required this.labels,
    required this.selectedLabel,
    required this.onSelected,
    this.displayLabels,
    this.showAvatar = false,
    this.petImage,
    this.petImageUrl,
    this.avatarKeyPrefix = 'collar-nav-pet',
    this.flatGlyphSize = _flatGlyphSize,
    this.raisedActionLabel,
    this.raisedActionDisplayLabel,
  });

  final List<String> labels;

  /// 与 [labels] 一一对应的展示文案；仅用于 Text / 读屏标签。
  final List<String>? displayLabels;

  final String? selectedLabel;
  final ValueChanged<String> onSelected;

  /// 是否渲染跟随选中的宠物头像（见类文档）。
  final bool showAvatar;

  /// 头像网络图缺失 / 加载中时的本地素材；缺省用萨摩耶素材（与一级底栏一致）。
  final String? petImage;
  final String? petImageUrl;

  /// 头像内部 `ValueKey` 前缀：两条底栏可能同时在一棵树里，必须各持一套 key。
  final String avatarKeyPrefix;

  /// 位图图标位的边长；默认 [_flatGlyphSize]（34）。
  ///
  /// 2026-11-12 用户口径（逐字）：「功能图标怎么那么大呀」——无摄像头喂食器底栏
  /// 「功能」一格图标偏大，调用方传 28 调小（项圈等其它底栏仍用默认 34）。
  final double flatGlyphSize;

  /// 中间突起的圆形行动（2026-11-16 用户口径：像商户端「核销」那样在底栏突出一块，
  /// 用作带摄像头喂食器的「立即喂食」）。
  ///
  /// 走与 [labels] 同一套回传：点按后回调 `onSelected(raisedActionLabel)`；
  /// 图标按 `_flatGlyphs` 的 label 映射（`立即喂食` 已有 3D 饭碗贴纸），展示文案走
  /// [raisedActionDisplayLabel]。为空时底栏布局与改造前逐项一致。
  final String? raisedActionLabel;
  final String? raisedActionDisplayLabel;

  @override
  State<DeviceDetailMenu> createState() => _DeviceDetailMenuState();
}

class _DeviceDetailMenuState extends State<DeviceDetailMenu>
    with TickerProviderStateMixin {
  /// 选中项的进度：0 = 还是旧项，1 = 已落到新项（静止态恒为 1）。驱动项内容的
  /// 缩放 / 淡出（不再驱动高亮块——那块浅桃背景已按真机口径去掉）。
  late final AnimationController _selection;

  /// 跟随头像的滑动进度：与 [_selection] 同一时长、同一档曲线，独立推进。
  late final AnimationController _avatar;

  /// 头像顶边到栏内容区顶部的距离。
  ///
  /// 栏高 [_menuHeight]（82）− 上下内边距各 8 = 内容区 66；项内容（图标位
  /// [_iconSlotHeight] 36 + 间距 2 + 文字 12×1.5 = 18）共 56，居中后图标位顶边落在
  /// (66 − 56) / 2 = 5 —— 头像与图标位同高、同起点，所以它正好盖住选中项的图标，
  /// **不会**压到下面那行文字（设备页文字固定 12 号、走 `PetType.fixedTextScaler`，
  /// 这个位置与系统字号档无关）。
  static const double _avatarTop = 5;

  /// 上一次选中的下标：头像从这一项出发。-1 = 此前没有任何选中项
  /// （动作菜单模式，或首次构建时还没有当前 tab）。
  int _previousIndex = -1;

  /// 「系统减少动效」开关，缓存到 `didChangeDependencies`：
  /// `didUpdateWidget` 里要据此决定「直接落到终态」还是「播一轮滑动」。
  bool _animationsDisabled = false;

  int _indexOf(List<String> labels, String? label) =>
      label == null ? -1 : labels.indexOf(label);

  int get _selectedIndex => _indexOf(widget.labels, widget.selectedLabel);

  @override
  void initState() {
    super.initState();
    _selection = AnimationController(
      vsync: this,
      duration: PetMotion.tabSelection,
      value: 1,
    );
    // 头像与高亮块同一时长：进入页面时头像已在当前 tab 上，不播入场动画。
    _avatar = AnimationController(
      vsync: this,
      duration: PetMotion.tabSelection,
      value: 1,
    );
    // 首次构建不播动画：高亮块直接出现在当前 tab 上。
    _previousIndex = _selectedIndex;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animationsDisabled = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(covariant DeviceDetailMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = _indexOf(oldWidget.labels, oldWidget.selectedLabel);
    final next = _indexOf(widget.labels, widget.selectedLabel);
    // 选中项没变（重复点当前 tab、或只是展示文案 / 语言变了）：不重放动画。
    if (previous == next) return;
    if (_animationsDisabled || previous < 0 || next < 0) {
      // 关掉动效、或没有可用的起点 / 终点（动作菜单模式）：直接落到终态，不播中间帧。
      _previousIndex = next;
      _selection.value = 1;
      _avatar.value = 1;
      return;
    }
    _previousIndex = previous;
    unawaited(_selection.forward(from: 0));
    // 头像与高亮块同步出发（各自的控制器，同一时长与曲线）。
    unawaited(_avatar.forward(from: 0));
  }

  @override
  void dispose() {
    _selection.dispose();
    _avatar.dispose();
    super.dispose();
  }

  /// 第 [index] 个动作的展示文案：英文缺失或列表长度不足时回落中文值。
  String _displayLabel(int index) {
    final labels = widget.displayLabels;
    if (labels == null || index >= labels.length) return widget.labels[index];
    return labels[index];
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = _selectedIndex;
    // 与一级底栏（毛球小屋那条）同一口径：底部安全区只折算**一半**加进栏高，另一半
    // 让内容整体下沉半格 —— 整段都算进栏高会让 iOS 上这条栏比安卓高出一个安全区。
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final dockedExtraHeight = safeBottom / 2;
    final verticalPadding = 8 + dockedExtraHeight / 2;
    return Container(
      key: const ValueKey('devices-detail-menu'),
      // 实际高度与容器算避让量用的 [deviceDetailMenuHeight] 是同一份口径。
      height: deviceDetailMenuHeight(context),
      padding: EdgeInsets.fromLTRB(8, verticalPadding, 8, verticalPadding),
      decoration: const BoxDecoration(
        color: _menuSurface,
        // 不带描边（用户口径 2026-10-13：顶部不要那条灰线）：一级底栏的栏面同样
        // 没有描边，只靠这一层落影与页面分界。
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(color: _menuShadow, offset: Offset(0, -8), blurRadius: 20),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final raisedLabel = widget.raisedActionLabel;
          if (raisedLabel != null) {
            return _buildRaisedLayout(
              constraints: constraints,
              selectedIndex: selectedIndex,
              raisedLabel: raisedLabel,
            );
          }
          final itemWidth = constraints.maxWidth / widget.labels.length;
          return Stack(
            // 不裁剪：头像在缩放回弹（最高 1.05）的那几帧会略微溢出内容区，但仍在
            // 栏面 8dp 内边距之内（主底栏同款处理）。
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  for (var i = 0; i < widget.labels.length; i++)
                    _buildAction(i, selectedIndex),
                ],
              ),
              // 跟随头像画在项内容**之上**（与一级底栏同序）：它就是选中那一格的
              // 「图标」，切换时从旧格滑到新格。
              if (widget.showAvatar && selectedIndex >= 0)
                _buildAvatar(selectedIndex, itemWidth),
            ],
          );
        },
      ),
    );
  }

  /// 中间突起圆形行动参与后的底栏：左右两组 tab 在剩余宽度内均分，圆形行动居中。
  ///
  /// 当前只有带摄像头喂食器（2 格：回看 / 喂食计划）使用；左组
  /// `labels.length ~/ 2` 格、右组其余格（2 格时左右各 1，圆钮正好居中），保证
  /// 阅读顺序不变。
  Widget _buildRaisedLayout({
    required BoxConstraints constraints,
    required int selectedIndex,
    required String raisedLabel,
  }) {
    final mid = widget.labels.length ~/ 2;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < mid; i++) _buildAction(i, selectedIndex),
            ],
          ),
        ),
        SizedBox(
          width: _raisedSlotWidth,
          height: constraints.maxHeight,
          child: _buildRaisedAction(
            label: raisedLabel,
            contentHeight: constraints.maxHeight,
          ),
        ),
        Expanded(
          child: Row(
            children: [
              for (var i = mid; i < widget.labels.length; i++)
                _buildAction(i, selectedIndex),
            ],
          ),
        ),
      ],
    );
  }

  /// 突起的圆形行动 + 与其它 tab 同一行的文字。
  ///
  /// 圆形按 [contentHeight] 反推位置：底边落在文字上方 2dp，顶部溢出栏面（父级
  /// 不裁剪）。白描边充当「嵌进栏面」的缺口，阴影与设备卡片圆钮同一档。
  Widget _buildRaisedAction({
    required String label,
    required double contentHeight,
  }) {
    final display = widget.raisedActionDisplayLabel ?? label;
    final spec = _flatGlyphs[label];
    final labelTop = contentHeight - _raisedLabelBottom - 18;
    final circleBottom = labelTop - 2;
    final circleTop = circleBottom - _raisedOrbSize;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: (_raisedSlotWidth - _raisedOrbSize) / 2,
          top: circleTop,
          child: SizedBox.square(
            dimension: _raisedOrbSize,
            child: DeviceTapTarget(
              onTap: () => widget.onSelected(label),
              semanticLabel: display,
              borderRadius: _raisedOrbSize / 2,
              gradient: PetFlatButtons.primaryFace,
              pressedColor: PetFlatButtons.pressedFace,
              border: Border.all(color: _menuSurface, width: 3),
              boxShadow: PetShadows.deviceCardOrb,
              child: Center(
                child: spec != null
                    ? Image.asset(
                        spec.imageAsset,
                        width: 30,
                        height: 30,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        excludeFromSemantics: true,
                      )
                    : const Icon(
                        LucideIcons.utensils,
                        size: 28,
                        color: PetColors.onCoral,
                      ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: _raisedLabelBottom,
          child: Text(
            display,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: _menuIdleInk,
              fontSize: PetTextSize.caption / PetType.fixedScale,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
      ],
    );
  }

  /// 跟随当前宠物的头像层（见 [DeviceDetailMenu.showAvatar]）。
  ///
  /// 位置 / 缩放全部来自共享几何 `tabAvatarLeft` / `tabAvatarScale`；关掉动效时直接
  /// 落在目标格。
  Widget _buildAvatar(int selectedIndex, double itemWidth) {
    return AnimatedBuilder(
      key: ValueKey<String>('${widget.avatarKeyPrefix}-motion'),
      animation: _avatar,
      builder: (context, child) {
        final progress = _animationsDisabled ? 1.0 : _avatar.value;
        return Positioned(
          left: tabAvatarLeft(
            progress: progress,
            previousIndex: _previousIndex,
            selectedIndex: selectedIndex,
            itemWidth: itemWidth,
          ),
          top: _avatarTop,
          child: IgnorePointer(
            child: Transform.scale(
              scale: _animationsDisabled ? 1 : tabAvatarScale(progress),
              child: child,
            ),
          ),
        );
      },
      child: NavPetAvatar(
        keyPrefix: widget.avatarKeyPrefix,
        petImage: widget.petImage ?? PetAssets.petSamoyed,
        networkUrl: widget.petImageUrl,
        // 这条底栏没有「宠物那一项」（4 项都是设备功能）：头像始终代表当前宠物，
        // 边光常亮，不像一级底栏那样按是否停在毛球小屋收暗。
        highlighted: true,
      ),
    );
  }

  Widget _buildAction(int index, int selectedIndex) {
    final label = widget.labels[index];
    final selected = index == selectedIndex;
    final displayLabel = _displayLabel(index);
    return Expanded(
      key: ValueKey('devices-detail-action-$label'),
      child: AnimatedBuilder(
        animation: _selection,
        builder: (context, child) {
          if (_animationsDisabled) return child!;
          final visual = tabSelectionItemVisual(
            progress: _selection.value,
            index: index,
            previousIndex: _previousIndex,
            selectedIndex: selectedIndex,
          );
          return Opacity(
            opacity: visual.opacity,
            child: Transform.scale(scale: visual.scale, child: child),
          );
        },
        child: DeviceTapTarget(
          onTap: () => widget.onSelected(label),
          semanticLabel: displayLabel,
          borderRadius: 12,
          // 按压**不加任何底色**（用户口径 2026-10-13：「按压…还是有个浅红色的，
          // 要去掉」）：这一格按下时的即时观感由选中态动画（缩放 + 颜色渐变）承担，
          // 底色保持全透明——`DeviceTapTarget` 的静止 / 按压两端都是透明色，
          // 120ms 过渡也就没有中间帧（同色相归一化保证 lerp 不经过黑）。
          child: TweenAnimationBuilder<double>(
            duration: _animationsDisabled
                ? Duration.zero
                : PetMotion.tabSelectionColor,
            tween: Tween<double>(end: selected ? 1 : 0),
            curve: Curves.ease,
            builder: (context, progress, _) {
              final ink = Color.lerp(_menuIdleInk, _menuSelectedInk, progress)!;
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 图标位固定 [_iconSlotHeight]（与跟随头像同高）：头像正好盖住
                  // 选中项的这一格，文字因此始终落在它下方，不会被压住
                  // （用户口径 2026-10-13 真机复核）。
                  SizedBox(
                    height: _iconSlotHeight,
                    child: Center(
                      child: switch (_flatGlyphs[label]) {
                        // 项圈四格：2026-10-26 换上的四枚功能位图（地图 / 运动轨迹 /
                        // 安全围栏 / 功能）；位图缺失时回落渐变底板字形。
                        _FlatGlyphSpec spec => Image.asset(
                          spec.imageAsset,
                          width: spec.size ?? widget.flatGlyphSize,
                          height: spec.size ?? widget.flatGlyphSize,
                          filterQuality: FilterQuality.medium,
                          excludeFromSemantics: true,
                          errorBuilder: (context, error, stackTrace) =>
                              ComicIcon(
                                LucideIcons.layoutGrid,
                                size: spec.size ?? widget.flatGlyphSize,
                                color: spec.face,
                                plate: true,
                              ),
                        ),
                        // 其它设备的动作菜单：保留 21 画布自绘字形（§52 不扩散）。
                        null => SizedBox.square(
                          dimension: _iconCanvasSize * _iconVisualScale,
                          child: Transform.scale(
                            scale: _iconVisualScale,
                            child: SizedBox.square(
                              dimension: _iconCanvasSize,
                              child: CustomPaint(
                                painter: _DetailMenuIconPainter(
                                  // 图标映射按中文值匹配（值不是文案），展示才按语言。
                                  label,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      },
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    displayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    // 与一级底栏同一档（2026-10-13 用户口径「文字大小一样」）：
                    // 固定 12 号、不随系统字号档变化，两栏文字在任何机型上等大。
                    textScaler: PetType.fixedTextScaler,
                    style: TextStyle(
                      color: ink,
                      fontSize: PetTextSize.caption / PetType.fixedScale,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DetailMenuIconPainter extends CustomPainter {
  const _DetailMenuIconPainter(this.label, {this.color = _menuIdleInk});

  final String label;
  final Color color;

  /// 字形笔画的基准线宽（21 画布口径）。
  static const double _strokeWidth = 1.8;

  /// 归一化目标框：21 画布内居中的 18 见方。
  static const Rect _glyphBox = Rect.fromLTWH(1.5, 1.5, 18, 18);

  /// 项圈 tab 栏四格字形在 21 画布上的**含描边**包围盒（笔画范围再外扩半个线宽）。
  ///
  /// 这四个字形原先各画各的尺子：外接宽 17.8~19.8、垂直中心从 10.5 到 11.5 都不同，
  /// 四格并排就是用户 2026-10-13 报的「图标不一样大，导致不在一个水平线」。这里给每支
  /// 记下自己的真实盒子，绘制时统一等比 contain 进 [_glyphBox] 并把线宽反向补偿，
  /// 于是四格视觉外接尺寸一致、中心都落在画布正中。
  ///
  /// 未收录的 label 返回 null → 原样绘制，其它设备的动作菜单一个字都没动。
  static const Map<String, Rect> _glyphBounds = <String, Rect>{
    // 三折地图：x 1.5~19.5、y 2.5~18.5。
    '地图': Rect.fromLTRB(0.6, 1.6, 20.4, 19.4),
    // 起终点圆 (5,17) / (17,5) 半径 2 + 中间曲线。
    '运动轨迹': Rect.fromLTRB(2.1, 2.1, 19.9, 19.9),
    // 小屋：x 3~19、y 3~20（SafetyFencePainter 的 21 设计稿）。
    '安全围栏': Rect.fromLTRB(2.1, 2.1, 19.9, 20.9),
    // 2×2 宫格：四枚 7.5 方格，覆盖 2.25~18.75。
    '功能': Rect.fromLTRB(1.35, 1.35, 19.65, 19.65),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = _glyphBounds[label];
    // 归一化：先把该字形的包围盒中心对到目标框中心，再等比缩放进目标框。
    final scale = bounds == null
        ? 1.0
        : math.min(
            _glyphBox.width / bounds.width,
            _glyphBox.height / bounds.height,
          );
    if (bounds != null) {
      canvas.save();
      canvas.translate(_glyphBox.center.dx, _glyphBox.center.dy);
      canvas.scale(scale);
      canvas.translate(-bounds.center.dx, -bounds.center.dy);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      // 线宽反向补偿：归一化放大 / 缩小之后，屏幕上的笔画粗细仍是 [_strokeWidth]。
      ..strokeWidth = _strokeWidth / scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // 项圈底栏第一格「地图」：标准折叠地图字形（三折面板 + 两条折缝）。
    //
    // 此前没有这一支，`地图` 落到文件末尾的兜底分支（5 条高低不一的竖线），
    // 看上去像音波而不是地图；用户口径 2026-10-13：「这个页面底部导航栏的地图
    // 的图标不像是地图，要使用标准的地图图标样式」。
    //
    // 几何：0~21 画布内留 1.5 边距（宽 18 / 高 16，中心 10.5 与画布中心重合），
    // 与同文件其它字形同一把尺子；三折各宽 6，折缝在 x=7.5 / 13.5。
    if (label == '地图') {
      canvas.drawPath(
        Path()
          ..moveTo(1.5, 5)
          ..lineTo(7.5, 2.5)
          ..lineTo(13.5, 5)
          ..lineTo(19.5, 2.5)
          ..lineTo(19.5, 16)
          ..lineTo(13.5, 18.5)
          ..lineTo(7.5, 16)
          ..lineTo(1.5, 18.5)
          ..close(),
        paint,
      );
      canvas.drawLine(const Offset(7.5, 2.5), const Offset(7.5, 16), paint);
      canvas.drawLine(const Offset(13.5, 5), const Offset(13.5, 18.5), paint);
    } else if (label == '功能') {
      // 项圈底栏第四格「功能」：2×2 宫格（功能入口集合的通用字形）。
      //
      // 它此前和旧「地图」一起落到文件末尾的兜底分支（5 条高低不一的竖线），
      // 看着像音波而不是功能（用户口径 2026-10-13：「功能按钮也要做一个合适的」）。
      // 几何：0~21 画布内的四枚 7.5 见方圆角方格，起点 2.25 / 11.25 —— 覆盖
      // 2.25~18.75，中心 10.5 与画布中心重合（与「地图」同一把尺子）。
      for (final corner in const <Offset>[
        Offset(2.25, 2.25),
        Offset(11.25, 2.25),
        Offset(2.25, 11.25),
        Offset(11.25, 11.25),
      ]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(corner.dx, corner.dy, 7.5, 7.5),
            const Radius.circular(2),
          ),
          paint,
        );
      }
    } else if (label == '声光报警') {
      canvas.drawPath(
        Path()
          ..moveTo(15.5, 9.8)
          ..cubicTo(15.5, 6.9, 13.3, 4.7, 10.5, 4.7)
          ..cubicTo(7.7, 4.7, 5.5, 6.9, 5.5, 9.8)
          ..cubicTo(5.5, 14.6, 2.8, 14.6, 2.8, 16.8)
          ..lineTo(18.2, 16.8)
          ..cubicTo(18.2, 14.6, 15.5, 14.6, 15.5, 9.8),
        paint,
      );
      canvas.drawLine(const Offset(8.5, 19.2), const Offset(12.5, 19.2), paint);
      // 顶部光线：表示「光」。
      canvas.drawLine(const Offset(10.5, 1.4), const Offset(10.5, 3.6), paint);
      canvas.drawLine(const Offset(7.1, 2.6), const Offset(8.4, 3.8), paint);
      canvas.drawLine(const Offset(13.9, 2.6), const Offset(12.6, 3.8), paint);
      // 右侧声波：表示「声」。
      canvas.drawArc(
        const Rect.fromLTWH(16, 10.6, 3.8, 3.8),
        -math.pi / 3,
        math.pi * 2 / 3,
        false,
        paint,
      );
      canvas.drawArc(
        const Rect.fromLTWH(17.6, 9.2, 3.2, 3.2),
        -math.pi / 3,
        math.pi * 2 / 3,
        false,
        paint,
      );
    } else if (label == '语音对讲') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(8, 2, 6, 12),
          const Radius.circular(3),
        ),
        paint,
      );
      canvas.drawArc(
        const Rect.fromLTWH(4, 6, 14, 12),
        0,
        math.pi,
        false,
        paint,
      );
      canvas.drawLine(const Offset(11, 18), const Offset(11, 21), paint);
      canvas.drawLine(const Offset(8, 21), const Offset(14, 21), paint);
    } else if (label == '运动轨迹') {
      canvas.drawCircle(const Offset(5, 17), 2, paint);
      canvas.drawCircle(const Offset(17, 5), 2, paint);
      canvas.drawPath(
        Path()
          ..moveTo(7, 17)
          ..cubicTo(14, 17, 9, 7, 15, 7),
        paint,
      );
    } else if (label == '安全围栏') {
      // 它自带 21 设计稿的等比换算（与本草图同尺），只需把线宽按归一化补偿后传进去。
      SafetyFencePainter(
        color: color,
        strokeWidth: _strokeWidth / scale,
      ).paint(canvas, size);
    } else if (label == '立即喂食' || label == '立即清理') {
      canvas.drawPath(
        Path()
          ..moveTo(12, 1)
          ..lineTo(4, 12)
          ..lineTo(10, 12)
          ..lineTo(9, 21)
          ..lineTo(18, 8)
          ..lineTo(12, 8)
          ..close(),
        paint,
      );
    } else if (label == '喂食计划' || label == '清理计划') {
      canvas.drawRect(const Rect.fromLTWH(3, 5, 16, 15), paint);
      canvas.drawLine(const Offset(3, 9), const Offset(19, 9), paint);
      canvas.drawLine(const Offset(7, 2), const Offset(7, 7), paint);
      canvas.drawLine(const Offset(15, 2), const Offset(15, 7), paint);
    } else if (label == '喂食记录' || label == '饮水记录') {
      canvas.drawLine(const Offset(5, 20), const Offset(5, 10), paint);
      canvas.drawLine(const Offset(11, 20), const Offset(11, 4), paint);
      canvas.drawLine(const Offset(17, 20), const Offset(17, 13), paint);
    } else if (label == '如厕记录') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(4, 3, 14, 18),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.drawRect(const Rect.fromLTWH(8, 1, 6, 4), paint);
      canvas.drawLine(const Offset(7, 10), const Offset(15, 10), paint);
      canvas.drawLine(const Offset(7, 14), const Offset(15, 14), paint);
      canvas.drawLine(const Offset(7, 18), const Offset(12, 18), paint);
    } else {
      // 兜底：只给**未收录**的 label（新增动作还没画字形时）一个不空白的占位，
      // 不再承担「地图 / 功能」这两格 —— 它们各有专属分支（见上）。
      for (var i = 0; i < 5; i++) {
        final x = 3.0 + i * 4;
        final top = [9.0, 6.0, 9.0, 4.0, 8.0][i];
        final bottom = [15.0, 18.0, 15.0, 20.0, 16.0][i];
        canvas.drawLine(Offset(x, top), Offset(x, bottom), paint);
      }
    }
    // 与上面那对 save / translate 配套（未收录字形没 save 过，不 restore）。
    if (bounds != null) canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DetailMenuIconPainter oldDelegate) {
    return oldDelegate.label != label || oldDelegate.color != color;
  }
}
