import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../orders/orders_models.dart';
import '../payments/payment_analytics.dart';
import '../payments/service_agreement_link.dart';
import '../profile/profile_membership_types.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/payment_agreement_row.dart';
import '../widgets/agreement_prompt_dialog.dart';
import '../widgets/back_arrow.dart';
import '../widgets/maoqiu_butler_orb.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/pet_footer_safe_area.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_solid_action_face.dart';
import '../widgets/pet_shimmer_card.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/points_roll_text.dart';
import '../widgets/points_value_text.dart';
import '../widgets/profile_formatters.dart';
import '../widgets/profile_painters.dart';
import '../widgets/profile_topup_widgets.dart';
import '../widgets/warm_points_text.dart';

// 批次 17-A：会员视觉/painter 已拆到 profile_membership_painters.dart；
// 这里 export 保持既有 `import 'profile_page_widgets.dart'` 的可见性不变。
import 'profile_membership_painters.dart';
import 'dart:async';
import '../widgets/furball_icon.dart';
import '../theme/pet_typography.dart';

export 'profile_membership_painters.dart';
export 'profile_page_header_widgets.dart';

extension on ProfileMembershipPurchase {
  String methodLabel(ProfileMessageCatalog messages) => switch (method) {
    'alipay' => messages.alipayLabel,
    'apple' => messages.applePayLabel,
    _ => messages.wechatPayLabel,
  };

  /// 应付金额展示：iOS 内购传入了 StoreKit displayPrice（amountDisplayLabel）
  /// 时以其为准，其余按人民币分格式化。
  String get amountLabel =>
      amountDisplayLabel ?? formatProfilePriceMinor(amountMinor);
}

ProfileMembershipTierVisual _tierVisual(String id) => _summaryTierVisual(id);

/// 铲屎官档位顺序（青铜 → 钻石）：档位 Tab、权益分页器、进度轴、升级提示共用这一份
/// 顺序表（AGENTS §56：这四处原先是各自写死一份同序数组）。
const List<String> profileMembershipTierOrder = <String>[
  'free',
  'gold',
  'platinum',
  'diamond',
  'black',
];

/// 下一档位 id；已是最高档（或未知档位）返回 null。
String? profileMembershipNextTier(String tierId) {
  final index = profileMembershipTierOrder.indexOf(tierId);
  if (index < 0 || index >= profileMembershipTierOrder.length - 1) return null;
  return profileMembershipTierOrder[index + 1];
}

/// 档位展示名（全 App 唯一一处档位名映射：Hero、Tab、升级提示都走这里）。
String profileMembershipTierLabel(String id, ProfileMessageCatalog messages) =>
    switch (id) {
      'gold' => messages.tierSilverLabel,
      'platinum' => messages.tierGoldLabel,
      'diamond' => messages.tierPlatinumLabel,
      'black' => messages.tierDiamondLabel,
      _ => messages.tierBronzeLabel,
    };

/// 档位状态行（铲屎官中心 Hero 与「我的」页摘要卡上那行灰字）：
/// **当前生效的就是这一档** → 「有效期至 2026-12-31」；免费档 → 「免费档位」；
/// 其余付费档 → 「尚未开通」。
///
/// 两处原先各写一份同义三元表达式（AGENTS §56），这里收敛成一份：Hero 传「正在看的
/// 档位」，摘要卡传「当前生效档位（没有就 free）」。
String profileMembershipTierStatus({
  required String tierId,
  required ProfileMembershipEntitlement? membership,
  required ProfileMessageCatalog messages,
}) {
  final active = membership;
  if (active != null && active.planId == tierId) {
    return messages.validUntilValue(
      _formatMembershipDate(active.latestExpiryAt, messages),
    );
  }
  return tierId == 'free'
      ? messages.tierLevelFreeLabel
      : messages.tierLevelUnownedLabel;
}

/// 档位视觉表（配色 / 墨色 / 描边 / 图标底）的公开读取口：进度轴、徽章与测试
/// 统一从这里取，避免各处再抄一份档位色值。
ProfileMembershipTierVisual profileMembershipTierVisual(String id) =>
    _tierVisual(id);

/// 等级徽章素材：档位 id → 五张位图之一（全 App 唯一一处映射，2026-10-15 入包）。
///
/// `free`（青铜）→ `tier-bronze`、`gold`（白银）→ `tier-silver`、`platinum`（黄金）→
/// `tier-gold`、`diamond`（铂金）→ `tier-platinum`、`black`（钻石）→ `tier-diamond`；
/// 未知档位按青铜兜底（与 [profileMembershipTierLabel] 同一套口径）。
String profileMembershipTierBadgeAsset(String tierId) => switch (tierId) {
  'gold' => PetAssets.membershipTierSilverBadge,
  'platinum' => PetAssets.membershipTierGoldBadge,
  'diamond' => PetAssets.membershipTierPlatinumBadge,
  'black' => PetAssets.membershipTierDiamondBadge,
  _ => PetAssets.membershipTierBronzeBadge,
};

/// 档位短名（进度轴节点用）。
String profileMembershipTierShortLabel(
  String id,
  ProfileMessageCatalog messages,
) => switch (id) {
  'gold' => messages.tierSilverShortLabel,
  'platinum' => messages.tierGoldShortLabel,
  'diamond' => messages.tierPlatinumShortLabel,
  'black' => messages.tierDiamondShortLabel,
  _ => messages.tierBronzeShortLabel,
};

ProfileMembershipTierVisual _summaryTierVisual(String? id) => switch (id) {
  'gold' => const ProfileMembershipTierVisual(
    colors: [Color(0xFFFBFDFE), Color(0xFFDCE8EC), Color(0xFFBFD1D9)],
    accent: Color(0xFF486671),
    text: Color(0xFF30434A),
    muted: Color(0xFF6F7F87),
    border: Color(0x57698B99),
    selectedBorder: Color(0xFF486671),
    innerBorder: Color(0xE6FFFFFF),
    chip: Color(0xCCFFFFFF),
  ),
  'platinum' => const ProfileMembershipTierVisual(
    colors: [Color(0xFFFFFDF4), Color(0xFFF7E8B8), Color(0xFFE4C269)],
    accent: Color(0xFF8D5F13),
    text: Color(0xFF493719),
    muted: Color(0xFF7A6848),
    border: Color(0x57BE8921),
    selectedBorder: Color(0xFF8D5F13),
    innerBorder: Color(0xE6FFFFFF),
    chip: Color(0xCCFFFFFF),
  ),
  'diamond' => const ProfileMembershipTierVisual(
    colors: [Color(0xFFFBFFFF), Color(0xFFDFEDEF), Color(0xFFB9D8DF)],
    accent: Color(0xFF3C687A),
    text: Color(0xFF2E4E5B),
    muted: Color(0xFF617680),
    border: Color(0x525B97A3),
    selectedBorder: Color(0xFF3C687A),
    innerBorder: Color(0xE6FFFFFF),
    chip: Color(0xCCFFFFFF),
  ),
  'black' => const ProfileMembershipTierVisual(
    colors: [Color(0xFFFBFBFF), Color(0xFFE5E8F7), Color(0xFFC5CDEC)],
    accent: Color(0xFF475B91),
    text: Color(0xFF37385C),
    muted: Color(0xFF697086),
    border: Color(0x525261A8),
    selectedBorder: Color(0xFF475B91),
    innerBorder: Color(0xE6FFFFFF),
    chip: Color(0xCCFFFFFF),
  ),
  _ => const ProfileMembershipTierVisual(
    colors: [Color(0xFFF8FAFC), Color(0xFFF3DECE), Color(0xFFE7BEA3)],
    accent: Color(0xFF8E4C32),
    text: Color(0xFF49372F),
    muted: Color(0xFF806D64),
    border: Color(0x4DA35F33),
    selectedBorder: Color(0xFF8E4C32),
    innerBorder: Color(0xF0FFFFFF),
    chip: Color(0xCCFFFFFF),
  ),
};

String _planName(String id, ProfileMessageCatalog messages) => switch (id) {
  'gold' => messages.tierSilverLabel,
  'platinum' => messages.tierGoldLabel,
  'diamond' => messages.tierPlatinumLabel,
  _ => messages.tierDiamondLabel,
};

String _summaryTierName(String? id, ProfileMessageCatalog messages) =>
    profileMembershipTierLabel(id ?? 'free', messages);

String _cycleLabel(
  ProfileMembershipBillingCycle cycle,
  ProfileMessageCatalog messages,
) => switch (cycle) {
  ProfileMembershipBillingCycle.month => messages.monthCardLabel,
  ProfileMembershipBillingCycle.quarter => messages.quarterCardLabel,
  ProfileMembershipBillingCycle.year => messages.yearCardLabel,
};

/// 周期短标签（月 / 季 / 年）；英文取 Mo / Qtr / Yr。
String _cycleUnitLabel(
  ProfileMembershipBillingCycle cycle,
  ProfileMessageCatalog messages,
) => switch (cycle) {
  ProfileMembershipBillingCycle.month => messages.cycleMonthShortLabel,
  ProfileMembershipBillingCycle.quarter => messages.cycleQuarterShortLabel,
  ProfileMembershipBillingCycle.year => messages.cycleYearShortLabel,
};

int _cycleMonths(ProfileMembershipBillingCycle cycle) => switch (cycle) {
  ProfileMembershipBillingCycle.month => 1,
  ProfileMembershipBillingCycle.quarter => 3,
  ProfileMembershipBillingCycle.year => 12,
};

int _planRank(String id) =>
    const ['gold', 'platinum', 'diamond', 'black'].indexOf(id);

OrdersMembershipPeriod _periodFromBillingCycle(
  ProfileMembershipBillingCycle cycle,
) => switch (cycle) {
  ProfileMembershipBillingCycle.month => OrdersMembershipPeriod.month,
  ProfileMembershipBillingCycle.quarter => OrdersMembershipPeriod.quarter,
  ProfileMembershipBillingCycle.year => OrdersMembershipPeriod.year,
};

/// 折扣展示：中文按「折」，英文按「% off」。
String _discountLabel(int basisPoints, ProfileMessageCatalog messages) {
  if (messages.isEnglish) {
    // 9500（9.5 折）= 省 5%；8000（8 折）= 省 20%。
    final percent = ((10000 - basisPoints) / 100).round();
    return '$percent% off';
  }
  return switch (basisPoints) {
    9500 => '9.5折',
    9000 => '9折',
    8500 => '8.5折',
    _ when basisPoints > 0 =>
      '${(basisPoints / 1000).toStringAsFixed(basisPoints % 1000 == 0 ? 0 : 1)}折',
    _ => '8折',
  };
}

String _aiLevelLabel(String code, ProfileMessageCatalog messages) =>
    switch (code) {
      'ai_basic' => messages.isEnglish ? 'Basic device AI' : '基础设备 AI',
      'ai_advanced' => messages.isEnglish ? 'Advanced device AI' : '进阶设备 AI',
      'ai_priority' => messages.isEnglish ? 'Priority device AI' : '优先设备 AI',
      'ai_all' || _ => messages.isEnglish ? 'All device AI' : '全部设备 AI',
    };

String _aiUpgradeLabel(String code, ProfileMessageCatalog messages) =>
    switch (code) {
      'ai_basic' => messages.isEnglish ? 'Basic' : '基础能力',
      'ai_advanced' => messages.isEnglish ? 'Advanced' : '进阶能力',
      'ai_priority' => messages.isEnglish ? 'Priority' : '优先能力',
      _ => messages.isEnglish ? 'All' : '全部能力',
    };

String _membershipIntentLabel(
  ProfileMembershipPurchaseIntent intent,
  ProfileMessageCatalog messages,
) => switch (intent) {
  ProfileMembershipPurchaseIntent.open => messages.membershipOpenIntentLabel,
  ProfileMembershipPurchaseIntent.upgrade =>
    messages.membershipUpgradeIntentLabel,
  ProfileMembershipPurchaseIntent.next => messages.membershipNextIntentLabel,
};

String _membershipSuccessLabel(
  ProfileMembershipPurchaseIntent intent,
  ProfileMessageCatalog messages,
) => switch (intent) {
  ProfileMembershipPurchaseIntent.open =>
    messages.isEnglish ? 'Subscribed' : '开通成功',
  ProfileMembershipPurchaseIntent.upgrade =>
    messages.isEnglish ? 'Upgraded' : '升级成功',
  ProfileMembershipPurchaseIntent.next =>
    messages.isEnglish ? 'Plan queued' : '套餐排期成功',
};

String _formatMembershipDate(DateTime date, ProfileMessageCatalog messages) =>
    messages.fullDate(date);

String _formatMembershipTime(DateTime date, ProfileMessageCatalog messages) =>
    '${_formatMembershipDate(date, messages)} '
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

/// 「我的」页顶部账户摘要卡（用户口径 2026-10-19：按「快手 · 成长中心」参考图重做）。
///
/// 2026-10-16 铲屎官中心已按同一张参考图换成**白卡 + 玻璃等级徽章 + 灰墨 +
/// 档位进度轴**；本次把同一套设计语言落到这张卡上：卡面从「档位金属质感底 +
/// 铲屎官立绘 + 右上角档位角标」改成**纯白圆角卡**，档位身份交给**玻璃等级徽章**
/// 与**档位进度轴**承担，卡内结构收敛成
/// `等级徽章 + 档位名 + 状态行 → 档位进度轴 → 毛球读数`。
/// 数据与入口一字未改：档位名 / 有效期 / 毛球读数照旧（读数仍是全 App 同一套口径），
/// 点击整卡仍进铲屎官中心，无 3D 倾斜、按压不缩小（[PetPressFeedback.none]）。
class ProfileAccountSummaryCard extends StatelessWidget {
  const ProfileAccountSummaryCard({
    super.key,
    required this.balance,
    required this.membership,
    required this.membershipLoaded,
    required this.messages,
    required this.onTap,
  });

  final int? balance;
  final ProfileMembershipEntitlement? membership;
  final bool membershipLoaded;
  final ProfileMessageCatalog messages;
  final VoidCallback onTap;

  /// 卡面圆角：与「我的」页其余卡片同一档。
  static const double radius = 22;

  /// 紧凑等级徽章宽：与 Hero 用的是同一支徽章，这里按卡内宽度收放并夹在
  /// 68~100 之间（长宽比由 [ProfileMembershipLevelBadge.aspect] 统一推出）——
  /// 320 窄屏不至于挤掉档位名，600 宽屏也不会缩在角落（AGENTS §28）。
  ///
  /// 用户口径 2026-10-20：「那个入口的等级图标大一些，毛球图标小一些」——
  /// 徽章区间 58~84 → 68~100、卡宽占比 .19 → .22（典型 390 屏上 68 → 79dp）；
  /// 卡内那枚毛球图标（当时是私有 `_YarnStat`，现已提成
  /// [ProfileFurballBalanceInline] 并挪到「我的毛球」入口行）42 → 32dp，
  /// 徽章因此成为卡内最大的图形。
  static const double _badgeMinWidth = 68;
  static const double _badgeMaxWidth = 100;

  // 徽章素材左右各约 8.8% 的透明边（512 画布上约 45px）原本用来把卡内毛球读数与
  // 徽章的**可见**左缘对齐（`_badgeArtInsetRatio`）。2026-11-19 起读数整行从这张卡
  // 下线（用户口径：「铲屎官中心卡片上毛球就没必要了，删除」），这段内缩随之删除；
  // 读数挪到「我的毛球」入口行，那里没有徽章，不需要补偿。

