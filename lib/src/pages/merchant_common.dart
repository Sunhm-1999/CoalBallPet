import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_network_image.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_solid_action_face.dart';
import 'care_common.dart';

import '../theme/pet_typography.dart';

/// 「附近门店 / 到店服务」各屏共用的视觉件。
///
/// 只放**跨页面复用**的组件（AGENTS §56）：门店封面、营业状态胶囊、评价摘要卡、
/// 筛选胶囊、时段日期格 / 时段格、加载 / 空 / 失败三态。单页专用的布局（门店卡、
/// 服务项、评价行）留在各自页面文件里，避免这个文件变成杂物间。
///
/// 2026-11-04 第二批把 `MerchantPillChip`（类目 / 排序 / 状态筛选 / 评价标签 /
/// 退款原因共用）、`MerchantDayChip` / `MerchantSlotChip`（门店详情与改约弹层共用）
/// 从页面私有类提上来。

/// 门店封面（列表卡 78×100 / 详情页通栏 142）。
///
/// `coverUrl` 为空或加载失败时回退到包内门店占位插画（[merchantStorePhotoAsset]）。
/// 解码宽度只给一个维度（§25），宽高比由 [fit] 保持。
/// 门店封面缺失时的**包内兜底插画**：按 `storeCode` 里的品牌关键字取一张。
///
/// 只用于 `coverUrl` 为空 / 加载失败时的占位，不参与任何业务判断——门店、服务、
/// 价格一律以 `GET /furball_home/merchants/*` 下发的字段为准（旧 `care_store` 的
/// 类目 / 套餐映射已随旧接口删除，这里只是三张包内图片的归属判断）。
String merchantStorePhotoAsset(String storeCode) {
  final code = storeCode.toLowerCase();
  if (code.contains('zhenai')) return PetAssets.storeTaskDental;
  if (code.contains('maoqiu')) return PetAssets.storeTaskGrooming;
  return PetAssets.storeTaskBath;
}

/// 服务卡没有商家封面时，按**服务类别 / 服务名**取一枚 3D 贴纸图标。
///
/// 类目 `categoryCode` 由服务端类目字典下发（契约 §15.2 明确写了「不硬编码 1..7」），
/// 所以这里只按文案匹配：先判具体护理项目，再退到通用护理（日历 + 刷子）。中英文目录
/// 都可能下发，关键词两套都给。命中顺序不能乱——「洗牙」「洗耳」都含「洗」，「打针」
/// 也可能出现在疫苗以外的文案里，所以牙 / 耳 / 疫苗必须排在洗澡前面。
String merchantServiceArtAsset(MerchantService service) {
  final text = '${service.categoryName} ${service.name}'.toLowerCase();
  bool mentions(List<String> keywords) => keywords.any(text.contains);

  if (mentions(const <String>['指甲', '剪甲', 'nail', 'trim'])) {
    return PetAssets.nailTrimOrderIcon;
  }
  if (mentions(const <String>['耳', 'ear'])) {
    return PetAssets.earOrderIcon;
  }
  if (mentions(const <String>['驱虫', '除虫', 'deworm'])) {
    return PetAssets.dewormOrderIcon;
  }
  if (mentions(const <String>[
    '口腔',
    '洁牙',
    '洗牙',
    '牙齿',
    '牙',
    'dental',
    'teeth',
    'tooth',
  ])) {
    return PetAssets.dentalOrderIcon;
  }
  if (mentions(const <String>['疫苗', '接种', '打针', 'vaccine', 'shot'])) {
    return PetAssets.vaccineOrderIcon;
  }
  if (mentions(const <String>['体检', '检查', 'checkup', 'exam'])) {
    return PetAssets.checkupOrderIcon;
  }
  if (mentions(const <String>[
    '洗澡',
    '洗护',
    '美容',
    '造型',
    '清洁',
    '香波',
    'bath',
    'groom',
    'spa',
    'wash',
  ])) {
    return PetAssets.bathOrderIcon;
  }
  return PetAssets.careOrderIcon;
}

