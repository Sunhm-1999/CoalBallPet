import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../config/app_config.dart';
import '../theme/pet_tokens.dart';
import 'comic_icon.dart';
import 'decode_size.dart';

import '../theme/pet_typography.dart';

/// 建档页 / 档案页「物种与品种」那张立绘卡。
///
/// 版式（用户口径 2026-1x，见当次截图）：卡片里**只剩**正中央那支放大的品种立绘
/// 与底部那条「物种与品种」身份块——原先左上角那组「毛球小屋形象 / 认识一下新朋友」
/// 标签 + 标题、以及左下角那张识别到的宠物头像缩略图，都按同一份口径删掉了；
/// 立绘也从原来的**右下角小图**改成**卡片正中**的大图（尺寸随卡片宽度走，见
/// [_dogZoneFor]，脚下那圈落影跟着一起放大）。
class PetCreateHero extends StatelessWidget {
  const PetCreateHero({
    required this.heroKey,
    this.identityKey,
    this.identityLabel,
    this.identityValue,
    this.identityLeadingIcon,
    this.identityBadge,
    this.identityActionLabel,
    this.onIdentityAction,
    this.identityGuide,
    this.heroImage = PetAssets.homeSamoyedIdle,
    this.heroImageOverride,
    this.language = AppLanguage.chinese,
    super.key,
  });

  final Key heroKey;
  final Key? identityKey;

  /// 身份块顶部那行小标题（现网：建档页的「物种与品种」）。
  ///
  /// 用户口径 2026-11-05（附创建宠物档案页截图）：「创建宠物档案页面的『物种和品种』
  /// 的文字不要」——**为空 / 不传时整行（连它下面那道 6dp 间距）都不进树**，
  /// 身份块里只剩品种图标 + 品种值 + 右侧徽标 / 「修改」动作；块高
  /// [_identityBlockHeight] 不变（那一行空出来的高度由 Row 的居中吸收，值行因此
  /// 落在块的正中）。本轮起两个建档页都不再传它，也不再回落语言目录里的默认值。
  final String? identityLabel;
  final String? identityValue;

  /// 身份块**数值前面的物种图标**（透明底 PNG，现网：狗头 / 猫头）。
  ///
  /// 用户口径（2026-09-24）：「物种与品种」那一行的前面用图标表示物种，不要再写
  /// 「狗狗 · 哈士奇」这种物种文案——文字只留品种名。传 null 时退化成纯文字（旧版式）。
  final String? identityLeadingIcon;
  final String? identityBadge;

  /// 身份块右侧的**动作按钮**（现网：建档页的「修改」物种与品种）。
  ///
  /// 与 [identityBadge] 并存、排在它后面；两者都不传时右侧留空（旧版式不变）。
  final String? identityActionLabel;
  final VoidCallback? onIdentityAction;

  /// 身份块（「物种与品种」那一格）**数值行下面那行品种选择引导**（可选，用户口径 2026-1x）。
  ///
  /// 用户口径：AI 识别不一定准、毛色也未必和自家宠物一致，所以在**物种与品种这个选择
  /// 入口上**给一句话，提醒"识别不准 / 毛色不符时，去品种库找一支贴合的品种"。所以它是
  /// **身份块内部**的一行说明（不是卡片外的浮层提示），与上面那枚「修改」按钮读作一组。
  ///
  /// 整行**可点**，走的就是 [onIdentityAction] 那颗回调（与「修改」同一入口、同一个品种库
  /// 页面）；[onIdentityAction] 为 null 时它退化成纯说明文字（不伪装成按钮）。
  ///
  /// ⚠ 当次用户口径（附创建宠物档案页截图）：「去掉这个界面『识别不准或毛色不符？
  /// 去品种库挑挑看』这行文案」——原唯一消费方（新用户建档页）已**不再传**，两个建档页
  /// 目前都是空值，整行因此不进树。参数与渲染分支按 §52 保留（不动公开构造契约，
  /// 出图 harness / 其它链路仍可传），组件也不再从这里回落语言目录的默认文案。
  ///
  /// 传 null / 空串时几何按「没有这一行」算（卡高相应少
  /// `_identityGuideGap + _identityGuideHeight`），身份块本体高度 [_identityBlockHeight]
  /// 不变，值行由 Row 的居中吸收空出来的高度。
  final String? identityGuide;

