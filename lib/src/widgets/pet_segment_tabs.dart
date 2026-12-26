import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import 'pet_accent_capsule.dart';
import 'pet_pressable.dart';

import '../theme/pet_typography.dart';

/// 全 App 唯一的**分段控件**（Segmented Control）：四档以内的横向等宽分段。
///
/// 材质（用户口径 2026-12-04，附「能不能吃」「养宠政策」两处截图）：
/// **玻璃轨道 + 实心珊瑚高光胶囊**——
///
/// * **轨道**：半透明系统灰 [PetColors.taskSkinGlassTrack] + 一道方向光
///   [PetColors.taskSkinGlassTrackSheen] + 一条半透明白发丝边
///   [PetColors.taskSkinGlassTrackBorder]，整条收成 [PetRadius.round] 的**胶囊**；
/// * **选中档**：一枚**实心珊瑚胶囊**，材质直接复用全 App 唯一的珊瑚行动面
///   [PetAccentCapsuleFace]（品牌珊瑚渐变 + 一层珊瑚柔影），文字转 [PetColors.onCoral]
///   纯白 w900；
/// * **未选中档**：透明底 + 次级灰字 w700（压在玻璃轨道上仍 ≥ 4.5:1，AGENTS §54）。
///
/// 两处材质都取现成的 token / 组件，本文件不新立任何一个色值或高光层（AGENTS §51）：
/// 轨道那一套与任务中心分签同源，珊瑚面片与全 App 主行动按钮同源。
///
/// 之前那份「浅棕/暖白底 + 白胶囊 + 珊瑚字」（46dp、圆角 14、无描边）的版本已下线：
/// 用户口径 2026-12-04（先看「能不能吃」三档、再说这张截图）「这个也改」，即所有分段
/// 控件都换成同一份玻璃轨道 + 珊瑚胶囊材质。
///
/// 档数、轨道高度、字号、前置图标由调用方给（[tabs] / [height] / [fontSize] /
/// [leadingBuilder]），结构、材质、交互骨架只有这一份（AGENTS §56/§58/§59）。
class PetSegmentTabs<T> extends StatelessWidget {
  const PetSegmentTabs({
    required this.value,
    required this.tabs,
    required this.onChanged,
    this.tabKeyBuilder,
    this.height = defaultHeight,
    this.fontSize = PetType.caption,
    this.leadingBuilder,
    this.trackColor,
    this.trackBorderColor,
    this.trackInset = trackPadding,
    this.trackless = false,
    this.thumbShadow = true,
    this.thumbDepth = 0,
    this.radius = PetRadius.round,
    this.clipThumbShadows = true,
    super.key,
  });

  /// **任务中心那套皮肤**的具名构造（白轨道 + 浅薄荷描边 + 14 方角 + 3D 珊瑚底座 +
  /// 不裁选中片阴影 + 内衬 3dp）。
  ///
  /// 2026-11-10/11 用户口径反复点到「要跟任务中心那种红色按钮一样」：进食详情、
  /// 喂食记录、如厕记录三处先后都用这套参数，这里按 §58 收成一处，调用方只传业务
  /// 参数（值 / 档位 / 回调 / 高度 / key），外观不再各写一遍。
  factory PetSegmentTabs.taskCenterSkin({
    required T value,
    required List<(T, String)> tabs,
    required ValueChanged<T> onChanged,
    Key Function(T value)? tabKeyBuilder,
    double height = 44,
    double fontSize = PetType.caption,
    Key? key,
  }) {
    return PetSegmentTabs<T>(
      key: key,
      value: value,
      tabs: tabs,
      onChanged: onChanged,
      tabKeyBuilder: tabKeyBuilder,
      height: height,
      fontSize: fontSize,
      trackColor: PetColors.taskSkinSurface,
      trackBorderColor: PetColors.taskSkinBorder,
      // 2026-11-13 用户口径（逐字）：「红色呢按钮和他后面的卡片圆角要一致」→ 随后
      // 「你怎么都撑满了」——内衬恢复 3dp（红片不贴轨道边），圆角仍与轨道同为 18。
      trackInset: 3,
      radius: PetRadius.toast,
      thumbDepth: 4,
      clipThumbShadows: false,
    );
  }

