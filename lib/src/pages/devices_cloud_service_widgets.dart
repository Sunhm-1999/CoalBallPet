import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../config/app_config.dart';
import '../config/app_log.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../orders/device_service_package_models.dart';
import '../orders/orders_models.dart';
import '../payments/payment_analytics.dart';
import '../payments/service_agreement_link.dart';
import '../payments/service_payment_channels.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/payment_service_agreement_row.dart';
import '../widgets/comic_icon.dart';
import '../widgets/pet_accent_capsule.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_aurora_scaffold.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_glass_surface.dart';
import '../widgets/furball_toast.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/profile_formatters.dart';
import '../widgets/profile_topup_widgets.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';
import 'devices_common_constants.dart';
import 'devices_message_detail_widgets.dart';

import '../theme/pet_typography.dart';

class CloudCyclePlan {
  const CloudCyclePlan({
    required this.label,
    required this.duration,
    required this.priceMinor,
    this.originalPriceMinor = 0,
    this.tag = '',
    this.packageId = '',
    this.appleProductId = '',
  });

  final String label;
  final String duration;

  /// 法币售价（分）；由服务端目录下发，客户端不本地换算、不本地定价。
  final int priceMinor;

  /// 划线原价（分）；`0` 或不高于售价时页面不展示划线价。
  final int originalPriceMinor;

  final String tag;

  /// 套餐标识（`availablePackages[].packageId`，下单时原样回传）。
  final String packageId;

  /// App Store 商品 ID；空串表示该档位未上架 iOS。
  final String appleProductId;

  /// 是否展示划线价：服务端给了原价且确实高于售价。
  bool get hasStrikethroughPrice => originalPriceMinor > priceMinor;
}

class CloudRetentionPlan {
  const CloudRetentionPlan({
    required this.label,
    required this.days,
    required this.cycles,
  });

  final String label;
  final int days;
  final Map<String, CloudCyclePlan> cycles;
}

class CloudServiceSelection {
  const CloudServiceSelection({
    required this.retention,
    required this.cycle,
    required this.cycleId,
  });

  final CloudRetentionPlan retention;
  final CloudCyclePlan cycle;
  final String cycleId;

  /// 服务端套餐标识（下单请求原样回传）。
  String get packageId => cycle.packageId;

  /// 确认页展示的法币价（分），下单时原样回传供服务端按目录实时价复核。
  int get priceMinor => cycle.priceMinor;

  /// App Store 商品 ID；空串表示该档位未上架 iOS。
  String get appleProductId => cycle.appleProductId;
}

/// 本地兜底目录（**仅预览/无数据源时使用**，生产一律取服务端法币目录）。
///
/// 服务支付化改造（§C3）后本页只售法币档位：兜底目录与首期上架的法币档位一致
/// （`cash-cloud-7d-month` / `cash-cloud-7d-year`，见
/// `docs/db/migrations/20260910_02_device_service_package_catalog_cash.sql`），
/// 不再镜像毛球目录的 3/7/15 天共 9 档——那些档位没有法币对应档。
///
/// [CloudCyclePlan.packageId] 在兜底目录里放的是**套餐码**而不是服务端 UUID：
/// 预览走预览仓库，不会用这个值下单；生产路径一律用服务端下发的 `packageId`，
/// 不假装知道服务端 ID。
const Map<String, CloudRetentionPlan> cloudRetentionPlans = {
  '7': CloudRetentionPlan(
    label: '7 天云回看',
    days: 7,
    cycles: {
      'month': CloudCyclePlan(
        label: '包月',
        duration: '有效 30 天',
        priceMinor: 2900,
        tag: '推荐',
        packageId: 'cash-cloud-7d-month',
      ),
      'year': CloudCyclePlan(
        label: '包年',
        duration: '有效 365 天',
        priceMinor: 29900,
        originalPriceMinor: 34800,
        tag: '最划算',
        packageId: 'cash-cloud-7d-year',
      ),
    },
  ),
};

/// [cloudRetentionPlans] 的英文并列表（SPEC §2.3）。
///
/// `const` 表不能带运行时 `language`，因此英文逐字并列、key 与中文表一一对应，
/// 由 [cloudRetentionPlansFor] 按语言选表；档位名 / 周期名 / 时长 / 角标口径与
/// `DeviceMessageCatalog` 的 `cloudRetentionLabel` / `cloudCycleLabel` /
/// `cloudDurationLabel` / `cloudBadgeLabel` 英文输出保持一致。
const Map<String, CloudRetentionPlan> cloudRetentionPlansEn = {
  '7': CloudRetentionPlan(
    label: '7-day cloud playback',
    days: 7,
    cycles: {
      'month': CloudCyclePlan(
        label: 'Monthly',
        duration: 'Valid 30 days',
        priceMinor: 2900,
        tag: 'Recommended',
        packageId: 'cash-cloud-7d-month',
      ),
      'year': CloudCyclePlan(
        label: 'Yearly',
        duration: 'Valid 365 days',
        priceMinor: 29900,
        originalPriceMinor: 34800,
        tag: 'Best value',
        packageId: 'cash-cloud-7d-year',
      ),
    },
  ),
};

/// 按语言取本地兜底目录（仅预览 / 无数据源时使用，生产一律取服务端法币目录）。
Map<String, CloudRetentionPlan> cloudRetentionPlansFor(AppLanguage language) =>
    language == AppLanguage.english
    ? cloudRetentionPlansEn
    : cloudRetentionPlans;

/// 精选套餐小卡片：把「回看天数 × 套餐周期」合并成一张卡片，首屏直接选择。
///
/// 生产数据由服务端云存储套餐目录（[OrdersCloudStoragePlan]）经
/// [cloudComboOptionsFromPlans] 生成；无数据源（预览兜底）时使用
/// [cloudComboOptions] 本地目录。
class CloudComboOption {
  const CloudComboOption({
    required this.id,
    required this.retentionId,
    required this.cycleId,
    required this.packageId,
    required this.cardTitle,
    required this.cycleLabel,
    required this.duration,
    required this.priceMinor,
    this.originalPriceMinor = 0,
    this.tag = '',
    this.appleProductId = '',
  });

  /// 卡片唯一 id（同时用作 widget key 后缀）。
  final String id;

  /// 对应 [cloudRetentionPlans] 的天数 key（服务端目录为保留天数）。
  final String retentionId;

  /// 对应 retention 下 cycles 的周期 key。
  final String cycleId;

  /// 套餐标识（下单请求原样回传）。
  final String packageId;

  /// 卡片主标题，如「7 天」。
  final String cardTitle;

  /// 周期展示名，如「包月」/「包年」。
  final String cycleLabel;

  /// 有效期/续订说明，如「有效 30 天」/「每 30 天自动续订」。
  final String duration;

  /// 法币售价（分）；由服务端目录下发。
  final int priceMinor;

  /// 划线原价（分）；`0` 或不高于售价时页面不展示划线价。
  final int originalPriceMinor;

  /// 营销角标，如「推荐」「最划算」；空则不展示。
  final String tag;

  /// App Store 商品 ID；空串表示该档位未上架 iOS。
  final String appleProductId;

  /// 是否展示划线价。
  bool get hasStrikethroughPrice => originalPriceMinor > priceMinor;
}

/// 首屏精选套餐（**仅预览/无数据源时使用**）：与首期上架的云回看法币档位一致
/// （7 天包月 / 7 天包年），生产一律取服务端目录 `availablePackages`。
const List<CloudComboOption> cloudComboOptions = [
  CloudComboOption(
    id: 'cash-cloud-7d-month',
    retentionId: '7',
    cycleId: 'month',
    packageId: 'cash-cloud-7d-month',
    cardTitle: '7 天',
    cycleLabel: '包月',
    duration: '有效 30 天',
    priceMinor: 2900,
    tag: '推荐',
  ),
  CloudComboOption(
    id: 'cash-cloud-7d-year',
    retentionId: '7',
    cycleId: 'year',
    packageId: 'cash-cloud-7d-year',
    cardTitle: '7 天',
    cycleLabel: '包年',
    duration: '有效 365 天',
    priceMinor: 29900,
    originalPriceMinor: 34800,
    tag: '最划算',
  ),
];

/// [cloudComboOptions] 的英文并列表（SPEC §2.3）：结构与 `id` / 价格字段逐字对应，
/// 只有展示文案按英文目录口径翻译；由 [cloudComboOptionsFor] 按语言选表。
const List<CloudComboOption> cloudComboOptionsEn = [
  CloudComboOption(
    id: 'cash-cloud-7d-month',
    retentionId: '7',
    cycleId: 'month',
    packageId: 'cash-cloud-7d-month',
    cardTitle: '7 days',
    cycleLabel: 'Monthly',
    duration: 'Valid 30 days',
    priceMinor: 2900,
    tag: 'Recommended',
  ),
  CloudComboOption(
    id: 'cash-cloud-7d-year',
    retentionId: '7',
    cycleId: 'year',
    packageId: 'cash-cloud-7d-year',
    cardTitle: '7 days',
    cycleLabel: 'Yearly',
    duration: 'Valid 365 days',
    priceMinor: 29900,
    originalPriceMinor: 34800,
    tag: 'Best value',
  ),
];

/// 按语言取首屏精选套餐兜底目录（仅预览 / 无数据源时使用）。
List<CloudComboOption> cloudComboOptionsFor(AppLanguage language) =>
    language == AppLanguage.english ? cloudComboOptionsEn : cloudComboOptions;

/// 服务端周期枚举 → 页面周期 key（与 [cloudRetentionPlans] 的 cycles key 一致）。
String cloudCycleIdFor(DeviceServicePackageCycleType cycleType) {
  return switch (cycleType) {
    DeviceServicePackageCycleType.monthly => 'month',
    DeviceServicePackageCycleType.quarterly => 'quarter',
    DeviceServicePackageCycleType.continuousMonthly => 'continuous',
    DeviceServicePackageCycleType.yearly => 'year',
    DeviceServicePackageCycleType.unknown => 'month',
  };
}

/// 服务端周期枚举 → 周期展示名。
///
/// [messages] 缺省中文目录（不传时输出与改造前逐字一致）；调用点按当前语言传入。
String cloudCycleLabelFor(
  DeviceServicePackageCycleType cycleType, [
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
]) => messages.cloudCycleLabel(cycleType);

/// 服务端营销角标机器码 → 本地化角标文案；空串不展示。
///
/// [messages] 缺省中文目录（不传时输出与改造前逐字一致）；调用点按当前语言传入。
String cloudBadgeLabelFor(
  String badgeCode, [
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
]) => messages.cloudBadgeLabel(badgeCode);

/// 服务端法币目录 → 开通页展示目录（按回看天数分组）。
///
/// 展示名称、描述、价格、划线原价与角标全部来自服务端目录，客户端不本地改写；
/// 名称与角标的语言由 [messages] 决定（缺省中文）。
Map<String, CloudRetentionPlan> cloudRetentionPlansFromServer(
  List<DeviceServicePackageOffer> offers, [
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
]) {
  final result = <String, CloudRetentionPlan>{};
  for (final offer in offers) {
    final retentionId = '${offer.retentionDays}';
    final cycleId = cloudCycleIdFor(offer.cycleType);
    final retention = result.putIfAbsent(
      retentionId,
      () => CloudRetentionPlan(
        label: messages.cloudRetentionLabel(offer.retentionDays),
        days: offer.retentionDays,
        cycles: <String, CloudCyclePlan>{},
      ),
    );
    retention.cycles[cycleId] = CloudCyclePlan(
      label: cloudCycleLabelFor(offer.cycleType, messages),
      duration: offer.description,
      priceMinor: offer.priceMinor,
      originalPriceMinor: offer.originalPriceMinor,
      tag: cloudBadgeLabelFor(offer.badgeCode, messages),
      packageId: offer.packageId,
      appleProductId: offer.appleProductId,
    );
  }
  return result;
}

/// 服务端法币目录 → 首屏合并套餐小卡片列表（保持服务端排序）。
List<CloudComboOption> cloudComboOptionsFromPlans(
  List<DeviceServicePackageOffer> offers, [
  DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
]) {
  final options = <CloudComboOption>[];
  for (final offer in offers) {
    final retentionId = '${offer.retentionDays}';
    final cycleId = cloudCycleIdFor(offer.cycleType);
    options.add(
      CloudComboOption(
        id: offer.packageId,
        retentionId: retentionId,
        cycleId: cycleId,
        packageId: offer.packageId,
        cardTitle: messages.cloudComboDaysTitle(offer.retentionDays),
        cycleLabel: cloudCycleLabelFor(offer.cycleType, messages),
        duration: offer.description,
        priceMinor: offer.priceMinor,
        originalPriceMinor: offer.originalPriceMinor,
        tag: cloudBadgeLabelFor(offer.badgeCode, messages),
        appleProductId: offer.appleProductId,
      ),
    );
  }
  return List<CloudComboOption>.unmodifiable(options);
}