  /// 立绘素材（**包内**占位图）：只在没有 [heroImageOverride] 时渲染。
  ///
  /// 建档页的「物种与品种」立绘改走 [heroImageOverride] 那条链（已上云的素材集从
  /// 云端下、猫那几套还没上云的从包内读，见 `PetIdleCloudImage`），
  /// 这里保留给「档案页新建宠物」那条固定品种的链路与出图 harness 用。
  final String heroImage;

  /// 立绘的**实际渲染层**；非空时替下 [heroImage]。
  ///
  /// 建档页传的是 `PetIdleCloudImage`（帧动画：已上云的**云端优先 + 包内兜底**
  /// ——云端那支没就绪就画包内注册表那一套，2026-10-14 用户口径「狗的素材如果云端
  /// 找不到就用本地加载」；现网全部猫的品种形象还没上云，那几套直接读包内素材）：
  /// 本组件刻意不订阅 Riverpod（会被裸 `MaterialApp` 的既有测试与出图 harness 直接
  /// 构造），所以素材解析放在调用方给进来的这个 Widget 里，这里只负责摆放与缩放。
  final Widget? heroImageOverride;

  /// 身份块小标题的语言；缺省中文。
  ///
  /// 本组件刻意**不订阅 Riverpod**（会被裸 `MaterialApp` 的既有测试与出图
  /// harness 直接构造），语言由调用方从 `appLanguageProvider` 传入。
  ///
  /// ⚠ 用户口径 2026-11-05 之后本字段**在组件内没有消费方**：唯一用它的是身份块
  /// 小标题（[identityLabel]）的语言兜底，而那一行已经下线。参数按 §52 保留
  /// （不动公开构造契约，调用方照旧可传），组件不再回落任何语言目录默认值。
  final AppLanguage language;

  /// 身份块（「物种与品种」那一格）的尺寸口径：块高、左右 / 下边距，以及立绘展示区
  /// 与身份块之间、以及展示区与卡片上沿之间的留白（两处同值＝立绘正好居净空正中）。
  /// 立绘卡总高由这几项加展示区高推出来（见 [build]）。
  ///
  /// ⚠ 用户口径（2026-10-15，附建档页身份块截图）：「这个输入框太高了，高得有些不协调」
  /// ——立绘身份块由 **68 → 48dp**。68 那一版是按**两 / 三行**内容定的（小标题
  /// 「物种与品种」+ 值行 + 品种引导行），那两行文案各自下线后块内**只剩值行一行**
  /// （18dp 的品种头像 + 13 号品种名，13 × 1.3 × 1.04 ≈ 17.6 的行盒被 18dp 头像顶到 18），
  /// 68 里于是多出约 50dp 的空白，读起来就是"格子过高、值行吊在正中"。
  ///
  /// ⚠ 48 这一档**站不住**（2026-10-15 真机报 `A RenderFlex overflowed by 4.0 pixels`，
  /// 溢出条正压在身份块下沿）：块内最高的其实不是值行，而是右侧那颗「修改」胶囊——
  /// `上下内距 6 × 2 + 描边 1 × 2 + 11 号字 × 1.4 × 1.04 的行高 16.02 ≈ 30.02dp`
  /// （先前按 ≈27.4dp 估，漏了那 1dp 描边与 1.04 的字号缩放）。所以块高算式必须按
  /// **胶囊**这一最高项定，而不是按值行：`30.02 + 2 × [_identityBlockPadding] +
  /// 2 × 身份块描边 1 = 52.02`，向上取到 **54**（余 ≈1.98dp 由 `Column` 居中吸收），
  /// 比 68 仍矮 14dp。立绘卡总高随之矮 14dp（390 宽屏 ≈368 → 354dp、430 宽屏
  /// ≈372 → 358dp）。
  ///
  /// 内距本身一字未动（原来就是 10），只是从内联字面量提成 [_identityBlockPadding]
  /// 常量，让「块高 ≥ 块内最高项 + 2 × 内距 + 2 × 描边」这条算式在代码里读得出来；
  /// 块高是固定值（不是 `MainAxisSize.min` 撑出来的），所以「高度口径」仍然只有这一处。
  static const _identityBlockHeight = 54.0;

