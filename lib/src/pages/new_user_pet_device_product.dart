import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../first_use/first_use_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/back_arrow.dart';
import '../widgets/device_demo_notice_banner.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_sheet_surface.dart';

import '../theme/pet_typography.dart';

enum _PetGear { feeder, litter, collar, water, camera }

/// 未绑定设备引导层卡片高度（不含安全区）：76 视觉位 + 标题/副标题 + 设备能力卡
/// （182.390625）+ 18 间距 + 48 动作行 + 上下内边距。两种动作行共用同一高度，
/// 保证「购买引导」与「虚拟体验引导」卡片几何一致、动作行始终落在可视区内。
const double _petPromptCardHeight = 447.578125;

/// 设备商品 / 虚拟体验的**全部展示文案**都按语言取：
///
/// - 纯文案（设备名、能力、模拟读数…）统一放 `FirstUseMessageCatalog` 的
///   `gearXxx(id)` 系列，键就是下面的 [id]（与 `_petGearForDeviceId` 的 deviceId
///   一一对应），中英文各一份、结构一一对应；
/// - **资产路径**（`asset`）与**设备 id**（[id]）是值，任何语言下不变。
///
/// 注意：本扩展里**没有**叫 `name` 的成员——`gear.name` 会落到 `Enum.name`
/// （`'feeder'` 之类），所以设备展示名统一走 [productName]，
/// 目录键统一走 [id]，不要再用 `.name`。
extension on _PetGear {
  /// 目录键 / deviceId：与 `_petGearForDeviceId` 一一对应（值，不译）。
  String get id => switch (this) {
    _PetGear.feeder => 'feeder',
    _PetGear.litter => 'litter',
    _PetGear.collar => 'collar',
    _PetGear.water => 'water',
    _PetGear.camera => 'camera',
  };