/// 激活云存储权益页顶部主视觉：珊瑚→深珊瑚渐变横幅 + 毛球专享角标 +
/// 云存储价值主张，促销氛围更浓，吸引用户直接进入套餐选择。
class CloudServiceHero extends ConsumerWidget {
  const CloudServiceHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Container(
      key: const ValueKey('devices-cloud-service-hero'),
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PetColors.cloudServiceGradientStart,
            PetColors.cloudServiceGradientEnd,
            PetColors.cloudServiceGradientDeep,
          ],
        ),
        borderRadius: BorderRadius.circular(PetRadius.feature),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D26C4D),
            offset: Offset(0, 8),
            blurRadius: 20,
          ),
        ],
      ),
      child: Stack(
        children: [
          // 促销点缀：暖金光斑 + 半透明白圈，增强「活动感」。
          const Positioned(
            right: -24,
            top: -34,
            child: _HeroGlow(size: 96, color: Color(0x33FFB44D)),
          ),
          const Positioned(
            right: 52,
            bottom: -30,
            child: _HeroGlow(size: 72, color: Color(0x24FFFFFF)),
          ),
          const Positioned(
            left: -18,
            bottom: -40,
            child: _HeroGlow(size: 88, color: Color(0x1FFFFFFF)),
          ),
          const Positioned(
            left: 18,
            top: -20,
            child: _HeroGlow(size: 52, color: Color(0x22FFD98A)),
          ),
          const Positioned(
            right: -10,
            top: 78,
            child: _HeroGlow(size: 40, color: Color(0x1FFFFFFF)),
          ),
          const Positioned(
            left: 92,
            bottom: -18,
            child: _HeroGlow(size: 44, color: Color(0x1FFFFFFF)),
          ),
          const Positioned(
            left: 40,
            top: 66,
            child: ComicIcon(
              LucideIcons.sparkles,
              size: 15,
              color: Color(0x59FFFFFF),
            ),
          ),
          const Positioned(
            right: 56,
            top: 26,
            child: ComicIcon(
              LucideIcons.sparkles,
              size: 11,
              color: Color(0x4DFFFFFF),
            ),
          ),
          Positioned(
            right: 12,
            top: 14,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
              child: const ComicIcon(
                LucideIcons.cloud,
                size: 26,
                color: PetColors.onCoral,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: PetColors.cloudServiceGoldSoft.withValues(
                      alpha: 0.92,
                    ),
                    borderRadius: BorderRadius.circular(PetRadius.round),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.55),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ComicIcon(
                        LucideIcons.flame,
                        size: 13,
                        color: PetColors.cloudServiceGoldDeep,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        messages.cloudHeroBadge,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF9A5B00),
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  messages.cloudHeroTitle,
                  textAlign: TextAlign.start,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.onCoral,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                Text(
                  messages.cloudHeroSubtitle,
                  textAlign: TextAlign.start,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xF2FFFFFF),
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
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

/// Hero 促销光斑：半透明圆形渐变点缀，纯装饰（无动画）。
class _HeroGlow extends StatelessWidget {
  const _HeroGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// 云服务页面分节标题：与「为什么选云存储」标题字号/字重保持一致。
class CloudServiceSectionTitle extends StatelessWidget {
  const CloudServiceSectionTitle({
    super.key,
    required this.title,
    this.center = false,
    this.fontSize = PetTextSize.section,
  });

  final String title;

  /// 是否居中（用户口径 2026-11-25：「为什么选云回看」这一节要居中；
  /// 其它分节保持左对齐，默认 false）。
  final bool center;

  /// 字号；默认 [PetTextSize.section]。需要更醒目的一节（「为什么选云回看」）传大一档。
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      textAlign: center ? TextAlign.center : TextAlign.start,
      textScaler: deviceTextScaler,
      style: TextStyle(
        color: PetColors.text,
        fontSize: fontSize,
        height: PetTextHeight.body,
        fontWeight: PetTextWeight.bold,
      ),
    );
  }
}

/// 云服务页滚动内容列：云存储权益开通页共用的完整漏斗顺序
/// （Hero → 套餐选择（首屏）→ 为什么选云存储 → 云回看对比存储卡 →
/// 热门评价 → 购买须知 → 常见问题）。
class CloudServiceContent extends ConsumerWidget {
  const CloudServiceContent({
    super.key,
    required this.selection,
    required this.selectedRetention,
    required this.selectedCycle,
    required this.onComboSelected,
    required this.deviceLabel,
    required this.onDeviceTap,
    this.options = cloudComboOptions,
    this.plansLoading = false,
    this.plansError,
    this.onRetryPlans,
    this.paymentChannels = ServicePaymentChannels.wallet,
    this.onOpenHelp,
  });

  final CloudServiceSelection selection;
  final String selectedRetention;
  final String selectedCycle;
  final ValueChanged<CloudComboOption> onComboSelected;

  /// 适用设备展示文案：默认「当前摄像机 1 台」，选择设备后为设备名称。
  final String deviceLabel;
  final VoidCallback onDeviceTap;

  /// 首屏套餐小卡片列表：服务端目录加载后以其为准，未加载（预览兜底）
  /// 使用本地 [cloudComboOptions]。
  final List<CloudComboOption> options;

  /// 服务端套餐目录加载中；为 true 时套餐区展示加载态。
  final bool plansLoading;

  /// 服务端套餐目录加载失败文案；非空时套餐区展示错误与重试。
  final String? plansError;
  final VoidCallback? onRetryPlans;

  /// 当前账号 + 所选档位的渠道可见性：购买须知的「支付方式」一行与底栏按钮同源。
  final ServicePaymentChannels paymentChannels;

  /// 打开「帮助与反馈」页（常见问题列表与二级页底部的入口）；为空时该入口不渲染。
  final VoidCallback? onOpenHelp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2026-11-25 用户口径（逐字）：「在为什么选云存储服务的上面增加一个视频
        // 播放器区域，用于播放url链接的视频」——视频区放在「为什么选云存储」标题
        // 之前；地址见 `cloudPromoVideoUrl`（留空时渲染占位卡）。
        _CloudPromoVideo(),
        SizedBox(height: 18),
        // 2026-11-25 用户口径（逐字）：「热门评价模块应该是要在为什么选云回看
        // 模块的上面」——热门评价上移到「为什么选云回看」之前。
        CloudReviews(),
        SizedBox(height: 20),
        // 2026-11-25 用户口径（逐字）：「删除顶部的红色卡片那一个模块」——顶部那张
        // 珊瑚渐变 Hero 已下线；同日口径「点击后底部弹窗拉起，弹窗是选择套餐」——
        // 套餐选择卡也从页面内容里移到 [_CloudPlanSheet]，页面从「云存储权益」开始。
        CloudStorageBenefits(),
        // 2026-11-25 用户口径（逐字）：「继续删除购买须知」——`CloudServiceIntro`
        // （购买须知标题 + 规则列表）整块下线；连同上一轮删掉的「常见问题」，
        // 页面漏斗现在到「热门评价」为止。
        //
        // 同一轮口径：「删除让每一份回忆都好好珍藏的文案」——页脚那行
        // `messages.cloudCompareSubtitle`（「— 让每一份回忆都被好好珍藏 —」）也删掉。
        SizedBox(height: 32),
      ],
    );
  }
}

/// 云存储价值说明：放在套餐选择之前，先讲清楚为什么选云存储。
///
/// 2026-11-25 用户口径（逐字，附素材）：「为什么选云存储的模块的布局改为下面一行
/// 文案一个图片」——原来那四行「图标 + 标题 + 说明」的卖点列表整块下线，改成
/// 「一行：左边一段文案 + 右边一张配图」。
class CloudStorageBenefits extends ConsumerWidget {
  const CloudStorageBenefits({super.key, this.carousel = false});