  /// 身份块内边距（上下左右同值）：左右给值行 / 「修改」胶囊收边，上下给值行留气口。
  ///
  /// 与 [_identityBlockHeight] 的算式绑定：`块内最高项（「修改」胶囊 ≈30.02） +
  /// 2 × 10 + 2 × 描边 1 = 52.02 ≤ 54`，余量 ≈1.98dp 由 `Column` 居中吸收
  /// （值行因此落在块的正中）。改块高时这个内距不必跟着动，只有
  /// 「块内最高项 + 内距 × 2 + 描边 × 2 > 块高」才会挤到内容。
  static const _identityBlockPadding = 10.0;

  /// 身份块的圆角。
  ///
  /// 2026-11-23 用户口径（逐字）：「创建宠物档案页面的品种右边的修改按钮的圆角要和
  /// 外面的卡片一致」→ 确认后为「改为跟品种那个白色卡片一样的圆角」——即这块**品种白卡**
  /// 自己的 14dp；「修改」按钮共用同一个常量，改一处两边一起走。
  static const _identityBlockRadius = 14.0;
  static const _identityBottomInset = 14.0;
  static const _identityTopGap = 12.0;

  /// 身份块里那行**品种选择引导**（[_identityGuide] 非空时才有）的几何：与数值行之间
  /// [_identityGuideGap]、字号 [_identityGuideFontSize] / 行高 [_identityGuideLineHeight]
  /// （与上方 label 同一档，所以整块读起来是"标签 + 数值 + 说明"三层）。
  ///
  /// 这几个值同时进了卡高算式（见 [build]）：引导行是**单行**（`maxLines: 1` + 省略号，
  /// 文案长度由 `FirstUseMessageCatalog.petIdentityBreedGuide` 按最窄屏控过），行高在固定
  /// 字号缩放下是常量，所以"身份块高 → 卡高"仍是一次精确推导，不会溢出。
  static const _identityGuideGap = 6.0;
  static const _identityGuideFontSize = 10.0;
  static const _identityGuideLineHeight = 1.4;
  static const _identityGuideIconGap = 4.0;
  static const _identityGuideHeight =
      _identityGuideFontSize * _identityGuideLineHeight * PetType.fixedScale;

  /// 卡片描边宽度（`Border.all` 的缺省宽度，这里显式命名）。
  ///
  /// 只为让「卡高 = 内容高 + 上下两条描边」这条算式在 [build] 里读得出来：`Container`
  /// 会把 `decoration.padding`（＝`border.dimensions`）**加在** [Padding] 之外当额外
  /// 内边距，所以内容区实际高 = 卡高 − `_cardBorderWidth * 2`。卡高按内容推导时漏掉
  /// 这两条，里面那个 `Column` 就恒溢出 2.0dp（用户 2026-10-14 截图）。
  static const _cardBorderWidth = 1.0;

  /// 立绘展示区与卡片上沿之间的留白（没有身份块的那套版式：立绘独占整张卡）。
  ///
  /// 带身份块时，卡片上沿到身份块之间的净空由 [_identityTopGap] 给（展示区上方、
  /// 下方各一份，立绘因此正好居这段净空的正中）。
  static const _dogBandPadding = 8.0;

  /// 立绘展示区（`BoxFit.contain` + 贴底居中）的尺寸口径。
  ///
  /// 高 = 卡片宽 × [_dogZoneHeightRatio]（夹到 [_dogZoneMaxHeight]），宽 = 可用宽，
  /// 且最多是高的 [_dogZoneMaxAspect] 倍。展示区本身不可见，之所以要一个**偏宽的
  /// 矩形**而不是正方形，是因为素材画布不止一种：帧动画的待机画布狗是 480×480、
  /// 猫是 640×480（＝4:3），内置立绘是 300×300——展示区取到 4:3 这一档，两种画布
  /// 都能「铺满展示区高度」，狗与猫在卡里的大小与站位才一致（正方形展示区会让猫
  /// 那套按宽度缩、在卡里明显偏小偏下）。
  ///
  /// ⚠ 画布里狗体只占一部分：帧动画画布底边留白 ≈5%、狗体高 ≈0.68 画布高、
  /// 水平居中；内置立绘（300×300）四边留白 ≈4%。所以「狗看着在卡片正中」靠的是
  /// **贴底居中 + 展示区上下留白相等**，而不是把画布当可见像素去量。
  static const _dogZoneHeightRatio = 0.74;
  static const _dogZoneMaxHeight = 280.0;
  static const _dogZoneMaxAspect = 4 / 3;

