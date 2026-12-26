import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_food_buy_store_providers.dart';
import '../pet_food/pet_food_buy_store_notifier.dart';
import '../pet_food/pet_food_messages.dart';
import '../store_task/nearby_store_models.dart';
import '../store_task/store_booking_target.dart';
import '../theme/pet_tokens.dart';
import '../widgets/nearby_store_row.dart';
import 'store_task_common.dart';

import '../theme/pet_typography.dart';

/// 套餐详情页底部的**「去哪买」区块**（2026-10-21）。
///
/// 用户口径（逐字）：「套餐详情页里面底下没有推荐线下购买门店的入口」→ 随后
/// 「套餐详情页下面的去哪买应该是个标题，然后下面就直接显示门店」。
///
/// 所以这里不是入口卡、也不开弹层：一行区块标题，标题下面直接按手机定位排列门店行；
/// 点门店复用全 App 同一份门店弹层（电话 / 营业时间 / 导航）。
///
/// 数据源（2026-10-28 起）：**服务端购买门店目录**为主表（`GET
/// /furball_home/orders/buy_stores`，装配见 `pet_food_buy_store_notifier.dart`），
/// 高德同名商家只补电话 / 营业时间 / 门店图 / 评分；纯高德商家不进表。
class PetFoodBuyStoresSection extends ConsumerStatefulWidget {
  const PetFoodBuyStoresSection({required this.messages, super.key});

  final PetFoodMessageCatalog messages;

  @override
  ConsumerState<PetFoodBuyStoresSection> createState() =>
      _PetFoodBuyStoresSectionState();
}