class MerchantStoreCover extends StatelessWidget {
  const MerchantStoreCover({
    required this.coverUrl,
    required this.storeCode,
    required this.height,
    this.width,
    this.borderRadius = PetRadius.sm,
    super.key,
  });

  final String coverUrl;
  final String storeCode;

  /// 展布宽；`null` = 由父约束决定（详情页通栏封面）。
  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    // 只按宽度给一个解码维度（§25）；通栏封面没有确定宽度时按 390 设计宽取两倍。
    final decodeWidth = ((width ?? 390) * 2).round();
    final placeholder = Image.asset(
      merchantStorePhotoAsset(storeCode),
      width: width,
      height: height,
      fit: BoxFit.cover,
      cacheWidth: decodeWidth,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: PetNetworkImage(
          url: coverUrl,
          fallback: placeholder,
          loadingFallback: placeholder,
          decodeWidth: decodeWidth,
          width: width,
          height: height,
        ),
      ),
    );
  }
}

/// 门店头像（圆形）：**与 [MerchantStoreCover] 是两套数据**——封面是入驻审核的
/// 门头照（`coverUrl` / `storefront_url`），头像是商家端「门店设置」上传的
/// `avatarUrl`（`StoreSummary.avatar_url`），两者不能互相替换。
///
/// `avatarUrl` 为空时返回 [SizedBox.shrink]，由调用方决定是否留位（详情页不留空位）；
/// 加载中 / 加载失败回退到 [fallback]（默认是「店名首字」圆底），不让图片撑破布局。
///
/// [fallback] 供调用方按自己的语境换一枚占位：门店详情 / 列表用默认的首字底；
/// 「我的预约」用与无图时同一个状态图标圆底，这样「有图 = 门店照片」「无图 = 状态图标」
/// 两种卡在列表里高度、留白完全一致。
class MerchantStoreAvatar extends StatelessWidget {
  const MerchantStoreAvatar({
    required this.avatarUrl,
    required this.storeName,
    required this.messages,
    this.size = 44,
    this.fallback,
    super.key,
  });

  final String avatarUrl;
  final String storeName;
  final MerchantMessages messages;
  final double size;

  /// 图片加载中 / 加载失败时画的占位；`null` = 「店名首字」圆底。
  final Widget? fallback;

  String get _initial {
    final trimmed = storeName.trim();
    return trimmed.isEmpty ? '' : trimmed.characters.first;
  }

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl.trim();
    if (url.isEmpty) return const SizedBox.shrink();
    final decodeWidth = (size * 2).round();
    final placeholder =
        fallback ??
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          color: PetColors.dealSoft,
          child: Text(
            _initial,
            maxLines: 1,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.deal,
              fontSize: PetTextSize.label,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        );
    return Semantics(
      image: true,
      label: messages.storeAvatarLabel,
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: PetNetworkImage(
            url: url,
            fallback: placeholder,
            loadingFallback: placeholder,
            decodeWidth: decodeWidth,
            width: size,
            height: size,
          ),
        ),
      ),
    );
  }
}

/// 营业状态胶囊：`营业中` 绿 / `休息中` 灰 / 未知状态不画。
///
/// 状态值来自服务端（契约 §3.2），客户端不按营业时间自行推导（§8）。
class MerchantOpenStatusPill extends StatelessWidget {
  const MerchantOpenStatusPill({
    required this.status,
    required this.messages,
    super.key,
  });