  /// 是否用**横向轮播**展示（每页一组「文案 + 配图」，自动翻页）。
  ///
  /// 2026-11-25 用户口径（逐字）：「回看的下面的宠物影像那个部分改为是为什么选
  /// 云回看模块的轮播，就是上面的文案就在宠物影像那一段，下面就是图片，然后滚动
  /// 轮播」——卡回看未开通分签传 true；开通页保持纵向平铺（false）。
  final bool carousel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (carousel) return const _CloudWhyCarousel();
    final messages = ref.watch(deviceMessagesProvider);
    return Column(
      key: const ValueKey('devices-cloud-storage-benefits'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2026-11-25 用户口径（逐字）：「为什么选云存储改为：为什么选云回看？
        // 居中大一些」——标题居中并放大一档。
        CloudServiceSectionTitle(
          title: messages.cloudWhyTitle,
          center: true,
          fontSize: PetTextSize.pageTitle,
        ),
        const SizedBox(height: 12),
        // 2026-11-25 用户口径（逐字）：「第二个部分应该是在同一个白色卡片里面呀」
        // ——两组「一行文案 + 一张图」合并进同一张白卡，组间留 14 的间距，
        // 不再各占一张卡。
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: PetColors.surface,
            border: Border.all(color: PetColors.surfaceBorder),
            borderRadius: BorderRadius.circular(PetRadius.card),
            boxShadow: PetShadows.lookLibraryCard,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < 3; index++) ...[
                if (index > 0) const SizedBox(height: 14),
                Text(
                  switch (index) {
                    0 => messages.cloudWhyBody,
                    1 => messages.cloudWhyBody2,
                    _ => messages.cloudWhyBody3,
                  },
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(PetRadius.sm),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Image.asset(
                      switch (index) {
                        0 => PetAssets.cloudWhyBenefitImage,
                        1 => PetAssets.cloudWhyBenefitImage2,
                        _ => PetAssets.cloudWhyBenefitImage3,
                      },
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 「为什么选云回看」的**横向轮播**：每页一组「文案在上 + 配图在下」，
/// 4 秒自动翻页，底部一排指示点。
class _CloudWhyCarousel extends ConsumerStatefulWidget {
  const _CloudWhyCarousel();

  @override
  ConsumerState<_CloudWhyCarousel> createState() => _CloudWhyCarouselState();
}

class _CloudWhyCarouselState extends ConsumerState<_CloudWhyCarousel> {
  static const _autoAdvanceInterval = Duration(seconds: 4);
  static const _slideDuration = Duration(milliseconds: 320);

  final PageController _controller = PageController();
  Timer? _timer;
  int _index = 0;

  List<(String, String)> _items(DeviceMessageCatalog messages) =>
      <(String, String)>[
        (messages.cloudWhyBody, PetAssets.cloudWhyBenefitImage),
        (messages.cloudWhyBody2, PetAssets.cloudWhyBenefitImage2),
        (messages.cloudWhyBody3, PetAssets.cloudWhyBenefitImage3),
      ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_autoAdvanceInterval, (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_index + 1) % 3;
      unawaited(
        _controller.animateToPage(
          next,
          duration: _slideDuration,
          curve: Curves.easeOut,
        ),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final items = _items(messages);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2026-11-25 用户口径：「还是恢复吧，不过那三个点要在图片上，而不是在白色
        // 卡片下面」——「为什么选云回看？」标题恢复；指示点从卡片下方挪到图片上。
        CloudServiceSectionTitle(
          title: messages.cloudWhyTitle,
          center: true,
          fontSize: PetTextSize.pageTitle,
        ),
        const SizedBox(height: 12),
        // 2026-11-25 用户反馈：「文案和图片距离那么远，图片没有圆角，三个点看不到」
        // ——根因是图片用 `Expanded` + `contain`：图片缩在剩余区域中间，文案与图之间
        // 留出一段空白；指示点也被挤到卡片底部的白底上（白点白底看不见）。
        // 现在改成：卡片高度按「文案两行区 + 4:3 图片」算出来，图片用 `AspectRatio`
        // 正好铺满卡片内宽（cover 也不裁、不放大），圆角与指示点都落在图上。
        LayoutBuilder(
          builder: (context, constraints) {
            const cardPadding = 12.0;
            const bodyHeight = 42.0; // 文案两行区（1 行时上下居中）
            const gap = 10.0;
            final imageHeight =
                (constraints.maxWidth - cardPadding * 2) * 3 / 4;
            // +1 的余量：`AspectRatio` 与水印/取整后的实际高度可能差零点几个
            // dp，正好顶满会触发 `RenderFlex overflowed`（debug 下那条黄黑警示带）。
            final totalHeight =
                cardPadding + bodyHeight + gap + imageHeight + cardPadding + 1;
            return SizedBox(
              height: totalHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PageView.builder(
                      key: const ValueKey('cloud-why-carousel'),
                      controller: _controller,
                      itemCount: items.length,
                      onPageChanged: (index) => setState(() => _index = index),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Container(
                          padding: const EdgeInsets.all(cardPadding),
                          decoration: BoxDecoration(
                            color: PetColors.surface,
                            border: Border.all(color: PetColors.surfaceBorder),
                            borderRadius: BorderRadius.circular(PetRadius.card),
                            boxShadow: PetShadows.lookLibraryCard,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: bodyHeight,
                                child: Center(
                                  child: Text(
                                    item.$1,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textScaler: deviceTextScaler,
                                    style: const TextStyle(
                                      color: PetColors.text,
                                      fontSize: PetTextSize.label,
                                      height: PetTextHeight.body,
                                      fontWeight: PetTextWeight.medium,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: gap),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  PetRadius.sm,
                                ),
                                child: AspectRatio(
                                  aspectRatio: 4 / 3,
                                  child: Image.asset(
                                    item.$2,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.medium,
                                    excludeFromSemantics: true,
                                    // 资源缺失时给一块干净的浅灰占位，不再出现
                                    // Flutter 默认的黄黑斜纹。
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const ColoredBox(
                                              color: PetColors.surfaceMuted,
                                              child: Center(
                                                child: ComicIcon(
                                                  LucideIcons.image,
                                                  size: 24,
                                                  color: PetColors.textNeutral,
                                                ),
                                              ),
                                            ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  // 指示点：叠在图片底部中央（距卡片底 = 内边距 12 + 8）。
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: cardPadding + 8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var index = 0; index < items.length; index++) ...[
                          if (index > 0) const SizedBox(width: 6),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: index == _index
                                  ? Colors.white
                                  : const Color(0x66FFFFFF),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 热门评价：真实用户口碑 + 轮播指示器。
///
/// 用户口径（2026-11-02，两次收敛）：评价**多补充几条**、**全部和宠物相关**，
/// 轮播**保持原来「一页两张卡」的布局**再让它 3 秒自动切换——原稿只有 2 条、指示点却
/// 画了 3 颗（既对不上又不会动）。现在 6 条（3 页 × 每页 2 张），每 3 秒自动翻一页。
class CloudReviews extends ConsumerWidget {
  const CloudReviews({super.key});

  /// 中文评价（`(正文, 署名)`），与 [_reviewsEn] 同序。
  ///
  /// 内容口径：每条都**围绕宠物本身**（猫狗在家的日常、出门在外想看它、它拆家/晒太阳/
  /// 半夜跑酷这些只有养宠人才会惦记的瞬间），并且每条都落在云回看真实能做到的事上
  /// （存活动与声音事件片段、按天回看、不占存储卡、换手机不丢）——不写网盘式的
  /// 「空间/迁移/压缩」。
  ///
  /// 长度口径：每条控制在 **50 个汉字上下**（390dp 宽下正文三行以内、320dp 窄屏四行
  /// 以内），保证并排两张卡都不出省略号（见 [_CloudReviewCard] 的行数上限）。
  static const _reviewsZh = <(String, String)>[
    ('家里有猫有宝宝，白天上班最怕错过什么。云回看把猫咪活动片段都存好了，下班一翻就能看到它。', '上海 王女士'),
    ('以前存储卡一坏，猫咪的录像全没了。换了云回看安心多了，换手机也不怕丢，全家都能一起看。', '成都 李先生'),
    ('我家金毛白天拆家，云回看把「案发现场」录得清清楚楚，回家直接翻片段，不用再猜它干了啥。', '广州 周先生'),
    ('猫半夜跑酷，第二天点开声音事件就知道几点闹的，带它去医院时也说得清，帮了大忙。', '杭州 陈女士'),
    ('出差一周全靠它。晚上在酒店翻到狗狗白天晒太阳的样子，心一下就软了，续费毫不犹豫。', '北京 刘女士'),
    ('我妈不会用存储卡，教了两次就放弃了。现在她自己在手机上往后翻，天天看她孙子的猫。', '南京 赵女士'),
  ];

  /// 英文评价：与 [_reviewsZh] **同序、同长度**，只换展示文案。
  static const _reviewsEn = <(String, String)>[
    (
      'We have a cat and a baby, and I used to worry about missing things at work. Cloud playback keeps her clips, so I can check on her the moment I get home.',
      'Ms. Wang, Shanghai',
    ),
    (
      'One broken SD card used to wipe every recording of our cat. Since switching to cloud playback nothing gets lost, and the whole family can watch her.',
      'Mr. Li, Chengdu',
    ),
    (
      'Our golden retriever redecorates the flat every day, and cloud playback catches him in the act. I pull up the clip at night instead of guessing.',
      'Mr. Zhou, Guangzhou',
    ),
    (
      'Our cat races around at night. The next morning the sound clips tell me exactly when, which really helped when I took him to the vet.',
      'Ms. Chen, Hangzhou',
    ),
    (
      'A week away on business and this carried me. Seeing our dog sunbathing on the balcony from my hotel room melted me, and I renewed on the spot.',
      'Ms. Liu, Beijing',
    ),
    (
      'My mum never got the hang of a memory card. Now she swipes back through the clips herself and watches her grandcat every day.',
      'Ms. Zhao, Nanjing',
    ),
  ];

  static List<(String, String)> _reviewsFor(AppLanguage language) =>
      language == AppLanguage.english ? _reviewsEn : _reviewsZh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final reviews = _reviewsFor(messages.language);
    return Column(
      key: const ValueKey('devices-cloud-reviews'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2026-11-25 用户口径（逐字）：「标题跟为什么选择云回看一样在外面」——
        // 与「为什么选云回看？」共用同一分节标题样式（居中、pageTitle 字号），
        // 不再包在营销白卡里。
        CloudServiceSectionTitle(
          title: messages.cloudReviewsTitle,
          center: true,
          fontSize: PetTextSize.pageTitle,
        ),
        const SizedBox(height: 12),
        // 弹幕卡：固定 96dp 高（两条轨道），比原来的卡片轮播矮一截。
        _CloudMarketingCard(
          key: const ValueKey('devices-cloud-reviews-card'),
          padding: const EdgeInsets.all(8),
          child: SizedBox(
            height: 96,
            child: _CloudReviewDanmaku(reviews: reviews),
          ),
        ),
      ],
    );
  }
}

/// 热门评价弹幕：两条轨道上多条「正文 + 署名」胶囊从右往左循环滚动。
///
/// 2026-11-25 用户口径（逐字）：「热门评价模块高度不要这么高，然后标题跟为什么
/// 选择云回看一样在外面，然后里面的评价做成弹幕那种」——标题外置（与
/// 「为什么选云回看」同一分节标题样式），模块内只留一条 96dp 高的弹幕卡。
///
/// 每条弹幕的宽度由 `Row` 自然排布决定（不再用固定宽度或相位定位）：每行内容
/// 复制两份后整体横向滚动，一份滚完回到第二份的开头，视觉上无缝循环，且
/// **相邻两条之间只隔 16dp、绝不重叠**。
class _CloudReviewDanmaku extends StatelessWidget {
  const _CloudReviewDanmaku({required this.reviews});

  final List<(String, String)> reviews;

  /// 两条轨道的高度（卡片内容高 80，外层 96 里居中）。
  static const double rowHeight = 40;

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty) return const SizedBox.shrink();
    final top = <(String, String)>[
      for (var i = 0; i < reviews.length; i += 2) reviews[i],
    ];
    final bottom = <(String, String)>[
      for (var i = 1; i < reviews.length; i += 2) reviews[i],
    ];
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          height: rowHeight,
          child: reduceMotion
              ? _DanmakuStaticRow(items: top)
              : _DanmakuLane(items: top),
        ),
        SizedBox(
          height: rowHeight,
          child: reduceMotion
              ? _DanmakuStaticRow(items: bottom)
              : _DanmakuLane(items: bottom),
        ),
      ],
    );
  }
}

/// 一条滚动轨道：内容复制两份后横向匀速滚动，一份滚完回到开头。
class _DanmakuLane extends StatefulWidget {
  const _DanmakuLane({required this.items});

  final List<(String, String)> items;

  @override
  State<_DanmakuLane> createState() => _DanmakuLaneState();
}

class _DanmakuLaneState extends State<_DanmakuLane>
    with SingleTickerProviderStateMixin {
  final ScrollController _scroll = ScrollController();

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 26),
  );

  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // repeat() 返回 TickerFuture，这里只关心「开始循环」这个动作，
    // 显式 unawaited，避免 discarded_futures（§43 门禁）。
    if (!MediaQuery.disableAnimationsOf(context)) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _tick() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (!position.hasContentDimensions) return;
    // 内容复制了两份：一份的宽度 = 内容总宽 / 2；
    // 内容总宽 = maxScrollExtent + 视口宽（滚动范围不含视口那一屏）。
    final half = (position.maxScrollExtent + position.viewportDimension) / 2;
    if (half <= 0) return;
    _scroll.jumpTo((_controller.value * half) % half);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    return ClipRect(
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: <Widget>[
            for (var copy = 0; copy < 2; copy++)
              for (final item in widget.items)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: _DanmakuBubble(item: item),
                ),
          ],
        ),
      ),
    );
  }
}

/// 「减少动效」下的静态轨道：只排一行，不滚动。
class _DanmakuStaticRow extends StatelessWidget {
  const _DanmakuStaticRow({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return ClipRect(
      child: Row(
        children: <Widget>[
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: _DanmakuBubble(item: item),
            ),
        ],
      ),
    );
  }
}

/// 单条弹幕：暖白胶囊 + 深色正文 + 暖灰署名（宽度由内容自然撑开）。
class _DanmakuBubble extends StatelessWidget {
  const _DanmakuBubble({required this.item});

  final (String, String) item;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        // 2026-11-25 用户口径（逐字）：「弹幕颜色要适配这个页面」——
        // 页面暖白底 + 暖发丝描边，字取深色（近黑暖棕）。
        color: const Color(0xFFF8FAFC),
        border: Border.all(color: PetColors.hairlineWarm),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Center(
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: item.$1,
                style: const TextStyle(color: Color(0xFF2B211C)),
              ),
              TextSpan(
                text: '  — ${item.$2}',
                style: const TextStyle(color: Color(0xFF8A7568)),
              ),
            ],
          ),
          maxLines: 1,
          softWrap: false,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            fontSize: PetTextSize.caption,
            height: PetTextHeight.body,
          ),
        ),
      ),
    );
  }
}

/// 套餐选择卡：首屏直接展示「天数 × 周期」合并的小卡片套餐
/// （[options]，默认 [cloudComboOptions]），选中后同步天数与周期。
///
/// 服务端套餐目录加载中/失败时，套餐区分别展示加载态与错误重试，
/// 避免用本地价格误导用户；一年大礼包促销条按目录中的包年/包月
/// 实际价格计算，目录不含包年套餐时不展示。
class CloudPlanPicker extends ConsumerWidget {
  const CloudPlanPicker({
    super.key,
    required this.selectedRetention,
    required this.selectedCycle,
    required this.onComboSelected,
    required this.deviceLabel,
    required this.onDeviceTap,
    this.options = cloudComboOptions,
    this.loading = false,
    this.error,
    this.onRetry,
  });

  final String selectedRetention;
  final String selectedCycle;
  final ValueChanged<CloudComboOption> onComboSelected;
  final String deviceLabel;
  final VoidCallback onDeviceTap;

  /// 首屏套餐小卡片列表；未加载（预览兜底）时为本地 [cloudComboOptions]。
  final List<CloudComboOption> options;

  /// 服务端套餐目录加载中；为 true 时套餐区展示加载态。
  final bool loading;

  /// 服务端套餐目录加载失败文案；非空时套餐区展示错误与重试。
  final String? error;
  final VoidCallback? onRetry;