  String productName(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearProductName(id);

  /// 引导层顶部圆形头像里，图片要**放大多少倍**绘制（1 = 原样 cover）。
  ///
  /// 用户口径 2026-10-28：「购买智能项圈的弹窗里，顶部的物品头像应该里面的图要放大
  /// 一些，不要都露出四边外的空白了」——项圈的产品照（`gear-collar.jpg`）是暖色桌面
  /// 布景图，产品本体只占画面 **宽 67% / 高 45%**，按 1.0 绘制时四周全是背景布景，
  /// 读作「一圈空白」。
  ///
  /// 2026-11-24：头像里的图片区从「76 圆形内缩 7dp 后的 62dp contain」改成
  /// 「铺满整个 76dp 圆形」，同样想填满头像的倍率按 `1.45 × 62 / 76 ≈ 1.18` 换算，
  /// 项圈产品主体在圆内的大小与改造前一致，超出的部分由 `ClipOval` 裁掉。
  ///
  /// 其它四台设备的产品图主体本来就占画面 63%~96%，保持 1.0：统一放大反而会把猫砂盆
  /// （96%）裁到边、把摄像机（宽 43%）的底座切掉。
  double get promptVisualScale => switch (this) {
    _PetGear.collar => 1.18,
    _PetGear.feeder ||
    _PetGear.litter ||
    _PetGear.water ||
    _PetGear.camera => 1,
  };

  String get asset => switch (this) {
    _PetGear.feeder => PetAssets.deviceFeeder,
    _PetGear.litter => PetAssets.deviceLitter,
    _PetGear.collar => PetAssets.deviceCollar,
    _PetGear.water => PetAssets.deviceWater,
    _PetGear.camera => PetAssets.deviceCamera,
  };

  String label(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearCategoryLabel(id);

  String description(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearSummary(id);

  List<({String title, String description})> capabilities(
    AppLanguage language,
  ) => FirstUseMessageCatalog(language).gearCapabilities(id);

  String detailTitle(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearDetailTitle(id);

  String detailText(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearDetailText(id);

  /// 「商品详情」区块里的**图文段**：每段 = 一张 16:9 产品图 + 图下一段专属文案
  /// （用户口径 2026-09-24：这一块「从上到下也放这两张图，再根据放的图片加专属文字
  /// 介绍」）。空列表表示这一款还没交付专属配图，继续用 [detailTitle] / [detailText]
  /// 那一格渐变文案块。
  ///
  /// 中文表与英文表**并列保留**（SPEC §2.3 的常量表口径）：`image` 是资源路径
  /// （值），两表一一对应，只切文案。
  List<({String image, String title, String body})> storySections(
    AppLanguage language,
  ) => switch (this) {
    // 项圈：第 1 张是粉色包装 / 产品图（讲外观与做工），第 2 张是金毛幼犬佩戴图
    // （讲佩戴感受）——与顶部图廊前两页是同一组素材。
    _PetGear.collar =>
      language == AppLanguage.english
          ? const [
              (
                image: PetAssets.deviceCollarGallery1,
                title: 'Smooth one-piece body, no snags',
                body:
                    'No sharp corners and no exposed buttons — the front is a soft rubber-trimmed cat-face panel. Sliding under the sofa or brushing the floor never pulls fur or digs into the neck.',
              ),
              (
                image: PetAssets.deviceCollarGallery2,
                title: 'A soft band that barely feels there',
                body:
                    'The flexible silicone collar follows the curve of the neck and the sensor rests lightly on the chest; running, sleeping and stretching all stay comfortable.',
              ),
            ]
          : const [
              (
                image: PetAssets.deviceCollarGallery1,
                title: '圆润一体机身，蹭到也不刮毛',
                body: '通体没有棱角和外露按键，正面是软胶包边的猫脸面板；钻进沙发缝、蹭到地板，都不刮毛也不硌脖。',
              ),
              (
                image: PetAssets.deviceCollarGallery2,
                title: '软带贴颈，戴着像没戴',
                body: '柔性硅胶项圈顺着脖颈起伏，传感器轻巧地贴在胸前；奔跑、趴睡、伸懒腰都不会被它硌到。',
              ),
            ],
    _ => const [],
  };

  List<String> features(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearFeatures(id);

  /// 「虚拟体验」页顶部状态文案：明确当前没有设备、展示的是模拟数据。
  String previewStatus(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearPreviewStatus(id);

  /// 「虚拟体验」页的模拟读数分组标题。
  String previewSectionTitle(AppLanguage language) =>
      FirstUseMessageCatalog(language).gearPreviewSectionTitle(id);

  /// 模拟读数（如厕分组按宠物名区分多猫记录，未传宠物名时回退默认昵称）。
  List<({String label, String value, String caption})> previewMetrics(
    AppLanguage language,
    String petName,
  ) => FirstUseMessageCatalog(language).gearPreviewMetrics(id, petName);
}

_PetGear _petGearForDeviceId(String deviceId) => switch (deviceId) {
  'feeder' => _PetGear.feeder,
  'litter' => _PetGear.litter,
  'collar' => _PetGear.collar,
  'water' => _PetGear.water,
  'camera' => _PetGear.camera,
  // 快乐时光的素材来自摄像头/带摄像能力的喂食器：引导层仍按智能摄像机推荐，
  // 但它是独立的 deviceId —— 「虚拟体验」要落到快乐时光页而不是相机消息页。
  'happy_time' => _PetGear.camera,
  _ => throw ArgumentError.value(deviceId, 'deviceId', 'Unsupported device'),
};

/// 「购买设备」引导层：点未绑定设备时展示该设备能力与购买引导。
///
/// 传 [onExperience] 时，主按钮换成「虚拟体验」（命中后进入该设备的模拟详情页），
/// 「查看商品」不再出现，左侧保留弱按钮「再看看」。[onSecondaryTap] 非空时由调用方
/// 自定义左侧按钮；都不传时保持「再看看 + 查看商品」。
///
/// [language] 只决定文案：默认中文，调用方（页面 / Widget）从 `appLanguageProvider`
/// 取当前语言传入。本文件里的组件刻意**不订阅 Riverpod**——它们会被单测与出图
/// harness 直接塞进普通 `MaterialApp`（无 `ProviderScope`）渲染，改成
/// `ConsumerWidget` 会让这些既有用例直接抛「No ProviderScope found」。
Widget buildPetDeviceProductPrompt({
  required String deviceId,
  required double safeBottom,
  required VoidCallback onClose,
  required VoidCallback onViewProduct,
  String? secondaryLabel,
  VoidCallback? onSecondaryTap,
  VoidCallback? onExperience,
  AppLanguage language = AppLanguage.chinese,
}) {
  final useExperiencePrimary = onExperience != null && onSecondaryTap == null;
  return _PetDevicePrompt(
    language: language,
    safeBottom: safeBottom,
    gear: _petGearForDeviceId(deviceId),
    onClose: onClose,
    onViewProduct: onViewProduct,
    secondaryLabel: useExperiencePrimary ? null : secondaryLabel,
    onSecondaryTap: useExperiencePrimary ? null : onSecondaryTap,
    virtualExperience: useExperiencePrimary,
    onExperience: onExperience,
  );
}

/// 「虚拟体验」引导层：未接入设备时告知没有设备，并把底部主按钮换成
/// 「虚拟体验」，点击进入对应的模拟页面。
///
/// 与 [buildPetDeviceProductPrompt] 传 `onExperience` 等价（同一条引导层，
/// 只是不需要商品详情回调时的便捷入口）；首页饮水/进食/快乐时光无设备入口
/// 与设备条统一走这一种引导层，避免同一场景出现两套弹层。
Widget buildNoDeviceExperiencePrompt({
  required String deviceId,
  required double safeBottom,
  required VoidCallback onClose,
  required VoidCallback onExperience,
  AppLanguage language = AppLanguage.chinese,
}) {
  return buildPetDeviceProductPrompt(
    deviceId: deviceId,
    safeBottom: safeBottom,
    onClose: onClose,
    onViewProduct: onClose,
    onExperience: onExperience,
    language: language,
  );
}

/// 设备商品介绍页（只有图与介绍文案，没有购买动作）。
///
/// 未绑定设备引导层的「查看商品」落到这一页：主图、设备名与一句话简介、
/// 能力卖点与详情图文都是**介绍**内容，页面里没有价格、配送、规格与服务
/// 面板，底部也没有购物袋 / 加入购物袋 / 立即购买，右上角也没有分享入口。
class PetDeviceProductDetailPage extends StatelessWidget {
  const PetDeviceProductDetailPage({
    required this.deviceId,
    this.language = AppLanguage.chinese,
    super.key,
  });

  final String deviceId;

  /// 文案语言；默认中文，调用方从 `appLanguageProvider` 传入（见
  /// [buildPetDeviceProductPrompt] 的说明：本文件不订阅 Riverpod）。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final gear = _petGearForDeviceId(deviceId);
    // 只读安全区：用 `paddingOf` 取 aspect，键盘/亮度/字号变化不再重建本页，
    // 取值与 `MediaQuery.of(context).padding` 完全相同。
    final mediaPadding = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: const Color(0xFFEFE2D7),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: math.min(constraints.maxWidth, PetLayout.contentMaxWidth),
            height: constraints.maxHeight,
            child: _PetProductIntroPage(
              language: language,
              safeTop: mediaPadding.top,
              safeBottom: mediaPadding.bottom,
              gear: gear,
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「虚拟体验」设备详情页：未接入设备时，用模拟数据演示这台设备的能力。
///
/// 与水/进食的模拟详情页（`HomeDailyDetailPage` + `PreviewHomeRepository`）
/// 同属「没有设备先看效果」链路，本页覆盖没有独立模拟页的设备（猫砂盆等），
/// 页面顶部固定「模拟体验 · 数据仅供演示」提示条，全部数据为内置常量，
/// 不请求任何真实接口，也不写回任何业务状态。
class PetDeviceVirtualDetailPage extends StatelessWidget {
  const PetDeviceVirtualDetailPage({
    required this.deviceId,
    this.petName,
    this.language = AppLanguage.chinese,
    super.key,
  });

  final String deviceId;
  final String? petName;

  /// 文案语言；默认中文（见 [PetDeviceProductDetailPage.language]）。
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final gear = _petGearForDeviceId(deviceId);
    // 只读安全区：用 `paddingOf` 取 aspect（理由同 [PetDeviceProductDetailPage.build]）。
    final mediaPadding = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: const Color(0xFFEFE2D7),
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: math.min(constraints.maxWidth, PetLayout.contentMaxWidth),
            height: constraints.maxHeight,
            child: _PetVirtualDeviceExperienceBody(
              language: language,
              gear: gear,
              safeTop: mediaPadding.top,
              safeBottom: mediaPadding.bottom,
              // `petName` 是用户数据（值），只在如厕读数里当主语，不翻译。
              petName:
                  petName ?? FirstUseMessageCatalog(language).defaultPetName,
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「虚拟体验」页骨架。
///
/// 由 [PetDeviceVirtualDetailPage] 装配（同一套头部/背景/滚动结构），
/// 单独公开是为了让聚焦测试用固定窗口尺寸渲染并断言模拟读数。
Widget buildPetDeviceVirtualExperience({
  required String deviceId,
  required double safeTop,
  required double safeBottom,
  required String petName,
  required VoidCallback onBack,
  AppLanguage language = AppLanguage.chinese,
}) {
  final gear = _petGearForDeviceId(deviceId);
  return _PetVirtualDeviceExperienceBody(
    language: language,
    gear: gear,
    safeTop: safeTop,
    safeBottom: safeBottom,
    petName: petName,
    onBack: onBack,
  );
}

class _PetVirtualDeviceExperienceBody extends StatelessWidget {
  const _PetVirtualDeviceExperienceBody({
    required this.language,
    required this.gear,
    required this.safeTop,
    required this.safeBottom,
    required this.petName,
    required this.onBack,
  });

  final AppLanguage language;
  final _PetGear gear;
  final double safeTop;
  final double safeBottom;
  final String petName;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final messages = FirstUseMessageCatalog(language);
    return Material(
      key: const ValueKey('pet-device-virtual-detail'),
      color: const Color(0xFFF5F6F8),
      child: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: PetAppBackground()),
          ),
          Column(
            children: [
              SizedBox(height: safeTop),
              Container(
                key: const ValueKey('pet-device-virtual-header'),
                // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
                // ——本页原先单写 54dp 页头，标题中心比 76dp 页头高 11dp；改为统一页头高。
                height: PetSizes.pageHeaderHeight,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    _PetProductIconButton(
                      key: const ValueKey('pet-device-virtual-back'),
                      visualKey: const ValueKey(
                        'pet-device-virtual-back-visual',
                      ),
                      label: messages.backSemantic,
                      onTap: onBack,
                      visualSize: 42,
                      // 面片 / 白边 / 暖影由共享返回键整枚绘制（2026-10 全 App
                      // 统一口径），外层只留 42dp 版位。
                      child: const BackArrowIcon(),
                    ),
                    Expanded(
                      child: Text(
                        messages.deviceDetailsTitle,
                        textAlign: TextAlign.center,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF1F2937),
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: const Color(0xFFF5F1EE),
                  child: SingleChildScrollView(
                    key: const ValueKey('pet-device-virtual-scroll'),
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 18 + safeBottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DeviceDemoNoticeBanner(language: language),
                        const SizedBox(height: 10),
                        _PetVirtualHero(language: language, gear: gear),
                        const SizedBox(height: 12),
                        _PetVirtualCapabilities(language: language, gear: gear),
                        const SizedBox(height: 14),
                        _PetVirtualReadingSection(
                          language: language,
                          gear: gear,
                          petName: petName,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PetVirtualHero extends StatelessWidget {
  const _PetVirtualHero({required this.language, required this.gear});

  final AppLanguage language;
  final _PetGear gear;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('pet-device-virtual-hero'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFEADFD9)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 92,
            height: 92,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment(-0.5736, -0.8192),
                end: Alignment(0.5736, 0.8192),
                colors: [Color(0xFFF2F8FF), Color(0xFFF4EEE2)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Image.asset(
              gear.asset,
              key: ValueKey('pet-device-virtual-image-${gear.id}'),
              fit: BoxFit.contain,
              // 与商品详情页大图同口径只给一维，宽高比交引擎保持。
              cacheWidth: 220,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F8FF),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0x59C56E49)),
                  ),
                  child: Text(
                    gear.label(language),
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF1978E4),
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  gear.productName(language),
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  gear.previewStatus(language),
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.regular,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PetVirtualCapabilities extends StatelessWidget {
  const _PetVirtualCapabilities({required this.language, required this.gear});

  final AppLanguage language;
  final _PetGear gear;

  @override
  Widget build(BuildContext context) {
    final capabilities = gear.capabilities(language);
    return Container(
      key: const ValueKey('pet-device-virtual-capabilities'),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 7),
      // 2026-11-24 用户口径（逐字）：「设备能力模块的卡片的颜色不好，然后里面的
      // 横线要去掉」——与引导弹窗里那块「设备能力」同一套口径：半透明暖米底换成
      // 白卡 + 暖发丝描边，行间分隔线由 `_PetPromptCapabilityRow` 统一去掉。
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.hairlineWarm),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 15.390625,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                FirstUseMessageCatalog(language).deviceCapabilitiesTitle,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          for (var index = 0; index < capabilities.length; index++)
            _PetPromptCapabilityRow(
              key: ValueKey('pet-device-virtual-capability-$index'),
              capability: capabilities[index],
            ),
        ],
      ),
    );
  }
}

class _PetVirtualReadingSection extends StatelessWidget {
  const _PetVirtualReadingSection({
    required this.language,
    required this.gear,
    required this.petName,
  });

  final AppLanguage language;
  final _PetGear gear;
  final String petName;

  @override
  Widget build(BuildContext context) {
    final metrics = gear.previewMetrics(language, petName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 18,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              gear.previewSectionTitle(language),
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (var index = 0; index < metrics.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          _PetVirtualReadingCard(
            key: ValueKey('pet-device-virtual-reading-$index'),
            metric: metrics[index],
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          height: 17,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              FirstUseMessageCatalog(language).virtualDemoFooterNote,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: Color(0xFF9A8880),
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.regular,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PetVirtualReadingCard extends StatelessWidget {
  const _PetVirtualReadingCard({required this.metric, super.key});

  final ({String label, String value, String caption}) metric;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFEADFD9)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  metric.label,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF514743),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  metric.caption,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF91837C),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.regular,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    metric.value,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PetDevicePrompt extends StatelessWidget {
  const _PetDevicePrompt({
    required this.language,
    required this.safeBottom,
    required this.gear,
    required this.onClose,
    required this.onViewProduct,
    this.secondaryLabel,
    this.onSecondaryTap,
    this.virtualExperience = false,
    this.onExperience,
  });

  final AppLanguage language;
  final double safeBottom;
  final _PetGear gear;
  final VoidCallback onClose;
  final VoidCallback onViewProduct;

  /// 自定义左侧引导文案；为空时保持默认「再看看」（弱按钮）。
  /// 非空时作为强调主按钮置于左侧，「查看商品」弱化到右侧。
  final String? secondaryLabel;

  /// 次按钮自定义行为；为空时保持默认关闭引导层。
  final VoidCallback? onSecondaryTap;

  /// 「虚拟体验」模式：告知没有设备，底部主按钮改为「虚拟体验」。
  final bool virtualExperience;

  /// 虚拟体验按钮命中回调（仅 [virtualExperience] 为 true 时使用）。
  final VoidCallback? onExperience;

  @override
  Widget build(BuildContext context) {
    final messages = FirstUseMessageCatalog(language);
    final title = virtualExperience
        ? messages.gearMissingTitle(gear.id)
        : messages.gearBuyTitle(gear.id);
    final subtitle = virtualExperience
        ? messages.gearMissingSubtitle(gear.id)
        : messages.gearBuySubtitle;
    final emphasizeSecondary = secondaryLabel != null;
    return Positioned.fill(
      key: const ValueKey('new-user-pet-device-prompt'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxCardHeight = math.max(0.0, constraints.maxHeight - 44);
          // 两种模式的动作行不同，但引导层卡片高度保持一致：卡片内是
          // 纵向滚动区，内容比卡片矮没问题，比卡片高会把动作行顶到可视区外。
          final cardHeight = math.min(
            _petPromptCardHeight + safeBottom,
            maxCardHeight,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const ValueKey('new-user-pet-device-prompt-backdrop'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: const ColoredBox(color: Color(0x4D312723)),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Material(
                  color: Colors.transparent,
                  child: PetBottomSheetSurface(
                    key: const ValueKey('new-user-pet-device-prompt-card'),
                    constraints: BoxConstraints.tightFor(height: cardHeight),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(18, 24, 18, 18 + safeBottom),
                      child: Column(
                        children: [
                          _PetPromptVisual(gear: gear),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 26,
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              textScaler: PetType.fixedTextScaler,
                              style: const TextStyle(
                                color: Color(0xFF3F3733),
                                fontSize: PetTextSize.pageTitle,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.bold,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 300,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                top: 8,
                                bottom: 14,
                              ),
                              child: SizedBox(
                                height: 19.1875,
                                child: Text(
                                  subtitle,
                                  textAlign: TextAlign.center,
                                  textScaler: PetType.fixedTextScaler,
                                  style: const TextStyle(
                                    color: Color(0xFF4B5563),
                                    fontSize: PetTextSize.caption,
                                    height: PetTextHeight.body,
                                    fontWeight: PetTextWeight.regular,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _PetPromptCapabilities(
                            capabilities: gear.capabilities(language),
                            title: messages.deviceCapabilitiesTitle,
                          ),
                          const SizedBox(height: 18),
                          // 动作行一律走全 App 唯一的双列行动按钮
                          // [PetDialogActionButton]（主行动 = 珊瑚玻璃胶囊
                          // `PetPrimaryActionButton`，次行动 = 米白平底，见 AGENTS
                          // §56/§58）；此处只传几何原值（48dp / 14dp 字重 w800），
                          // 高度与 `_petPromptCardHeight` 里的 48 保持同一口径。
                          // 用户口径 2026-10-14：本引导层原先自己写的「实色平按钮」
                          // 与其余弹层按钮不一致，按规范统一。
                          if (virtualExperience)
                            Row(
                              key: const ValueKey(
                                'new-user-pet-device-prompt-actions',
                              ),
                              children: [
                                Expanded(
                                  child: PetDialogActionButton(
                                    key: const ValueKey(
                                      'new-user-pet-device-prompt-cancel',
                                    ),
                                    label: messages.notNowAction,
                                    height: PetSizes.controlMedium,
                                    fontSize: PetTextSize.button,
                                    onTap: onClose,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: PetDialogActionButton(
                                    key: const ValueKey(
                                      'new-user-pet-device-prompt-experience',
                                    ),
                                    label: messages.tryDemoAction,
                                    primary: true,
                                    height: PetSizes.controlMedium,
                                    fontSize: PetTextSize.button,
                                    onTap: onExperience ?? onClose,
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              key: const ValueKey(
                                'new-user-pet-device-prompt-actions',
                              ),
                              children: [
                                // 2026-11-24 用户口径（逐字）：「购买智能项圈的弹窗里，两枚
                                // 按钮要和查看商品一样宽」——原来强调档用 135/100 的宽度比，
                                // 现在两枚按钮等分。
                                Expanded(
                                  flex: 100,
                                  child: PetDialogActionButton(
                                    key: ValueKey(
                                      emphasizeSecondary
                                          ? 'new-user-pet-device-prompt-experience'
                                          : 'new-user-pet-device-prompt-cancel',
                                    ),
                                    label:
                                        secondaryLabel ?? messages.notNowAction,
                                    primary: emphasizeSecondary,
                                    // 2026-11-24 用户口径（逐字）：「按钮高度要和查看商品
                                    // 保持一致」——主行动不再叠 4dp 底座，按与「查看商品」相同的
                                    // 48dp 平面高度绘制（原来主面 44 + 底座 4，可见面比
                                    // 右侧那枚矮 4dp）。
                                    depth: 0,
                                    height: PetSizes.controlMedium,
                                    fontSize: PetTextSize.button,
                                    onTap: onSecondaryTap ?? onClose,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  flex: emphasizeSecondary ? 100 : 135,
                                  child: PetDialogActionButton(
                                    key: ValueKey(
                                      emphasizeSecondary
                                          ? 'new-user-pet-device-prompt-view-product'
                                          : 'new-user-pet-device-prompt-view',
                                    ),
                                    label: messages.viewProductAction,
                                    primary: !emphasizeSecondary,
                                    height: PetSizes.controlMedium,
                                    fontSize: PetTextSize.button,
                                    onTap: onViewProduct,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PetPromptVisual extends StatelessWidget {
  const _PetPromptVisual({required this.gear});

  final _PetGear gear;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('new-user-pet-device-prompt-visual'),
      width: 76,
      height: 76,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFF5F1EE),
        boxShadow: [
          BoxShadow(
            color: Color(0x17573E33),
            offset: Offset(0, 7),
            blurRadius: 18,
          ),
        ],
      ),
      // 白边改画在图片之上（`foregroundDecoration`），图片铺满圆形后仍留得下那圈
      // 1dp 亮边。
      foregroundDecoration: const BoxDecoration(
        shape: BoxShape.circle,
        border: Border.fromBorderSide(BorderSide(color: Color(0xEBFFFFFF))),
      ),
      // 2026-11-24 用户口径（逐字）：「顶部的设备头像有问题，图片是方的，区域是
      // 圆形的，导致漏出来了一些圆形区域在设备图片的四个边外面」——原来图片区
      // 内缩 7dp 再 contain，方形产品照四周会露出一圈圆形底色；现在去掉内缩、
      // 改 `BoxFit.cover` 让照片**铺满整个 76dp 圆形**，四个边的圆形底色不再外露。
      child: ClipOval(
        // 产品照按 [gear.promptVisualScale] 放大绘制（只有项圈 > 1），溢出圆形的
        // 部分由 `ClipOval` 裁掉。`Transform.scale` 不参与布局，76dp 视觉位与
        // 卡片高度都不变。
        child: Transform.scale(
          scale: gear.promptVisualScale,
          child: Image.asset(
            gear.asset,
            fit: BoxFit.cover,
            // 放大后仍要清晰：76 × 1.45 × 约 3 倍屏 ≈ 330，取 320 留余量。
            cacheWidth: 320,
          ),
        ),
      ),
    );
  }
}

class _PetPromptCapabilities extends StatelessWidget {
  const _PetPromptCapabilities({
    required this.capabilities,
    required this.title,
  });

  final List<({String title, String description})> capabilities;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('new-user-pet-device-prompt-capabilities'),
      height: 182.390625,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 7),
      // 2026-11-24 用户口径（逐字）：「设备能力模块的卡片的颜色不好，然后里面的
      // 横线要去掉」——原来的半透明暖米底（压在纯白弹层上读成一片发灰）+ 土黄描边
      // 换成与弹层同色的白卡 + 暖发丝描边，块面干净、不再和弹层抢色。
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: PetColors.hairlineWarm),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 15.390625,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          for (var index = 0; index < capabilities.length; index++)
            _PetPromptCapabilityRow(
              key: ValueKey('new-user-pet-device-prompt-capability-$index'),
              capability: capabilities[index],
            ),
        ],
      ),
    );
  }
}

class _PetPromptCapabilityRow extends StatelessWidget {
  const _PetPromptCapabilityRow({required this.capability, super.key});

  final ({String title, String description}) capability;

  @override
  Widget build(BuildContext context) {
    // 2026-11-24 用户口径（逐字）：「设备能力模块的卡片的颜色不好，然后里面的
    // 横线要去掉」——行与行之间那条 1dp 浅棕分隔线整块下线，行高 46 与三行的
    // 留白本身保留。
    return SizedBox(
      height: 46,
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0x1F4397F7),
            ),
            child: const Text(
              '✓',
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: Color(0xFFD5634A),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  capability.title,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF514743),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  capability.description,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF91837C),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.regular,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 商品介绍页骨架：主图 + 名称/简介 + 商品详情图文。
///
/// 骨架与转场沿用原商品详情页（同一套头部、画廊与白块排版），只去掉全部
/// 购买相关区块——价格、配送、规格、服务面板与底部购买动作行，以及右上角
/// 分享入口。
class _PetProductIntroPage extends StatelessWidget {
  const _PetProductIntroPage({
    required this.language,
    required this.safeTop,
    required this.safeBottom,
    required this.gear,
    required this.onBack,
  });

  final AppLanguage language;
  final double safeTop;
  final double safeBottom;
  final _PetGear gear;
  final VoidCallback onBack;

  LinearGradient get _galleryGradient => switch (gear) {
    _PetGear.feeder => const LinearGradient(
      begin: Alignment(-0.5736, -0.8192),
      end: Alignment(0.5736, 0.8192),
      colors: [Color(0xFFF2F8FF), Color(0xFFF4EEE2)],
    ),
    _PetGear.litter => const LinearGradient(
      begin: Alignment(-0.5736, -0.8192),
      end: Alignment(0.5736, 0.8192),
      colors: [Color(0xFFEDE8F5), Color(0xFFE5F0EE)],
    ),
    _PetGear.collar => const LinearGradient(
      begin: Alignment(-0.5736, -0.8192),
      end: Alignment(0.5736, 0.8192),
      colors: [Color(0xFFF3ECD9), Color(0xFFF7E4DC)],
    ),
    _PetGear.water => const LinearGradient(
      begin: Alignment(-0.5736, -0.8192),
      end: Alignment(0.5736, 0.8192),
      colors: [Color(0xFFE5F2F3), Color(0xFFEEF7F3)],
    ),
    _PetGear.camera => const LinearGradient(
      begin: Alignment(-0.5736, -0.8192),
      end: Alignment(0.5736, 0.8192),
      colors: [Color(0xFFF2F8FF), Color(0xFFF4EEE2)],
    ),
  };

  @override
  Widget build(BuildContext context) {
    final messages = FirstUseMessageCatalog(language);
    return Material(
      key: const ValueKey('new-user-pet-product-detail'),
      color: const Color(0xFFF5F6F8),
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            const Positioned.fill(
              child: RepaintBoundary(child: PetAppBackground()),
            ),
            Column(
              children: [
                SizedBox(height: safeTop),
                Container(
                  key: const ValueKey('new-user-pet-product-header'),
                  // 同页设备详情标题：统一到 76dp 页头，标题回到标准中线。
                  height: PetSizes.pageHeaderHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      _PetProductIconButton(
                        key: const ValueKey('new-user-pet-product-back'),
                        visualKey: const ValueKey(
                          'new-user-pet-product-back-visual',
                        ),
                        label: messages.backToPreviousPageSemantic,
                        onTap: onBack,
                        visualSize: 42,
                        // 同上：返回键自带整枚奶白圆面，外层不再铺白色方块。
                        child: const BackArrowIcon(),
                      ),
                      Expanded(
                        child: Text(
                          messages.productDetailsTitle,
                          textAlign: TextAlign.center,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: Color(0xFF1F2937),
                            fontSize: PetTextSize.pageTitle,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      // 分享入口已下线：右侧保持与左侧返回按钮同宽的占位，
                      // 标题仍是几何居中（换掉 44 会让标题左偏）。
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: const Color(0xFFF5F1EE),
                    child: SingleChildScrollView(
                      key: const ValueKey('new-user-pet-product-scroll'),
                      // 底部购买栏已下线，滚动内容自己吃掉安全区，避免最后
                      // 一段图文压到 Home Indicator 上。
                      padding: EdgeInsets.only(bottom: safeBottom),
                      clipBehavior: Clip.hardEdge,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 项圈那一款：顶部主图位是**三页图廊**（第 1 页产品故事短片，
                          // 第 2 / 3 页产品图；16:9 满宽、可左右切换）；其余四款仍是
                          // 「渐变底 + 190² 圆角图框里的设备渲染图」。
                          if (gear == _PetGear.collar)
                            const _PetProductGallery()
                          else
                            SizedBox(
                              height: 291,
                              child: OverflowBox(
                                alignment: Alignment.topCenter,
                                minHeight: 292,
                                maxHeight: 292,
                                child: Transform.translate(
                                  offset: const Offset(0, -1),
                                  child: Container(
                                    key: const ValueKey(
                                      'new-user-pet-product-gallery',
                                    ),
                                    height: 292,
                                    decoration: BoxDecoration(
                                      gradient: _galleryGradient,
                                    ),
                                    child: Stack(
                                      children: [
                                        const Positioned(
                                          top: -92,
                                          right: -58,
                                          width: 250,
                                          height: 250,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Color(0x7AFFFFFF),
                                            ),
                                          ),
                                        ),
                                        Center(
                                          child: Container(
                                            key: const ValueKey(
                                              'new-user-pet-product-image-frame',
                                            ),
                                            width: 190,
                                            height: 190,
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: const Color(0xB8FFFFFF),
                                              border: Border.all(
                                                color: const Color(0xE6FFFFFF),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(46),
                                            ),
                                            child: Image.asset(
                                              gear.asset,
                                              fit: BoxFit.contain,
                                              // 外框 190dp、内边距 12 ⇒ 内容 166dp；
                                              // 素材（device-feeder/litter-box/
                                              // collar/water-fountain/camera）实测
                                              // 均为 2048²，单张原图解码 16.78MB。
                                              // 取 ≈2.3× 与同文件齿轮小图（166 框用
                                              // 176）同口径，只给一维、宽高比由引擎
                                              // 保持，避免与那处形成两份缓存条目。
                                              cacheWidth: 440,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          right: 17,
                                          bottom: 16,
                                          child: _GalleryBadge(
                                            label: gear.label(language),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: Container(
                              key: const ValueKey(
                                'new-user-pet-product-title-block',
                              ),
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                14,
                                18,
                                16,
                              ),
                              color: PetColors.onCoral,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    gear.productName(language),
                                    textScaler: PetType.fixedTextScaler,
                                    style: const TextStyle(
                                      color: Color(0xFF1F2937),
                                      fontSize: PetTextSize.pageTitle,
                                      height: PetTextHeight.body,
                                      fontWeight: PetTextWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    gear.description(language),
                                    textScaler: PetType.fixedTextScaler,
                                    style: const TextStyle(
                                      color: Color(0xFF957B70),
                                      fontSize: PetTextSize.caption,
                                      height: PetTextHeight.body,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _PetProductDetail(language: language, gear: gear),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PetProductIconButton extends StatelessWidget {
  const _PetProductIconButton({
    required this.label,
    required this.onTap,
    required this.visualKey,
    required this.visualSize,
    required this.child,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final Key visualKey;
  final double visualSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 54,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              key: visualKey,
              width: visualSize,
              height: visualSize,
              alignment: Alignment.center,
              child: SizedBox.square(
                dimension: backArrowIconBoxSize,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PetProductDetail extends StatelessWidget {
  const _PetProductDetail({required this.language, required this.gear});

  final AppLanguage language;
  final _PetGear gear;

  @override
  Widget build(BuildContext context) {
    final messages = FirstUseMessageCatalog(language);
    final storySections = gear.storySections(language);
    return Container(
      key: const ValueKey('new-user-pet-product-detail-block'),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      color: PetColors.onCoral,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 22.5,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 19,
                  child: Divider(height: 1, color: Color(0xFFE5E7EB)),
                ),
                const SizedBox(width: 8),
                Text(
                  messages.productDetailsTitle,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: PetTextSize.cardTitle,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                const SizedBox(
                  width: 19,
                  child: Divider(height: 1, color: Color(0xFFE5E7EB)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 交付了专属配图的那一款（现网：项圈）走**图文段**：一张 16:9 产品图 + 图下
          // 一段专属文案，自上而下依次排；其余四款沿用原来那格渐变文案块。
          if (storySections.isEmpty)
            Container(
              key: const ValueKey('new-user-pet-product-detail-visual'),
              height: 118,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment(-0.6428, -0.7660),
                  end: Alignment(0.6428, 0.7660),
                  colors: [Color(0xFFF2F8FF), Color(0xFFEEF3EF)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    gear.detailTitle(language),
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    gear.detailText(language),
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: Color(0xFF6E4834),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final (index, section) in storySections.indexed) ...[
              if (index > 0) const SizedBox(height: 18),
              _PetProductStorySection(
                index: index,
                image: section.image,
                title: section.title,
                body: section.body,
              ),
            ],
          const SizedBox(height: 13),
          for (final feature in gear.features(language))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: SizedBox(
                height: 24,
                child: Row(
                  children: [
                    const SizedBox(
                      width: 8.953125,
                      height: 24,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '✓',
                          textScaler: PetType.fixedTextScaler,
                          style: TextStyle(
                            color: Color(0xFFE1755A),
                            fontSize: PetTextSize.caption,
                            height: PetTextHeight.fixed,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        feature,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF765D50),
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 智能项圈商品介绍页**顶部主图位**：**两页可左右切换的图廊**（包装图 / 佩戴实拍），
/// 底部两点分页指示。
///
/// 2026-11-24 用户口径（逐字）：「算了，还是把第一个视频去掉和视频资源去掉吧，就留两个
/// 图在顶部」——原来第 1 页是产品故事短片，本轮整块下线（素材与 pubspec 声明一并删除），
/// 图廊只剩两张 16:9 产品图。
///
/// 口径：
/// - **16:9 满宽**：两页同比例，滑动时版面不跳、也没有裁切或信箱黑边；顶部区域高度随
///   屏宽变化（320→180dp、390→219dp、600 上限→337dp）。
/// - **不叠标签胶囊**：原来的「户外守护装备」那颗药丸按用户口径去掉，主图位不再有任何
///   压字（其余四款的渐变主图仍保留各自标签）。
class _PetProductGallery extends StatefulWidget {
  const _PetProductGallery();

  @override
  State<_PetProductGallery> createState() => _PetProductGalleryState();
}

class _PetProductGalleryState extends State<_PetProductGallery> {
  /// 两页产品图（包装 / 佩戴）。
  static const int _pageCount = 2;

  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 产品图：与视频同比例（16:9），满宽铺满、不裁切。
  Widget _image(String asset, Key key) {
    return Image.asset(
      asset,
      key: key,
      fit: BoxFit.cover,
      // 满宽（页宽上限 600、最高 3× DPR）：素材已按 1920 宽入库，落在 1280 解码
      // 与视频封面同档，只给一维、宽高比交引擎保持。
      cacheWidth: 1280,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      // 与渐变版主图共用同一个 key：外部（用例 / 出图）按「顶部主图位」找它。
      key: const ValueKey('new-user-pet-product-gallery'),
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: PageView(
            key: const ValueKey('new-user-pet-product-gallery-pages'),
            controller: _controller,
            onPageChanged: (index) => setState(() => _page = index),
            children: [
              _image(
                PetAssets.deviceCollarGallery1,
                const ValueKey('new-user-pet-product-gallery-image-1'),
              ),
              _image(
                PetAssets.deviceCollarGallery2,
                const ValueKey('new-user-pet-product-gallery-image-2'),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var index = 0; index < _pageCount; index++) ...[
                if (index > 0) const SizedBox(width: 5),
                if (index == _page)
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      color: PetColors.surface,
                      borderRadius: BorderRadius.all(Radius.circular(5)),
                    ),
                    child: SizedBox(width: 14, height: 5),
                  )
                else
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xB3FFFFFF),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(dimension: 5),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 「商品详情」区块里的一段图文：**16:9 产品图 + 图下一段专属文案**。
///
/// 文案口径：标题说「这张图里看得见的东西」（外观 / 佩戴），正文补一句使用感受；
/// 不复述下面能力列表里的功能（活动监测 / 定位 / 离家提醒各占一条，不重复）。
class _PetProductStorySection extends StatelessWidget {
  const _PetProductStorySection({
    required this.index,
    required this.image,
    required this.title,
    required this.body,
  });

  /// 段序号（0 起）：用于 key，方便用例 / 出图按段定位。
  final int index;
  final String image;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: ValueKey('new-user-pet-product-story-$index'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.asset(
              image,
              fit: BoxFit.cover,
              // 与顶部图廊同一批素材、同一解码口径：只给一维，宽高比交引擎保持。
              cacheWidth: 1280,
            ),
          ),
        ),
        const SizedBox(height: 11),
        Text(
          title,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: Color(0xFF1F2937),
            fontSize: PetTextSize.pageTitle,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          body,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: Color(0xFF957B70),
            fontSize: PetTextSize.caption,
            height: PetTextHeight.body,
          ),
        ),
      ],
    );
  }
}

/// 顶部主图位右下角的标签胶囊（例如「智能喂养装备」）：只用于渐变版主图（其余四款设备）。
class _GalleryBadge extends StatelessWidget {
  const _GalleryBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('new-user-pet-product-gallery-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x9E423631),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        textScaler: PetType.fixedTextScaler,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.caption,
          height: PetTextHeight.body,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}