class _PetFoodBuyStoresSectionState
    extends ConsumerState<PetFoodBuyStoresSection> {
  /// 防止「进入页面」与「点重新定位」同时发起两轮检索。
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // 页面先出、再取定位与门店目录：定位权限 / 网络慢时不把套餐内容卡住。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_locateAndLoad());
    });
  }

  Future<void> _locateAndLoad({bool refreshLocation = false}) async {
    if (_busy) return;
    _busy = true;
    try {
      var location = ref.read(phoneLocationProvider).asData?.value;
      if (location == null || refreshLocation) {
        // 只有用户点「重试 / 重新定位」（refreshLocation = true）才弹系统定位权限框；
        // 进入页面时的自动取定位是静默检查（vivo 审核场景 7 口径，2026-11-11）。
        await ref
            .read(phoneLocationProvider.notifier)
            .refresh(requestPermission: refreshLocation);
        if (!mounted) return;
        location = ref.read(phoneLocationProvider).asData?.value;
      }
      if (location == null) return;
      await ref
          .read(petFoodBuyStoresProvider.notifier)
          .load(latitude: location.latitude, longitude: location.longitude);
    } finally {
      _busy = false;
    }
  }

  /// 点门店：复用全 App 的门店弹层（电话 / 营业时间 / 导航）。
  Future<void> _openStore(NearbyStore store) async {
    final messages = ref.read(storeTaskMessagesProvider);
    await showStoreBookingSheet(
      context,
      target: StoreBookingTarget.fromNearbyStore(store),
      messages: messages,
      sheetKey: const ValueKey('pet-food-store-sheet'),
      mapSheetKey: const ValueKey('pet-food-store-map'),
      mapOptionKeyPrefix: 'pet-food-store-map-option',
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final view = ref.watch(petFoodBuyStoresProvider);
    final location = ref.watch(phoneLocationProvider);
    final locating = location.isLoading;
    final loading = locating || view.status == PetFoodBuyStoresStatus.loading;
    final failed =
        !loading &&
        (view.status == PetFoodBuyStoresStatus.error || location.hasError);
    final stores = view.stores;

    return Column(
      key: const ValueKey('pet-food-buy-stores'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 用户口径 2026-10-21：「去哪买应该是个图标加标题，大一些」——图标 + 20 号
        // 粗体标题，不再放右侧「重新定位」，也不再写标题下的说明。
        Row(
          children: [
            // 用户口径 2026-10-22：「去哪买的图标要有抖动效果，图标再大一些」→
            // 「还是做那种从小变大，再恢复原来的效果」——24dp 静态图标 → 30dp 的
            // 「先缩小、再放大回原尺寸」脉冲小店招（见 [_PulsingStorefrontIcon]）。
            // 2026-10-27 再按「去哪买左边的图标大一些」把基准提到 36dp。
            const _PulsingStorefrontIcon(),
            const SizedBox(width: PetSpacing.s2),
            Expanded(
              child: Text(
                messages.buyStoresTitle,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.section,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
          ],
        ),
        // 标题与下面内容（转圈行 / 空态 / 门店列表）之间留 s5：用户口径 2026-10-22
        // 「整体再下移一些，离上面的去哪买太近了」——原来 12dp，标题几乎贴着内容。
        const SizedBox(height: PetSpacing.s5),
        if (loading)
          _loadingRow(messages)
        else if (failed) ...[
          SizedBox(
            width: double.infinity,
            child: Text(
              messages.buyStoresError,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: () => unawaited(_locateAndLoad(refreshLocation: true)),
              child: Text(messages.buyStoresRetry),
            ),
          ),
        ] else if (stores.isEmpty)
          SizedBox(
            width: double.infinity,
            child: Text(
              messages.buyStoresEmpty,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.title,
              ),
            ),
          )
        else
          for (final store in stores) ...[
            NearbyStoreRow(
              key: ValueKey('pet-food-store-${store.id}'),
              semanticLabel: messages.buyStoreSemantic(
                store.name,
                store.address,
              ),
              onTap: () => unawaited(_openStore(store)),
              name: store.name,
              address: store.address,
              photos: store.photos,
              meta: switch (store.distanceMeters) {
                final double distance => Text(
                  messages.buyStoreDistance(distance.round()),
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.micro,
                  ),
                ),
                _ => null,
              },
            ),
            const SizedBox(height: PetSpacing.s2),
          ],
        // 2026-10-27 用户口径（逐字）：「去除搭配套餐详情页最下面的门店信息来自高德的一行
        // 文案」——原来门店列表下面那句居中的 `buyStoresSourceNote`（「门店信息来自高德
        // 地图，营业情况以门店为准」）整行下线，门店列表到此为止。该文案在 2026-10-28
        // 随数据源改为「门店信息来自煤球宠物合作门店」，仍按用户口径保持下线。
      ],
    );
  }

  /// 定位 / 检索进行中的一行：转圈 + 文案**整组水平居中**。
  ///
  /// 用户口径 2026-10-21：「套餐详情页面底部[的]商家定位转圈应该在页面中间，现在在
  /// 最左边」——原来是一个左对齐的 Row（外层 Column 是 `crossAxisAlignment.start`），
  /// 16dp 的转圈贴在页面左缘；现在整组居中，文案仍排在转圈右侧。
  ///
  /// 用 `Flexible` 而不是 `Expanded`：文案短时 Row 的剩余空间才归 `center` 分配；
  /// 一旦用 `Expanded`，文字会吃掉整行，转圈又被顶回最左边。
  Widget _loadingRow(PetFoodMessageCatalog messages) {
    // 显式撑满整行再居中：外层 Column 是 `crossAxisAlignment.start`，Row 若按内容宽
    // 收缩，`mainAxisAlignment.center` 就只在那一小段里居中、整组仍贴着左边。
    return SizedBox(
      width: double.infinity,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: PetSpacing.s2),
          Flexible(
            child: Text(
              messages.buyStoresLoading,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「去哪买」标题前的小店招：36dp（2026-10-27 从 30 提到 36），**从小变大再恢复**的脉冲。
///
/// 用户口径 2026-10-22：「去哪买的图标要有抖动效果，图标再大一些」→ 随后「还是做那种
/// 从小变大，再恢复原来的效果」：不做左右摆动，改为缩放脉冲——0.86 倍缩到最小、
/// 放大到 1.12 倍、再回到基准，循环播放。
/// 关闭系统动效（`MediaQuery.disableAnimationsOf`）时停在原尺寸不动（§54）。
class _PulsingStorefrontIcon extends StatefulWidget {
  const _PulsingStorefrontIcon();

  @override
  State<_PulsingStorefrontIcon> createState() => _PulsingStorefrontIconState();
}

class _PulsingStorefrontIconState extends State<_PulsingStorefrontIcon>
    with SingleTickerProviderStateMixin {
  /// 一个来回的时长（720ms：快到读成「一跳一跳」，又不至于像故障闪烁）。
  static const Duration _period = Duration(milliseconds: 720);

  /// 缩到最小的比例。
  static const double _minScale = 0.86;

  /// 放到最大的比例（基准尺寸之上）。
  static const double _maxScale = 1.12;

  /// 图标基准边长（原 24 → 30 → 2026-10-27 用户口径「去哪买左边的图标大一些」再提到 36）。
  static const double _size = 36;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _period,
  );

  late final Animation<double> _scale = Tween<double>(
    begin: _minScale,
    end: _maxScale,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      return;
    }
    if (!_controller.isAnimating) {
      unawaited(_controller.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      // ⚠ `scale` 必须在 builder 里取：放到 build 外层只会在首次构建时算一次，
      // 之后动画每一帧拿的都是同一个值——图标看起来完全不动（用户反馈：「图标怎么
      // 没效果呀」）。关闭动效时按**原尺寸** 1.0 画，不停在略小的中间帧。
      builder: (context, child) {
        final scale = MediaQuery.disableAnimationsOf(context)
            ? 1.0
            : _scale.value;
        return Transform.scale(scale: scale, child: child);
      },
      // 2026-10-26 用户口径（附 `icon-shop.png`）：「搭配套餐里面的去哪买的左边的
      // 商店图标」——原来那枚单色 `LucideIcons.store` 换成成品贴纸（奶油店身 +
      // 珊瑚雨棚 + 爪印招牌），基准尺寸 30dp（2026-10-27 提到 36dp），「先缩后放」的
      // 脉冲动效原样保留。
      child: Image.asset(
        PetAssets.petFoodStoreIcon,
        width: _size,
        height: _size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        cacheWidth: (_size * 3).round(),
        excludeFromSemantics: true,
      ),
    );
  }
}