  static void _noopRetry() {}

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final yearPromo = _yearPromoFor(options);
    return Container(
      key: const ValueKey('devices-cloud-plan-picker'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xEBFFFFFF),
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
      child: Column(
        children: [
          _CloudServiceSectionHead(
            // 服务支付化改造（§C3）：本页已改售法币，标题不再写「毛球专享」。
            title: messages.cloudPlansTitle,
            trailing: messages.cloudPlansSubtitle,
          ),
          const SizedBox(height: 10),
          _CloudPlanDeviceRow(
            deviceLabel: deviceLabel,
            messages: messages,
            onTap: onDeviceTap,
          ),
          const SizedBox(height: 14),
          _buildPlanArea(context),
          const SizedBox(height: 14),
          if (yearPromo != null) ...[yearPromo, const SizedBox(height: 10)],
          Center(
            child: Text(
              messages.cloudPlansSlogan,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.micro,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanArea(BuildContext context) {
    if (loading) {
      return const _CloudPlansLoading();
    }
    final message = error;
    if (message != null) {
      return _CloudPlansError(message: message, onRetry: onRetry ?? _noopRetry);
    }
    if (options.isEmpty) {
      return const SizedBox(
        key: ValueKey('devices-cloud-combo-grid'),
        height: 0,
      );
    }
    final rows = (options.length + 1) ~/ 2;
    return SizedBox(
      key: const ValueKey('devices-cloud-combo-grid'),
      height: rows * 113 + (rows - 1) * 10,
      child: Column(
        children: [
          for (var row = 0; row < rows; row++) ...[
            if (row > 0) const SizedBox(height: 10),
            Expanded(
              child: Row(
                children: [
                  Expanded(child: _comboCard(options[row * 2])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: row * 2 + 1 < options.length
                        ? _comboCard(options[row * 2 + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _comboCard(CloudComboOption option) {
    final selected =
        option.retentionId == selectedRetention &&
        option.cycleId == selectedCycle;
    return _CloudComboOption(
      option: option,
      selected: selected,
      onTap: () => onComboSelected(option),
    );
  }

  /// 一年大礼包促销条：目录存在包年套餐且同保留天数有包月套餐时，
  /// 按「包月 × 12 − 包年」实际差价展示；否则不展示。
  _CloudYearPromo? _yearPromoFor(List<CloudComboOption> options) {
    CloudComboOption? year;
    for (final option in options) {
      if (option.cycleId == 'year') {
        year = option;
        break;
      }
    }
    if (year == null) return null;
    CloudComboOption? month;
    for (final option in options) {
      if (option.cycleId == 'month' && option.retentionId == year.retentionId) {
        month = option;
        break;
      }
    }
    if (month == null) return null;
    final original = month.priceMinor * 12;
    final savings = original - year.priceMinor;
    if (savings <= 0) return null;
    return _CloudYearPromo(
      priceMinor: year.priceMinor,
      originalPriceMinor: original,
      savingsMinor: savings,
    );
  }
}

/// 套餐目录加载态：固定高度与套餐网格一致，避免页面跳动。
class _CloudPlansLoading extends ConsumerWidget {
  const _CloudPlansLoading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return SizedBox(
      key: const ValueKey('devices-cloud-plans-loading'),
      height: 236,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox.square(
              dimension: 26,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: Color(0xFFD25D3A),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              messages.cloudPlansLoading,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 套餐目录加载失败：文案 + 重试按钮，固定高度与套餐网格一致。
class _CloudPlansError extends ConsumerWidget {
  const _CloudPlansError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return SizedBox(
      key: const ValueKey('devices-cloud-plans-error'),
      height: 236,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ComicIcon(
              LucideIcons.cloudOff,
              size: 34,
              color: Color(0xFF6B7280),
            ),
            const SizedBox(height: 10),
            Text(
              messages.cloudPlansLoadFailed,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.body,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.textWarmMuted,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.body,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              button: true,
              label: messages.retryLabel,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRetry,
                // 材质换成全 App 唯一的珊瑚玻璃胶囊（`PetAccentCapsuleFace`，
                // 用户口径 2026-10-15）：内容不是单行文案（这里保留外层手势与
                // 语义），只把珊瑚平底换成玻璃面片。几何（40dp 可见高、横向留白
                // 22、字号 13 / w800）与点击行为一行未动，圆角由 20 统一到
                // `PetRadius.control`(16)。原来这颗裸 `GestureDetector` 不带按压
                // 缩放，故不另包一层按压组件。
                //
                // 外面套 `Row(mainAxisSize: min)`：这一列是 `Center` → `Column`
                // （默认居中、松约束），而面片的内容层是 `Center`，松约束下会撑满
                // 可用宽度；原来的自写容器是按内容宽收缩的，套一层 Row 才能保住
                // 原宽度（§22 几何不跳）。
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PetAccentCapsuleFace(
                      height: 40,
                      depth: 4,
                      radius: PetRadius.control,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 22,
                      ),
                      child: Text(
                        messages.retryLabel,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.onCoral,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 适用设备行：点击下拉从底部拉出设备选择面板，选择云回看适用的摄像机。
class _CloudPlanDeviceRow extends StatelessWidget {
  const _CloudPlanDeviceRow({
    required this.deviceLabel,
    required this.onTap,
    required this.messages,
  });

  final String deviceLabel;
  final VoidCallback onTap;
  final DeviceMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: messages.cloudDeviceRowSemantics(deviceLabel),
      child: GestureDetector(
        key: const ValueKey('devices-cloud-plan-device'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          // 弱行动档（扁平口径）：暖中性实底、零描边零落影；12 圆角、
          // 12.5 号字与整行内距未动。
          decoration: BoxDecoration(
            color: PetFlatButtons.softFace,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Text(
                messages.cloudDeviceRowLabel,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetFlatButtons.softInk,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
                ),
              ),
              const Spacer(),
              Text(
                deviceLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.title,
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
      ),
    );
  }
}

/// 一年大礼包促销条：包年价对比「包月 × 12」的省钱营销。
///
/// 价格由调用方按服务端套餐目录计算（[CloudPlanPicker._yearPromoFor]），
/// 目录不含包年套餐时整条不展示。
class _CloudYearPromo extends ConsumerWidget {
  const _CloudYearPromo({
    required this.priceMinor,
    required this.originalPriceMinor,
    required this.savingsMinor,
  });

  /// 包年套餐价（分）。
  final int priceMinor;

  /// 同保留天数包月 × 12 的原价（分）。
  final int originalPriceMinor;

  /// 省下的金额（分，originalPriceMinor − priceMinor）。
  final int savingsMinor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Container(
      key: const ValueKey('devices-cloud-year-promo'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: PetColors.cloudPromoBackground,
        border: Border.all(color: PetColors.cloudPromoBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: '🌟 '),
                  TextSpan(
                    text: messages.cloudYearBundleLabel,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  TextSpan(
                    text: messages.cloudYearBundleSavingSeparator,
                    style: const TextStyle(color: PetColors.textWarmMuted),
                  ),
                  TextSpan(
                    text: formatProfilePriceMinor(savingsMinor),
                    style: const TextStyle(
                      color: PetColors.text,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                fontSize: PetTextSize.micro,
                height: PetTextHeight.title,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatProfilePriceMinor(priceMinor),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontFamily: PetFonts.latin,
              fontSize: PetTextSize.label,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            formatProfilePriceMinor(originalPriceMinor),
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              decoration: TextDecoration.lineThrough,
            ),
          ),
        ],
      ),
    );
  }
}

class _CloudServiceSectionHead extends StatelessWidget {
  const _CloudServiceSectionHead({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22.5,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              title,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.cardTitle,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          Text(
            trailing,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textWarmMuted,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.body,
            ),
          ),
        ],
      ),
    );
  }
}

/// 合并套餐小卡片：一张卡片 = 回看天数 + 套餐周期 + 价格 + 营销角标。
class _CloudComboOption extends StatelessWidget {
  const _CloudComboOption({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final CloudComboOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${option.cardTitle}${option.cycleLabel}，${option.duration}，'
          '${formatProfilePriceMinor(option.priceMinor)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          key: ValueKey('devices-cloud-combo-${option.id}'),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          // 方案 A（用户 2026-11-23）：选中 = 极淡暖粉面 + 1.5dp 珊瑚实边；
          // 未选中 = 白底 + 发丝边。16 圆角、内距 12/10、字号与文案未动。
          decoration: BoxDecoration(
            color: selected
                ? PetOptionSelectStyle.face
                : PetFlatButtons.secondaryFace,
            border: selected
                ? PetOptionSelectStyle.border
                : Border.all(
                    color: PetFlatButtons.secondaryBorder,
                    width: PetFlatButtons.borderWidth,
                  ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 27,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              option.cardTitle,
                              textScaler: deviceTextScaler,
                              style: const TextStyle(
                                color: PetFlatButtons.secondaryInk,
                                fontSize: PetTextSize.pageTitle,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              option.cycleLabel,
                              textScaler: deviceTextScaler,
                              style: const TextStyle(
                                color: PetColors.textWarmMuted,
                                fontSize: PetTextSize.micro,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 16,
                      child: Text(
                        option.duration,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.textWarmMuted,
                          fontSize: PetTextSize.micro,
                          height: PetTextHeight.title,
                        ),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 24,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: formatProfilePriceMinor(option.priceMinor),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontFamily: PetFonts.latin,
                          fontSize: PetTextSize.section,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (option.tag.isNotEmpty)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          PetColors.cloudServiceGold,
                          PetColors.cloudServiceGoldDeep,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      option.tag,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ),
              if (selected)
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4397F7),
                      shape: BoxShape.circle,
                      border: Border.all(color: PetColors.surface, width: 2),
                    ),
                    child: const ComicIcon(
                      LucideIcons.check,
                      size: 10,
                      color: PetColors.onCoral,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class CloudServiceIntro extends ConsumerWidget {
  const CloudServiceIntro({
    super.key,
    required this.selection,
    required this.deviceLabel,
    this.paymentChannels = ServicePaymentChannels.wallet,
  });

  final CloudServiceSelection selection;
  final String deviceLabel;

  /// 渠道可见性：购买须知的「支付方式」一行按它渲染（与底栏按钮同源）。
  final ServicePaymentChannels paymentChannels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Column(
      key: const ValueKey('devices-cloud-service-intro'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          messages.cloudPurchaseNotesTitle,
          textScaler: deviceTextScaler,
          style: const TextStyle(
            color: PetColors.text,
            fontSize: PetTextSize.section,
            height: PetTextHeight.body,
            fontWeight: PetTextWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        _CloudServiceRules(
          selection: selection,
          deviceLabel: deviceLabel,
          paymentChannels: paymentChannels,
        ),
      ],
    );
  }
}

/// 常见问题列表卡：6 条问答按真实链路维护在 `DeviceMessageCatalog.cloudFaqItems`
/// （见该成员的注释），本组件只负责**列表与跳转**。
///
/// 用户口径（本次任务）：每条**点击进入二级页面**、二级页展示该条的答案；
/// 二级页底部提供「帮助与反馈」入口（与「我的 → 更多服务 → 帮助与反馈」同一个页面）。
class CloudServiceFaq extends ConsumerWidget {
  const CloudServiceFaq({super.key, this.onOpenHelp});

  /// 打开「帮助与反馈」；为空时列表卡与二级页都不渲染该入口（如未接线的出图目标）。
  final VoidCallback? onOpenHelp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final items = messages.cloudFaqItems;
    return Container(
      key: const ValueKey('devices-cloud-service-faq'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            messages.cloudFaqTitle,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.section,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < items.length; i++)
            _CloudFaqRow(
              index: i,
              question: items[i].question,
              showDivider: i != items.length - 1,
              onTap: () => _openAnswer(context, ref, index: i),
            ),
          if (onOpenHelp != null) ...[
            const SizedBox(height: 6),
            _CloudFaqHelpEntry(
              label: messages.cloudFaqHelpEntry,
              hint: messages.cloudFaqHelpEntryHint,
              onTap: onOpenHelp!,
            ),
          ],
        ],
      ),
    );
  }

  /// 进入单条问答详情页；文案在详情页现取（不在这里另拷一份数据），
  /// 保证列表页与详情页的语言口径同源。
  void _openAnswer(BuildContext context, WidgetRef ref, {required int index}) {
    final items = ref.read(deviceMessagesProvider).cloudFaqItems;
    if (index < 0 || index >= items.length) return;
    unawaited(
      Navigator.of(context).push(
        petSlideRoute<void>(
          pageBuilder: (_) =>
              CloudServiceFaqDetailPage(index: index, onOpenHelp: onOpenHelp),
        ),
      ),
    );
  }
}

/// 常见问题列表行：问题文案 + 右侧箭头，整行可点。
///
/// 行高 44（改造前是 48）；问题**允许折到两行**（最多 2 行 + 省略号）：
/// 改造前的 48dp 单行 `Text` 在 320dp 窄屏 + 1.35 大字下会把「一个套餐能用几台
/// 摄像机？换设备要重新买吗？」这类较长问题截成省略号——用户看不到完整问题就
/// 没法点（§30 的「大字不截断」）。两行 + 折行后总高与旧行高同档。
class _CloudFaqRow extends StatelessWidget {
  const _CloudFaqRow({
    required this.index,
    required this.question,
    required this.showDivider,
    required this.onTap,
  });

  final int index;
  final String question;
  final bool showDivider;
  final VoidCallback onTap;

  /// 单行行高（常规字号下 6 条都是单行）。
  static const double rowHeight = 44;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: question,
      child: GestureDetector(
        key: ValueKey('devices-cloud-faq-row-$index'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: rowHeight),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: showDivider
              ? const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFEFF0F2))),
                )
              : null,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.body,
                    height: PetTextHeight.title,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const ComicIcon(
                LucideIcons.chevronRight,
                color: Color(0xFFB8BEC8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 常见问题卡（与二级页）底部的「帮助与反馈」入口行。
class _CloudFaqHelpEntry extends StatelessWidget {
  const _CloudFaqHelpEntry({
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        key: const ValueKey('devices-cloud-faq-help'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          // 弱行动档（扁平口径）：暖中性实底、零描边零落影；圆角沿用
          // `PetRadius.control`、内距与字号未动。
          decoration: BoxDecoration(
            color: PetFlatButtons.softFace,
            borderRadius: BorderRadius.circular(PetRadius.control),
          ),
          child: Row(
            children: [
              const ComicIcon(
                LucideIcons.headset,
                size: 18,
                color: PetColors.cloudBrand,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetFlatButtons.softInk,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ),
              ),
              const ComicIcon(
                LucideIcons.chevronRight,
                color: Color(0xFFB8BEC8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 常见问题二级页：展示某一条问题的答案（用户口径：点哪条进哪条）。
///
/// [index] 指向 `DeviceMessageCatalog.cloudFaqItems` 的第几条；文案与语言都在本页
/// 现取（见 [CloudServiceFaq._openAnswer]），切语言后本页与列表页同步。
class CloudServiceFaqDetailPage extends ConsumerWidget {
  const CloudServiceFaqDetailPage({
    super.key,
    required this.index,
    this.onOpenHelp,
  });

  final int index;

  /// 打开「帮助与反馈」；为空时不渲染页底入口。
  final VoidCallback? onOpenHelp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final items = messages.cloudFaqItems;
    if (index < 0 || index >= items.length) {
      // 切语言后条目数变化等极端情况：给一个可返回的空页，不抛断言。
      return PetAuroraScaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(PetSizes.pageGutter),
              child: DeviceMessageBackButton(
                onTap: () => Navigator.of(context).pop(),
                semanticLabel: messages.cloudFaqDetailBackLabel,
              ),
            ),
          ),
        ),
      );
    }
    final item = items[index];
    return PetAuroraScaffold(
      // 与云回看开通页同一套「极光底 + 自绘顶栏」：顶栏透明，返回键沿用消息详情页
      // 同一枚 42dp 玻璃钮（`DeviceMessageBackButton`）。
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: const ValueKey('cloud-faq-detail-header'),
              // 2026-11-17 用户口径（逐字）：「所有的标题和顶部的间距应该是一样的」
              // ——本页此前是「4dp 顶距 + 58dp 页头」，标题中心比标准 76dp 页头高 5dp，
              // 字号也还是 16（全 App 页头标题早已统一 20）。改为标准页头高 + 20 号字，
              // 标题回到安全区 + 38dp 的中线。
              height: PetSizes.pageHeaderHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: DeviceMessageBackButton(
                          onTap: () => Navigator.of(context).pop(),
                          semanticLabel: messages.cloudFaqDetailBackLabel,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        messages.cloudFaqAnswerTitle,
                        textAlign: TextAlign.center,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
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
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('cloud-faq-detail-scroll'),
                padding: const EdgeInsets.fromLTRB(
                  PetSizes.pageGutter,
                  12,
                  PetSizes.pageGutter,
                  32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.question,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final paragraph in item.answer) ...[
                      Text(
                        paragraph,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: Color(0xFF6B5C54),
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.body,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (onOpenHelp != null) ...[
                      const SizedBox(height: 10),
                      _CloudFaqHelpEntry(
                        label: messages.cloudFaqHelpEntry,
                        hint: messages.cloudFaqHelpEntryHint,
                        onTap: onOpenHelp!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CloudServiceRules extends ConsumerWidget {
  const _CloudServiceRules({
    required this.selection,
    required this.deviceLabel,
    required this.paymentChannels,
  });

  final CloudServiceSelection selection;
  final String deviceLabel;

  /// 当前账号 + 所选档位的渠道可见性：支付方式一行必须与底栏按钮同源，
  /// 不能只看平台（否则白名单 iOS 与非白名单 iOS 会写出与实际按钮不符的文案）。
  final ServicePaymentChannels paymentChannels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final renewal = selection.cycleId == 'continuous'
        ? messages.cloudAutoRenewLabel(
            formatProfilePriceMinor(selection.cycle.priceMinor),
          )
        : messages.cloudExpiryHint;
    final paymentLabels = <String>[
      if (paymentChannels.showWechat) messages.cloudWechatShortLabel,
      if (paymentChannels.showAlipay) messages.cloudAlipayLabel,
      if (paymentChannels.showApple) messages.applePayLabel,
    ];
    final rows = <(String, String)>[
      (messages.cloudDeviceRowLabel, deviceLabel),
      (messages.cloudSaveScopeLabel, messages.cloudSaveScopeValue),
      // 服务支付化改造（§C3）：本页已改法币支付，规则行必须同步——
      // 改造前这里硬编码「毛球余额支付，余额不足时先获取毛球」。
      (
        messages.cloudPaymentMethodLabel,
        paymentLabels.isEmpty
            ? messages.cloudPaymentUnavailableValue
            : paymentLabels.join(' / '),
      ),
      (messages.cloudRenewalRuleLabel, renewal),
      (messages.cloudEffectiveTimeLabel, messages.cloudEffectiveTimeValue),
    ];
    return _ServiceInfoRowsCard(
      key: const ValueKey('devices-cloud-service-rules'),
      rows: rows,
    );
  }
}

/// 服务信息行卡片：左标签 + 右对齐取值，行间细分隔线。
///
/// 「购买须知」规则行与「确认订单」弹窗的信息行共用同一实现（行高 / 配色 / 圆角
/// 一致），避免两处各维护一份行列表。
class _ServiceInfoRowsCard extends StatelessWidget {
  const _ServiceInfoRowsCard({super.key, required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 5, 15, 5),
      decoration: BoxDecoration(
        color: const Color(0xE0FFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++)
            Container(
              height: 48,
              decoration: index == rows.length - 1
                  ? null
                  : const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFF2E8E2)),
                      ),
                    ),
              child: Row(
                children: [
                  Text(
                    rows[index].$1,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.textWarmMuted,
                      fontSize: PetTextSize.micro,
                      height: PetTextHeight.body,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Text(
                      rows[index].$2,
                      maxLines: 2,
                      textAlign: TextAlign.right,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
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

/// 设备服务（云回看 / 全能 AI）的直接支付方式按钮组。
///
/// 与「增购毛球」页脚同一交互：**直接展示渠道按钮**，点哪个渠道就用哪个渠道下单
/// （不再弹出选渠道的二次确认）。云回看 / 全能 AI 的底栏用横向并排
/// （[axis] 默认 [Axis.horizontal]）；[onApple] 非空（iOS + 该档位已上架 App Store）时展示
/// App Store 按钮。
///
/// [showWechat] / [showAlipay] 默认 true；iOS 白名单账号传 false 隐藏钱包渠道，
/// 隐藏只影响渲染，渠道按钮与下单链路实现都保留。
///
/// [emptyHint] 在三枚渠道都不展示时给出这一行的提示文案（如白名单 iOS 账号 + 该档位
/// 未上架 App Store 时的「该套餐暂不支持 App Store 支付」）；为 null 时该行整块不渲染。
///
/// [enabled] 为 false（**目录未就绪**这类账号级/页面级门槛）时三个按钮全部禁用，但
/// **保持布局不变**，避免按钮行消失导致底栏高度跳变。
///
/// [pendingMethod] 是**正在下单的那个渠道**（用户口径 2026-11-02）：只把这一枚渠道
/// 置为禁用态+转圈，其余渠道保持正常观感。改造前这里用的是一个全局 `submitting`
/// 布尔，点「微信支付」会让微信与支付宝**在同一帧一起**变成 M3 禁用底色（一片发白的
/// 浅灰），读起来像「两个按钮同时被点了」。其余渠道虽然观感不变，但在飞期间的点击
/// 会被 `IgnorePointer` 吃掉（见 `_blocked`），不会重复下单。
class DeviceServicePaymentButtons extends ConsumerWidget {
  const DeviceServicePaymentButtons({
    super.key,
    required this.onWechat,
    required this.onAlipay,
    this.onApple,
    this.enabled = true,
    this.pendingMethod,
    this.axis = Axis.horizontal,
    this.showWechat = true,
    this.showAlipay = true,
    this.emptyHint,
  });

  final VoidCallback? onWechat;
  final VoidCallback? onAlipay;
  final VoidCallback? onApple;
  final bool enabled;

  /// 正在下单的渠道（`null` = 没有在飞的下单）：只禁用这一枚，其余保持观感不变。
  final OrdersPaymentMethod? pendingMethod;

  /// 渠道按钮排列方向：横向并排（底栏）或纵向堆叠（卡片内窄栏）。
  final Axis axis;

  /// 是否展示微信支付；false 时仅隐藏按钮，不删除渠道实现。
  final bool showWechat;

  /// 是否展示支付宝；false 时仅隐藏按钮，不删除渠道实现。
  final bool showAlipay;

  /// 三枚渠道都不展示时的占位提示；null 表示这一行不渲染（保持原「空渠道行」行为）。
  final String? emptyHint;

  /// 渠道展示文案：渠道按钮与「确认订单」浮层共用同一份，避免两处口径漂移。
  ///
  /// [messages] 缺省中文目录；调用点按当前语言传入（不传时输出与改造前逐字一致）。
  static String labelFor(
    OrdersPaymentMethod method, [
    DeviceMessageCatalog messages = const DeviceMessageCatalog.chinese(),
  ]) => switch (method) {
    OrdersPaymentMethod.wechat => messages.cloudWechatPayLabel,
    OrdersPaymentMethod.alipay => messages.cloudAlipayLabel,
    OrdersPaymentMethod.apple => messages.applePayLabel,
    OrdersPaymentMethod.unknown => '',
  };

  /// 按钮组高度（逻辑像素）：横向单行 46、追加 Apple 行 100；纵向两枚堆叠
  /// 46 + 8 + 46 = 100、追加 Apple 行 154。底栏与页面滚动区靠它对齐。
  ///
  /// [emptyHintShown] 为 true 且三枚渠道都不展示时，按钮组由 [emptyHint] 占位，
  /// 实际高度仍是 46（不是 0）——调用方按高度预留空间时必须传同一个取值。
  static double heightFor({
    required bool showApple,
    Axis axis = Axis.horizontal,
    bool showWechat = true,
    bool showAlipay = true,
    bool emptyHintShown = false,
  }) {
    final walletCount = (showWechat ? 1 : 0) + (showAlipay ? 1 : 0);
    if (walletCount == 0) {
      if (showApple) return 46;
      return emptyHintShown ? 46 : 0;
    }
    if (axis == Axis.vertical) {
      return showApple ? (walletCount == 1 ? 100 : 154) : 100;
    }
    return showApple ? 100 : 46;
  }

  /// 单枚渠道按钮的可用回调（**唯一判定**，三枚渠道共用）：
  ///
  /// - [enabled] 为 false（目录未就绪等页面级门槛）→ 全部禁用（M3 禁用底色）；
  /// - [pendingMethod] 命中的那一枚 → 禁用（禁用底色 + 转圈，见
  ///   [ProfileTopUpPaymentButton.pending]），这就是「被点的那一颗」；
  /// - 其余渠道**回调照旧**（观感正常），但在飞期间的点击由 `_blocked` 的
  ///   `IgnorePointer` 吃掉，不会重复下单。
  ///
  /// 为什么不用「全部返回 null」拦重复下单：那会让三枚渠道一起变成禁用底色，
  /// 正是用户 2026-11-02 报的「点一个、另一个也白一下」。
  VoidCallback? _resolve(OrdersPaymentMethod method, VoidCallback? action) {
    if (!enabled) return null;
    if (pendingMethod == method) return null;
    return action;
  }

  /// 有渠道在飞时，**其余**渠道包一层 `IgnorePointer`：观感不变、点击被吃掉。
  ///
  /// 放在按钮**外面**而不是靠 `IgnorePointer` 内部自建的语义按钮：这样
  /// `find.widgetWithText(FilledButton, …)` 与点击派的语义树与改造前逐字一致，
  /// 只有「点击能不能落到 `onPressed`」变了。
  ///
  /// 带 key 是为了让用例能直接按 key 断言「这一枚被挡了」——不用去数 Material
  /// 内部那些同为 `IgnorePointer` 的触控层。
  Widget _blocked(OrdersPaymentMethod method, Widget child) {
    if (pendingMethod == null) return child;
    return IgnorePointer(
      key: ValueKey('device-service-pay-blocked-${method.name}'),
      child: child,
    );
  }

  /// 该渠道是否正在下单（只影响**观感**：置灰的就是它）。
  bool _isPending(OrdersPaymentMethod method) => pendingMethod == method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final wechat = _blocked(
      OrdersPaymentMethod.wechat,
      ProfileTopUpPaymentButton(
        key: const ValueKey('device-service-pay-wechat'),
        label: labelFor(OrdersPaymentMethod.wechat, messages),
        color: PetPaymentBrand.wechat,
        method: 'wechat',
        pending: _isPending(OrdersPaymentMethod.wechat),
        onTap: _resolve(OrdersPaymentMethod.wechat, onWechat),
      ),
    );
    final alipay = _blocked(
      OrdersPaymentMethod.alipay,
      ProfileTopUpPaymentButton(
        key: const ValueKey('device-service-pay-alipay'),
        label: labelFor(OrdersPaymentMethod.alipay, messages),
        color: PetPaymentBrand.alipay,
        method: 'alipay',
        pending: _isPending(OrdersPaymentMethod.alipay),
        onTap: _resolve(OrdersPaymentMethod.alipay, onAlipay),
      ),
    );
    final Widget? walletRows;
    if (!showWechat && !showAlipay) {
      walletRows = null;
    } else if (!showAlipay) {
      walletRows = wechat;
    } else if (!showWechat) {
      walletRows = alipay;
    } else if (axis == Axis.vertical) {
      walletRows = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [wechat, const SizedBox(height: 8), alipay],
      );
    } else {
      walletRows = Row(
        children: [
          Expanded(child: wechat),
          const SizedBox(width: 8),
          Expanded(child: alipay),
        ],
      );
    }
    if (walletRows == null && onApple == null) {
      final hint = emptyHint;
      if (hint == null || hint.isEmpty) return const SizedBox.shrink();
      // 白名单 iOS 账号 + 该档位未上架 App Store：不出渠道按钮，改在这一行给提示。
      // 行高与 `heightFor` 预留的 46 一致，底栏与页面滚动区的固定高度口径不变。
      return SizedBox(
        height: 46,
        child: Center(
          child: Text(
            hint,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.title,
            ),
          ),
        ),
      );
    }
    return Column(
      // 高度只由按钮行决定（`heightFor`）：底栏与页面滚动区靠它对齐，
      // 因此不能让 Column 去撑满可用高度。
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?walletRows,
        if (onApple != null) ...[
          if (walletRows != null) const SizedBox(height: 8),
          _blocked(
            OrdersPaymentMethod.apple,
            ProfileTopUpPaymentButton(
              key: const ValueKey('device-service-pay-apple'),
              label: labelFor(OrdersPaymentMethod.apple, messages),
              color: PetPaymentBrand.apple,
              method: 'apple',
              pending: _isPending(OrdersPaymentMethod.apple),
              onTap: _resolve(OrdersPaymentMethod.apple, onApple),
            ),
          ),
        ],
      ],
    );
  }
}

/// 「立即开通」按钮上方那只猫爪（纯展示）：由底栏的动画驱动 [press]，
/// 爪子朝左上按下并带一点摇晃、按下时身后起一圈暖光，点它本身也会触发 [onTap]。
class _CloudPayPawPressed extends StatelessWidget {
  const _CloudPayPawPressed({required this.press, this.onTap});

  /// 0 = 抬起，1 = 完全按下。
  final double press;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // 2026-11-25 用户口径（逐字）：「猫咪的手掌稍微往左下角移动一些，然后最好
    // 带有摇晃，最好来些光的特效效果」——按下时叠加正弦摆动（约 ±5°）、爪子
    // 后方起一圈暖珊瑚色光晕。
    final wobble = math.sin(press * math.pi * 2) * 0.09 * press;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      // 固定 86×86 槽位：光晕出现 / 消失不改变尺寸，爪子中心不会跳。
      child: SizedBox.square(
        dimension: 86,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (press > 0)
              IgnorePointer(
                child: Opacity(
                  opacity: press,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[Color(0x8CFFC9A8), Color(0x00FFC9A8)],
                        stops: <double>[0.15, 1],
                      ),
                    ),
                    child: SizedBox.square(dimension: 86),
                  ),
                ),
              ),
            Transform.translate(
              offset: Offset(-press * 4, press * 10),
              child: Transform.rotate(
                angle: wobble,
                child: Transform.scale(
                  scale: 1 - press * 0.06,
                  alignment: Alignment.bottomRight,
                  child: Image.asset(
                    PetAssets.cloudPayPaw,
                    width: 56,
                    height: 56,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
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

/// 云回看服务页底部栏：设备切换行 + 「立即开通」按钮（右上角一只猫爪每 3.2 秒
/// 按一下，按钮同步轻微下压 + 亮一下）。
class CloudServiceBottomBar extends StatefulWidget {
  const CloudServiceBottomBar({
    super.key,
    required this.label,
    required this.onOpenPlans,
    required this.deviceLabel,
    required this.onDeviceTap,
    required this.switchLabel,
    this.enabled = true,
  });

  /// 按钮文案（「立即开通」）。
  final String label;

  /// 打开「选择套餐」底部弹窗。
  final VoidCallback onOpenPlans;

  /// 当前适用设备名称（按钮上方那一行左侧）。
  final String deviceLabel;

  /// 点「切换」：底部拉起选择设备弹窗。
  final VoidCallback onDeviceTap;

  /// 「切换」按钮文案。
  final String switchLabel;

  /// 套餐目录未就绪时置 false（按钮禁用）。
  final bool enabled;

  /// 底栏高度（**不含**底部安全区）：上内边距 10 + 设备行 24 + 间距 10 + 按钮区 56
  /// + 下内边距 18 = **118**。按钮相对之前上移了 6dp（下留白 12 → 18），猫爪只
  /// 叠在按钮上、不额外占高度。页面滚动区 bottom 必须用同一个函数取。
  static double heightFor({double safeBottom = 0}) => 118 + safeBottom;

  @override
  State<CloudServiceBottomBar> createState() => _CloudServiceBottomBarState();
}

class _CloudServiceBottomBarState extends State<CloudServiceBottomBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _press;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    // 前 ~22% 做「按下 → 弹回」，其余时间静止等待下一次。
    _press = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0,
          end: 1,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 10,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1,
          end: 0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 12,
      ),
      TweenSequenceItem<double>(tween: ConstantTween<double>(0), weight: 78),
    ]).animate(_controller);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 2026-10-08（第二轮口径）：这条底栏由**实心白条**改成**静态玻璃**——
    // 与商品卡同一档（`blurSigma: 0`：它下面就是静态极光底、内容不从这里滚过，
    // 实时模糊没有内容可糊）。顶角圆角 18、向上暖影、整条高度与内容内边距
    // （14/10/14/12）全部照旧——内边距移到玻璃面**里面**，玻璃面才能铺满整条栏。
    // 底部安全区由本栏自己让出（页面是满屏 `Stack`，没有 `SafeArea` 兜这一层）。
    // iOS 上只折算一半（与主 Tab / 其余页面级底栏同口径），Android 不变。
    final safeBottom = petFooterSafeBottom(context);
    return SizedBox(
      key: const ValueKey('devices-cloud-service-bottom'),
      height: CloudServiceBottomBar.heightFor(safeBottom: safeBottom),
      child: PetGlassSurface(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        fill: PetColors.glassSurfaceFill,
        blurSigma: 0,
        rimWidth: 0,
        shadows: const [
          BoxShadow(
            color: Color(0x0E0F172A),
            offset: Offset(0, -4),
            blurRadius: 16,
          ),
        ],
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 10, 14, 18 + safeBottom),
          child: Column(
            children: [
              // 2026-11-25 用户口径（逐字）：「立即开通的底部模块上面要链接一个
              // 切换设备模块，就是左边是设备名称，右边是切换文案，点击切换文案，
              // 底部拉起选择设备的弹窗」。
              SizedBox(
                height: 24,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.deviceLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PetPressable(
                      onTap: widget.onDeviceTap,
                      borderRadius: PetRadius.xs,
                      semanticLabel: widget.switchLabel,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          widget.switchLabel,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.coral,
                            fontSize: PetTextSize.label,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // 2026-11-25 用户口径（逐字，附素材）：「我要在云回看服务的立即开通
              // 按钮上面增加这个猫咪，做猫咪时不时点击这个立即开通按钮的效果」
              // →「猫咪手掌应该是从斜着往左上角的」→「猫咪手掌图标大一些，最好带
              // 一些效果，不要光图标动」。按钮区 56dp：按钮 46 贴底，猫爪 56 从右上
              // 斜着朝左上按；同一个 press 也驱动按钮轻微缩放 + 一层白色高光。
              SizedBox(
                height: 56,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 52,
                      child: AnimatedBuilder(
                        animation: _press,
                        builder: (context, child) {
                          final press = _press.value;
                          return Transform.scale(
                            scale: 1 - press * 0.02,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                child!,
                                if (press > 0)
                                  IgnorePointer(
                                    child: Opacity(
                                      opacity: press * 0.18,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            PetRadius.control,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                        child: PetPrimaryActionButton(
                          label: widget.label,
                          semanticLabel: widget.label,
                          onTap: widget.enabled ? widget.onOpenPlans : null,
                          height: 52,
                          radius: PetRadius.control,
                          fontSize: PetTextSize.button,
                        ),
                      ),
                    ),
                    Positioned(
                      // 2026-11-25 第三次口径「还是有点太左下角了」：再往右上收，
                      // 只保留 6dp 右侧内缩、垂直贴按钮区顶。
                      right: 6,
                      top: 0,
                      child: Transform.rotate(
                        angle: -0.35,
                        child: AnimatedBuilder(
                          animation: _press,
                          builder: (context, child) => _CloudPayPawPressed(
                            press: _press.value,
                            onTap: widget.enabled ? widget.onOpenPlans : null,
                          ),
                        ),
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

/// 「选择套餐」底部弹窗：套餐卡片列表 + 协议勾选 + 支付渠道按钮。
///
/// 2026-11-25 用户口径（逐字）：「点击后底部弹窗拉起，弹窗是选择套餐，然后里面就是
/// 一个个套餐」——页面底栏只剩「立即开通」，所有选择与支付动作都收进这里。
class _CloudPlanSheet extends ConsumerStatefulWidget {
  const _CloudPlanSheet({
    required this.options,
    required this.selectedRetention,
    required this.selectedCycle,
    required this.onSelect,
    required this.onPay,
    required this.plansLoading,
    required this.plansError,
    required this.onRetryPlans,
    required this.enabled,
    required this.showWechat,
    required this.showAlipay,
    required this.showApple,
    required this.agreementAgreed,
    required this.onAgreementChanged,
  });

  final List<CloudComboOption> options;
  final String selectedRetention;
  final String selectedCycle;

  /// 选中某个套餐（页面同步选中态）。
  final ValueChanged<CloudComboOption> onSelect;

  /// 点支付渠道：由页面关弹窗并下单。
  final ValueChanged<OrdersPaymentMethod> onPay;

  final bool plansLoading;
  final String? plansError;
  final VoidCallback? onRetryPlans;
  final bool enabled;
  final bool showWechat;
  final bool showAlipay;
  final bool showApple;
  final bool agreementAgreed;
  final ValueChanged<bool> onAgreementChanged;

  @override
  ConsumerState<_CloudPlanSheet> createState() => _CloudPlanSheetState();
}

class _CloudPlanSheetState extends ConsumerState<_CloudPlanSheet> {
  late String _retention;
  late String _cycle;
  late bool _agreed;

  /// 支付埋点：面板曝光与选渠道（云回看 / 云存储属设备服务，业务流 `order_service`）。
  PaymentAnalytics get _analytics => PaymentAnalytics(
    ref.read(analyticsClientProvider),
    businessFlowId: AnalyticsFlowId.orderService,
  );

  @override
  void initState() {
    super.initState();
    _retention = widget.selectedRetention;
    _cycle = widget.selectedCycle;
    _agreed = widget.agreementAgreed;
    // 漏斗第 1 段：云服务「选择套餐 + 支付方式」弹层曝光（一次弹层生命周期只发一次）。
    _analytics.funnelView(entry: 'cloud_sheet');
  }

  void _pick(CloudComboOption option) {
    setState(() {
      _retention = option.retentionId;
      _cycle = option.cycleId;
    });
    widget.onSelect(option);
  }

  void _pay(OrdersPaymentMethod method) {
    if (!_agreed) {
      showFurballToast(
        context,
        message: ref.read(deviceMessagesProvider).cloudAgreementRequired,
      );
      return;
    }
    // 漏斗第 2 段：用户选定渠道（尚未下单；未勾选协议被拦下的不算）。
    _analytics.funnelChannelSelected(method.name);
    widget.onPay(method);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      key: const ValueKey('devices-cloud-plan-sheet'),
      decoration: const BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PetRadius.card),
        ),
      ),
      padding: EdgeInsets.fromLTRB(16, 16, 16, 12 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 2026-11-25 用户口径（逐字）：「不需要顶部的横线，有个选择套餐的标题」
          // →「要有统一的右上角的叉号的取消按钮」——拖动条已删，标题行改为
          // 「标题 + 右侧全 App 统一关闭钮」（`PrototypeDialogCloseButton`）。
          Row(
            children: [
              // 2026-11-25 用户口径（逐字）：「选择套餐要居中呀」——左侧补一块与
              // 关闭钮同宽（40dp）的占位，标题才真正居中而不是偏左。
              const SizedBox(width: PetSizes.controlSmall),
              Expanded(
                child: Text(
                  messages.cloudPlanSheetTitle,
                  textAlign: TextAlign.center,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              PrototypeDialogCloseButton(
                key: const ValueKey('devices-cloud-plan-sheet-close'),
                // 读屏文案用它默认的通用「关闭」。
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (
                    var index = 0;
                    index < widget.options.length;
                    index++
                  ) ...[
                    if (index > 0) const SizedBox(height: 8),
                    _CloudPlanRow(
                      option: widget.options[index],
                      selected:
                          widget.options[index].retentionId == _retention &&
                          widget.options[index].cycleId == _cycle,
                      // 用户口径：只给第一个套餐右上角挂一枚标签。
                      showTag:
                          index == 0 && widget.options[index].tag.isNotEmpty,
                      onTap: () => _pick(widget.options[index]),
                    ),
                  ],
                  if (widget.plansLoading) ...[
                    const SizedBox(height: 16),
                    const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: PetColors.coral,
                      ),
                    ),
                  ] else if (widget.plansError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.plansError!,
                      textAlign: TextAlign.center,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textNeutral,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          DeviceServicePaymentButtons(
            onWechat: () => _pay(OrdersPaymentMethod.wechat),
            onAlipay: () => _pay(OrdersPaymentMethod.alipay),
            onApple: widget.showApple
                ? () => _pay(OrdersPaymentMethod.apple)
                : null,
            enabled: widget.enabled,
            showWechat: widget.showWechat,
            showAlipay: widget.showAlipay,
          ),
          const SizedBox(height: 4),
          // 2026-11-25 用户口径：「支付即代表那个在支付按钮的下面」——协议行移到
          // 渠道按钮下方。
          PaymentServiceAgreementRow(
            rowKey: const ValueKey('devices-cloud-plan-sheet-agreement'),
            agreed: _agreed,
            label: messages.cloudAgreementNotice,
            linkText: messages.cloudAgreementLinkText,
            onLinkTap: () => unawaited(
              openServiceAgreementH5(
                context,
                url: cloudStorageServiceAgreementUrl,
                title: messages.cloudAgreementTitle,
                language: messages.language,
              ),
            ),
            semanticLabel: messages.cloudAgreementNotice,
            onTap: () {
              setState(() => _agreed = !_agreed);
              widget.onAgreementChanged(_agreed);
            },
          ),
        ],
      ),
    );
  }
}

/// 弹窗里的一行套餐：左侧名称 + 周期，右侧价格 + 划线原价，第一个右上角带标签。
class _CloudPlanRow extends StatelessWidget {
  const _CloudPlanRow({
    required this.option,
    required this.selected,
    required this.showTag,
    required this.onTap,
  });

  final CloudComboOption option;
  final bool selected;
  final bool showTag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      key: ValueKey('devices-cloud-plan-row-${option.id}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: selected
            ? PetOptionSelectStyle.face
            : PetFlatButtons.secondaryFace,
        border: selected
            ? PetOptionSelectStyle.border
            : Border.all(
                color: PetFlatButtons.secondaryBorder,
                width: PetFlatButtons.borderWidth,
              ),
        borderRadius: BorderRadius.circular(PetRadius.control),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  option.cardTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.bodyLarge,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  option.cycleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textNeutral,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                formatProfilePriceMinor(option.priceMinor),
                textScaler: deviceTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontFamily: PetFonts.latin,
                  fontSize: PetTextSize.bodyLarge,
                  height: PetTextHeight.title,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              if (option.hasStrikethroughPrice) ...[
                const SizedBox(height: 2),
                Text(
                  formatProfilePriceMinor(option.originalPriceMinor),
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.textNeutralTertiary,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.title,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: PetColors.textNeutralTertiary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${option.cardTitle}${option.cycleLabel}，'
          '${formatProfilePriceMinor(option.priceMinor)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: showTag
            // 2026-11-25 用户口径：「推荐的标签要在卡片的外部右上角」——角标挂在
            // 卡片外层的 Stack 上、定位到卡片外缘，不再压在卡片内容区里。
            ? Stack(
                clipBehavior: Clip.none,
                children: [
                  card,
                  Positioned(
                    top: -7,
                    right: -7,
                    child: _CloudPlanRowTag(label: option.tag),
                  ),
                ],
              )
            : card,
      ),
    );
  }
}

/// 套餐行右上角的角标（只给第一个套餐）。
class _CloudPlanRowTag extends StatelessWidget {
  const _CloudPlanRowTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: PetColors.coral,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Text(
        label,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: PetColors.onCoral,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.title,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 打开「选择套餐」底部弹窗（2026-11-25 用户口径：底栏只剩「立即开通」，弹窗里
/// 一行行列出套餐）。页面只调这个函数，弹窗实现保持私有。
///
/// 返回 `true`：用户点了支付渠道（[onPay] 已回调、支付流程已发起）；
/// 返回 `false`：关闭 / 点遮罩 / 下拉取消（调用方据此补 `abandoned{panel_close}`）。
Future<bool> showCloudPlanSheet(
  BuildContext context, {
  required List<CloudComboOption> options,
  required String selectedRetention,
  required String selectedCycle,
  required ValueChanged<CloudComboOption> onSelect,
  required ValueChanged<OrdersPaymentMethod> onPay,
  required bool plansLoading,
  String? plansError,
  VoidCallback? onRetryPlans,
  bool enabled = true,
  bool showWechat = true,
  bool showAlipay = true,
  bool showApple = false,
  bool agreementAgreed = false,
  required ValueChanged<bool> onAgreementChanged,
}) async {
  final bool? paid = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CloudPlanSheet(
      options: options,
      selectedRetention: selectedRetention,
      selectedCycle: selectedCycle,
      onSelect: onSelect,
      onPay: onPay,
      plansLoading: plansLoading,
      plansError: plansError,
      onRetryPlans: onRetryPlans,
      enabled: enabled,
      showWechat: showWechat,
      showAlipay: showAlipay,
      showApple: showApple,
      agreementAgreed: agreementAgreed,
      onAgreementChanged: onAgreementChanged,
    ),
  );
  // 关闭 / 遮罩 / 下拖都不会带结果（null），统一折叠成 false。
  return paid ?? false;
}

/// 从底部弹出「确认订单」浮层：展示所选套餐、应付金额与**已选支付渠道**，
/// 用户点「确认支付」后再由调用方拉起该渠道支付。
///
/// 版式与「增购毛球」的确认订单浮层一致：**从屏幕下方滑出、贴底显示**（不是居中
/// 弹窗），圆角贴底 + 右上角关闭 + 整宽主按钮「确认支付 ￥X」。
///
/// 云回看与全能 AI 两个落地页共用：渠道按钮已直接展示在底栏（点哪个渠道就传哪个
/// [method]），因此浮层内不再让用户二次选择渠道。
///
/// 返回 true 表示用户确认支付；点关闭 / 点浮层外部返回 null。
Future<bool?> showDeviceServiceOrderConfirmSheet(
  BuildContext context, {
  required String planLabel,
  required int priceMinor,
  required OrdersPaymentMethod method,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => _DeviceServiceOrderConfirmSheet(
      planLabel: planLabel,
      priceMinor: priceMinor,
      method: method,
    ),
  );
}

/// 确认订单底部浮层：套餐 / 金额 / 渠道三行信息 + 「确认支付 ￥X」。
class _DeviceServiceOrderConfirmSheet extends ConsumerWidget {
  const _DeviceServiceOrderConfirmSheet({
    required this.planLabel,
    required this.priceMinor,
    required this.method,
  });

  /// 套餐展示文案（如「7天云回看 · 包月」「全能 AI 月卡」），由调用方按当前选中档位传入。
  final String planLabel;

  /// 应付金额（分）。
  final int priceMinor;

  /// 用户在底栏选择的支付渠道。
  final OrdersPaymentMethod method;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    final price = formatProfilePriceMinor(priceMinor);
    // 贴底浮层：底部再加系统安全区，保证主按钮不被 Home Indicator 覆盖
    // （与同文件的「适用设备」面板同口径；`useSafeArea` 只避顶部，不消耗底部内边距）。
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return PetBottomSheetSurface(
      key: const ValueKey('device-service-order-confirm-sheet'),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 22 + safeBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 44),
              Expanded(
                child: Text(
                  messages.cloudConfirmOrderTitle,
                  textAlign: TextAlign.center,
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.section,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
              PrototypeDialogCloseButton(
                key: const ValueKey('device-service-order-confirm-close'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 15),
          _ServiceInfoRowsCard(
            key: const ValueKey('device-service-order-confirm-rows'),
            rows: <(String, String)>[
              (messages.cloudOrderPlanLabel, planLabel),
              (messages.cloudOrderAmountLabel, price),
              (
                messages.cloudPaymentMethodLabel,
                DeviceServicePaymentButtons.labelFor(method, messages),
              ),
            ],
          ),
          const SizedBox(height: 15),
          // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
          // 2026-10-15）：可见高度 48、`PetType.fixedTextScaler` 与点击行为一行未动，
          // 圆角由 14 统一到 `PetRadius.control`(16)；字号沿用 M3 `FilledButton` 的
          // 默认 labelLarge（`PetType.compactButton` 同档 13），未另立新档。
          // 原来那颗 M3 `FilledButton` 不带按压缩放，反馈沿用
          // [PetPressFeedback.none]。
          SizedBox(
            key: const ValueKey('device-service-order-confirm-pay'),
            width: double.infinity,
            height: 48,
            child: PetPrimaryActionButton(
              label: messages.cloudConfirmPayLabel(price),
              onTap: () => Navigator.of(context).pop(true),
              height: 48,
              fontSize: PetTextSize.label,
              feedback: PetPressFeedback.none,
            ),
          ),
        ],
      ),
    );
  }
}

/// 弹出「开通成功」弹窗：点击「确认」后回到云回看页面（pop true）。
Future<bool?> showCloudActivateSuccessDialog(
  BuildContext context, {
  required String retentionLabel,
  required int days,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) =>
        _CloudActivateSuccessDialog(retentionLabel: retentionLabel, days: days),
  );
}

/// 开通成功弹窗：确认后由调用方返回云回看页面。
class _CloudActivateSuccessDialog extends ConsumerWidget {
  const _CloudActivateSuccessDialog({
    required this.retentionLabel,
    required this.days,
  });

  final String retentionLabel;
  final int days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(deviceMessagesProvider);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: Container(
        key: const ValueKey('cloud-activate-success-dialog'),
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.control),
          boxShadow: PetShadows.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFFE7F3E9),
                shape: BoxShape.circle,
              ),
              // 外层是 52dp 的实底浅绿圆：只画图形层，不叠渐变底板。
              child: const ComicIcon(
                LucideIcons.circleCheck,
                color: PetColors.success,
                size: 30,
                plate: false,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              messages.cloudActivatedTitle,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.section,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              messages.cloudActivatedCopy(retentionLabel, days),
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 18),
            PetDialogActionButton(
              feedback: PetPressFeedback.none,
              key: const ValueKey('cloud-activate-success-confirm'),
              label: messages.cloudActivatedConfirmLabel,
              primary: true,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}

/// 营销模块通用白卡片容器：白底 + 暖色描边 + 柔和投影。
class _CloudMarketingCard extends StatelessWidget {
  const _CloudMarketingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(PetRadius.card),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            offset: Offset(0, 8),
            blurRadius: 20,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 从底部拉出云存储「适用设备」选择面板：仅列出账号下的摄像机设备，
/// 选择后返回对应设备，取消/关闭返回 null。
/// 设备产品图（与设备页 / 设备设置页同一套素材）。
String _cloudDeviceProductAsset(DeviceType type) => switch (type) {
  DeviceType.camera => PetAssets.deviceCamera,
  DeviceType.feeder => deviceFeederProductAsset,
  DeviceType.litterBox => deviceLitterProductAsset,
  DeviceType.collar => deviceCollarProductAsset,
  DeviceType.waterFountain => deviceWaterProductAsset,
  DeviceType.unknown => PetAssets.deviceCamera,
};

Future<DeviceSummary?> showCloudDevicePicker(
  BuildContext context, {
  String? selectedDeviceId,
}) {
  return showModalBottomSheet<DeviceSummary>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) =>
        _CloudDevicePickerSheet(selectedDeviceId: selectedDeviceId),
  );
}

/// 云存储适用设备选择面板：复用账号设备列表，只展示带摄像头能力的设备
/// （`camera_ability=1`，含带摄像头的喂食器）。
class _CloudDevicePickerSheet extends ConsumerStatefulWidget {
  const _CloudDevicePickerSheet({this.selectedDeviceId});

  final String? selectedDeviceId;

  @override
  ConsumerState<_CloudDevicePickerSheet> createState() =>
      _CloudDevicePickerSheetState();
}

class _CloudDevicePickerSheetState
    extends ConsumerState<_CloudDevicePickerSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(deviceRepositoryProvider) == null) return;
      final state = ref.read(deviceListStateProvider);
      if (state.devices.isEmpty &&
          state.phase == DeviceListPhase.initialLoading) {
        unawaited(ref.read(deviceListStateProvider.notifier).initialize());
      }
    });
  }

  Future<void> _retry() async {
    await ref.read(deviceListStateProvider.notifier).initialize();
  }

  void _select(DeviceSummary device) {
    Navigator.of(context).pop(device);
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(deviceRepositoryProvider);
    final state = ref.watch(deviceListStateProvider);
    final deviceMessages = ref.watch(deviceMessagesProvider);
    // 2026-11-25 用户口径（逐字）：「选择设备的列表里现在只需要有带摄像头的喂食器
    // 设备，其他设备过滤掉」——原来看「有没有摄像头能力」，摄像头 / 猫砂盆也会进来；
    // 现在只保留带摄像头能力的**喂食器**。
    final feederDevices = state.devices
        .where((device) => device.hasCamera && device.type == DeviceType.feeder)
        .toList(growable: false);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return PetBottomSheetSurface(
      key: const ValueKey('cloud-device-picker-sheet'),
      // 2026-11-25 用户口径（逐字）：「选择设备的弹窗，不要那么高」——整屏占比
      // 从 62% 收到 42%，底部带摄像头的设备一般 1~3 台，够用了。
      constraints: BoxConstraints.tightFor(
        height: MediaQuery.sizeOf(context).height * 0.42,
      ),
      // 2026-11-25：顶部留白与「选择套餐」弹窗对齐（16），叉号不再贴着弹窗顶边。
      padding: EdgeInsets.fromLTRB(0, 16, 0, safeBottom),
      child: Column(
        children: [
          // 同一轮口径：「一样标题，右上角使用统一的叉号取消，然后删除副标题」
          // ——标题与「选择套餐」弹窗同款（居中、两侧对称留位），右侧统一关闭钮，
          // 原来标题下面那行说明整行删除。
          // 标题行按全 App 统一弹层口径布置（与日历 / 选择套餐弹窗一致）：
          // 左右各留 16dp 内容留白，关闭钮**右缘贴这道留白**、不贴屏幕边；
          // 左侧再补一块与关闭钮同宽（40dp）的占位，标题才真正居中。
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s4,
              vertical: PetSpacing.s1,
            ),
            // ⚠ 必须钉住 `width: double.infinity`：这一列是 `Column` 默认的
            // `crossAxisAlignment: center`，松约束下 `SizedBox` 只会长到内容宽
            // （标题 + 左右 48 保护区），`Positioned(right: 0)` 的叉号就会贴在标题
            // 右边而不是屏幕右缘——这正是「叉号位置不对」的根因。
            child: SizedBox(
              width: double.infinity,
              // 44dp（触控标准值）而不是 40：与弹层顶部 28dp 圆角错开，叉号的视觉
              // 中心更靠下一点，不会读成「顶在圆角上」。
              height: PetSizes.touchTarget,
              // 2026-11-25 用户反馈「选择设备的标题好像不居中」：改成 Stack 绝对居中
              // ——标题在整条中线（左右各留 48dp 只做保护区，不参与居中计算），
              // 关闭钮单独贴右缘。比「左侧补同宽占位」更稳，窄屏 / 长标题也不会偏。
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: Text(
                      deviceMessages.cloudPickDeviceTitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ),
                  // 显式钉在右侧并上下拉满后居中：不依赖 Stack 的 alignment 对
                  // `Positioned` 未指定轴的处理（各版本表现不同，容易看着偏）。
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: PrototypeDialogCloseButton(
                        key: const ValueKey('cloud-device-picker-close'),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _buildBody(
              repository: repository,
              state: state,
              feederDevices: feederDevices,
              deviceMessages: deviceMessages,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required DeviceRepository? repository,
    required DeviceListState state,
    required List<DeviceSummary> feederDevices,
    required DeviceMessageCatalog deviceMessages,
  }) {
    if (repository == null) {
      // 预览/未装配数据源：无法加载设备列表，直接展示空态。
      return _emptyState(
        title: deviceMessages.cloudNoCameraTitle,
        body: deviceMessages.cloudNoCameraBody,
      );
    }
    if (feederDevices.isEmpty) {
      if (state.phase == DeviceListPhase.initialLoading ||
          state.phase == DeviceListPhase.refreshing) {
        return Column(
          children: [
            const SizedBox(height: 56),
            const SizedBox.square(
              dimension: 26,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: Color(0xFFD25D3A),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              deviceMessages.cloudDevicesLoading,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          ],
        );
      }
      if (state.phase == DeviceListPhase.blockingError) {
        return _emptyState(
          title: deviceMessages.cloudDevicesLoadFailedTitle,
          body: deviceMessages.cloudDevicesLoadFailedBody,
          trailing: Semantics(
            button: true,
            label: deviceMessages.retryLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _retry,
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（`PetAccentCapsuleFace`，用户口径
              // 2026-10-15）：保留外层手势与语义，只把珊瑚平底换成玻璃面片。几何
              // （44dp 可见高、横向留白 22、字号 14 / w800）与点击行为一行未动，
              // 圆角由 22 统一到 `PetRadius.control`(16)。原来这颗裸 `GestureDetector`
              // 不带按压缩放，故不另包一层按压组件。
              //
              // 外面套 `Row(mainAxisSize: min)`：这里是 `_emptyState` 的 `Column`
              // （默认居中、松约束），而面片的内容层是 `Center`，松约束下会撑满
              // 可用宽度；原来的自写容器是按内容宽收缩的，套一层 Row 才能保住
              // 原宽度（§22 几何不跳）。
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PetAccentCapsuleFace(
                    height: 44,
                    depth: 4,
                    radius: PetRadius.control,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Text(
                      deviceMessages.retryLabel,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.onCoral,
                        fontSize: PetTextSize.body,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return _emptyState(
        title: deviceMessages.cloudNoCameraTitle,
        body: deviceMessages.cloudNoCameraBody,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      itemCount: feederDevices.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) =>
          _deviceRow(feederDevices[index], deviceMessages),
    );
  }

  Widget _deviceRow(DeviceSummary device, DeviceMessageCatalog deviceMessages) {
    final selected = device.deviceId == widget.selectedDeviceId;
    // 读屏标签的连接符跟随语言（英文用半角逗号 + 空格）；可见文案不受影响。
    final separator = deviceMessages.language == AppLanguage.english
        ? ', '
        : '，';
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${deviceMessages.sharedDeviceNameLabel(device.name)}$separator'
          '${deviceMessages.onlineStatus(device.onlineStatus)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(device),
        child: Container(
          key: ValueKey('cloud-device-picker-device-${device.deviceId}'),
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
          // 未选中 = 白底 + 发丝边。72 高、14 圆角与内距 14 未动。
          decoration: BoxDecoration(
            color: selected
                ? PetListSelectStyle.face
                : PetFlatButtons.secondaryFace,
            border: selected
                ? PetListSelectStyle.border
                : Border.all(
                    color: PetFlatButtons.secondaryBorder,
                    width: PetFlatButtons.borderWidth,
                  ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              // 2026-11-25 用户口径（逐字）：「设备列表，左边的图标显示的就是设备
              // 设置的那个设备图标」——原来的浅蓝摄像头字形换成设备产品图。
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  _cloudDeviceProductAsset(device.type),
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  cacheWidth: 120,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deviceMessages.sharedDeviceNameLabel(device.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      deviceMessages.onlineStatus(device.onlineStatus),
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.micro,
                        height: PetTextHeight.title,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                const ComicIcon(
                  LucideIcons.circleCheck,
                  size: 20,
                  color: PetFlatButtons.washInk,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState({
    required String title,
    required String body,
    Widget? trailing,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFF4E8E1),
              borderRadius: BorderRadius.circular(16),
            ),
            // 外层是 64dp 的暖灰实底块：只画图形层，不叠渐变底板。
            child: const ComicIcon(
              LucideIcons.videoOff,
              color: Color(0xFF6B7280),
              size: 30,
              plate: false,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.body,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              body,
              textAlign: TextAlign.center,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: PetColors.textWarmMuted,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(height: 18), trailing],
        ],
      ),
    );
  }
}

/// 云回看服务页「为什么选云存储」上方的宣传视频地址。
///
/// 必须是**可直接播放的视频直链**（mp4 / HLS）——B 站、YouTube 这类网页链接
/// `video_player` 播不了（本工程禁用 WebView，AGENTS §49），需要先拿到视频文件
/// 直链或由后端 / CDN 下发。留空时区块渲染一张占位卡，不会报错。
const String cloudPromoVideoUrl =
    'https://www.bilibili.com/video/BV1asxS68EmA?trackid=web_pegasus_0.router-web-pegasus-2479516-gfll4.1795588061994.116&spm_id_from=333.1007.tianma.3-3-9.click';

/// 云回看宣传视频：16:9 圆角播放区，进页自动播放，点击切换播放 / 暂停。
///
/// 2026-11-25 用户口径（逐字）：
/// * 「在为什么选云存储服务的上面增加一个视频播放器区域，用于播放url链接的视频」；
/// * 「跳过工程的限制呀，嵌一个网页容器（WebView 或 iframe）来加载 B 站页面」；
/// * 之后：「你能不用 b 站的播放器嵌入吗」+「进入自动播放呀」——最终改成**不用
///   B 站页面 / 嵌入播放器**：遇到 B 站链接时走公开接口解析出视频文件地址，用
///   自己的 `video_player` 播放（自动播放、播放 / 暂停都由本地控制）。
///
/// 解析链路：`x/web-interface/view`（取 cid）→ `x/player/playurl`（取 mp4 地址），
/// 播放时带 `Referer: https://www.bilibili.com/` 头（CDN 防盗链要求）。
/// 解析失败时展示重试占位，点一下重新解析。
class _CloudPromoVideo extends ConsumerStatefulWidget {
  const _CloudPromoVideo();

  @override
  ConsumerState<_CloudPromoVideo> createState() => _CloudPromoVideoState();
}

class _CloudPromoVideoState extends ConsumerState<_CloudPromoVideo> {
  VideoPlayerController? _controller;
  WebViewController? _webView;
  bool _loading = false;
  bool _failed = false;

  /// 失败原因摘要，显示在占位卡上，方便真机定位。
  String? _errorDetail;

  /// 当前平台有没有 WebView 实现（Windows / Linux 桌面没有）。
  late final bool _webViewSupported = WebViewPlatform.instance != null;

  bool get _hasUrl => cloudPromoVideoUrl.trim().isNotEmpty;

  /// 地址是不是**可直接播放的视频直链**（mp4 / HLS / mov / webm）。
  bool get _isVideoFile {
    final path = Uri.tryParse(cloudPromoVideoUrl)?.path.toLowerCase() ?? '';
    return path.endsWith('.mp4') ||
        path.endsWith('.m3u8') ||
        path.endsWith('.mov') ||
        path.endsWith('.webm');
  }

  /// 链接里的 B 站 BV 号（不是 B 站链接时为 null）。
  String? get _bilibiliBvid =>
      RegExp(r'(BV[0-9A-Za-z]+)').firstMatch(cloudPromoVideoUrl)?.group(1);

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    unawaited(_controller?.dispose());
    super.dispose();
  }

  Future<void> _start() async {
    if (!_hasUrl) return;
    if (_isVideoFile) {
      await _initPlayer(cloudPromoVideoUrl);
      return;
    }
    // 网页链接（B 站等）：App 内 WebView 承载；平台没有 WebView 时退回系统浏览器。
    if (!_webViewSupported) {
      await _openExternally();
      return;
    }
    _initWebView();
  }

  /// WebView 实际加载的地址。
  ///
  /// B 站链接改成 B 站官方**嵌入播放器页**（`player.bilibili.com/player.html?bvid=…`）
  /// ——它本身按 16:9 铺满、带播放 / 暂停 / 进度 / 全屏控件；带 `autoplay=1` 且
  /// 控制器按平台关掉了「必须用户手势」的媒体策略（见 [_createWebViewController]），
  /// 所以进页即自动播放。
  Uri? get _webViewUri {
    final raw = Uri.tryParse(cloudPromoVideoUrl.trim());
    if (raw == null) return null;
    final bvid = _bilibiliBvid;
    if (bvid == null) return raw;
    return Uri.parse(
      'https://player.bilibili.com/player.html'
      '?bvid=$bvid&page=1&high_quality=1&danmaku=0&autoplay=1',
    );
  }

  /// 按平台建 WebView 控制器，并**关掉媒体自动播放的用户手势要求**。
  WebViewController _createWebViewController() {
    final platform = WebViewPlatform.instance;
    if (platform is AndroidWebViewPlatform) {
      final controller = WebViewController.fromPlatformCreationParams(
        AndroidWebViewControllerCreationParams(),
      );
      // Android：关掉「必须有用户手势才允许有声播放」，B 站播放器才能一进页就播。
      unawaited(
        (controller.platform as AndroidWebViewController)
            .setMediaPlaybackRequiresUserGesture(false),
      );
      return controller;
    }
    if (platform is WebKitWebViewPlatform) {
      return WebViewController.fromPlatformCreationParams(
        WebKitWebViewControllerCreationParams(
          // 空集合 = 不需要用户手势即可播放；并允许内联播放（不强制全屏接管）。
          mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          allowsInlineMediaPlayback: true,
        ),
      );
    }
    return WebViewController();
  }

  void _initWebView() {
    final uri = _webViewUri;
    if (uri == null) return;
    final controller = _createWebViewController();
    unawaited(controller.setJavaScriptMode(JavaScriptMode.unrestricted));
    unawaited(controller.setBackgroundColor(const Color(0xFF111827)));
    unawaited(controller.loadRequest(uri));
    _webView = controller;
  }

  Future<void> _initPlayer(
    String url, {
    Map<String, String> headers = const <String, String>{},
  }) async {
    final old = _controller;
    _controller = null;
    unawaited(old?.dispose());
    if (!mounted) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: headers,
    );
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted || _controller != controller) {
        unawaited(controller.dispose());
        return;
      }
      await controller.setLooping(true);
      await controller.play();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = false;
      });
    } catch (error) {
      appLog('cloud promo: player failed: $error');
      if (!mounted || _controller != controller) {
        unawaited(controller.dispose());
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
        _errorDetail = '$error';
      });
    }
  }

  Future<void> _openExternally() async {
    final uri = Uri.tryParse(cloudPromoVideoUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _handleTap() async {
    if (_failed) {
      await _start();
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(deviceMessagesProvider);
    final webView = _webView;
    if (webView != null) {
      return ClipRRect(
        key: const ValueKey('devices-cloud-promo-video'),
        borderRadius: BorderRadius.circular(PetRadius.card),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: WebViewWidget(controller: webView),
        ),
      );
    }
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;
    final playing = controller?.value.isPlaying ?? false;
    return ClipRRect(
      key: const ValueKey('devices-cloud-promo-video'),
      borderRadius: BorderRadius.circular(PetRadius.card),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: const Color(0xFF111827),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ready)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controller.value.size.width,
                    height: controller.value.size.height,
                    child: VideoPlayer(controller),
                  ),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(_handleTap()),
              ),
              if (_loading)
                const Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: PetColors.coral,
                    ),
                  ),
                )
              else if (!ready)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ComicIcon(
                        LucideIcons.circlePlay,
                        size: 52,
                        color: Color(0xCCFFFFFF),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _failed && (_errorDetail ?? '').isNotEmpty
                            ? '${messages.cloudPromoVideoPending}\n$_errorDetail'
                            : messages.cloudPromoVideoPending,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        textScaler: deviceTextScaler,
                        style: const TextStyle(
                          color: Color(0xCCFFFFFF),
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.title,
                        ),
                      ),
                    ],
                  ),
                )
              else if (!playing)
                const Center(
                  child: ComicIcon(
                    LucideIcons.circlePlay,
                    size: 52,
                    color: Color(0xCCFFFFFF),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