  /// 默认轨道高度（46dp）：沿用「我的资产」「我的订单」原有档位，换材质不动几何。
  ///
  /// 需要更高的档位时按页给（「能不能吃」三档传 [PetSizes.controlLarge] = 52dp）。
  static const double defaultHeight = 46;

  /// 轨道那条发丝描边的宽度（逻辑像素，token 级固定值）。
  static const double trackBorderWidth = 1;

  /// 轨道内衬：选中胶囊与轨道之间那一圈 4dp 的玻璃。
  static const double trackPadding = PetSpacing.s1;

  /// 某条高度的轨道里，选中胶囊的**可见高度**（扣掉上下两处描边与两处内衬）。
  static double thumbHeightFor(double height) =>
      height - trackBorderWidth * 2 - trackPadding * 2;

  /// 当前选中值。
  final T value;

  /// 分段项：(值, 文案)。
  final List<(T, String)> tabs;

  final ValueChanged<T> onChanged;

  /// 每个分段的 key（保留各页原有的定位 key）。
  final Key Function(T value)? tabKeyBuilder;

  /// 轨道高度；默认 [defaultHeight]。
  final double height;

  /// 档名字号；默认 [PetType.caption]（紧凑档）。高轨道可按页放大（见 [height]）。
  final double fontSize;

  /// 轨道描边色覆盖；`null` = 默认的半透明白发丝边（玻璃轨道口径）。
  ///
  /// 2026-11-10 用户口径（逐字）：「进食详情的顶部切换按钮的颜色好像和任务中心的
  /// 不一样」——任务中心那条轨道是**白底 + 浅薄荷描边**（`taskSkinSurface` /
  /// `taskSkinBorder`），玻璃轨道的半透明灰压在模糊底上颜色差得更明显；进食 / 饮水
  /// 详情传任务中心那对色值，轨道与选中片才和任务中心完全同色。
  final Color? trackBorderColor;

  /// 轨道内衬（选中胶囊与轨道之间那一圈玻璃）的覆盖值；默认 [trackPadding]（4dp）。
  ///
  /// 2026-11-10 用户口径（逐字）：「感觉按钮是不是高度太小了」——任务中心那条轨道
  /// 高 44、内衬 3、内腔 36；`PetSegmentTabs` 默认内衬 4，同样 44 高时内腔只剩 34，
  /// 选中片比任务中心矮 2dp。进食 / 饮水详情传 3，轨道与内腔（以及选中片高度）
  /// 与任务中心逐 dp 对齐。其它调用方不传，默认 4 不变。
  final double trackInset;

  /// 轨道底色覆盖；`null` = 默认的半透明玻璃轨道（全 App 既有口径）。
  ///
  /// 用户口径 2026-10-21（「能不能吃」页）：「切换按钮最好是白色的背景呀，显示透明的」——
  /// 半透明轨道压在那页的暖白底上读起来是「透明」，按页给白底；其余调用方不传，
  /// 玻璃轨道逐像素不变。
  final Color? trackColor;

  /// 不要轨道：三个档位直接落在页面背景上（无底色、无描边、无阴影、无内衬）。
  ///
  /// 用户口径 2026-10-22（「能不能吃」页）：「切换模块的背后的卡片不是背景呢？」——
  /// 这一页要让切换条背后的东西就是页面背景本身，白底轨道整块下线；其余调用方不传，
  /// 玻璃轨道逐像素不变。
  ///
  /// 与 [trackColor] 的区别：传透明色仍会画描边与阴影（看起来还是一张卡），本开关
  /// 是把轨道这一层整个去掉。
  final bool trackless;

  /// 选中胶囊的**3D 底座厚度**（dp）。`0`（默认）= 原来的平贴胶囊。
  ///
  /// 2026-10-28 用户口径（逐字）：「能不能吃的食物清单里面的能吃切换按钮怎没改，这种
  /// 切换按钮也要改」——这一档只在**无轨道**（[trackless]）的分段控件上传，选中胶囊
  /// 因此读成一枚实体按键；有轨道的分段控件不加：胶囊是"在轨道里滑动的色块"，
  /// 给它加底座会被轨道裁掉一半、看着像漏出来一块。
  ///
  /// 传值后**轨高不变**：选中胶囊的总高仍是 [height]，主面让出这几 dp 当底座。
  final double thumbDepth;