  final MerchantOpenStatus status;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    if (status == MerchantOpenStatus.unknown) return const SizedBox.shrink();
    // 四态四文案：`SUSPENDED` / `CLOSED` 不能被说成「休息中」（契约 §3.2）。
    final open = status.isOnline;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s1 + 2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: open ? PetColors.successSoft : PetColors.surfaceMuted,
        borderRadius: BorderRadius.circular(PetRadius.xs2),
        border: Border.all(
          color: open ? PetColors.successLine : PetColors.surfaceBorder,
        ),
      ),
      child: Text(
        messages.openStatusLabel(status),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textScaler: PetType.fixedTextScaler,
        style: TextStyle(
          color: open ? PetColors.success : PetColors.textTertiary,
          fontSize: PetTextSize.micro,
          height: PetTextHeight.single,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}

/// 门店标签循环（`可停车` / `可开票`…），复用护理那枚胶囊。
///
/// [maxTags] 只截断展示，不改变数据。
class MerchantTagLine extends StatelessWidget {
  const MerchantTagLine({required this.tags, this.maxTags = 3, super.key});

  final List<String> tags;
  final int maxTags;

  @override
  Widget build(BuildContext context) {
    final shown = <String>[
      for (final tag in tags)
        if (tag.trim().isNotEmpty) tag.trim(),
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: PetSpacing.s1,
      runSpacing: PetSpacing.s1,
      children: <Widget>[
        for (final tag in shown.take(maxTags)) CareStoreTagChip(label: tag),
      ],
    );
  }
}

/// 评价摘要卡：左边展示分（`displayRating`），右边星级分布。
///
/// [showDistribution] 为 false 时只出展示分 + 条数（门店详情首屏够用），
/// 评价列表页打开分布条——两处共用同一份几何与配色（§56）。
class MerchantReviewSummaryCard extends StatelessWidget {
  const MerchantReviewSummaryCard({
    required this.summary,
    required this.messages,
    this.showDistribution = true,
    super.key,
  });

  final MerchantReviewSummary summary;
  final MerchantMessages messages;
  final bool showDistribution;

  @override
  Widget build(BuildContext context) {
    // 空店口径（§1.1）：`count == 0` 或服务端标记 `isDefault` 时，大号分数用
    // `displayRating`（= 5.0），下面标「暂无评价」，分布条全 0——不再直接返回一句
    // 纯文本。门店**列表卡**仍是「0 分不显示」，两处不要混。
    final isDefault = summary.count <= 0 || summary.isDefault;
    final score = Text(
      summary.displayRating.toStringAsFixed(1),
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.rating,
        fontSize: PetTextSize.pageTitle,
        height: PetTextHeight.fixed,
        fontWeight: PetTextWeight.heavy,
      ),
    );
    final caption = Text(
      isDefault
          ? messages.defaultRatingHint
          : messages.reviewCount(summary.count),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.textTertiary,
        fontSize: PetTextSize.micro,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.bold,
      ),
    );
    if (!showDistribution) {
      return CareSurfaceCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            score,
            const SizedBox(width: PetSpacing.s1 + 2),
            Flexible(child: caption),
          ],
        ),
      );
    }
    return CareSurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[score, const SizedBox(height: 2), caption],
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              children: <Widget>[
                for (var index = 0; index < 5; index++) ...[
                  if (index > 0) const SizedBox(height: 3),
                  _DistributionRow(
                    star: 5 - index,
                    count: summary.countsByStar[index],
                    total: summary.count,
                    messages: messages,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DistributionRow extends StatelessWidget {
  const _DistributionRow({
    required this.star,
    required this.count,
    required this.total,
    required this.messages,
  });

  final int star;
  final int count;
  final int total;
  final MerchantMessages messages;

  @override
  Widget build(BuildContext context) {
    final ratio = total <= 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return Row(
      children: <Widget>[
        SizedBox(
          width: 30,
          child: Text(
            messages.starLabel(star),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PetRadius.xs2),
            child: SizedBox(
              height: 4,
              child: Stack(
                children: <Widget>[
                  const Positioned.fill(
                    child: ColoredBox(color: PetColors.surfaceMuted),
                  ),
                  FractionallySizedBox(
                    widthFactor: ratio,
                    child: const ColoredBox(color: PetColors.rating),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: PetSpacing.s2),
        SizedBox(
          width: 30,
          child: Text(
            '$count',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// 轻量加载态（页面主体区居中转圈）。
class MerchantLoading extends StatelessWidget {
  const MerchantLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: PetSpacing.s8),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

/// 失败态：一句人话 + 「重试」，不展示服务端错误码（§38）。
class MerchantFailureView extends StatelessWidget {
  const MerchantFailureView({
    required this.message,
    required this.messages,
    required this.onRetry,
    this.actionLabel,
    super.key,
  });

  final String message;
  final MerchantMessages messages;
  final VoidCallback onRetry;

  /// 动作按钮文案；null = 默认「重试」。
  ///
  /// 契约 §2 有几档要求的动作不是重试（例如 `STORE_NOT_FOUND` / `BOOKING_NOT_FOUND`
  /// 要回列表），由调用方换一句话，本组件不认业务码（§36）。
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: PetSpacing.s6,
        horizontal: PetSpacing.s3,
      ),
      child: Column(
        children: <Widget>[
          Text(
            message,
            textAlign: TextAlign.center,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.bold,
            ),
          ),
          const SizedBox(height: PetSpacing.s3),
          TextButton(
            onPressed: onRetry,
            child: Text(actionLabel ?? messages.retry),
          ),
        ],
      ),
    );
  }
}

/// 空态：标题 + 一句下一步建议。
class MerchantEmptyView extends StatelessWidget {
  const MerchantEmptyView({required this.title, this.hint, super.key});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: PetSpacing.s6,
        horizontal: PetSpacing.s3,
      ),
      child: Column(
        children: <Widget>[
          Text(
            title,
            textAlign: TextAlign.center,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.caption,
              height: PetTextHeight.body,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(height: PetSpacing.s1),
            Text(
              hint!,
              textAlign: TextAlign.center,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.textTertiary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 白底胶囊次按钮（列表尾部「加载更多」/ 城市兜底入口共用）。
///
/// 与 `PetPressableButton` 的差别：这里**不写死 48dp 高**，按列表收尾的小尺寸
/// 走 [PetSizes.controlSmall]，两处调用各自给高度不合适时再用 [height] 覆盖。
class MerchantOutlineButton extends StatelessWidget {
  const MerchantOutlineButton({
    required this.label,
    required this.onTap,
    this.height = PetSizes.controlSmall,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.round,
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PetColors.surface,
          borderRadius: BorderRadius.circular(PetRadius.round),
          border: Border.all(color: PetColors.surfaceBorder),
          boxShadow: PetShadows.lookLibraryCard,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.coral,
            fontSize: PetTextSize.caption,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 通用小胶囊的两种形态（结构 / 交互相同，只有几何与材质分档）。
enum MerchantPillChipStyle {
  /// 筛选类：30dp 高、整圆、白底发丝边（默认，既有调用方不变）。
  outlined,

  /// 评价页「选择总体印象」：38dp 高、大圆角、浅底无描边、13dp 字号。
  ///
  /// 参考美团 / 点评的评价标签块：一眼看过去是一组**实心浅底方块**，不是一溜描边胶囊；
  /// 选中改为与筛选胶囊同一块实心珊瑚面 + 白字白勾（见 [MerchantPillChip] 的说明）。
  impression,
}

/// 通用小胶囊：未选中保持各自形态，选中态**全 App 只有一块实心珊瑚面**。
///
/// - [MerchantPillChipStyle.outlined]（默认）：白底发丝边，给筛选 / 排序 / 退款原因；
/// - [MerchantPillChipStyle.impression]：浅底无描边的大圆角方块，给评价页「选择总体印象」。
///
/// 选中态在 2026-11-19 由「珊瑚淡底 + 珊瑚描边 + 珊瑚字」换成
/// 「我的订单」顶部切换滑块同款：**品牌珊瑚渐变面 + 纯白 w800 文字**（见 [MerchantPillChip]
/// 的 build）；几何（高度 / 内边距 / 圆角）一个像素未动，切档时不缩不抽。
///
/// 使用方：附近门店的类目 tab / 排序、我的预约的状态筛选、评价标签、退款原因。
class MerchantPillChip extends StatelessWidget {
  const MerchantPillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.showSelectedCheck = false,
    this.style = MerchantPillChipStyle.outlined,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  /// 选中时在文字前补一枚对勾（选中为白勾，压在上面的实心珊瑚面上）。
  ///
  /// 只给「点选多项、选没选中要一眼看清」的评价标签用（2026-11-09 评价页改版）：
  /// 筛选类胶囊的选中语义由整颗翻实心珊瑚面承担，多一枚勾反而吵；默认关闭，老调用方不变。
  final bool showSelectedCheck;

  final MerchantPillChipStyle style;

  @override
  Widget build(BuildContext context) {
    final impression = style == MerchantPillChipStyle.impression;
    final radius = impression ? PetRadius.sm : PetRadius.round;
    final height = impression ? 38.0 : (compact ? 26.0 : 30.0);
    // 印象标签是浅底无描边的大方块；筛选胶囊仍是白底发丝边。选中态两者共用一套实心珊瑚面。
    final Border? idleBorder = impression
        ? null
        : Border.all(color: PetColors.taskSkinBorder);
    const contentPadding = EdgeInsets.symmetric(horizontal: PetSpacing.s3);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      // 选中面片用 IntrinsicWidth 定宽，可能余下零点几 dp；内容始终居中。
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (showSelectedCheck && selected) ...<Widget>[
          const Icon(LucideIcons.check, size: 13, color: PetColors.onCoral),
          const SizedBox(width: PetSpacing.s1),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: TextStyle(
              // 选中压在实心珊瑚面上：与「我的订单」顶部滑块同一档前景色（纯白）。
              color: selected
                  ? PetColors.onCoral
                  : impression
                  ? PetColors.text
                  : PetColors.textSecondary,
              fontSize: impression
                  ? PetType.compactButton
                  : PetTextSize.micro + 0.5,
              height: PetTextHeight.fixed,
              // 字重沿用原口径（筛选胶囊恒 w800、印象标签选中 w800 / 未选 w600）：
              // 胶囊按内容定宽，选中再提到 w900 会让字宽变化、把相邻胶囊顶跑。
              fontWeight: selected || !impression
                  ? PetTextWeight.heavy
                  : PetTextWeight.medium,
            ),
          ),
        ),
      ],
    );
    return PetPressable(
      borderRadius: radius,
      onTap: onTap,
      semanticLabel: label,
      // 2026-11-19 用户口径（附「我的预约」「我的订单」截图）：「预约页面……上面标签
      // 选中的样式与我的订单页面不一致……如果样式和我的预约页面的选中样式一样，就都
      // 修改为我的订单页面的选中样式」——选中不再是「珊瑚淡底 + 珊瑚描边 + 珊瑚字」，
      // 改成和订单页顶部切换滑块**同一块主行动面片**：品牌珊瑚渐变 + 纯白文字；
      // 不用 3dp 底座（面片主面会比未选中矮一截，正是「选中变小」的老问题），
      // 也不带珊瑚柔影（订单页滑块同样关掉了那层光晕）。
      //
      // 面片自带 alignment，在 Wrap 这类**有界宽度**里会铺满一整行；用 [IntrinsicWidth]
      // 锁回「文字 + 内边距」的宽度（与订单卡按钮、首页入口胶囊同一条口径）。
      child: selected
          ? IntrinsicWidth(
              child: PetSolidActionFace(
                height: height,
                radius: radius,
                // 只取订单页滑块那层「珊瑚主面」（渐变 + 发丝边），不加 3dp 底座：
                // 底座会让主面比未选中矮一截，正是「选中变小」的老问题。
                depth: 0,
                shadowed: false,
                child: Padding(padding: contentPadding, child: content),
              ),
            )
          : AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.ease,
              height: height,
              padding: contentPadding,
              // 这里**不能**给 alignment：Container 一旦有 alignment，在 Wrap 这类有界
              // 约束下会横向撑满整行（评价页的印象标签就会变成一行一个的居中长条）。
              // 去掉后宽度跟随文字，高度由上面的 height 撑住，Row 默认纵向居中，
              // 与筛选 / 排序等其它调用方的观感一致。
              decoration: BoxDecoration(
                color: impression
                    ? PetColors.taskSkinSurfaceMuted
                    : PetColors.taskSkinSurface,
                borderRadius: BorderRadius.circular(radius),
                border: idleBorder,
              ),
              child: content,
            ),
    );
  }
}

/// 时段条的日期格：星期 + 日期。
class MerchantDayChip extends StatelessWidget {
  const MerchantDayChip({
    super.key,
    required this.day,
    required this.messages,
    required this.selected,
    required this.onTap,
  });

  final MerchantSlotDay day;
  final MerchantMessages messages;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = merchantParseDate(day.date);
    final enabled = day.hasSelectable;
    return PetPressable(
      borderRadius: PetRadius.sm,
      onTap: enabled ? onTap : null,
      enabled: enabled,
      semanticLabel: '${messages.weekday(day.weekday)} ${day.date}',
      child: Container(
        width: 66,
        padding: const EdgeInsets.symmetric(vertical: PetSpacing.s1 + 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? PetColors.coralSoft : PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: Border.all(
            color: selected ? PetColors.coral : PetColors.taskSkinBorder,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              messages.weekday(day.weekday),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: enabled
                    ? (selected ? PetColors.coral : PetColors.textSecondary)
                    : PetColors.textTertiary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              date == null ? day.date : messages.shortDate(date),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: enabled
                    ? (selected ? PetColors.coral : PetColors.text)
                    : PetColors.textTertiary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 单个时段格：`10:00-11:30` + 余位 / 已满。
class MerchantSlotChip extends StatelessWidget {
  const MerchantSlotChip({
    super.key,
    required this.slot,
    required this.messages,
    required this.selected,
    required this.onTap,
  });

  final MerchantSlot slot;
  final MerchantMessages messages;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return PetPressable(
      borderRadius: PetRadius.sm,
      onTap: onTap,
      enabled: enabled,
      semanticLabel:
          '${slot.rangeLabel} ${slot.isSelectable ? messages.slotRemaining(slot.remaining) : messages.slotFull}',
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s1,
          vertical: PetSpacing.s2,
        ),
        decoration: BoxDecoration(
          // 方案 A（用户 2026-11-23）：选中 = 极淡暖粉面 + 1.5dp 珊瑚实边；
          // 时间文字保持未选中态深墨，不再随选中变珊瑚。
          color: selected
              ? PetOptionSelectStyle.face
              : PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.sm),
          border: selected
              ? PetOptionSelectStyle.border
              : Border.all(color: PetColors.taskSkinBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              slot.rangeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: enabled ? PetColors.text : PetColors.textTertiary,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              slot.isSelectable
                  ? messages.slotRemaining(slot.remaining)
                  : messages.slotFull,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: PetType.fixedTextScaler,
              style: TextStyle(
                color: enabled
                    ? PetColors.textTertiary
                    : PetColors.textTertiary.withValues(alpha: 0.7),
                fontSize: FlowType.tiny,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 评价区标题 + 「全部评价」入口：门店详情与服务详情共用。
class MerchantReviewsHeader extends StatelessWidget {
  const MerchantReviewsHeader({
    super.key,
    required this.messages,
    required this.onSeeAll,
  });

  final MerchantMessages messages;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            messages.reviewsSectionTitle,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.body,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
        ),
        PetPressable(
          borderRadius: PetRadius.xs,
          onTap: onSeeAll,
          semanticLabel: messages.seeAllReviews,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: PetSpacing.s1,
              vertical: PetSpacing.s1,
            ),
            child: Text(
              messages.seeAllReviews,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.coral,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.single,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 须知清单：珊瑚小圆点 + 一句一条（预约须知 / 预约单使用须知共用）。
///
/// 2026-11-05 预约单详情按「订单详情」版式改版时从服务详情页的私有卡里提上来
/// （AGENTS §56–§60）：同一结构已经出现在第二处，几何与配色只留这一份，
/// 外层卡片（是否带小节标题、内边距多少）仍由调用方各自决定。
class MerchantNoticeList extends StatelessWidget {
  const MerchantNoticeList({required this.items, super.key});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) const SizedBox(height: PetSpacing.s2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: PetSpacing.s1 + 2,
                height: PetSpacing.s1 + 2,
                margin: const EdgeInsets.only(top: PetSpacing.s1 + 2),
                decoration: const BoxDecoration(
                  color: PetColors.coral,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Text(
                  items[index],
                  textScaler: PetType.fixedTextScaler,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.body,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