  /// 卡片宽度拿不到时（无界约束）的兜底宽度：正文里卡片总是有界，这里只为
  /// 「被塞进无界 `Row` / `ListView(scrollDirection: horizontal)`」这类误用时兜住。
  static const _fallbackWidth = 350.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : _fallbackWidth;
        final hasIdentity = identityValue != null;
        // 引导行只在**有身份块、而且真的给了文案**时才算进高度（空串按没给处理）：
        // 不传的链路（「我的-新建宠物」）几何与改造前逐像素一致。
        final guide = identityGuide?.trim();
        final hasGuide = hasIdentity && guide != null && guide.isNotEmpty;
        final identityBlockHeight =
            _identityBlockHeight +
            (hasGuide ? _identityGuideGap + _identityGuideHeight : 0);
        final dogZone = _dogZoneFor(width);
        // 带身份块时：展示区上下各留一份 [_identityTopGap]（展示区因此正好居「卡片
        // 上沿到身份块」这段净空的正中），再往下是身份块本体与 [_identityBottomInset]；
        // 没有身份块时立绘独占整张卡，上下各留 [_dogBandPadding]。
        final contentHeight = hasIdentity
            ? _identityTopGap +
                  dogZone.height +
                  _identityTopGap +
                  identityBlockHeight +
                  _identityBottomInset
            : _dogBandPadding * 2 + dogZone.height;
        // 卡高要把描边算进去：上面每一项量的是**内容区**（展示区 + 身份块 + 留白），
        // 而 `Container` 还会把 `border.dimensions`（上下各 [_cardBorderWidth]）当内边距
        // 垫在 [Padding] 外面。漏掉这两条时，`Column` 拿到的可用高比内容少 2.0dp，
        // 于是恒溢出 2.0dp（用户 2026-10-14 报的「BOTTOM OVERFLOWED BY 2.0 PIXELS」，
        // 溢出条正好压在「物种与品种」那一格的下沿）。视觉口径一字未动，只是把卡高
        // 补成"内容 + 描边"的实数。
        final height = contentHeight + _cardBorderWidth * 2;
        return Container(
          key: heroKey,
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFE5DC), Color(0xFFFFF3DC), Color(0xFFDCEFEB)],
              stops: [0, 0.48, 1],
            ),
            border: Border.all(
              color: const Color(0xF5FFFFFF),
              width: _cardBorderWidth,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x145B4032),
                offset: Offset(0, 12),
                blurRadius: 28,
              ),
              BoxShadow(color: Color(0xDBFFFFFF), offset: Offset(0, 1)),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              _identityBottomInset,
              hasIdentity ? _identityTopGap : _dogBandPadding,
              _identityBottomInset,
              hasIdentity ? _identityBottomInset : _dogBandPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 立绘居卡片正中：横向居中由这一层 `Center` 给；纵向是展示区上下那两份
                // 等长留白（卡高就是按展示区高加这些留白推出来的）。
                Center(
                  child: _HeroDog(
                    width: dogZone.width,
                    height: dogZone.height,
                    child: heroImageOverride ?? _heroImage(),
                  ),
                ),
                if (identityValue case final value?) ...[
                  const SizedBox(height: _identityTopGap),
                  // 身份块整块是**静态**内容，但同一张卡正中那支云端待机帧动画在
                  // 不停换帧，整个 hero 会跟着每帧重绘一次：静态的 18dp 品种头像于是
                  // 每帧被重新栅格化（Skia 的 mipmap 采样 / raster cache 在重绘间
                  // 命中与失效交替），边缘在 1px 级别游移——用户 2026-10-12 报的
                  // 「物种与品种下面的头像一直在上下抖」就是它。
                  // 隔离成独立重绘图层后，这枚头像只在自身内容变化（换品种）时重绘，
                  // 不再被帧动画牵着逐帧重算；layout 与视觉口径一字未动（AGENTS §24）。
                  RepaintBoundary(
                    key: const ValueKey('pet-hero-identity-repaint'),
                    child: SizedBox(
                      height: identityBlockHeight,
                      width: double.infinity,
                      child: PetStageIdentityBar(
                        identityKey: identityKey,
                        identityLabel: identityLabel,
                        identityValue: value,
                        identityLeadingIcon: identityLeadingIcon,
                        identityBadge: identityBadge,
                        identityActionLabel: identityActionLabel,
                        onIdentityAction: onIdentityAction,
                        identityGuide: hasGuide ? guide : null,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// 立绘展示区：宽不超过卡片可用宽（左右各留 [_identityBottomInset]），高按卡片宽度
  /// 取比例并夹到 [_dogZoneMaxHeight]；卡越宽展示区越宽，最宽到 [_dogZoneMaxAspect]
  /// 那一档就封顶（再宽的卡片上素材仍然贴底居中，只是两侧多出留白）。
  static Size _dogZoneFor(double width) {
    final availableWidth = math.max(0.0, width - _identityBottomInset * 2);
    final preferredHeight = math.min(
      width * _dogZoneHeightRatio,
      _dogZoneMaxHeight,
    );
    final zoneWidth = math.min(
      availableWidth,
      preferredHeight * _dogZoneMaxAspect,
    );
    // 展示区比 4:3 窄时（极窄屏）高度跟着回缩：素材贴底居中，宽度这一侧才是硬约束。
    return Size(zoneWidth, math.min(preferredHeight, zoneWidth));
  }

  Widget _heroImage() {
    // 立绘素材本身只有 300×300（`home-*-idle.webp`）：asset 分支按统一口径压到 300，
    // 与首页宠物卡/预取共用同一缓存 key（§6 P2-6）。
    //
    // 建档页那条路已改走 [heroImageOverride]（云端素材，解码宽度由调用方按同一口径
    // 算好传进去）；这里只剩「档案页新建宠物」这条固定品种的本地链路。
    return Image.asset(
      heroImage,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      cacheWidth: petIdleDecodeWidth(heroImage, 384),
      excludeFromSemantics: true,
    );
  }
}

/// 立绘那一格：展示区 + 脚下的落影。
///
/// 素材按 `BoxFit.contain` + 贴底居中铺进展示区（与调用方给进来的渲染层同一口径），
/// 落影贴展示区底边往上 5dp，宽度取**展示区高度**的一部分——正方形画布（狗待机
/// 480×480、内置立绘 300×300）铺进来时画布宽＝展示区高，所以这正是改造前那套
/// 「落影宽 = 画布宽 × 104/174、贴卡片底往上 5dp」的同一比例（§29：不新造视觉口径）。
/// 立绘与落影共用一个 `Stack`：这是**层叠**（影子压在脚下），不是一维序列（§62）。
class _HeroDog extends StatelessWidget {
  const _HeroDog({
    required this.width,
    required this.height,
    required this.child,
  });

  final double width;
  final double height;
  final Widget child;

  static const _shadowWidthRatio = 104 / 174;
  static const _shadowHeight = 11.0;
  static const _shadowBottomGap = 5.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: _shadowBottomGap),
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: SizedBox(
                  width: height * _shadowWidthRatio,
                  height: _shadowHeight,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0x1A53433A),
                      borderRadius: BorderRadius.all(Radius.elliptical(52, 6)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 素材层必须拿到**紧约束**（＝展示区大小）才谈得上 `contain`：`Image` /
          // `PetCloudIdleFrames` 在没有宽高约束时是按素材自身尺寸占位的（原实现靠
          // `Positioned(width/height)` 给紧约束，这里等价地铺满展示区）。
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

/// 宠物舞台底部的身份条：品种头像 + 品种名。
///
/// 旧建档立绘卡与通用舞台卡外置的身份条共用这一份，不复制布局与样式。
class PetStageIdentityBar extends StatelessWidget {
  const PetStageIdentityBar({
    this.identityKey,
    this.identityLabel,
    required this.identityValue,
    this.identityLeadingIcon,
    this.identityBadge,
    this.identityActionLabel,
    this.onIdentityAction,
    this.identityGuide,
    super.key,
  });

  final Key? identityKey;

  /// 顶部那行小标题；为空 / 不传时整行不进树（见 [PetCreateHero.identityLabel]）。
  final String? identityLabel;

  final String identityValue;
  final String? identityLeadingIcon;
  final String? identityBadge;
  final String? identityActionLabel;
  final VoidCallback? onIdentityAction;

  /// 数值行下面那行**品种选择引导**（见 [PetCreateHero.identityGuide]）。
  final String? identityGuide;

  @override
  Widget build(BuildContext context) {
    final badge = identityBadge;
    final action = identityActionLabel;
    final guide = identityGuide;
    // 小标题那行（含它下面那道 6dp 间距）只在真有文案时进树。
    final label = identityLabel ?? '';
    return Container(
      key: identityKey,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: PetCreateHero._identityBlockPadding,
        vertical: PetCreateHero._identityBlockPadding,
      ),
      decoration: BoxDecoration(
        color: const Color(0xB3FFFFFF),
        border: Border.all(color: const Color(0xE6E5E7EB)),
        borderRadius: BorderRadius.circular(PetCreateHero._identityBlockRadius),
      ),
      // 有引导行时整块是**两行**（数值行 + 引导行）：改成 Column 是因为引导行要占**整块
      // 内宽**（不被右上角那颗「修改」胶囊挤窄），窄屏上那行文案才有完整一行可写。
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label.isNotEmpty) ...[
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      children: [
                        if (identityLeadingIcon case final icon?) ...[
                          ExcludeSemantics(
                            child: Image.asset(
                              icon,
                              // 身份块前面那枚图标：2026-10-10 起是**该品种自己的头像**
                              // （不再是统一的物种头像），见 `petBreedAvatarAssetFor`。
                              key: const ValueKey(
                                'pet-hero-identity-avatar-icon',
                              ),
                              // 2026-11-23 用户口径（逐字）：「左边的品种左边的头像
                              // 大一些」→「再大一些」——品种头像 18 → 22 → **26dp**
                              // （身份块内高 = 54 − 2×10 − 2×1 = 32dp，26 仍留 6dp 上下
                              // 气口；也仍小于右侧「修改」胶囊的 ≈30dp，块高不用改。
                              // 上限约 30dp，再大就会顶到「修改」胶囊的高度）。
                              width: 26,
                              height: 26,
                              // 展示盒 26dp × 3 倍屏 = 78，留余量到 84。
                              cacheWidth: 84,
                              filterQuality: FilterQuality.medium,
                              // 识别结果写入 / 手动改品种时这一枚会换图（如「通用猫」→ 该品种
                              // 专属头像）：不保留上一帧的话，新图解码完成前会闪一帧空白，
                              // 看起来就是"头像在抖"（用户 2026-10-12 反馈）。
                              gaplessPlayback: true,
                            ),
                          ),
                          // 头像放大后与品种名之间仍留 5dp（原口径）。
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            identityValue,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: Color(0xFF3F3733),
                              fontSize: PetTextSize.label,
                              height: PetTextHeight.title,
                              fontWeight: PetTextWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F4ED),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badge,
                    maxLines: 1,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF5F9276),
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
              ],
              if (action != null) ...[
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: action,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onIdentityAction,
                    child: Container(
                      key: const ValueKey('new-user-pet-hero-identity-action'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEFEA),
                        // 2026-11-23 用户口径：「改为跟品种那个白色卡片一样的圆角」——
                        // 与身份块共用 [_identityBlockRadius]（14），不再是 99 的全圆胶囊。
                        borderRadius: BorderRadius.circular(
                          PetCreateHero._identityBlockRadius,
                        ),
                        border: Border.all(color: const Color(0xFFF6CFC7)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const ComicIcon(
                            LucideIcons.pencil,
                            size: 12,
                            color: PetColors.coralDeep,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            action,
                            maxLines: 1,
                            textScaler: PetType.fixedTextScaler,
                            style: const TextStyle(
                              color: PetColors.coralDeep,
                              fontSize: PetTextSize.micro,
                              height: PetTextHeight.title,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          // 品种选择引导（用户口径 2026-1x）：识别不准 / 毛色不符时，从这儿去品种库
          // 挑一支更贴合的。整行可点、走「修改」那颗回调（`PetCreateHero.identityGuide`）。
          if (guide != null) ...[
            const SizedBox(height: PetCreateHero._identityGuideGap),
            Semantics(
              button: onIdentityAction != null,
              label: guide,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onIdentityAction,
                child: Row(
                  children: [
                    const ExcludeSemantics(
                      child: ComicIcon(
                        LucideIcons.lightbulb,
                        // 图标盒取全 App「非关键图形标记」那一档（`PetType.micro`）。
                        size: PetType.micro,
                        color: PetColors.coralDeep,
                      ),
                    ),
                    const SizedBox(width: PetCreateHero._identityGuideIconGap),
                    Expanded(
                      child: Text(
                        guide,
                        key: const ValueKey('pet-hero-identity-guide'),
                        // 单行 + 省略号：行高因此在固定字号缩放下是常量，身份块高
                        // （见 `_identityGuideHeight`）与卡高仍是一次精确推导。
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.coralDeep,
                          fontSize: PetCreateHero._identityGuideFontSize,
                          height: PetCreateHero._identityGuideLineHeight,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