  /// 是否把选中片的柔影 / 阳光投影裁在轨道内腔里；默认 true。
  ///
  /// 2026-10-29 用户口径（逐字）：「养宠政策里面的切换模块的选择红色按钮好像跟通用的
  /// 专属形象那种的不一样」——专属形象那枚是直接浮在页面上的 3D 实体键，柔影与投影
  /// 能往外散；分段控件默认裁到内腔，选中片的投影只剩 4dp 一条，读起来"扁平"。
  /// 需要「跟专属形象一样」的页面传 false（养宠政策），投影落进轨道那圈内衬里。
  final bool clipThumbShadows;

  /// 轨道与选中片的圆角：默认 [PetRadius.round]（全 App 既有胶囊档）。
  ///
  /// 2026-10-29 用户口径（逐字）：「你的切换按钮咋不是方的，改一下」——品种百科传
  /// [PetRadius.glassControl]（14，与全 App 红色按钮同档的圆角方形），轨道与选中片
  /// 一起变方；其它调用方不传，胶囊口径一个像素不动。
  final double radius;

  /// 选中胶囊是否带珊瑚柔影；默认 true。
  ///
  /// 「能不能吃」页的三档切换传 false（用户口径 2026-10-22：「切换按钮怎么还有阴影呢，
  /// 红色的，去掉」）——那一页没有轨道，胶囊直接压在页面背景上，柔影会散成一圈红边。
  final bool thumbShadow;

  /// 档名前那枚图标的构建器：`(BuildContext, T 值, 是否选中)`。
  ///
  /// null = 这一档只画文字（我的资产 / 我的订单 / 养宠政策）。
  /// 选中与否要影响图标本身时由这里决定（例如「能不能吃」选中档压在珊瑚面上
  /// 要用纯白负形、未选中档用本档色相的渐变底板）。
  final Widget Function(BuildContext context, T value, bool selected)?
  leadingBuilder;

  @override
  Widget build(BuildContext context) {
    // 无轨道档：选中胶囊直接用整条高度（没有描边与内衬可扣）；
    // 具体取值在 `_buildTabsRow` 里按同一个口径算。
    return Container(
      height: height,
      padding: trackless ? EdgeInsets.zero : EdgeInsets.all(trackInset),
      decoration: trackless
          ? null
          : BoxDecoration(
              // 玻璃轨道：底色与方向光同时给（方向光画在底色之上，与任务中心分签
              // 同一条口径：上缘一线冷调凹槽 → 下缘一线白釉）。传了 [trackColor] 的页面
              // 用实色底、不再叠方向光。
              color: trackColor ?? PetColors.taskSkinGlassTrack,
              gradient: trackColor == null
                  ? PetColors.taskSkinGlassTrackSheen
                  : null,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: trackBorderColor ?? PetColors.taskSkinGlassTrackBorder,
                width: trackBorderWidth,
              ),
              boxShadow: PetShadows.sm,
            ),
      child: _buildTabsRow(context),
    );
  }

  /// 分段 Row：`clipThumbShadows` 决定是否裁到轨道内腔（见该参数的说明）。
  Widget _buildTabsRow(BuildContext context) {
    final row = Row(
      children: [
        for (final tab in tabs)
          Expanded(
            child: _SegmentTab(
              key: tabKeyBuilder?.call(tab.$1),
              label: tab.$2,
              selected: value == tab.$1,
              height: trackless
                  ? height
                  : height - trackBorderWidth * 2 - trackInset * 2,
              fontSize: fontSize,
              shadowed: thumbShadow,
              thumbDepth: thumbDepth,
              // 2026-11-13 用户口径（逐字）：「红色按钮和后面色白色卡片感觉圆角有点
              // 不一致」——红片比轨道内缩 3dp，圆角同步减到 15，外缘与轨道内缘同心，
              // 视觉上才是与白卡相同的圆角。
              radius: (radius - trackInset).clamp(0.0, radius),
              leadingBuilder: leadingBuilder == null
                  ? null
                  : (isSelected) =>
                        leadingBuilder!(context, tab.$1, isSelected),
              onTap: () => onChanged(tab.$1),
            ),
          ),
      ],
    );
    if (!clipThumbShadows) return row;
    return ClipRRect(
      // 选中胶囊自带一层珊瑚柔影，不裁的话会漏出轨道、糊到紧邻的内容卡上；
      // 裁到**轨道内腔**为止：满圆角在内高上自动收成 stadium，与胶囊端头同径。
      borderRadius: BorderRadius.circular(radius),
      child: row,
    );
  }
}