  @override
  Widget build(BuildContext context) {
    final active = membership;
    final tierId = active?.planId ?? 'free';
    final name = membershipLoaded
        ? profileMembershipTierLabel(tierId, messages)
        : '--';
    // 已开通档位显示有效期，未开通的付费档位显示「尚未开通」；“我的”页的
    // 青铜免费档不显示状态行，避免在档位名下重复展示免费身份。
    final status = membershipLoaded
        ? profileMembershipTierStatus(
            tierId: tierId,
            membership: active,
            messages: messages,
          )
        : '--';
    return RepaintBoundary(
      child: PetShimmerCard(
        borderRadius: radius,
        // 我的页摘要卡：平行四边形高光沿对角线斜扫过卡面（流光刷新），点击仍
        // 由卡内按钮进入铲屎官中心；无 3D 倾斜、不响应指针手势。
        child: PetPressable(
          key: const ValueKey('profile-account-summary'),
          onTap: onTap,
          semanticLabel: active == null
              ? messages.openMembershipSemantic
              : messages.openMembershipTierSemantic(name),
          // 会员卡固定不动：保留点击进入铲屎官中心，但长按/按压不再有
          // 缩小下沉等变化效果。
          feedback: PetPressFeedback.none,
          borderRadius: radius,
          child: Container(
            key: const ValueKey('profile-account-summary-face'),
            decoration: BoxDecoration(
              color: PetColors.membershipCard,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: PetColors.membershipCardBorder),
              boxShadow: const [
                BoxShadow(
                  color: PetColors.membershipCardShadow,
                  offset: Offset(0, 8),
                  blurRadius: 20,
                ),
              ],
            ),
            // 高度由内容撑开（AGENTS §28：不再写死 196 的卡片盒高）。
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final badgeWidth = (constraints.maxWidth * .22).clamp(
                  _badgeMinWidth,
                  _badgeMaxWidth,
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ProfileMembershipLevelBadge(
                          width: badgeWidth,
                          tierId: tierId,
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  name,
                                  key: const ValueKey(
                                    'profile-account-summary-tier-name',
                                  ),
                                  maxLines: 1,
                                  textScaler: TextScaler.noScaling,
                                  style: const TextStyle(
                                    color: PetColors.membershipTitleInk,
                                    fontSize: PetTextSize.pageTitle,
                                    height: PetTextHeight.single,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                              ),
                              if (!(membershipLoaded && tierId == 'free')) ...[
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    status,
                                    key: const ValueKey(
                                      'profile-account-summary-tier-status',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textScaler: TextScaler.noScaling,
                                    style: const TextStyle(
                                      color: PetColors.membershipMutedInk,
                                      fontSize: PetTextSize.caption,
                                      height: PetTextHeight.single,
                                      fontWeight: PetTextWeight.medium,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        // 2026-12-03 用户口径（逐字）：「把我的界面上，所有组件有>的都去掉」
                        // ——标题行右侧那枚「›」整块下线（原 `profile-account-summary-arrow`
                        // 24dp / 1.8 笔宽 + 它前面 8dp 间距），档位名与状态行不再被箭头挤位。
                        // 整卡仍是 `PetPressable` 的一个可点节点、进铲屎官中心，读屏语义不变。
                      ],
                    ),
                    const SizedBox(height: 14),
                    ProfileMembershipTierProgress(
                      currentTier: tierId,
                      messages: messages,
                    ),
                    // 2026-11-19 用户口径（逐字）：「那么我的-铲屎官中心卡片上毛球就没必要
                    // 了，删除」——这张卡只保留档位身份（徽章 / 档位名 / 状态 / 进度轴），
                    // 底部那行「毛球图标 + 读数」连同它上面的分隔线整块下线；读数改到
                    // 「我的」页新加的「我的毛球」入口行右侧显示。
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 毛球读数（毛球图标 + 滚动数字）的**单行**形态。
///
/// 2026-11-19 起两处宿主共用：原本只给「我的」页账户摘要卡底部那行用（用户口径
/// 2026-10-22：「只要图标➕数值」），同日口径把那张卡上的读数删掉、改到「我的毛球」
/// 入口行的箭头左边显示——所以这里从私有 `_YarnStat` 提成公开组件，并补一个
/// [iconSize] 让入口行（54 高）能收小，卡片里的 32dp 调用已不存在。
class ProfileFurballBalanceInline extends StatelessWidget {
  const ProfileFurballBalanceInline({
    required this.balance,
    required this.valueFontSize,
    this.iconSize = 32,
    this.iconLeadingInset = 0,
    this.maxValueWidth = 140,
    this.minValueWidth = 42,
    this.alignEnd = false,
    this.showIcon = true,
    this.color = valueColor,
    super.key,
  });

  final int? balance;
  final double valueFontSize;

  /// 毛球图标的边长（dp）：入口行用 22，原卡片那行是 32。
  final double iconSize;

  /// 毛球图标左侧的额外内缩：用来抵消等级徽章素材自带的透明边，让两行的**可见**左缘
  /// 对齐。默认 0＝其它宿主保持原样。
  final double iconLeadingInset;

  /// 是否在数字左边画那枚毛球图标。
  ///
  /// 2026-11-19 用户口径（逐字）：「右边只要显示毛球数就好了，不要再有一个毛球图标」——
  /// 「我的毛球」入口行已经有自己的入口图标，行尾只留读数，所以那里传 false；
  /// 默认 true 保持组件原有的「图标 + 数字」形态。
  final bool showIcon;

  /// 读数墨色：默认 [valueColor]（全 App 毛球读数统一的那支品牌深珊瑚）。
  ///
  /// 2026-11-20 用户口径（逐字）：「数值跟查看文案的颜色一致」——「我的毛球」入口行
  /// 与它下面宠物卡的「查看 ›」同屏相邻，两处珊瑚深浅不一（#A53A21 / #D45A41）
  /// 读起来像没对齐色板，故入口行传 [PetColors.coralDeep]，与「查看 ›」完全一致；
  /// 铲屎官中心顶栏那枚毛球胶囊不传，仍是默认 [valueColor]。
  final Color color;

  /// 读数的最小宽度（dp）：兜住 1~2 位数时不塌成一条，也让滚动数字换位时不抖。
  ///
  /// 卡片里那行用默认 42；宿主是行尾读数（紧挨箭头）时传 0，数字右缘才会贴到箭头前，
  /// 不然多出来的空白会读成"数字和箭头没靠在一起"（2026-11-19 用户口径）。
  final double minValueWidth;

  /// 数字在可用宽度里是否**右对齐**（默认左对齐）。
  ///
  /// 2026-11-19 用户口径（逐字）：「数值怎么不和右边的箭头靠在一起」——行尾读数传 true，
  /// 数字缩小时仍贴着右侧的箭头，而不是在 `maxValueWidth` 的余量里靠左浮着。
  final bool alignEnd;

  /// 读数允许占用的最大宽度（dp）：余额很长时由 `FittedBox` 等比收小，不撑破宿主行。
  ///
  /// 不能用 `Flexible` 换宽度：这个组件会被放进 `Row` 的行尾（「我的毛球」入口行），
  /// 那里拿到的是**无界宽度约束**，`flex` 子项在无界约束下会直接断言失败
  /// （RenderFlex children have non-zero flex but incoming width constraints are
  /// unbounded），整页 build 中断——2026-11-19 真机上就表现为「点我的进空白页」。
  final double maxValueWidth;

  /// 读数墨色：**回到改动前的品牌深珊瑚**（[PetColors.pointsChipInk]）。
  ///
  /// 沿革：2026-10-15 用户口径「『我的』页面卡片中的毛球数字颜色跟其他地方不一样，
  /// 修改一下」→ 统一到深珊瑚；2026-11-19 同日「全 App 读数去红」时曾跟到深墨
  /// [PetColors.text]；2026-11-19 用户口径（逐字）：「把我的毛球右边的数值颜色改为
  /// 一样的颜色」并确认选择「恢复成改动前的品牌珊瑚 #A53A21」→ 这里恢复为深珊瑚。
  /// 它与「我的毛球」标签的深墨、行尾箭头形成两层墨色：读数是唯一带品牌色的信息，
  /// 与首页顶栏胶囊 / 福利中心 / 签到页的读数色系重新对齐。
  ///
  /// ⚠ 2026-11-20：「我的」页的「我的毛球」入口行已改为传 [PetColors.coralDeep]
  /// （与同屏「查看 ›」同色，见 [color]），这里的深珊瑚只剩铲屎官中心顶栏胶囊在用。
  static const Color valueColor = PetColors.pointsChipInk;

  @override
  Widget build(BuildContext context) {
    // 用户口径 2026-10-22：「顶部的铲屎官中心的入口下面的『我的毛球』的文案不要，
    // 只要图标➕数值」——原先「11dp 灰字标签 + 20dp 数字」的竖排收敛成
    // **图标 + 数值一行横排**，标签文案整条去掉（卡内已有徽章 + 档位名交代身份，
    // 这行只承担读数）。
    //
    // 数字口径不变（用户口径 2026-10-15）：与首页顶栏、福利中心「我的毛球」、签到页、
    // 增购毛球页、明细页**同一套读数**——单一墨色 + `tabularFigures()` + 0.2 字距 + w700，
    // 墨色一律用 [valueColor]；数字仍按行内剩余宽度 `scaleDown`，长余额不撑破卡宽。
    return RepaintBoundary(
      child: Row(
        key: const ValueKey('profile-yarn-stat'),
        // 必须 `min`：宿主是行尾的一个非弹性格位，宽度约束无界（见 [maxValueWidth]）。
        mainAxisSize: MainAxisSize.min,
        children: [
          // 用户口径 2026-10-20：「那个入口的等级图标大一些，毛球图标小一些」——
          // 这枚毛球图标 42 → 32dp，让同卡里的等级徽章成为最抢眼的图形。
          if (showIcon) ...[
            if (iconLeadingInset > 0) SizedBox(width: iconLeadingInset),
            SizedBox.square(dimension: iconSize, child: const FurballIcon()),
            SizedBox(width: iconSize >= 28 ? 10 : 6),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: minValueWidth,
              maxWidth: maxValueWidth,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignEnd
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: minValueWidth),
                child: PointsRollText(
                  balance: balance,
                  textScaler: TextScaler.noScaling,
                  placeholder: '0',
                  placeholderWarm: false,
                  // 单一墨色（不传时是逐位暖色）。
                  digitColor: color,
                  style: TextStyle(
                    color: color,
                    fontFamily: PetFonts.round,
                    fontSize: valueFontSize,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.bold,
                    letterSpacing: 0.2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 铲屎官中心 Hero（用户口径 2026-10-16：按「快手 · 成长中心」截图重做）。
///
/// 原实现是「档位立绘卡 + 卡内毛球读数」；新版换成参考图的
/// **居中大号等级徽章 → 档位名 → 状态行 → 毛球读数胶囊**，徽章直接浮在页面渐变底上
/// （不再有卡面、不再有立绘）。数据与入口一律不变：档位名/有效期照旧，
/// 毛球读数仍是点击进「毛球明细」（键位与无障碍语义未改）。
///
/// 用户口径 2026-11-29：**整块「我的毛球」读数从 Hero 底部搬到顶栏右侧**
/// （顶栏标题「铲屎官中心」的最右边，见 `ProfileUtilityPage.headerTrailing`），
/// 因此 [balance] 与 [onLedger] 改成可选——两个都不传时 Hero 只画
/// 「徽章 → 档位名 → 状态行」，页面不再在内容区重复一份读数。
/// 仍保留这两个参数，供预览 harness 与其它嵌入宿主按需在 Hero 内显示读数。
class ProfileMembershipHero extends StatelessWidget {
  const ProfileMembershipHero({
    super.key,
    this.balance,
    required this.viewingTier,
    required this.membership,
    required this.messages,
    this.onLedger,
  });

  final int? balance;
  final String viewingTier;
  final ProfileMembershipEntitlement? membership;
  final ProfileMessageCatalog messages;
  final VoidCallback? onLedger;

  /// 等级徽章：参考图里最抢眼的那颗玻璃盾（比高略宽，和参考图同形）。
  ///
  /// 大块几何不写死绝对值（AGENTS §28）：按内容宽取 48%，并夹在 140~176 之间——
  /// 320dp 窄屏不至于占满整屏，600dp 宽屏也不会显得缩在角落，长宽比恒定。
  static const double _badgeMinWidth = 140;
  static const double _badgeMaxWidth = 176;

  @override
  Widget build(BuildContext context) {
    final visual = _tierVisual(viewingTier);
    final name = _summaryTierName(viewingTier, messages);
    // 状态行：参考图里徽章下方那行灰字（「本周未达成」的位置）；与「我的」页
    // 摘要卡同一份实现（[profileMembershipTierStatus]）。
    //
    // 用户口径 2026-10-15（两条）：青铜免费档不再显示「免费档位」；白银 / 黄金等
    // **未开通**的付费档不再显示「尚未开通」。
    // ⇒ 只有「正在看的这一档就是当前生效的**付费**档」才渲染这一行（内容是
    // 「有效期至 …」），免费档与未开通档一律不渲染。
    final status = profileMembershipTierStatus(
      tierId: viewingTier,
      membership: membership,
      messages: messages,
    );
    final showStatus =
        viewingTier != 'free' && membership?.planId == viewingTier;
    return RepaintBoundary(
      child: SizedBox(
        key: const ValueKey('profile-membership-hero'),
        width: double.infinity,
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final badgeWidth = (constraints.maxWidth * .48).clamp(
                  _badgeMinWidth,
                  _badgeMaxWidth,
                );
                return ProfileMembershipLevelBadge(
                  width: badgeWidth,
                  tierId: viewingTier,
                );
              },
            ),
            const SizedBox(height: 6),
            _MembershipHeroIdentity(
              name: name,
              ink: visual.text,
              centered: true,
            ),
            if (showStatus)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: visual.muted,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            if (onLedger case final onLedger?) ...[
              const SizedBox(height: 16),
              ProfileMembershipBalancePill(
                balance: balance,
                visual: visual,
                messages: messages,
                onLedger: onLedger,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 等级徽章：按档位取一张**美术位图**渲染（青铜 / 白银 / 黄金 / 铂金 / 钻石）。
///
/// 用户口径 2026-10-15：「把我的-铲屎官中心里面的等级图标对应替换成这个，注意入口那也要
/// 换」——原先这里是自绘的玻璃六边形壳（[ProfileMembershipLevelBadgePainter]）里叠
/// 「档位纹章 + `V1~V5` 等级号」，本轮整块换成位图：壳、棱面、纹章与等级号都不再绘制，
/// 档位身份只由素材本身表达。素材映射见 [profileMembershipTierBadgeAsset]。
///
/// 铲屎官中心 Hero 与「我的」页入口摘要卡共用同一支（AGENTS §56：原先是 Hero 的私有
/// 实现，摘要卡改白卡后需要同一支徽章的紧凑尺寸），两处只差 [width]——位图带自身的
/// 透明边距，缩放不会串味。
///
/// 用户口径 2026-10-15：「铲屎官中心，包括入口，五个等级图标要加抖动效果」——
/// 徽章因此常驻一个循环动效（周期 [PetMotion.membershipBadgeMotion]）：前段左右轻摆
/// 几次（幅度递减），后段静一拍。两处宿主共用，所以入口卡那枚也一起"活"起来。
///
/// 同日晚些时候用户追加：「去除铲屎官中心你做的图标的高光效果，抖动就好了」——
/// 原先跟着抖动一起扫过的那道斜掠高光（`ShaderMask`）已整块撤掉，只剩摆动本身。
class ProfileMembershipLevelBadge extends StatefulWidget {
  const ProfileMembershipLevelBadge({
    super.key,
    required this.width,
    required this.tierId,
  });

  /// 徽章长宽比：五张素材都是 512×512 的正方形画布（图案上下各留 36 的透明边距、
  /// 内容高 440，由美术统一对齐），因此按 1:1 摆；高度一律由宽度推出，
  /// 两支调用方不各写一份比例。
  static const double aspect = 1;

  final double width;

  /// 档位 id（`free` / `gold` / `platinum` / `diamond` / `black`）。
  final String tierId;

  double get height => width * aspect;

  @override
  State<ProfileMembershipLevelBadge> createState() =>
      _ProfileMembershipLevelBadgeState();
}

class _ProfileMembershipLevelBadgeState
    extends State<ProfileMembershipLevelBadge>
    with SingleTickerProviderStateMixin {
  /// 摆动的最大角度（度）：176dp 的 Hero 徽章边缘约移动 6~9dp、摘要卡那枚（58~84dp）
  /// 约 3~4dp——两处都看得出"被碰了一下在抖"，又不至于读成"徽章在晃荡"。
  static const double _maxTiltDegrees = 4;

  /// 一个循环里摆动占前 55%：剩下那 45% 是"静一拍"——抖完停一下再抖，
  /// 比整周期都在摆更像"被碰了一下"。
  static const double _tiltSpan = .55;

  late final AnimationController _controller;

  /// 动效已启动 = 系统没开「减少动态效果」。为假时整枚徽章是静态位图
  /// （颜色与几何不变，只是不动）。
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: PetMotion.membershipBadgeMotion,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    // 系统「减弱动态效果」：不播（徽章停在原始姿态），与全 App 其它循环动效同口径。
    if (MediaQuery.disableAnimationsOf(context)) return;
    _started = true;
    unawaited(_controller.repeat());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 摆动角（度）：一个循环里短促地左右抖 4 个来回（[local] 上 4 个 sin 周期 ≈ 每 0.33s
  /// 一个来回，够快才读成"抖"而不是"摇"），幅度按 (1-t)^1.4 递减（像被轻碰一下的回弹），
  /// 到 [_tiltSpan] 之后收在 0 度。
  double _tiltDegreesAt(double t) {
    final local = (t / _tiltSpan).clamp(0.0, 1.0);
    final envelope = math.pow(1 - local, 1.4).toDouble();
    return math.sin(local * 2 * math.pi * 4) * _maxTiltDegrees * envelope;
  }

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      profileMembershipTierBadgeAsset(widget.tierId),
      key: const ValueKey('profile-membership-tier-badge-image'),
      width: widget.width,
      height: widget.height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (!_started) return image;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: image,
        builder: (context, child) {
          // 只摆动：贴图上那道扫光（`ShaderMask` + `srcATop`）按用户口径整块撤掉，
          // 位图本身保持原始材质。
          return Transform.rotate(
            angle: _tiltDegreesAt(_controller.value) * math.pi / 180,
            child: child,
          );
        },
      ),
    );
  }
}

/// 毛球读数胶囊：压在渐变底上的一枚玻璃胶囊（读数口径与全 App 其余毛球读数一致）。
///
/// 两处宿主共用这唯一一支（AGENTS §56）：
/// - 铲屎官中心**顶栏右侧**——用户口径 2026-11-29：整块「我的毛球」从 Hero 底下搬
///   到标题「铲屎官中心」的最右边，顶栏位置按 [compact] 紧凑档落；
/// - 预览 harness / 其它嵌入宿主在 Hero 内容区显示读数时用默认档。
class ProfileMembershipBalancePill extends StatelessWidget {
  const ProfileMembershipBalancePill({
    super.key,
    required this.balance,
    required this.visual,
    required this.messages,
    required this.onLedger,
    this.compact = false,
  });

  final int? balance;
  final ProfileMembershipTierVisual visual;
  final ProfileMessageCatalog messages;
  final VoidCallback onLedger;

  /// 紧凑档（顶栏那枚）：顶栏内容区只有 63dp 高、右侧还要给居中标题让出宽度，
  /// 因此高度 46 → 40、毛球图标 26 → 22、标签 11 → 10、数字 20 → 17、箭头 16 → 13，
  /// 内边距与间距同步收一档；配色、99 圆角、白描边、落影与点击语义（进「毛球明细」）
  /// 与内容区那枚完全一致。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 22.0 : 26.0;
    final labelSize = compact ? 10.0 : 11.0;
    final valueSize = compact ? 17.0 : 20.0;
    return PetPressable(
      key: const ValueKey('profile-membership-balance-ledger'),
      onTap: onLedger,
      semanticLabel: messages.furballDetailsSemantic,
      borderRadius: 99,
      child: Container(
        height: compact ? 40 : 46,
        padding: EdgeInsets.fromLTRB(compact ? 8 : 10, 0, compact ? 10 : 12, 0),
        decoration: BoxDecoration(
          // 扁平口径（用户 2026-12）：白底 + 一条暖发丝描边，半透明白玻璃底、白亮边
          // 与那层落影一并下线；几何（40/46 高 / 全圆角 / 内衬）与图标、读数一行未动。
          color: PetFlatButtons.secondaryFace,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: PetFlatButtons.secondaryBorder,
            width: PetFlatButtons.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(dimension: iconSize, child: const FurballIcon()),
            SizedBox(width: compact ? 6 : 7),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  messages.myFurballsLabel,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: visual.muted,
                    fontSize: labelSize,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.bold,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: compact ? 36 : 42),
                    child: PointsRollText(
                      key: const ValueKey(
                        'profile-membership-balance-animated',
                      ),
                      balance: balance,
                      textScaler: TextScaler.noScaling,
                      placeholder: '0',
                      placeholderWarm: false,
                      // 单一墨色 + 等宽数字：墨色与全 App 其余毛球读数统一用
                      // `ProfileFurballBalanceInline.valueColor`（深墨，去红口径见那里）。
                      digitColor: ProfileFurballBalanceInline.valueColor,
                      style: TextStyle(
                        color: ProfileFurballBalanceInline.valueColor,
                        fontFamily: PetFonts.round,
                        fontSize: valueSize,
                        height: PetTextHeight.fixed,
                        fontWeight: PetTextWeight.bold,
                        letterSpacing: 0.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(width: compact ? 3 : 4),
            // 同上：共享 [PetChevron]（原来是字号 24 的字形 `›`）。
            PetChevron(
              key: const ValueKey('profile-membership-balance-ledger-arrow'),
              height: compact ? 13 : 16,
              color: visual.accent,
            ),
          ],
        ),
      ),
    );
  }
}

class _MembershipHeroIdentity extends StatelessWidget {
  const _MembershipHeroIdentity({
    required this.name,
    required this.ink,
    this.centered = false,
  });

  final String name;
  final Color ink;

  /// 居中版（铲屎官中心 Hero 的居中大标题）：整块按标题宽度收拢，下划线改成
  /// 标题正下方的一小截短杠——原来的下划线是「撑满右侧整栏」的画法，居中后会
  /// 变成横穿全屏的分隔线（见 [ProfileAccountSummaryCard] 的左对齐用法，那里不变）。
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 74,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: centered ? Alignment.center : Alignment.centerLeft,
            child: Row(
              key: const ValueKey('profile-membership-hero-heading-row'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: math.pi / 4,
                  child: Opacity(
                    opacity: 0.82,
                    child: Container(
                      key: const ValueKey(
                        'profile-membership-hero-heading-diamond',
                      ),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: ink,
                        border: Border.all(color: const Color(0xB3FFFFFF)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33FFFFFF),
                            offset: Offset(0, 1),
                            blurRadius: 2,
                          ),
                          BoxShadow(
                            color: Color(0x2E2A1F1A),
                            offset: Offset(0, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  name,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: ink,
                    fontSize: PetTextSize.page,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.heavy,
                    letterSpacing: 0,
                    shadows: const [
                      Shadow(color: Color(0x80FFDCBE), offset: Offset(0, 1)),
                      Shadow(
                        color: Color(0x2E4E2617),
                        offset: Offset(0, 2),
                        blurRadius: 2,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Opacity(
            opacity: 0.52,
            child: Container(
              key: const ValueKey('profile-membership-hero-heading-underline'),
              height: 2,
              width: centered ? 96 : null,
              margin: centered
                  ? null
                  : const EdgeInsets.only(left: 9, right: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(
                  colors: [ink, const Color(0xD1FFFFFF), ink],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMembershipBackgroundPattern extends StatelessWidget {
  const ProfileMembershipBackgroundPattern({super.key, this.tierId = 'free'});

  final String tierId;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        // 档位主色在这里解析后传进 painter：档位配色表只有 `_tierVisual()` 一份实现，
        // painter 里不再自带一份 switch（AGENTS §56）。
        painter: ProfileMembershipBackgroundPatternPainter(
          tierId: tierId,
          accent: _tierVisual(tierId).accent,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class ProfileMembershipLegacyHero extends StatelessWidget {
  const ProfileMembershipLegacyHero({
    super.key,
    required this.balance,
    required this.purchasedPoints,
    required this.activityPoints,
    required this.membership,
    required this.membershipLoaded,
    required this.messages,
    required this.onTopUp,
    required this.onLedger,
    required this.onManage,
  });

  final int? balance;
  final int purchasedPoints;
  final int activityPoints;
  final ProfileMembershipEntitlement? membership;
  final bool membershipLoaded;
  final ProfileMessageCatalog messages;
  final VoidCallback onTopUp;
  final VoidCallback onLedger;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final active = membership;
    final visual = active == null ? null : _tierVisual(active.planId);
    return RepaintBoundary(
      child: AnimatedContainer(
        duration: PetMotion.normal,
        curve: Curves.easeOutCubic,
        key: const ValueKey('profile-membership-hero'),
        constraints: active == null
            ? const BoxConstraints(minHeight: 190.875)
            : null,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0, 0.52, 1],
            colors:
                visual?.colors ??
                const [Color(0xFFF8FAFC), Color(0xFFFFE5D3), Color(0xFFE5F0E4)],
          ),
          border: Border.all(color: visual?.border ?? const Color(0xFFF2C9BB)),
          borderRadius: BorderRadius.circular(18),
          boxShadow: active == null
              ? const [
                  BoxShadow(
                    color: Color(0x1F9E643F),
                    offset: Offset(0, 15),
                    blurRadius: 30,
                  ),
                ]
              : const [],
        ),
        child: Stack(
          children: [
            if (visual != null)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: AnimatedContainer(
                    duration: PetMotion.normal,
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      border: Border.all(color: visual.innerBorder),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    messages.currentPlanLabel,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: visual?.accent ?? const Color(0xFFD56B4E),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                      fontWeight: PetTextWeight.heavy,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          active == null
                              ? (membershipLoaded
                                    ? messages.tierBronzeLabel
                                    : '--')
                              : _planName(active.planId, messages),
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: visual?.text ?? const Color(0xFF111827),
                            fontSize: PetTextSize.page,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      if (active != null) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: visual!.chip,
                            border: Border.all(color: visual.border),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            messages.activeLabel,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: visual.accent,
                              fontSize: PetTextSize.caption,
                              fontWeight: PetTextWeight.heavy,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (active == null) ...[
                    const SizedBox(height: 5),
                    Text(
                      membershipLoaded
                          ? messages.membershipLifetimeLabel
                          : messages.membershipUnknownLabel,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: PetColors.textWarmMuted,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 11),
                  ] else ...[
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: const Color(0x6BFFFFFF),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  messages.validUntilLabel,
                                  style: TextStyle(
                                    color: visual!.text,
                                    fontSize: PetTextSize.caption,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatMembershipDate(
                                    active.expiryAt,
                                    messages,
                                  ),
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: visual.muted,
                                    fontSize: PetTextSize.caption,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        SizedBox(
                          height: 44,
                          child: TextButton(
                            key: const ValueKey('profile-membership-manage'),
                            onPressed: onManage,
                            style: TextButton.styleFrom(
                              foregroundColor: visual.accent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              messages.manageMembershipLabel,
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(
                                fontSize: PetTextSize.caption,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                  ],
                  Divider(
                    color: visual?.border ?? const Color(0x33BC815C),
                    height: 1,
                  ),
                  const SizedBox(height: 9.7),
                  Row(
                    children: [
                      const SizedBox.square(
                        dimension: 38,
                        child: FurballIcon(),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              messages.myFurballsLabel,
                              style: TextStyle(
                                color: visual?.muted ?? const Color(0xFF4B5563),
                                fontSize: PetTextSize.caption,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 30,
                              child: WarmPointsText(
                                profilePointsText(balance),
                                maxLines: 1,
                                softWrap: false,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  color: visual?.text,
                                  fontFamily: PetFonts.round,
                                  fontSize: PetTextSize.display,
                                  height: PetTextHeight.fixed,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PetPressable(
                            onTap: onLedger,
                            semanticLabel: messages.viewDetailsLabel,
                            borderRadius: 13,
                            child: Container(
                              height: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                              ),
                              alignment: Alignment.center,
                              // 扁平口径（用户 2026-12）：白底 + 一条暖发丝描边，
                              // 半透明白玻璃底下线；几何（38 高 / 圆角 13 / 内衬 11）
                              // 与文案、字号、回调一行未动。
                              decoration: BoxDecoration(
                                color: PetFlatButtons.secondaryFace,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: PetFlatButtons.secondaryBorder,
                                  width: PetFlatButtons.borderWidth,
                                ),
                              ),
                              child: Text(
                                messages.viewDetailsLabel,
                                maxLines: 1,
                                softWrap: false,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  color: visual?.text ?? PetColors.coralDeep,
                                  fontSize: PetTextSize.label,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          PetPressable(
                            onTap: onTopUp,
                            semanticLabel: messages.topUpPointsOrderLabel,
                            borderRadius: 13,
                            child: Container(
                              height: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                              ),
                              alignment: Alignment.center,
                              // 扁平口径（用户 2026-12）：白底 + 一条暖发丝描边，
                              // 半透明白玻璃底下线；几何（38 高 / 圆角 13 / 内衬 11）
                              // 与文案、字号、回调一行未动。
                              decoration: BoxDecoration(
                                color: PetFlatButtons.secondaryFace,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: PetFlatButtons.secondaryBorder,
                                  width: PetFlatButtons.borderWidth,
                                ),
                              ),
                              child: Text(
                                messages.topUpEntryLabel,
                                maxLines: 1,
                                softWrap: false,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  color: visual?.text ?? PetColors.coralDeep,
                                  fontSize: PetTextSize.label,
                                  fontWeight: PetTextWeight.heavy,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.only(top: 11),
                    child: Row(
                      key: const ValueKey('profile-membership-balance-sources'),
                      children: [
                        Expanded(
                          child: ProfileMembershipBalanceSource(
                            label: messages.buyFurballsLabel,
                            points: purchasedPoints,
                            isActivity: false,
                            accent: visual?.accent ?? const Color(0xFFE48155),
                            muted: visual?.muted ?? const Color(0xFF71645E),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ProfileMembershipBalanceSource(
                            label: messages.activityFurballsLabel,
                            points: activityPoints,
                            isActivity: true,
                            accent: visual?.accent ?? const Color(0xFF69A58A),
                            muted: visual?.muted ?? const Color(0xFF71645E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileBillingTabs extends StatelessWidget {
  const ProfileBillingTabs({
    super.key,
    required this.value,
    required this.messages,
    required this.onChanged,
  });

  final ProfileMembershipBillingCycle value;
  final ProfileMessageCatalog messages;
  final ValueChanged<ProfileMembershipBillingCycle> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('profile-billing-tabs'),
      height: 42,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7E8DF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: ProfileMembershipBillingCycle.values
            .map((cycle) {
              final selected = cycle == value;
              final label = _cycleLabel(cycle, messages);
              return Expanded(
                child: PetPressable(
                  onTap: () => onChanged(cycle),
                  semanticLabel: label,
                  borderRadius: 10,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        color: selected
                            ? PetColors.coralDeep
                            : const Color(0xFF4B5563),
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class ProfileMembershipBalanceSource extends StatelessWidget {
  const ProfileMembershipBalanceSource({
    super.key,
    required this.label,
    required this.points,
    required this.isActivity,
    required this.accent,
    required this.muted,
  });

  final String label;
  final int points;
  final bool isActivity;
  final Color accent;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x80FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: isActivity ? const Color(0xFF69A58A) : accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: muted,
                fontSize: PetTextSize.micro,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 6),
          PointsValueText(
            formatProfilePoints(points),
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Color(0xFF4F433D),
              fontFamily: PetFonts.round,
              fontSize: PetTextSize.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ],
      ),
    );
  }
}

/// 档位进度轴（参考图的「V4 —— V5·区间 —— V6」）。
///
/// 与可点的 [ProfileMembershipTierTabs] 分工不同：**轴上标示「我的等级」**
/// （`currentTier`，即当前生效档位），Tab 上是「我正在看的档位」，因此点 Tab 不会
/// 让轴移动——轴只在你真的开通/升级后前进。
class ProfileMembershipTierProgress extends StatelessWidget {
  const ProfileMembershipTierProgress({
    super.key,
    required this.currentTier,
    required this.messages,
  });

  final String currentTier;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final index = profileMembershipTierOrder.indexOf(currentTier);
    final current = index < 0 ? 0 : index;
    final visual = _tierVisual(profileMembershipTierOrder[current]);
    return Semantics(
      label: messages.tierProgressSemantic(
        profileMembershipTierShortLabel(
          profileMembershipTierOrder[current],
          messages,
        ),
      ),
      child: SizedBox(
        key: const ValueKey('profile-membership-tier-progress'),
        height: 44,
        child: Column(
          children: [
            SizedBox(
              height: 22,
              child: CustomPaint(
                painter: ProfileMembershipTierProgressPainter(
                  count: profileMembershipTierOrder.length,
                  currentIndex: current,
                  accent: visual.accent,
                ),
                size: Size.infinite,
              ),
            ),
            const SizedBox(height: 4),
            // 标签与 painter 里的节点用同一套等分位置（每格等宽 → 圆心落在格中心）。
            Row(
              children: [
                for (var i = 0; i < profileMembershipTierOrder.length; i++)
                  Expanded(
                    child: Text(
                      profileMembershipTierShortLabel(
                        profileMembershipTierOrder[i],
                        messages,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: i == current
                            ? visual.accent
                            : PetColors.membershipMutedInk,
                        // 2026-11-19 用户口径（逐字）：「上面的一行的青铜、白银、黄金那一行
                        // 文案有点小」——短名从 micro（10）提到 caption（12）；行高 fixed（1.0）
                        // 下整行仍只占 22 + 4 + 12 = 38dp，44dp 的进度槽不跳。
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.fixed,
                        fontWeight: i == current
                            ? PetTextWeight.heavy
                            : PetTextWeight.medium,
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

class ProfileMembershipTierTabs extends StatefulWidget {
  const ProfileMembershipTierTabs({
    super.key,
    required this.value,
    required this.currentTier,
    required this.messages,
    required this.onChanged,
  });

  final String value;
  final String? currentTier;
  final ProfileMessageCatalog messages;
  final ValueChanged<String> onChanged;

  @override
  State<ProfileMembershipTierTabs> createState() =>
      _ProfileMembershipTierTabsState();
}

class _ProfileMembershipTierTabsState extends State<ProfileMembershipTierTabs> {
  final ScrollController _controller = ScrollController();

  /// 档位条几何（滚动定位与 build 共用这一份，避免两处各写一遍）。
  static const double _itemWidth = 116;
  static const double _separatorWidth = 6;
  static const double _horizontalPadding = 14;

  /// 铲屎官中心页内容区的左右内边距（`ProfileUtilityPage` 里那对 20）。
  ///
  /// 档位条要能滑到**屏幕左右边缘**（用户口径 2026-10-15：「怎么没有滑动到页面左边
  /// 边缘，按钮就被盖住了」），所以用它把轨道往两侧各撑出这么多（见 [build]）。
  static const double _pageInset = 20;

  @override
  void didUpdateWidget(ProfileMembershipTierTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    final index = profileMembershipTierOrder.indexOf(widget.value);
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      if (position.isScrollingNotifier.value) return;
      final itemStart =
          _horizontalPadding + index * (_itemWidth + _separatorWidth);
      final target =
          (itemStart + _itemWidth / 2 - position.viewportDimension / 2).clamp(
            0.0,
            position.maxScrollExtent,
          );
      if ((position.pixels - target).abs() < 1) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        position.jumpTo(target);
      } else {
        unawaited(
          position.animateTo(
            target,
            duration: PetMotion.normal,
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 档位条**出血到屏幕左右边缘**（用户口径 2026-10-15：「怎么没有滑动到页面左边边缘，
    // 按钮就被盖住了」）：直接放在内容区里横向滚动时，轨道两端各被页面内边距（20）截断，
    // 滑到底也贴不到屏幕边缘、看着像按钮被切掉。这里用 [OverflowBox] 把轨道比内容区
    // 往两侧各撑出 [_pageInset]（自身只保留 [_horizontalPadding] 的内边距），
    // 溢出的部分由外层视口按屏幕宽度裁掉，滚动范围与几何口径都不变。
    return SizedBox(
      key: const ValueKey('profile-membership-tier-tabs'),
      height: 64,
      child: LayoutBuilder(
        builder: (context, constraints) => OverflowBox(
          maxWidth: constraints.maxWidth + _pageInset * 2,
          alignment: Alignment.center,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
            itemCount: profileMembershipTierOrder.length,
            separatorBuilder: (_, _) => const SizedBox(width: _separatorWidth),
            itemBuilder: (context, index) {
              final id = profileMembershipTierOrder[index];
              final label = profileMembershipTierLabel(id, widget.messages);
              final selected = id == widget.value;
              final current = id == widget.currentTier;
              final visual = _tierVisual(id);
              // 档位 Tab（用户口径 2026-10-16）：段面从「透明 + 下划线」改成参考图的
              // **白胶囊**——选中的那一档是白卡面 + 冷投影，未选中是压底的玻璃胶囊。
              // 用户口径 2026-10-15：「删除铲屎官中心…青铜铲屎官右上角的『当前』按钮」
              // ⇒ 胶囊右上角那枚「当前」徽章已去掉；「我在哪一档」由上方进度轴的
              // 「我的等级」高亮表达（[ProfileMembershipTierProgress]），读屏语义仍按
              // 是否当前档位播报（[tierCurrentSemantic]），信息不丢。
              return SizedBox(
                width: _itemWidth,
                height: 56,
                child: PetPressable(
                  key: ValueKey('profile-membership-tier-$id'),
                  onTap: () => widget.onChanged(id),
                  semanticLabel: current
                      ? widget.messages.tierCurrentSemantic(label)
                      : widget.messages.tierBenefitsSemantic(label),
                  borderRadius: 16,
                  child: AnimatedContainer(
                    duration: PetMotion.fast,
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: selected
                          ? PetColors.membershipCard
                          : PetColors.membershipGlass,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFFFFFFFF)
                            : const Color(0x66FFFFFF),
                      ),
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: PetColors.membershipCardShadow,
                                offset: Offset(0, 6),
                                blurRadius: 14,
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: selected
                                ? visual.accent
                                : PetColors.membershipMutedInk,
                            fontSize: PetTextSize.body,
                            height: PetTextHeight.fixed,
                            fontWeight: selected
                                ? PetTextWeight.heavy
                                : PetTextWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class ProfileMembershipTierPager extends StatefulWidget {
  const ProfileMembershipTierPager({
    super.key,
    required this.value,
    required this.onChanged,
    required this.itemBuilder,
    this.height = 345,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final Widget Function(BuildContext context, String tierId) itemBuilder;
  final double height;

  @override
  State<ProfileMembershipTierPager> createState() =>
      _ProfileMembershipTierPagerState();
}

class _ProfileMembershipTierPagerState
    extends State<ProfileMembershipTierPager> {
  late final PageController _controller;
  late int _reportedIndex;

  /// 程序化跳转（点击 Tab 触发 animate/jump）的目标页下标；
  /// 跳转途中的中间页会触发 onPageChanged，需忽略以免闪跳中间档位。
  int? _programmaticTarget;

  int get _targetIndex {
    final index = profileMembershipTierOrder.indexOf(widget.value);
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    _reportedIndex = _targetIndex;
    _controller = PageController(initialPage: _reportedIndex);
  }

  @override
  void didUpdateWidget(ProfileMembershipTierPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value || _targetIndex == _reportedIndex) {
      return;
    }
    final target = _targetIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      if (position.isScrollingNotifier.value) return;
      if (_controller.page?.round() == target) return;
      _reportedIndex = target;
      _programmaticTarget = target;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.jumpToPage(target);
        _programmaticTarget = null;
      } else {
        unawaited(
          _controller
              .animateToPage(
                target,
                duration: PetMotion.normal,
                curve: Curves.easeOutCubic,
              )
              .whenComplete(() {
                // 动画结束（到达或被打断）后恢复中间页回调同步。
                if (_programmaticTarget == target) _programmaticTarget = null;
              }),
        );
      }
    });
  }

  void _handlePageChanged(int index) {
    final target = _programmaticTarget;
    if (target != null) {
      // 程序化跳转途经的中间页不向外同步，到达目标页后清除标记。
      if (index != target) return;
      _programmaticTarget = null;
    }
    final tierId = profileMembershipTierOrder[index];
    if (index == _reportedIndex) return;
    _reportedIndex = index;
    widget.onChanged(tierId);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('profile-membership-tier-pager'),
      height: widget.height,
      child: PageView.builder(
        controller: _controller,
        itemCount: profileMembershipTierOrder.length,
        onPageChanged: _handlePageChanged,
        itemBuilder: (context, index) =>
            widget.itemBuilder(context, profileMembershipTierOrder[index]),
      ),
    );
  }
}

/// 权益卡（参考图「V5 等级 · 9 项权益」那张白卡）。
///
/// 用户口径 2026-10-16：从「暖白卡 + 菱形小标 + 两行三列网格」改成参考图的
/// **白圆角卡 + 标题（档位 · N 项权益）+ 一排描边图标（角上「专属」小标）+ 底部升级提示**。
/// 权益条目本身（4 项 / 数值 / 点击看说明 / 无障碍语义）一律不变。
class ProfileMembershipSelectedBenefits extends StatelessWidget {
  const ProfileMembershipSelectedBenefits({
    super.key,
    required this.tierId,
    required this.messages,
    required this.onBenefitTap,
    this.plan,
    this.upgradeHint,
  });

  final String tierId;
  final ProfileMessageCatalog messages;
  final ValueChanged<String> onBenefitTap;
  final OrdersMembershipPlan? plan;

  /// 底部提示文案（由页面按「当前看着的档位」算好，含下一档的具体权益；
  /// 已在最高档时是「已是最高等级」）。为空则不画这一行。
  final String? upgradeHint;

  /// 权益中文表：保持原样（key 与 [_benefitLabel] 一一对应）。
  ///
  /// 2026-10-27 起不再带 `IconData`：原来三项折扣用档位配色的字形图标，现在换成
  /// 成品贴纸（见 [_benefitArt]），「毛球补给」继续用 `FurballIcon`。
  static const _benefits = <(String, String)>[
    ('yarn', '毛球补给'),
    ('cloud', '云回看折扣'),
    ('ai', '设备AI折扣'),
    ('discount', '权益折扣'),
  ];

  /// 三格折扣的贴纸素材（2026-10-27 用户口径：「更换铲屎官中心底部的云回看折扣、
  /// ai折扣、权益折扣的图标」）；「毛球补给」不在这张表里。
  static String _benefitArt(String benefit) => switch (benefit) {
    'cloud' => PetAssets.membershipBenefitCloudIcon,
    'ai' => PetAssets.membershipBenefitAiIcon,
    _ => PetAssets.membershipBenefitDiscountIcon,
  };

  /// 权益展示名：按当前语言取，key 与 [_benefits] 一一对应。
  String _benefitLabel(String benefit) => switch (benefit) {
    'cloud' => messages.benefitCloudPlaybackDiscount,
    'ai' => messages.benefitDeviceAiDiscount,
    'discount' => messages.benefitMallDiscount,
    _ => messages.benefitFurballAllowance,
  };

  @override
  Widget build(BuildContext context) {
    final visual = _tierVisual(tierId);
    final plan = this.plan;
    final hint = upgradeHint;
    return Container(
      key: const ValueKey('profile-membership-selected-benefits'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: PetColors.membershipCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PetColors.membershipCardBorder),
        boxShadow: const [
          BoxShadow(
            color: PetColors.membershipCardShadow,
            offset: Offset(0, 12),
            blurRadius: 26,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 0),
            child: Text(
              messages.tierBenefitsTitle(
                profileMembershipTierLabel(tierId, messages),
                _benefits.length,
              ),
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: PetColors.membershipTitleInk,
                fontSize: PetTextSize.cardTitle,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
            // 4 项权益在一排里排开（与参考图的图标行同构）；每格等宽，
            // 窄屏靠标签/数值的 scaleDown 兜住，不换行也不溢出。
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _benefits.length; i++)
                  Expanded(child: _benefitCell(visual, plan, i)),
              ],
            ),
          ),
          if (hint != null) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: SizedBox(
                height: 1,
                child: ColoredBox(color: PetColors.membershipDivider),
              ),
            ),
            // 2026-11-19 用户口径（逐字）：「文案要下移，要在下面的卡片空白区域居中」
            // ——分割线仍留在权益行下方，hint 放进「分割线 → 卡底」之间的剩余空间里
            // 垂直居中。卡片在 `ProfileMembershipTierPager` 里是固定高度（240 − 40），
            // 所以这里的 Expanded 一定有界；本组件也只有那一个使用处。
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 9),
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: PetColors.membershipMutedInk,
                      // 2026-11-19 用户口径（逐字）：「提升至…那个文案有点小，起码要跟
                      // 上面的毛球补给一样」——从 micro（10）提到 caption（12），比上面
                      // 「毛球补给」标签那一档还大一档，不再比它小。
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ),
              ),
            ),
          ] else
            const SizedBox(height: 18),
        ],
      ),
    );
  }

  /// 单个权益格子：{贴纸 / 毛球素材}图标 + 名称 + 该档数值。
  ///
  /// 图标本身不再吃档位配色（三项折扣用成品贴纸、「毛球补给」用毛球素材），但数值
  /// 那行小字仍用 [visual] 的强调色，所以这个参数保留。
  Widget _benefitCell(
    ProfileMembershipTierVisual visual,
    OrdersMembershipPlan? plan,
    int index,
  ) {
    if (index >= _benefits.length) {
      return const SizedBox.shrink();
    }
    final (benefit, _) = _benefits[index];
    final label = _benefitLabel(benefit);
    final value = switch (benefit) {
      'yarn' =>
        plan == null ? '' : messages.furballsPerMonth('${plan.monthlyPoints}'),
      'cloud' =>
        plan == null
            ? ''
            : messages.cloudPlaybackDaysLabel(plan.cloudPlaybackDays),
      'ai' => plan == null ? '' : _aiLevelLabel(plan.aiLevelCode, messages),
      'discount' =>
        plan == null
            ? ''
            : _discountLabel(plan.mallDiscountBasisPoints, messages),
      _ => '',
    };
    return PetPressable(
      onTap: () => onBenefitTap(benefit),
      semanticLabel: messages.benefitHelpSemantic(label),
      borderRadius: 12,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 2026-10-27 用户口径：「更换铲屎官中心底部的云回看折扣、ai折扣、权益折扣的
            // 图标」——三项折扣的字形图标换成成品贴纸（30dp，贴纸自带留白，比原来那档
            // 27dp 略大）；「毛球补给」仍是毛球素材。
            // 更早的口径保持：删「专属」角标（2026-10-16）、去 44dp 圆形底（2026-10-27）。
            SizedBox.square(
              dimension: 44,
              child: Center(
                child: benefit == 'yarn'
                    ? const FurballIcon(size: 27)
                    : PetStickerIcon(
                        _benefitArt(benefit),
                        // 2026-10-27 用户口径（追加）：「云回看折扣的图标大一些，权益折扣
                        // 也是」——这两张画面横向、四周留白多，同尺寸看着比 AI 那枚小，
                        // 单独放大到 34dp（AI 仍 30dp）；图标位 44dp 放得下。
                        size: switch (benefit) {
                          'cloud' || 'discount' => 34,
                          _ => 30,
                        },
                      ),
              ),
            ),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: PetColors.membershipTitleInk,
                  fontSize: PetTextSize.micro,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            if (value.isNotEmpty) ...[
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: visual.accent,
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ProfileMembershipPrimaryFooter extends StatelessWidget {
  const ProfileMembershipPrimaryFooter({
    super.key,
    required this.safeBottom,
    required this.planId,
    required this.cycle,
    required this.priceMinor,
    required this.intent,
    required this.messages,
    required this.onTap,
    this.onRestore,
  });

  final double safeBottom;
  final String planId;
  final ProfileMembershipBillingCycle cycle;
  final int? priceMinor;
  final ProfileMembershipPurchaseIntent intent;
  final ProfileMessageCatalog messages;
  final VoidCallback? onTap;

  /// 「恢复购买」入口（仅 iOS App Store 内购场景传入；null 不展示，
  /// 布局与旧版一致）。
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    final visual = _tierVisual(planId);
    // 2026-11-19 用户口径（逐字）：「铲屎官中心底部的所有等级的开通按钮统一的红色带阴影的
    // 按钮」——原先按档位各给一套配色（铂金金黄 / 钻石银蓝 / 黑卡紫 / 白银钢灰，见 git 历史），
    // 切换等级时底部按钮跟着换色，同一页的「开通」读起来不像同一个动作。现在所有档位统一成
    // 品牌珊瑚主行动：渐变取共享的 `PetSolidActionFace.gradientFor(primary)`、字色
    // `PetColors.onCoral`，柔影与**其它红色主行动按钮**同一层：`PetFlatButtons.primaryShadow`
    // （offset 8 / blur 20）。2026-11-19 用户口径（逐字）：「铲屎官中心的底部的立即开通的
    // 红色按钮的阴影不对，看其他红色按钮的阴影」——页脚专用那套「向下主落影 + 四周弥散」
    // 两层太重、太散，看起来不像同一族按钮；这里换回全 App 唯一的珊瑚柔影档。
    // 几何（48 高、14 圆角、页脚高度）一点没动。
    final gradient = PetSolidActionFace.gradientFor(PetSolidActionTone.primary);
    const foreground = PetColors.onCoral;
    const buttonShadow = PetFlatButtons.primaryShadow;
    final label = switch (intent) {
      ProfileMembershipPurchaseIntent.open => messages.membershipSubscribeLabel,
      ProfileMembershipPurchaseIntent.upgrade =>
        messages.membershipUpgradeLabel,
      ProfileMembershipPurchaseIntent.next => messages.membershipQueueLabel,
    };
    // iOS 上安全区只折算一半（见 `petFooterSafeBottom`）：高度与下内距同源。
    final footerSafeBottom = petFooterSafeBottom(
      context,
      safeBottom: safeBottom,
    );
    return Container(
      key: const ValueKey('profile-membership-payment-footer'),
      // 2026-10-29 用户口径沿革：「现在按钮都没投影了好像」→「怎么导航栏都变高了」——
      // 页脚高度保持 76 / 106 不动；按钮那层珊瑚柔影（`PetFlatButtons.primaryShadow`，
      // offset 8 / blur 20）落在页脚内的 13.5dp 空间里可见，不靠加高页脚换投影空间。
      height: (onRestore == null ? 76.0 : 106.0) + footerSafeBottom,
      padding: EdgeInsets.fromLTRB(20, 11, 20, 10 + footerSafeBottom),
      decoration: BoxDecoration(
        color: const Color(0xE6FFFFFF),
        border: Border(top: BorderSide(color: visual.border)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0E0F172A),
            offset: Offset(0, -8),
            blurRadius: 22,
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = math.min(320.0, constraints.maxWidth);
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: buttonWidth,
                height: 48,
                // 2026-10-29 用户口径（逐字）：「铲屎官中心底部的按钮也要是投影那种的，
                // 不要是3d的」——撤掉 2026-10-28 的实体按键（外底座 + 4dp 厚度 + 深
                // 一档的侧面色），回到「档位渐变主面 + 一层档位色柔影」的投影档；
                // 总高仍是 48、宽度与页脚高度都不动。
                child: DecoratedBox(
                  key: const ValueKey('profile-membership-primary-pay'),
                  decoration: BoxDecoration(
                    gradient: gradient,
                    borderRadius: BorderRadius.circular(12),
                    // 与红色主行动按钮同一层珊瑚柔影（30% / offset 8 / blur 20）。
                    boxShadow: buttonShadow,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(12),
                      child: Center(
                        child: Text(
                          label,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            color: foreground,
                            fontSize: PetTextSize.body,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (onRestore != null) ...[
                const SizedBox(height: 2),
                TextButton(
                  key: const ValueKey('profile-membership-restore'),
                  onPressed: onRestore,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(44, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    messages.restorePurchasesLabel,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: visual.accent,
                      fontSize: PetTextSize.caption,
                      fontWeight: PetTextWeight.medium,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class ProfileMembershipPackageSelection extends ConsumerStatefulWidget {
  const ProfileMembershipPackageSelection({
    super.key,
    required this.planId,
    required this.plans,
    required this.cycle,
    required this.safeTop,
    required this.safeBottom,
    required this.onCycleChanged,
    required this.onPay,
    required this.onBack,
    required this.onTerms,
    this.appleStore = false,
    this.applePriceById = const <String, String>{},
    this.showWalletPayments = true,
    this.messages = const ProfileMessageCatalog.chinese(),
  });

  final String planId;
  final List<OrdersMembershipPlan> plans;
  final ProfileMembershipBillingCycle cycle;
  final double safeTop;
  final double safeBottom;
  final ValueChanged<ProfileMembershipBillingCycle> onCycleChanged;
  final void Function(String method) onPay;
  final VoidCallback onBack;
  final VoidCallback onTerms;

  /// iOS App Store 内购模式：价格展示与支付按钮均按 StoreKit 处理。
  final bool appleStore;

  /// StoreKit 商品 ID → displayPrice 映射（仅 [appleStore] 时消费）。
  final Map<String, String> applePriceById;

  /// 是否展示微信/支付宝入口；iOS 传 false 时仅保留 Subscribe。
  final bool showWalletPayments;

  /// 「我的」页文案目录；默认中文，未接入语言的调用方行为不变。
  final ProfileMessageCatalog messages;

  @override
  ConsumerState<ProfileMembershipPackageSelection> createState() =>
      _ProfileMembershipPackageSelectionState();
}

class _ProfileMembershipPackageSelectionState
    extends ConsumerState<ProfileMembershipPackageSelection> {
  bool _agreed = false;

  /// 支付埋点：面板曝光与选渠道（会员购买业务流 `order_member`）。
  PaymentAnalytics get _analytics => PaymentAnalytics(
    ref.read(analyticsClientProvider),
    businessFlowId: AnalyticsFlowId.orderMember,
  );

  @override
  void initState() {
    super.initState();
    // 漏斗第 1 段：「选择套餐 + 支付方式」面板曝光，一次面板生命周期只发一次。
    _analytics.funnelView(entry: 'member_sheet');
  }

  OrdersMembershipPlan? _planForCycle(ProfileMembershipBillingCycle cycle) {
    final tier = switch (widget.planId) {
      'gold' => OrdersMembershipTier.gold,
      'platinum' => OrdersMembershipTier.platinum,
      'diamond' => OrdersMembershipTier.diamond,
      _ => OrdersMembershipTier.premium,
    };
    final period = switch (cycle) {
      ProfileMembershipBillingCycle.month => OrdersMembershipPeriod.month,
      ProfileMembershipBillingCycle.quarter => OrdersMembershipPeriod.quarter,
      ProfileMembershipBillingCycle.year => OrdersMembershipPeriod.year,
    };
    for (final plan in widget.plans) {
      if (plan.tier == tier && plan.period == period) return plan;
    }
    return null;
  }

  /// 真正发起支付：先记漏斗「选定渠道」（此时尚未下单），再交给页面下单。
  ///
  /// [method] 是 `wechat` / `alipay` / `apple`，与 `OrdersPaymentMethod.name` 同值。
  void _confirmPay(String method) {
    _analytics.funnelChannelSelected(method);
    widget.onPay(method);
  }

  Future<void> _handlePay(String method) async {
    if (_agreed) {
      _confirmPay(method);
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AgreementPromptDialog(
        dialogKey: const ValueKey('profile-membership-agreement-prompt'),
        // 2026-10-27 用户口径：「请先同意会员协议的弹窗也换为使用这个」——弹窗整张卡
        // 换成萌宠探头奶油卡素材（猫狗趴在上沿），文案与两枚按钮的位置沿用
        // `AgreementPromptDialog` 现有的「标题 → 正文 → 按钮」摆法。
        artAsset: PetAssets.membershipAgreementCardArt,
        artOpaqueBottom: 0.9375,
        // 2026-10-27 用户口径：「有点太小了，然后里面的文案尺寸太大」——卡宽 360 → 420，
        // 标题 20 → 16、正文 14 → 12、按钮 16 → 12，卡片变大而文字收一档。
        artMaxWidth: 420,
        titleFontSize: PetType.body,
        bodyFontSize: PetType.caption,
        actionFontSize: PetType.caption,
        title: widget.messages.agreeMembershipTitle,
        body: widget.messages.membershipAgreementBody,
        cancelLabel: widget.messages.cancelLabel,
        confirmLabel: widget.messages.agreeAndPayLabel,
        confirmKey: const ValueKey('profile-membership-agreement-accept'),
        // 2026-10-27 用户口径：「弹窗里面协议模块应该是红色的，可以点击进入协议页面，
        // 然后返回还是展示弹窗」——传了 `onTapDocument`，正文里的《煤球宠物会员协议》
        // 就会走链接样式（珊瑚红 + 下划线）并可点；
        // 点开后**盖一层新路由**（不是关掉弹窗），返回时弹窗原样还在。
        // 2026-10-27 用户口径：「不需要下划线」——链接只留珊瑚红与加粗，不画下划线。
        linkUnderline: false,
        onTapDocument: (_) {
          // 2026-11-23：「会员协议」改调线上 H5（与 `profile_page.dart` 同一入口），
          // 仍是在 App 内 WebView 盖一层新路由，返回后弹窗原样还在。
          unawaited(
            openMembershipAgreementH5(
              context,
              title: widget.messages.membershipTermsTitle,
              language: widget.messages.language,
            ),
          );
        },
      ),
    );
    if (accepted == true && mounted) {
      setState(() => _agreed = true);
      _confirmPay(method);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    // 2026-10-27 用户口径：「你选择套餐是套餐颜色呢，很奇怪，你就是统一一下，没选中，
    // 金额就是灰色，选中就是红色，然后选中效果也是红色」——这一页不再按铲屎官档位
    // 取色（原来青铜/白银/黄金各一套），统一成品牌珊瑚。
    // 2026-11-23 方案 A：选中 = 1.5dp 珊瑚实边 + 极淡暖粉面；金额文字不再随选中
    // 换色（与未选中同为纯黑）。周期卡片按服务端套餐目录（plans）动态渲染：
    // 目录未下发的周期（如季卡停售）不展示卡片，避免出现无价格/无毛球数值的空卡片。
    final availableCycles = ProfileMembershipBillingCycle.values
        .where((cycle) => _planForCycle(cycle) != null)
        .toList(growable: false);
    return ProfileMembershipFullPage(
      key: const ValueKey('profile-membership-package'),
      // 2026-11-23 用户口径（逐字）：「标题要改一下，就是选择套餐」。
      title: messages.choosePlanTitle,
      safeTop: widget.safeTop,
      utilityHeader: true,
      onBack: widget.onBack,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Column(
                children: availableCycles
                    .map((cycle) {
                      final plan = _planForCycle(cycle);
                      final selected = cycle == widget.cycle;
                      final periodLabel = messages.cycleMonthsLabel(
                        _cycleMonths(cycle),
                      );
                      final amount = _membershipAmountLabel(
                        plan,
                        appleStore: widget.appleStore,
                        applePriceById: widget.applePriceById,
                      );
                      final points = plan == null
                          ? 0
                          : plan.monthlyPoints * _cycleMonths(cycle);
                      final unit = _cycleUnitLabel(cycle, messages);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SizedBox(
                          height: 86,
                          child: PetPressable(
                            key: ValueKey(
                              'profile-membership-package-${cycle.name}',
                            ),
                            onTap: () => widget.onCycleChanged(cycle),
                            semanticLabel: messages.chooseCycleSemantic(
                              _cycleLabel(cycle, messages),
                            ),
                            borderRadius: 18,
                            child: AnimatedContainer(
                              duration: PetMotion.fast,
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                              ),
                              decoration: BoxDecoration(
                                // 2026-11-23 用户口径（逐字）：「铲屎官中心，点击立即开通
                                // 进入的页面的套餐卡片选中样式……就是在白色卡片的基础上增加
                                // 红色的框选描边呀」——选中态不再叠那层 8% 珊瑚水洗底，
                                // 两种状态都是同一块白，选中只靠珊瑚描边表达（与增购毛球
                                // 档位卡 `ProfileTopUpOption` 同一口径：白底 + 1.6dp 红框）。
                                color: const Color(0xEFFFFFFF),
                                border: Border.all(
                                  color: selected
                                      ? PetColors.coral
                                      : const Color(0xFFE5E7EB),
                                  width: selected ? 1.6 : 1,
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // 2026-11-23 用户口径（逐字）：「删除所有这个套餐
                                        // 的月卡、年卡标题，就留剩下的」——卡片左上那一行
                                        // 「月卡 / 季卡 / 年卡」标题整行下线，只留周期说明
                                        // （连续包月…）、毛球数与金额；`_cycleLabel` 在
                                        // 页脚 / 订单摘要等处仍在用，保留。
                                        // 2026-11-23 用户口径（逐字）：「名称放大一些，
                                        // 名称下面的文案怎么这么小，还是绿色的」——
                                        // 名称（周期说明）12.5 → **16**；下面那行毛球数
                                        // 10 → **13**，颜色从偏绿的 `textTertiary`
                                        // （#8C9D93）换成暖棕墨 `creamPointsChipInk`
                                        // （#6C554A，白底约 6.8:1）。
                                        Text(
                                          periodLabel,
                                          textScaler: TextScaler.noScaling,
                                          style: const TextStyle(
                                            color: PetColors.text,
                                            fontSize: PetTextSize.bodyLarge,
                                            fontWeight: PetTextWeight.heavy,
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          messages.pointsPerCycle(
                                            '$points',
                                            unit,
                                          ),
                                          textScaler: TextScaler.noScaling,
                                          style: const TextStyle(
                                            color: PetColors.creamPointsChipInk,
                                            fontSize: PetTextSize.label,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    amount,
                                    textScaler: TextScaler.noScaling,
                                    style: const TextStyle(
                                      // 方案 A：选中只改「面 + 边」，金额文字保持
                                      // 未选中态同一档纯黑，不再随选中换墨色。
                                      color: Colors.black,
                                      fontSize: PetTextSize.pageTitle,
                                      fontWeight: PetTextWeight.heavy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
            ),
          ),
          _MembershipPackageFooter(
            safeBottom: widget.safeBottom,
            planId: widget.planId,
            cycle: widget.cycle,
            plans: widget.plans,
            agreed: _agreed,
            messages: messages,
            onAgreed: (value) => setState(() => _agreed = value),
            appleStore: widget.appleStore,
            applePriceById: widget.applePriceById,
            showWalletPayments: widget.showWalletPayments,
            // 非 iOS 展示微信/支付宝并排；Apple 模式在下方追加 Subscribe。
            onWechat: widget.showWalletPayments
                ? () => _handlePay('wechat')
                : null,
            onAlipay: widget.showWalletPayments
                ? () => _handlePay('alipay')
                : null,
            onApple: widget.appleStore ? () => _handlePay('apple') : null,
            onTerms: widget.onTerms,
          ),
        ],
      ),
    );
  }
}

class _MembershipPackageFooter extends StatelessWidget {
  const _MembershipPackageFooter({
    required this.safeBottom,
    required this.planId,
    required this.cycle,
    required this.plans,
    required this.agreed,
    required this.messages,
    required this.onAgreed,
    required this.onWechat,
    required this.onAlipay,
    required this.onTerms,
    this.appleStore = false,
    this.applePriceById = const <String, String>{},
    this.onApple,
    this.showWalletPayments = true,
  });

  final double safeBottom;
  final String planId;
  final ProfileMembershipBillingCycle cycle;
  final List<OrdersMembershipPlan> plans;
  final bool agreed;
  final ProfileMessageCatalog messages;
  final ValueChanged<bool> onAgreed;

  /// 微信支付回调；[showWalletPayments] 为 true 时与 [onAlipay] 同一行并排展示。
  final VoidCallback? onWechat;

  /// 支付宝回调；[showWalletPayments] 为 true 时与 [onWechat] 同一行并排展示。
  final VoidCallback? onAlipay;
  final VoidCallback onTerms;

  /// Apple 模式开关：为 true 时渲染 App Store 直付按钮并按 StoreKit 展示价计价
  /// （[onApple] 必须传入）；仍有微信/支付宝行时追加在其下方。
  final bool appleStore;
  final Map<String, String> applePriceById;

  /// App Store 内购回调：仅 [appleStore] 模式传入；当前周期套餐没有 appleProductId 时
  /// 按钮禁用。
  final VoidCallback? onApple;
  final bool showWalletPayments;

  @override
  Widget build(BuildContext context) {
    final plan = _planForCycle(planId: planId, cycle: cycle, plans: plans);
    final amount = _membershipAmountLabel(
      plan,
      appleStore: appleStore,
      applePriceById: applePriceById,
    );
    // App Store 模式下当前周期的套餐没有 appleProductId 时不可购买（禁用）。
    final appleEnabled = appleStore && plan?.appleProductId != null;
    // iOS 上安全区只折算一半（见 `petFooterSafeBottom`）。
    final footerSafeBottom = petFooterSafeBottom(
      context,
      safeBottom: safeBottom,
    );
    return Container(
      key: const ValueKey('profile-membership-package-footer'),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + footerSafeBottom),
      decoration: const BoxDecoration(
        color: Color(0xFAFFFCF9),
        border: Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0E0F172A),
            offset: Offset(0, -8),
            blurRadius: 22,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // 2026-11-23 用户口径（逐字）：「底部微信支付和支付宝支付的按钮要宽一点，
              // 宽度一样哦」——左右两栏原来各占一半（每枚渠道按钮只有约 83dp），
              // 现在应付金额那栏按 1 : 2 让位给支付区：金额栏约 117dp、支付区约 233dp，
              // 两枚按钮各自等分（约 112dp，比原来宽 35%），且始终严格等宽。
              Expanded(
                flex: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.amountDueLabel,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF4B5563),
                        fontSize: PetTextSize.caption,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      amount,
                      textScaler: TextScaler.noScaling,
                      // 2026-10-27 用户口径：「你的应付金额也要是红色呀」——页脚这枚
                      // 应付金额原来取的是铲屎官档位色（青铜 / 白银各一套），
                      // 现在与套餐行的选中态统一成品牌珊瑚红。
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.pageTitle,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showWalletPayments)
                      // 微信支付与支付宝同一行左右并排。
                      Row(
                        children: [
                          Expanded(
                            child: ProfileMembershipDirectPaymentButton(
                              key: const ValueKey(
                                'profile-membership-package-pay-wechat',
                              ),
                              method: 'wechat',
                              messages: messages,
                              onTap: onWechat,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ProfileMembershipDirectPaymentButton(
                              key: const ValueKey(
                                'profile-membership-package-pay-alipay',
                              ),
                              method: 'alipay',
                              messages: messages,
                              onTap: onAlipay,
                            ),
                          ),
                        ],
                      ),
                    if (appleStore) ...[
                      if (showWalletPayments) const SizedBox(height: 6),
                      // Apple 模式在微信/支付宝并排行的下一行追加 App Store
                      // 直付按钮：当前周期套餐没有 appleProductId 时禁用，避免出现
                      // “只能 Apple 付但档位未上架”的不可购买态。
                      ProfileMembershipDirectPaymentButton(
                        key: const ValueKey(
                          'profile-membership-package-pay-apple',
                        ),
                        method: 'apple',
                        messages: messages,
                        onTap: appleEnabled ? onApple : null,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          // 2026-11-23 用户口径（逐字）：「把底部导航栏，我已阅读那一行上面的所有部分
          // 整体下移一点点」——页脚整体贴底，勾选行被底部内衬锚住，「上面那块」
          // （应付金额 + 支付按钮）要往下就把它与勾选行之间的间距收窄：11 → 5dp，
          // 整块下移 6dp，勾选行位置不动（页脚随之矮 6dp，可多露出一点列表）。
          const SizedBox(height: 5),
          PaymentAgreementRow(
            agreed: agreed,
            onAgreed: onAgreed,
            onTerms: onTerms,
            rowKey: const ValueKey('profile-membership-package-agree'),
            termsKey: const ValueKey('profile-membership-package-terms'),
          ),
        ],
      ),
    );
  }
}

/// 会员套餐应付金额展示：App Store 模式下优先 StoreKit displayPrice，
/// 未拉取到/无 appleProductId 时回退目录价（与套餐卡的展示口径一致）。
String _membershipAmountLabel(
  OrdersMembershipPlan? plan, {
  required bool appleStore,
  required Map<String, String> applePriceById,
}) {
  if (plan == null) return '--';
  if (appleStore) {
    final productId = plan.appleProductId;
    final store = productId == null ? null : applePriceById[productId];
    if (store != null && store.isNotEmpty) return store;
  }
  return formatProfilePriceMinor(plan.priceMinor);
}

OrdersMembershipPlan? _planForCycle({
  required String planId,
  required ProfileMembershipBillingCycle cycle,
  required List<OrdersMembershipPlan> plans,
}) {
  final tier = switch (planId) {
    'gold' => OrdersMembershipTier.gold,
    'platinum' => OrdersMembershipTier.platinum,
    'diamond' => OrdersMembershipTier.diamond,
    _ => OrdersMembershipTier.premium,
  };
  final period = switch (cycle) {
    ProfileMembershipBillingCycle.month => OrdersMembershipPeriod.month,
    ProfileMembershipBillingCycle.quarter => OrdersMembershipPeriod.quarter,
    ProfileMembershipBillingCycle.year => OrdersMembershipPeriod.year,
  };
  for (final plan in plans) {
    if (plan.tier == tier && plan.period == period) return plan;
  }
  return null;
}

class ProfileMembershipPaymentFooter extends StatelessWidget {
  const ProfileMembershipPaymentFooter({
    super.key,
    required this.safeBottom,
    required this.planId,
    required this.cycle,
    required this.priceMinor,
    required this.intent,
    required this.messages,
    required this.onWechat,
  });

  final double safeBottom;
  final String planId;
  final ProfileMembershipBillingCycle cycle;
  final int? priceMinor;
  final ProfileMembershipPurchaseIntent intent;
  final ProfileMessageCatalog messages;
  final VoidCallback? onWechat;

  @override
  Widget build(BuildContext context) {
    final price = priceMinor;
    final cycleLabel = _cycleLabel(cycle, messages);
    final actionCopy = switch (intent) {
      ProfileMembershipPurchaseIntent.open => messages.selectedPlanLabel(
        _planName(planId, messages),
      ),
      ProfileMembershipPurchaseIntent.upgrade => messages.selectedPlanLabel(
        _planName(planId, messages),
      ),
      ProfileMembershipPurchaseIntent.next => messages.selectedPlanLabel(
        _planName(planId, messages),
      ),
    };
    // iOS 上安全区只折算一半（见 `petFooterSafeBottom`）；当前无生产调用方，
    // 仍按统一口径收口，避免以后接入时又长出一条 iOS 专属白带。
    final footerSafeBottom = petFooterSafeBottom(
      context,
      safeBottom: safeBottom,
    );
    return Container(
      key: const ValueKey('profile-membership-payment-footer'),
      height: 76 + footerSafeBottom,
      decoration: const BoxDecoration(
        color: Color(0xFAFFFCF9),
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0E0F172A),
            offset: Offset(0, -8),
            blurRadius: 22,
          ),
        ],
      ),
      child: CustomPaint(
        foregroundPainter: const ProfileMembershipFooterTopBorderPainter(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 10.5, 20, 9.5 + footerSafeBottom),
          child: Row(
            children: [
              SizedBox(
                width: 112,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      actionCopy,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF4B5563),
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      price == null
                          ? '-- $cycleLabel'
                          : '${formatProfilePriceMinor(price)} $cycleLabel',
                      maxLines: 1,
                      softWrap: false,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF3D302A),
                        fontSize: PetTextSize.cardTitle,
                        height: PetTextHeight.body,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: ProfileMembershipDirectPaymentButton(
                        key: const ValueKey('profile-pay-wechat'),
                        method: 'wechat',
                        messages: messages,
                        onTap: onWechat,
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

/// 会员中心支付渠道按钮（微信 / 支付宝 / App Store）。
///
/// 点击动效与其它支付按钮**同一份实现**（用户口径 2026-11-02：所有支付按钮改成
/// 「按下往下压」，不要 Material `FilledButton` 那层点一下白闪的 overlay）：
/// 几何（44 高 / 圆角 13）、实色平底与禁用变淡都交给 [PetPaymentButtonFace]，
/// 本类只决定渠道色与渠道图标（AGENTS §56/§58：同一结构只留一份）。
class ProfileMembershipDirectPaymentButton extends StatelessWidget {
  const ProfileMembershipDirectPaymentButton({
    required this.method,
    required this.messages,
    required this.onTap,
    super.key,
  });

  final String method;
  final ProfileMessageCatalog messages;
  final VoidCallback? onTap;

  /// 可见高度：沿用会员中心页脚既有值（14dp 小于设备云服务的 46）。
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final wechat = method == 'wechat';
    final apple = method == 'apple';
    return PetPaymentButtonFace(
      label: apple
          ? messages.applePayLabel
          : wechat
          ? messages.wechatPayLabel
          : messages.alipayLabel,
      color: apple
          ? PetPaymentBrand.apple
          : wechat
          ? PetPaymentBrand.wechat
          : PetPaymentBrand.alipay,
      height: height,
      onTap: onTap,
      disabled: onTap == null,
      // 2026-10-27 用户口径：「选择套餐页面底部的微信支付，微信支付文案都没显示完整」
      // ——会员中心页脚是微信 / 支付宝**各占一半宽**并排（单枚约 84dp），默认的
      // 6/18/5 几何刚好把「微信支付」四个字挤到截断。这里收紧左右内距与图文间距，
      // 图标 18 → 16：4×2 + 16 + 4 + 48 ≈ 76dp，四个字完整放下。
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      iconGap: 4,
      child: SizedBox.square(
        dimension: 16,
        child: CustomPaint(
          painter: apple
              ? const ApplePayPainter()
              : wechat
              ? const WechatPayPainter()
              : const AlipayPayPainter(),
        ),
      ),
    );
  }
}

class ProfileMembershipPaymentResult extends StatelessWidget {
  const ProfileMembershipPaymentResult({
    super.key,
    required this.purchase,
    required this.safeTop,
    required this.safeBottom,
    required this.messages,
    required this.onBack,
  });

  final ProfileMembershipPurchase purchase;
  final double safeTop;
  final double safeBottom;
  final ProfileMessageCatalog messages;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final queued = purchase.intent == ProfileMembershipPurchaseIntent.next;
    final planName = _planName(purchase.planId, messages);
    final rows = <(String, String)>[
      (
        messages.planFieldLabel,
        '$planName · ${_cycleLabel(purchase.cycle, messages)}',
      ),
      (messages.paymentAmountLabel, purchase.amountLabel),
      (messages.paymentMethodFieldLabel, purchase.methodLabel(messages)),
      (
        messages.orderedAtLabel,
        _formatMembershipTime(purchase.orderedAt, messages),
      ),
      if (queued)
        (
          messages.queueOrderFieldLabel,
          messages.queueOrderValue(
            purchase.queuePosition,
            _formatMembershipTime(purchase.effectiveAt, messages),
          ),
        ),
      (
        messages.effectiveAtFieldLabel,
        queued
            ? _formatMembershipTime(purchase.effectiveAt, messages)
            : messages.effectiveImmediatelyLabel,
      ),
      (
        messages.planValidityFieldLabel,
        messages.validUntilValue(
          _formatMembershipDate(purchase.expiryAt, messages),
        ),
      ),
    ];
    return ProfileMembershipFullPage(
      key: const ValueKey('profile-membership-payment-result'),
      title: messages.paymentResultTitle,
      safeTop: safeTop,
      utilityHeader: true,
      onBack: onBack,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                children: [
                  const PaymentSuccessMark(),
                  const SizedBox(height: 18),
                  Text(
                    _membershipSuccessLabel(purchase.intent, messages),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: PetTextSize.page,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    queued
                        ? messages.queuedPlanNotice(
                            planName,
                            purchase.queuePosition,
                          )
                        : messages.planActivatedNotice(planName),
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xFF4B5563),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ProfileMembershipPlanPreview(
                    purchase: purchase,
                    messages: messages,
                  ),
                  const SizedBox(height: 8),
                  ProfileMembershipDetails(rows: rows, dense: true),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + safeBottom),
            child: SizedBox(
              key: const ValueKey('profile-membership-result-back'),
              width: double.infinity,
              height: 48,
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
              // 2026-10-15）：可见高度 48、字号 14 / w800、`TextScaler.noScaling`
              // 与点击行为一行未动，圆角由 14 统一到 `PetRadius.control`(16)。
              // 原来那颗 M3 `FilledButton` 不带按压缩放，反馈沿用
              // [PetPressFeedback.none]。
              child: PetPrimaryActionButton(
                label: messages.backToMembershipLabel,
                onTap: onBack,
                height: 48,
                fontSize: PetTextSize.body,
                feedback: PetPressFeedback.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMembershipPaymentPending extends StatelessWidget {
  const ProfileMembershipPaymentPending({
    super.key,
    required this.purchase,
    required this.safeTop,
    required this.safeBottom,
    required this.checking,
    required this.messages,
    required this.onRefresh,
    required this.onBack,
    this.timedOut = false,
  });

  final ProfileMembershipPurchase purchase;
  final double safeTop;
  final double safeBottom;
  final bool checking;

  /// 待确认轮询跑满上限仍未认领到排期：不再转圈，改成「未等到支付结果」并保留
  /// 「刷新结果 / 返回会员中心」两个出口。
  final bool timedOut;
  final ProfileMessageCatalog messages;
  final VoidCallback onRefresh;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      (
        messages.planFieldLabel,
        '${_planName(purchase.planId, messages)} · ${_cycleLabel(purchase.cycle, messages)}',
      ),
      (messages.paymentAmountLabel, purchase.amountLabel),
      (messages.paymentMethodFieldLabel, purchase.methodLabel(messages)),
      if (purchase.orderId != null)
        (messages.orderNoRowLabel, purchase.orderId!),
    ];
    return ProfileMembershipFullPage(
      key: const ValueKey('profile-membership-payment-pending'),
      title: messages.paymentResultTitle,
      safeTop: safeTop,
      onBack: onBack,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 30, 20, 26 + safeBottom),
        child: Column(
          children: [
            // 超时态不再转圈：轮询已经停了，继续转圈会让用户以为还在实时确认。
            if (!timedOut) ...[
              const SizedBox.square(
                dimension: 66,
                child: CircularProgressIndicator(
                  color: Color(0xFF4397F7),
                  strokeWidth: 5,
                  strokeCap: StrokeCap.round,
                ),
              ),
              const SizedBox(height: 18),
            ] else
              const SizedBox(height: 6),
            Text(
              timedOut
                  ? messages.paymentTimeoutTitle
                  : messages.paymentConfirmingTitle,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                fontSize: PetTextSize.page,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              timedOut
                  ? messages.paymentTimeoutCopy
                  : messages.paymentPendingBenefitsCopy,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Color(0xFF4B5563),
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
              ),
            ),
            const SizedBox(height: 22),
            ProfileMembershipDetails(rows: rows),
            const SizedBox(height: 18),
            SizedBox(
              key: const ValueKey('profile-membership-pending-refresh'),
              width: double.infinity,
              height: 48,
              // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，用户口径
              // 2026-10-15）：可见高度 48、字号 14 / w800、`TextScaler.noScaling`
              // 与点击行为一行未动，圆角由 14 统一到 `PetRadius.control`(16)。
              // 查询中原来就是 M3 的置灰不可点，换成共享按钮的禁用口径（米白平底 +
              // 次要字色，见 §38）。原来那颗 M3 `FilledButton` 不带按压缩放，反馈
              // 沿用 [PetPressFeedback.none]。
              child: PetPrimaryActionButton(
                label: checking
                    ? messages.refreshingResultLabel
                    : messages.refreshResultLabel,
                onTap: checking ? null : onRefresh,
                height: 48,
                fontSize: PetTextSize.body,
                feedback: PetPressFeedback.none,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('profile-membership-pending-back'),
              onPressed: onBack,
              child: Text(
                messages.backToMembershipLabel,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontSize: PetTextSize.body,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileMembershipManagement extends StatelessWidget {
  const ProfileMembershipManagement({
    super.key,
    required this.membership,
    required this.plans,
    required this.safeTop,
    required this.safeBottom,
    required this.messages,
    required this.onBack,
    required this.onUpgrade,
  });

  final ProfileMembershipEntitlement? membership;
  final List<OrdersMembershipPlan> plans;
  final double safeTop;
  final double safeBottom;
  final ProfileMessageCatalog messages;
  final VoidCallback onBack;
  final void Function(String planId, ProfileMembershipBillingCycle cycle)
  onUpgrade;

  @override
  Widget build(BuildContext context) {
    final membership = this.membership;
    final freePlan = _planForTierCycle(
      'gold',
      ProfileMembershipBillingCycle.month,
    );
    if (membership == null) {
      return ProfileMembershipFullPage(
        key: const ValueKey('profile-membership-management'),
        title: messages.managementTitle,
        compactTitle: true,
        safeTop: safeTop,
        onBack: onBack,
        background: const ProfileMembershipBackgroundPattern(tierId: 'free'),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 26 + safeBottom),
          child: ProfileMembershipFreeRecommendation(
            plan: freePlan,
            messages: messages,
            onUpgrade: () =>
                onUpgrade('gold', ProfileMembershipBillingCycle.month),
          ),
        ),
      );
    }
    ProfileMembershipPurchase? highestQueued;
    for (final queued in membership.queue) {
      if (highestQueued == null ||
          _planRank(queued.planId) > _planRank(highestQueued.planId)) {
        highestQueued = queued;
      }
    }
    final basePlan =
        highestQueued != null &&
            _planRank(highestQueued.planId) > _planRank(membership.planId)
        ? highestQueued.planId
        : membership.planId;
    final baseCycle = highestQueued != null && basePlan == highestQueued.planId
        ? highestQueued.cycle
        : membership.cycle;
    const planIds = ['gold', 'platinum', 'diamond', 'black'];
    final nextIndex = _planRank(basePlan) + 1;
    final upgradePlan = nextIndex < planIds.length ? planIds[nextIndex] : null;
    final currentPlan = _planForTierCycle(basePlan, baseCycle);
    final upgradePlanModel = upgradePlan == null
        ? null
        : _planForTierCycle(upgradePlan, baseCycle);
    final hasUpgrade =
        upgradePlan != null && upgradePlanModel != null && currentPlan != null;
    final queue = membership.queue;
    final hasContent = hasUpgrade || queue.isNotEmpty;
    final Widget body = hasContent
        ? SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 26 + safeBottom),
            child: Column(
              children: [
                if (hasUpgrade)
                  ProfileMembershipUpgradeOffer(
                    currentPlanId: basePlan,
                    currentPlan: currentPlan,
                    upgradePlanId: upgradePlan,
                    upgradePlan: upgradePlanModel,
                    cycle: baseCycle,
                    messages: messages,
                    onUpgrade: () => onUpgrade(upgradePlan, baseCycle),
                  ),
                if (queue.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _ProfileMembershipQueueHeader(
                    count: queue.length,
                    visual: _tierVisual(membership.planId),
                    messages: messages,
                  ),
                  const SizedBox(height: 10),
                  for (var index = 0; index < queue.length; index++) ...[
                    if (index > 0) const SizedBox(height: 16),
                    ProfileMembershipQueuedPlanCard(
                      purchase: queue[index],
                      position: index + 1,
                      messages: messages,
                    ),
                  ],
                ],
              ],
            ),
          )
        : ProfileMembershipManagementEmpty(
            safeBottom: safeBottom,
            messages: messages,
          );

    return ProfileMembershipFullPage(
      key: const ValueKey('profile-membership-management'),
      title: messages.managementTitle,
      compactTitle: true,
      safeTop: safeTop,
      onBack: onBack,
      background: ProfileMembershipBackgroundPattern(tierId: membership.planId),
      child: body,
    );
  }

  OrdersMembershipPlan? _planForTierCycle(
    String id,
    ProfileMembershipBillingCycle cycle,
  ) {
    final tier = switch (id) {
      'gold' => OrdersMembershipTier.gold,
      'platinum' => OrdersMembershipTier.platinum,
      'diamond' => OrdersMembershipTier.diamond,
      _ => OrdersMembershipTier.premium,
    };
    final period = _periodFromBillingCycle(cycle);
    for (final plan in plans) {
      if (plan.tier == tier && plan.period == period) return plan;
    }
    return null;
  }
}

class _ProfileMembershipQueueHeader extends StatelessWidget {
  const _ProfileMembershipQueueHeader({
    required this.count,
    required this.visual,
    required this.messages,
  });

  final int count;
  final ProfileMembershipTierVisual visual;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              messages.queuedPlansTitle,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: visual.text,
                fontSize: PetTextSize.section,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0x8AFFFFFF),
              border: Border.all(color: visual.border),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              messages.countUnitLabel(count),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: visual.accent,
                fontSize: PetTextSize.micro,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMembershipManagementEmpty extends StatelessWidget {
  const ProfileMembershipManagementEmpty({
    super.key,
    required this.safeBottom,
    required this.messages,
  });

  final double safeBottom;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 18, 24, 76 + safeBottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, constraints.maxHeight - 18),
            ),
            child: Center(
              child: Column(
                key: const ValueKey('profile-membership-empty'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 会员空态也挂**会动**的标准毛球（原来是 `ButlerPainter(progress: 0)`
                  // 的静态脸，与「帮助与反馈」等页面不一致）。
                  const MaoqiuButlerOrb(
                    size: 122,
                    animationKeyPrefix: 'profile-membership-orb',
                  ),
                  const SizedBox(height: 18),
                  Text(
                    messages.noQueuedPlansLabel,
                    textScaler: TextScaler.noScaling,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF4F433D),
                      fontSize: PetTextSize.pageTitle,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 270),
                    child: Text(
                      messages.highestTierHint,
                      textScaler: TextScaler.noScaling,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF4B5563),
                        fontSize: PetTextSize.label,
                        height: PetTextHeight.body,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ProfileMembershipFreeRecommendation extends StatelessWidget {
  const ProfileMembershipFreeRecommendation({
    super.key,
    required this.plan,
    required this.messages,
    required this.onUpgrade,
  });

  final OrdersMembershipPlan? plan;
  final ProfileMessageCatalog messages;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final plan = this.plan;
    final visual = _tierVisual('gold');
    return Container(
      key: const ValueKey('profile-membership-free-recommendation'),
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: visual.border),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: .14),
            offset: const Offset(0, 12),
            blurRadius: 24,
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: visual.innerBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: ProfileMembershipSurfacePainter(
                  planId: 'gold',
                  visual: visual,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: visual.chip,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      messages.recommendedPlanTitle,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: visual.accent,
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  Text(
                    messages.tierSilverLabel,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: visual.text,
                      fontSize: PetTextSize.pageTitle,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    messages.freePlanIntro,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: visual.muted,
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: visual.accent.withValues(alpha: .16),
                        ),
                        bottom: BorderSide(
                          color: visual.accent.withValues(alpha: .16),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        for (var index = 0; index < 3; index++) ...[
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  [
                                    plan == null
                                        ? '--'
                                        : '${plan.monthlyPoints}',
                                    plan == null
                                        ? '--'
                                        : messages.daysLabel(
                                            plan.cloudPlaybackDays,
                                          ),
                                    plan == null
                                        ? '--'
                                        : _aiUpgradeLabel(
                                            plan.aiLevelCode,
                                            messages,
                                          ),
                                  ][index],
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: visual.accent,
                                    fontSize: PetTextSize.cardTitle,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    messages.perkFurballsPerMonth,
                                    messages.perkCloudPlayback,
                                    messages.perkDeviceFeatures,
                                  ][index],
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: visual.muted,
                                    fontSize: PetTextSize.micro,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (index < 2)
                            Container(
                              width: 1,
                              height: 34,
                              color: visual.accent.withValues(alpha: .14),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.only(top: 13),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: visual.accent.withValues(alpha: .16),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  messages.subscriptionsFromMonthLabel,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: visual.muted,
                                    fontSize: PetTextSize.caption,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  plan == null
                                      ? '--'
                                      : formatProfilePriceMinor(
                                          plan.priceMinor,
                                        ),
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: visual.text,
                                    fontSize: PetTextSize.pageTitle,
                                    height: PetTextHeight.fixed,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 148),
                          child: SizedBox(
                            height: 48,
                            child: FilledButton(
                              key: const ValueKey(
                                'profile-membership-free-upgrade',
                              ),
                              onPressed: onUpgrade,
                              style: FilledButton.styleFrom(
                                backgroundColor: visual.accent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                              child: Text(
                                messages.viewPlansLabel,
                                textScaler: TextScaler.noScaling,
                                style: const TextStyle(
                                  fontSize: PetTextSize.label,
                                  fontWeight: PetTextWeight.heavy,
                                ),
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
          ],
        ),
      ),
    );
  }
}

class ProfileMembershipFullPage extends StatelessWidget {
  const ProfileMembershipFullPage({
    required this.title,
    required this.safeTop,
    required this.onBack,
    required this.child,
    this.compactTitle = false,
    this.utilityHeader = false,
    this.background,
    super.key,
  });

  final String title;
  final double safeTop;
  final VoidCallback onBack;
  final Widget child;
  final bool compactTitle;
  final bool utilityHeader;
  final Widget? background;

  @override
  Widget build(BuildContext context) {
    const headerHeight = PetSizes.pageHeaderHeight;
    final headerPadding = utilityHeader
        ? const EdgeInsets.symmetric(horizontal: 20)
        : const EdgeInsets.symmetric(horizontal: 14);
    // 2026-11-12 用户口径（逐字）：「所有页面顶部居中的标题的大小统一成跟设备设置
    // 页面一样的大小」——铲屎官中心等页头统一 20。
    const titleFontSize = PetType.pageTitle;
    return Stack(
      children: [
        Positioned.fill(child: background ?? const PetAppBackground()),
        Column(
          children: [
            SizedBox(
              height: safeTop + headerHeight,
              child: Padding(
                padding: EdgeInsets.only(top: safeTop),
                child: SizedBox(
                  height: headerHeight,
                  child: Padding(
                    padding: headerPadding,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                            key: const ValueKey(
                              'profile-membership-overlay-back',
                            ),
                            behavior: HitTestBehavior.opaque,
                            onTap: onBack,
                            // 圆面 / 白边 / 暖影由共享返回键整枚绘制，外层只留
                            // 42dp 版位（2026-10 全 App 统一口径）。
                            child: const SizedBox.square(
                              dimension: 42,
                              child: BackArrowIcon(),
                            ),
                          ),
                        ),
                        Text(
                          title,
                          maxLines: 1,
                          softWrap: false,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            fontSize: titleFontSize,
                            height: PetTextHeight.title,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ],
    );
  }
}

class ProfileMembershipPlanPreview extends StatelessWidget {
  const ProfileMembershipPlanPreview({
    super.key,
    required this.purchase,
    required this.messages,
  });

  final ProfileMembershipPurchase purchase;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final visual = _tierVisual(purchase.planId);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: visual.colors,
        ),
        border: Border.all(color: visual.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_membershipIntentLabel(purchase.intent, messages)} · ${_cycleLabel(purchase.cycle, messages)}',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: visual.muted,
              fontSize: PetTextSize.caption,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _planName(purchase.planId, messages),
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: visual.accent,
              fontSize: PetTextSize.pageTitle,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          const SizedBox(height: 15),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                purchase.amountLabel,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: visual.text,
                  fontSize: PetTextSize.display,
                  height: PetTextHeight.fixed,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
              const SizedBox(width: 5),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  messages.singlePurchaseLabel,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: visual.muted,
                    fontSize: PetTextSize.caption,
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

class ProfileMembershipDetails extends StatelessWidget {
  const ProfileMembershipDetails({
    super.key,
    required this.rows,
    this.dense = false,
  });

  final List<(String, String)> rows;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      decoration: BoxDecoration(
        color: PetColors.surface,
        border: Border.all(color: const Color(0xFFEFE3DD)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: rows
            .asMap()
            .entries
            .map(
              (entry) => Container(
                constraints: BoxConstraints(minHeight: dense ? 40 : 44),
                padding: EdgeInsets.symmetric(vertical: dense ? 5 : 8),
                decoration: BoxDecoration(
                  border: entry.key == rows.length - 1
                      ? null
                      : const Border(
                          bottom: BorderSide(color: Color(0xFFF3EAE5)),
                        ),
                ),
                child: Row(
                  children: [
                    Text(
                      entry.value.$1,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF8D7B73),
                        fontSize: PetTextSize.caption,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        entry.value.$2,
                        maxLines: 2,
                        textAlign: TextAlign.right,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          color: Color(0xFF44362F),
                          fontSize: PetTextSize.caption,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

class ProfileMembershipUpgradeOffer extends StatelessWidget {
  const ProfileMembershipUpgradeOffer({
    super.key,
    required this.currentPlanId,
    required this.currentPlan,
    required this.upgradePlanId,
    required this.upgradePlan,
    required this.cycle,
    required this.messages,
    required this.onUpgrade,
  });

  final String currentPlanId;
  final OrdersMembershipPlan currentPlan;
  final String upgradePlanId;
  final OrdersMembershipPlan upgradePlan;
  final ProfileMembershipBillingCycle cycle;
  final ProfileMessageCatalog messages;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final visual = _tierVisual(upgradePlanId);
    final dark = upgradePlanId == 'black';
    final rows = <(String, String, String)>[
      (
        messages.furballUnit,
        '${currentPlan.monthlyPoints * _cycleMonths(cycle)}',
        '${upgradePlan.monthlyPoints * _cycleMonths(cycle)}',
      ),
      (
        messages.perkCloudPlayback,
        messages.daysLabel(currentPlan.cloudPlaybackDays),
        messages.daysLabel(upgradePlan.cloudPlaybackDays),
      ),
      (
        messages.deviceAiLabel,
        _aiUpgradeLabel(currentPlan.aiLevelCode, messages),
        _aiUpgradeLabel(upgradePlan.aiLevelCode, messages),
      ),
    ];
    return Container(
      key: const ValueKey('profile-membership-upgrade-offer'),
      decoration: BoxDecoration(
        border: Border.all(color: visual.border),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x17476978),
            offset: Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: visual.innerBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: ProfileMembershipSurfacePainter(
                  planId: upgradePlanId,
                  visual: visual,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: visual.chip,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          messages.scheduleRecommendationTitle,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: visual.accent,
                            fontSize: PetTextSize.caption,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      Text(
                        messages.effectiveAfterCurrentPlanLabel,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: visual.text.withValues(alpha: .66),
                          fontSize: PetTextSize.caption,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Text(
                    messages.schedulePurchaseLabel(
                      _planName(upgradePlanId, messages),
                    ),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: visual.text,
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    messages.upgradeAfterCurrentCopy,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: visual.text.withValues(alpha: .75),
                      fontSize: PetTextSize.caption,
                      height: PetTextHeight.body,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0x0DFFFFFF)
                          : const Color(0x47FFFFFF),
                      border: Border.all(
                        color: dark
                            ? const Color(0x1FF0C66D)
                            : const Color(0x8FFFFFFF),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        ProfileMembershipUpgradeRow(
                          label: messages.benefitColumnLabel,
                          current: messages.currentPlanTag(
                            _planName(currentPlanId, messages),
                          ),
                          upgrade: messages.scheduledPlanTag(
                            _planName(upgradePlanId, messages),
                          ),
                          visual: visual,
                          header: true,
                        ),
                        for (final row in rows)
                          ProfileMembershipUpgradeRow(
                            label: row.$1,
                            current: row.$2,
                            upgrade: row.$3,
                            visual: visual,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Divider(
                    color: visual.accent.withValues(alpha: .16),
                    height: 1,
                  ),
                  const SizedBox(height: 13),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              messages.cycleScheduleLabel(
                                _cycleLabel(cycle, messages),
                              ),
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                color: visual.text.withValues(alpha: .64),
                                fontSize: PetTextSize.caption,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              formatProfilePriceMinor(upgradePlan.priceMinor),
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                color: visual.text,
                                fontSize: PetTextSize.pageTitle,
                                height: PetTextHeight.fixed,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 148),
                        child: SizedBox(
                          height: 48,
                          child: FilledButton(
                            key: const ValueKey(
                              'profile-membership-upgrade-buy',
                            ),
                            onPressed: onUpgrade,
                            style: FilledButton.styleFrom(
                              backgroundColor: dark
                                  ? const Color(0xFFF0C66D)
                                  : upgradePlanId == 'diamond'
                                  ? const Color(0xFF625B92)
                                  : const Color(0xFF365F62),
                              foregroundColor: dark
                                  ? const Color(0xFF281A08)
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: Text(
                              messages.viewLabel,
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(
                                fontSize: PetTextSize.label,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileMembershipUpgradeRow extends StatelessWidget {
  const ProfileMembershipUpgradeRow({
    super.key,
    required this.label,
    required this.current,
    required this.upgrade,
    required this.visual,
    this.header = false,
  });

  final String label;
  final String current;
  final String upgrade;
  final ProfileMembershipTierVisual visual;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: header ? 48 : 42),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: visual.accent.withValues(alpha: .1)),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 58,
            child: Text(
              label,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: visual.text.withValues(alpha: .62),
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
          Expanded(
            child: Text(
              current,
              maxLines: 2,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: visual.muted,
                fontSize: header ? 11 : 13,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '→',
            style: TextStyle(color: visual.muted.withValues(alpha: .55)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              upgrade,
              maxLines: 2,
              textAlign: TextAlign.right,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: visual.accent,
                fontSize: header ? 11 : 13,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMembershipQueuedPlanCard extends StatelessWidget {
  const ProfileMembershipQueuedPlanCard({
    super.key,
    required this.purchase,
    required this.position,
    required this.messages,
  });

  final ProfileMembershipPurchase purchase;
  final int position;
  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final visual = _tierVisual(purchase.planId);
    final rows = <(String, String, String)>[
      (
        messages.planCycleFieldLabel,
        messages.singlePurchaseLabel,
        _cycleLabel(purchase.cycle, messages),
      ),
      (
        messages.paymentAmountLabel,
        purchase.methodLabel(messages),
        purchase.amountLabel,
      ),
      (
        messages.effectiveAtFieldLabel,
        position == 1
            ? messages.effectiveAfterPlanEndLabel
            : messages.effectiveAfterQueuedPlanLabel,
        _formatMembershipTime(purchase.effectiveAt, messages),
      ),
      (
        messages.validUntilLabel,
        messages.cycleMonthsLabel(_cycleMonths(purchase.cycle)),
        _formatMembershipDate(purchase.expiryAt, messages),
      ),
    ];
    return Container(
      key: ValueKey('profile-membership-queued-$position'),
      decoration: BoxDecoration(
        border: Border.all(color: visual.border),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: visual.accent.withValues(alpha: .1),
            offset: const Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: visual.innerBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: ProfileMembershipSurfacePainter(
                  planId: purchase.planId,
                  visual: visual,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 4),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _planName(purchase.planId, messages),
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: visual.text,
                          fontSize: PetTextSize.body,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: visual.chip,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          messages.positionLabel(position),
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: visual.accent,
                            fontSize: PetTextSize.caption,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var index = 0; index < rows.length; index++) ...[
                    Container(
                      key: ValueKey(
                        'profile-membership-queued-$position-row-$index',
                      ),
                      constraints: const BoxConstraints(minHeight: 60),
                      decoration: BoxDecoration(
                        border: index == rows.length - 1
                            ? null
                            : Border(
                                bottom: BorderSide(
                                  color: visual.border.withValues(alpha: .7),
                                ),
                              ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  rows[index].$1,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: visual.text,
                                    fontSize: PetTextSize.caption,
                                    fontWeight: PetTextWeight.heavy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  rows[index].$2,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: visual.muted,
                                    fontSize: PetTextSize.caption,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              rows[index].$3,
                              maxLines: 2,
                              textAlign: TextAlign.right,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                color: visual.text,
                                fontSize: PetTextSize.caption,
                                height: PetTextHeight.title,
                                fontWeight: PetTextWeight.heavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileMemberPlanCard extends StatelessWidget {
  const ProfileMemberPlanCard({
    super.key,
    required this.id,
    this.plan,
    required this.cycle,
    required this.selected,
    required this.current,
    required this.messages,
    required this.onTap,
    required this.onBenefitHelp,
  });

  final String id;
  final OrdersMembershipPlan? plan;
  final ProfileMembershipBillingCycle cycle;
  final bool selected;
  final bool current;
  final ProfileMessageCatalog messages;
  final VoidCallback onTap;
  final ValueChanged<String> onBenefitHelp;

  @override
  Widget build(BuildContext context) {
    final plan = this.plan;
    final visual = _tierVisual(id);
    final summary = switch (id) {
      'gold' => messages.tierTaglineGold,
      'platinum' => messages.tierTaglinePlatinum,
      'diamond' => messages.tierTaglineDiamond,
      _ => messages.tierTaglineDefault,
    };
    final priceLabel = plan == null
        ? '--'
        : formatProfilePriceMinor(plan.priceMinor);
    final pointsLabel = plan == null
        ? messages.furballsPerMonthEmpty
        : messages.furballsPerMonth('${plan.monthlyPoints}');
    final discount = plan == null
        ? null
        : _discountLabel(plan.mallDiscountBasisPoints, messages);
    return SizedBox(
      key: ValueKey('profile-member-plan-$id'),
      width: 244,
      height: 300,
      child: PetPressable(
        onTap: onTap,
        semanticLabel: _planName(id, messages),
        borderRadius: 20,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: id == 'black'
                  ? const [0, .62, 1]
                  : id == 'gold'
                  ? const [0, .60, 1]
                  : const [0, .58, 1],
              colors: visual.colors,
            ),
            border: Border.all(
              color: selected ? visual.selectedBorder : visual.border,
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(color: Color(0x5CFFFFFF), offset: Offset(0, 1)),
              BoxShadow(
                color: Color(0x1470432F),
                offset: Offset(0, 10),
                blurRadius: 22,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 15,
                    child: CustomPaint(
                      painter: ProfileMembershipTierMarkPainter(
                        color: visual.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _planName(id, messages),
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: visual.text,
                        fontSize: PetTextSize.pageTitle,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  if (current)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: visual.chip,
                        border: Border.all(color: visual.border),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        messages.activeNowLabel,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: visual.accent,
                          fontSize: PetTextSize.label,
                          height: PetTextHeight.fixed,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                summary,
                style: TextStyle(
                  color: visual.muted,
                  fontSize: PetTextSize.caption,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    priceLabel,
                    style: TextStyle(
                      color: visual.text,
                      fontSize: PetTextSize.display,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      _cycleLabel(cycle, messages),
                      style: TextStyle(
                        color: visual.muted,
                        fontSize: PetTextSize.caption,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ProfilePlanBenefitRow(label: pointsLabel, visual: visual),
              const SizedBox(height: 7),
              ProfilePlanBenefitRow(
                label: messages.activateCloudPlaybackLabel,
                badge: discount,
                visual: visual,
                onHelp: () => onBenefitHelp('cloud'),
              ),
              const SizedBox(height: 7),
              ProfilePlanBenefitRow(
                label: messages.activateDeviceAiLabel,
                badge: discount,
                visual: visual,
                onHelp: () => onBenefitHelp('ai'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfilePlanBenefitRow extends StatelessWidget {
  const ProfilePlanBenefitRow({
    super.key,
    required this.label,
    required this.visual,
    this.badge,
    this.onHelp,
  });

  final String label;
  final ProfileMembershipTierVisual visual;
  final String? badge;
  final VoidCallback? onHelp;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          SizedBox.square(
            dimension: 11,
            child: CustomPaint(
              painter: ProfileBenefitCheckPainter(color: visual.accent),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: visual.muted,
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
          if (onHelp != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onHelp,
              child: SizedBox(
                width: 30,
                height: 30,
                child: Center(
                  child: Container(
                    width: 23,
                    height: 23,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: visual.chip,
                      shape: BoxShape.circle,
                      // 扁平口径（用户 2026-12）：这枚 23dp 问号底上原来压着一层
                      // 1px 白色亮边（玻璃受光），与全 App 的扁平按钮口径不符，
                      // 已删；圆的尺寸、底色与问号字一笔未动。
                    ),
                    child: Text(
                      '?',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: visual.accent,
                        fontSize: PetTextSize.micro,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: visual.chip,
                borderRadius: BorderRadius.circular(7),
                boxShadow: const [
                  BoxShadow(color: Color(0x4FFFFFFF), offset: Offset(0, 1)),
                ],
              ),
              child: Text(
                badge!,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: visual.accent,
                  fontSize: PetTextSize.label,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ProfileBenefitComparison extends StatefulWidget {
  const ProfileBenefitComparison({
    super.key,
    required this.selectedPlan,
    required this.messages,
    this.plans,
  });

  final String selectedPlan;
  final ProfileMessageCatalog messages;
  final List<OrdersMembershipPlan>? plans;

  @override
  State<ProfileBenefitComparison> createState() =>
      ProfileBenefitComparisonState();
}

class ProfileBenefitComparisonState extends State<ProfileBenefitComparison> {
  final ScrollController _controller = ScrollController();

  @override
  void didUpdateWidget(covariant ProfileBenefitComparison oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPlan == widget.selectedPlan) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final index = const [
        'gold',
        'platinum',
        'diamond',
        'black',
      ].indexOf(widget.selectedPlan);
      final max = _controller.position.maxScrollExtent;
      final target = index < 2 ? 0.0 : max * ((index - 1) / 2);
      unawaited(
        _controller.animateTo(
          target,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  OrdersMembershipPlan? _planForTier(String id) {
    final tier = switch (id) {
      'gold' => OrdersMembershipTier.gold,
      'platinum' => OrdersMembershipTier.platinum,
      'diamond' => OrdersMembershipTier.diamond,
      _ => OrdersMembershipTier.premium,
    };
    for (final plan in widget.plans ?? const <OrdersMembershipPlan>[]) {
      if (plan.tier == tier) return plan;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    // 档位短名中文表保持原样；展示名按语言取。
    const tiers = <(String, String)>[
      ('gold', '白银'),
      ('platinum', '黄金'),
      ('diamond', '铂金'),
      ('black', '钻石'),
    ];
    final plans = tiers
        .map(
          (tier) => (
            tier.$1,
            switch (tier.$1) {
              'gold' => messages.tierSilverShortLabel,
              'platinum' => messages.tierGoldShortLabel,
              'diamond' => messages.tierPlatinumShortLabel,
              _ => messages.tierDiamondShortLabel,
            },
            _benefitsForTier(tier.$1),
          ),
        )
        .toList(growable: false);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        key: const ValueKey('profile-benefit-comparison'),
        height: 248,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xADFFFFFF),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
              color: Color(0x090F172A),
              offset: Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 104,
              child: ProfileBenefitLabelColumn(messages: messages),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('profile-benefit-scroll'),
                controller: _controller,
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: plans
                      .map(
                        (plan) => ProfileBenefitPlanColumn(
                          id: plan.$1,
                          title: plan.$2,
                          values: plan.$3,
                          active: widget.selectedPlan == plan.$1,
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _benefitsForTier(String id) {
    final messages = widget.messages;
    final plan = _planForTier(id);
    if (plan == null) {
      return <String>['--', '--', '--', '--'];
    }
    return <String>[
      '${plan.monthlyPoints}',
      messages.cloudPlaybackDaysLabel(plan.cloudPlaybackDays),
      _aiLevelLabel(plan.aiLevelCode, messages),
      _discountLabel(plan.mallDiscountBasisPoints, messages),
    ];
  }
}

class ProfileBenefitLabelColumn extends StatelessWidget {
  const ProfileBenefitLabelColumn({super.key, required this.messages});

  final ProfileMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    final labels = [
      messages.benefitColumnLabel,
      messages.monthlyFurballsLabel,
      messages.perkCloudPlayback,
      messages.deviceAiLabel,
      messages.benefitMallDiscount,
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xF0FFFFFF),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(14),
          bottomLeft: Radius.circular(14),
        ),
      ),
      child: Column(
        children: labels
            .asMap()
            .entries
            .map((entry) {
              return SizedBox(
                height: entry.key == 0 ? 48 : 50,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      entry.value,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Color(0xFF8B776D),
                        fontSize: PetTextSize.micro,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class ProfileBenefitPlanColumn extends StatelessWidget {
  const ProfileBenefitPlanColumn({
    super.key,
    required this.id,
    required this.title,
    required this.values,
    required this.active,
  });

  final String id;
  final String title;
  final List<String> values;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tone = switch (id) {
      'gold' => const (Color(0xFF8C5F14), Color(0xBDFFF1BE), Color(0xFFD7A443)),
      'platinum' => const (
        Color(0xFF446977),
        Color(0xC2DAEEF2),
        Color(0xFF91AAB5),
      ),
      'diamond' => const (
        Color(0xFF625B92),
        Color(0xC7EAE7F3),
        Color(0xFF9A92C4),
      ),
      _ => const (Color(0xFF72551C), Color(0xC7EFDEA8), Color(0xFFD7B65C)),
    };
    return Container(
      width: 104,
      color: active ? tone.$2 : Colors.transparent,
      child: Column(
        children: [
          SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 20,
                  height: 3,
                  decoration: BoxDecoration(
                    color: tone.$3,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  title,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: tone.$1,
                    fontSize: PetTextSize.micro,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ],
            ),
          ),
          ...values.map(
            (value) => SizedBox(
              height: 50,
              child: Center(
                child: Text(
                  value,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: active ? tone.$1 : const Color(0xFF5F5048),
                    fontSize: PetTextSize.micro,
                    fontWeight: active
                        ? PetTextWeight.heavy
                        : PetTextWeight.medium,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