/// 分段里的一档：未选中落在玻璃轨道上，选中时兜一枚珊瑚胶囊。
class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.height,
    required this.fontSize,
    required this.onTap,
    this.leadingBuilder,
    this.shadowed = true,
    this.thumbDepth = 0,
    this.radius = PetRadius.round,
    super.key,
  });

  final String label;
  final bool selected;

  /// 选中胶囊的高度（= 轨道内高）：切档时整条高度不变，不会顶动下方内容。
  final double height;

  final double fontSize;

  /// 选中胶囊是否带柔影（由 [PetSegmentTabs.thumbShadow] 透传）。
  final bool shadowed;

  /// 选中胶囊的 3D 底座厚度（见 `PetSegmentTabs.thumbDepth`）。
  final double thumbDepth;

  /// 轨道 / 选中片的圆角（由 [PetSegmentTabs.radius] 透传）。
  final double radius;

  /// 档名前那枚图标；`(是否选中) → 图标`。null = 只画文字。
  final Widget Function(bool selected)? leadingBuilder;

  final VoidCallback onTap;

  /// 选中态过渡时长（与品种百科物种 Tab 同一档 160ms）。
  static const Duration _duration = Duration(milliseconds: 160);

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (leadingBuilder != null) ...[
          leadingBuilder!(selected),
          const SizedBox(width: PetSpacing.s1),
        ],
        Flexible(
          child: AnimatedDefaultTextStyle(
            duration: _duration,
            curve: Curves.easeOut,
            style: TextStyle(
              // 选中压在珊瑚胶囊上 ⇒ 与主行动按钮同一档前景色（[PetColors.onCoral]）
              // + w900；未选中留在玻璃轨道上 ⇒ 次级灰 w700（比原来的三级灰深一档，
              // 玻璃轨道的浅灰底上仍读得清，AGENTS §54）。
              // 2026-11-12 用户口径（逐字）：「里面的文案咋是绿色的，就是没选中的
              // 时候」——未选中不再用偏绿的 `textSecondary`，改正文黑。
              color: selected ? PetColors.onCoral : PetColors.text,
              fontSize: fontSize,
              height: PetTextHeight.single,
              fontWeight: selected ? PetTextWeight.heavy : PetTextWeight.bold,
              fontFamily: PetFonts.sans,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
            ),
          ),
        ),
      ],
    );
    return PetPressable(
      onTap: onTap,
      // 选中片是一整枚胶囊，按压裁切也跟着走满圆角。
      borderRadius: radius,
      semanticLabel: label,
      feedback: PetPressFeedback.subtle,
      // 珊瑚胶囊的柔影由**轨道**那圈 `ClipRRect` 统一裁到内腔；这里再裁一层会把它整片
      // 削掉，选中片就退化成一张平贴的色块。
      clip: false,
      child: SizedBox(
        height: height,
        child: selected
            ? (thumbDepth > 0
                  ? OverflowBox(
                      // 2026-10-29 用户口径（逐字）：「按钮不上下居中呀，在框内」——
                      // 3D 面片的总高 = 主面 + 底座：直接按内腔高给，主面会少掉底座那几
                      // dp 并贴顶，中心比未选中态的文字高一半底座。按「内腔 + 底座」绘制
                      // 并顶对齐、向下溢出：主面正好填满内腔、与未选中态同中心，底座与
                      // 阳光投影落到轨道那圈内衬里。
                      alignment: Alignment.topCenter,
                      minHeight: height + thumbDepth,
                      maxHeight: height + thumbDepth,
                      child: PetAccentCapsuleFace(
                        height: height + thumbDepth,
                        radius: radius,
                        depth: thumbDepth,
                        contentPadding: EdgeInsets.zero,
                        shadowed: shadowed,
                        child: content,
                      ),
                    )
                  : PetAccentCapsuleFace(
                      height: height,
                      radius: radius,
                      depth: 0,
                      contentPadding: EdgeInsets.zero,
                      shadowed: shadowed,
                      child: content,
                    ))
            : Center(child: content),
      ),
    );
  }
}
