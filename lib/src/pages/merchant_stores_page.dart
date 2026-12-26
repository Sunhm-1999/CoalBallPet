import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../activity/activity_location_service.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/merchant_providers.dart';
import '../merchant/merchant_failure.dart';
import '../merchant/merchant_messages.dart';
import '../merchant/merchant_models.dart';
import '../merchant/merchant_stores_notifier.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/pet_flat_button.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_pressable.dart';
import 'care_common.dart';
import 'merchant_common.dart';
import 'merchant_store_page.dart';

import '../theme/pet_typography.dart';

/// 附近门店（契约 §4.1）：类目 tab + 筛选条（排序 / 门店标签）+ 门店卡，定位 / 城市两条路径都能出列表。
///
/// 入口是护理笔记底部那条「看看附近 N 家门店」：2026-11-04 服务端下线旧的护理
/// 预约接口之后，这已是**唯一**的门店入口（旧链路与灰度开关一并删除，不再有回退
/// 分支）。
///
/// 数据源全部来自 `/furball_home/merchants/*`：类目 code 由服务端下发（不硬编码
/// 1..7），距离由服务端按 GCJ-02 算，价格是整数分（页面只在展示时转元）。
class MerchantStoresPage extends ConsumerStatefulWidget {
  const MerchantStoresPage({super.key});

  @override
  ConsumerState<MerchantStoresPage> createState() => _MerchantStoresPageState();
}

class _MerchantStoresPageState extends ConsumerState<MerchantStoresPage>
    with WidgetsBindingObserver {
  bool _loadScheduled = false;

  /// 刚把用户送去系统设置页：回到前台时自动补一次定位。
  ///
  /// 2026-11-17 用户口径（逐字）：「为啥我从系统开了权限后，返回到app后怎么还是定位
  /// 服务暂不可用」——只在「去开启」确实打开了系统页之后置位，避免用户从后台随便
  /// 切回来也重复发起定位。
  bool _awaitingSettingsReturn = false;

  /// 本页面实例是否已经为用户弹过一次系统定位授权框。
  ///
  /// 空态「去开启」的节奏（与养宠政策页同一套）：第一次点先弹系统授权框，
  /// 用户拒绝就停在空态；再点一次才打开系统设置页。避免「刚点拒绝就被拉去设置」
  /// 的打断感，也避免反复弹框骚扰（vivo 审核场景 7）。
  bool _permissionAsked = false;

  /// 「去开启」是否正在执行：系统授权框还开着时连点不能并发发起第二轮
  /// （否则第二轮会直接走到设置页，把授权框顶掉）。
  bool _enablingLocation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState != AppLifecycleState.resumed) return;
    if (!_awaitingSettingsReturn) return;
    _awaitingSettingsReturn = false;
    if (!mounted) return;
    // 从系统设置回来：权限可能已经打开，强制重新定位一次（成功即重拉门店列表）。
    // 这里只静默检查——用户没在设置里开定位时不在回前台的瞬间再弹系统框。
    unawaited(
      ref
          .read(merchantStoresProvider.notifier)
          .refreshLocation(requestPermission: false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(merchantStoresProvider.notifier).load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(merchantMessagesProvider);
    final state = ref.watch(merchantStoresProvider);
    // 2026-11-17 用户口径（逐字）：「我点击禁止，怎么还是弹出来了输入框…应该不会
    // 弹出来输入框，然后页面中间显示定位服务暂不可用的提示文案，下面是一个去开启
    // 的按钮」——定位被拒后不再自动弹城市输入弹层，改为空态里的「去开启」入口
    // （城市入口仍保留在定位行右侧，手动点才弹）。
    return CarePageScaffold(
      title: messages.storesTitle,
      scrollable: false,
      padding: const EdgeInsets.fromLTRB(
        PetSpacing.s3,
        PetSpacing.s3,
        PetSpacing.s3,
        0,
      ),
      // 2026-11-12 用户口径（逐字）：「如果一个附近门店都没有，应该也要有一个全部的
      // 匹配条件的展示吧，我看现在如果没有会把查询过滤隐藏掉。不需要隐藏。」——
      // 定位行、类目 tab 与排序 / 标签筛选条在任何状态下都保留（原来是整页短路，
      // 空态把这三层一起吃掉），空态只占列表区，见 [_showsNoPartnerStores]。
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _LocationLine(
            state: state,
            messages: messages,
            onRetryLocation: () => unawaited(
              ref.read(merchantStoresProvider.notifier).refreshLocation(),
            ),
            onPickCity: _pickCity,
          ),
          if (state.categories.isNotEmpty) ...[
            const SizedBox(height: PetSpacing.s2),
            _CategoryBar(
              state: state,
              messages: messages,
              onSelect: (code) => unawaited(
                ref.read(merchantStoresProvider.notifier).selectCategory(code),
              ),
            ),
          ],
          const SizedBox(height: PetSpacing.s2),
          _FilterBar(
            state: state,
            messages: messages,
            onSort: () => unawaited(_pickSort()),
            onTag: () => unawaited(_pickTag()),
          ),
          const SizedBox(height: PetSpacing.s2),
          Expanded(
            child: _showsNoPartnerStores(state)
                ? _emptyPartnerBody(messages)
                : _body(state: state, messages: messages),
          ),
        ],
      ),
    );
  }

  /// 列表区没有任何合作门店可展示（加载 / 失败 / 未定位都不算）：只留毛小球空态。
  ///
  /// 命中条件：空列表，或服务端回 `notFound`（`MerchantFailureKind.notFound`，
  /// 失败文案是「内容已经不在了。」）。
  ///
  /// 2026-11-10 用户口径（逐字）：「从手机截图查看，怎么还是有内容已经不在了和重试
  /// 按钮」——`notFound` 那份失败文案与重试按钮不再露出，一律按「暂无合作门店」空态
  /// 处理。加载中 / 网络失败 / 未定位（按城市找店）仍保留各自的提示与重试。
  ///
  /// 2026-11-12 起空态**只管列表区**：定位行、类目 tab 与排序 / 标签筛选条始终可见，
  /// 用户在没有门店时仍能换类目 / 排序 / 标签再看一次。
  bool _showsNoPartnerStores(MerchantStoresState state) {
    final contentGone =
        state.hasError && state.failure == MerchantFailureKind.notFound;
    return (state.isEmpty || contentGone) &&
        !(state.locationDenied && !state.usesCity);
  }

  /// 列表区的空态：毛小球 + 「暂无合作门店」（层级与筛选条之间整块留白），
  /// 下拉仍可刷新；筛选条留在上方，不随空态一起下线。
  Widget _emptyPartnerBody(MerchantMessages messages) {
    return RefreshIndicator(
      onRefresh: _refresh,
      color: PetColors.coral,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: MaoqiuOrbEmptyState(
              message: messages.emptyPartnerStores,
              keyPrefix: 'merchant-stores',
            ),
          ),
        ),
      ),
    );
  }

  Widget _body({
    required MerchantStoresState state,
    required MerchantMessages messages,
  }) {
    if (state.stores.isNotEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: PetColors.coral,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: PetSpacing.s3),
          itemCount: state.stores.length + (state.hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index >= state.stores.length) {
              return _LoadMoreFooter(
                loading: state.loadingMore,
                failed: state.loadMoreFailed,
                messages: messages,
                onLoadMore: () => unawaited(
                  ref.read(merchantStoresProvider.notifier).loadMore(),
                ),
              );
            }
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == state.stores.length - 1 ? 0 : PetSpacing.s3,
              ),
              child: _MerchantStoreCard(
                store: state.stores[index],
                messages: messages,
                onTap: () => _openStore(state.stores[index], state),
              ),
            );
          },
        ),
      );
    }
    if (state.locationDenied && !state.usesCity) {
      // 2026-11-17 用户口径（逐字）：「页面中间显示定位服务暂不可用的提示文案，下面是
      // 一个去开启的按钮」——未定位空态在列表区**垂直居中**（与「暂无合作门店」同一套
      // LayoutBuilder + ConstrainedBox 骨架），下拉刷新照常可用。
      return RefreshIndicator(
        onRefresh: _refresh,
        color: PetColors.coral,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              // 2026-11-17 用户口径（逐字）：「毛小球、文案和按钮整体上移一些」——
              // 居中后在底部垫 80dp：`Center` 把「内容 + 80」整体居中 ⇒ 内容中心比
              // 列表区正中高 40dp，整块空态上移一档。
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 80),
                  child: _NoLocationView(
                    messages: messages,
                    onEnableLocation: () => unawaited(_enableLocation()),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final Widget content;
    if (state.isLocating || state.isLoading) {
      content = const MerchantLoading();
    } else if (state.hasError) {
      content = MerchantFailureView(
        message: _failureMessage(state.failure, messages),
        messages: messages,
        onRetry: () =>
            unawaited(ref.read(merchantStoresProvider.notifier).refresh()),
      );
    } else {
      // 理论上到不了：空态已在 build 里短路到 [_emptyPartnerBody]；
      // 留一份同款兜底，避免任何路径下再露出旧的两行文字空态。
      content = MaoqiuOrbEmptyState(
        message: messages.emptyPartnerStores,
        keyPrefix: 'merchant-stores',
      );
    }
    // 空态 / 失败态也包一层可滚区：下拉刷新在任何状态下都能用（§39）。
    return RefreshIndicator(
      onRefresh: _refresh,
      color: PetColors.coral,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: PetSpacing.s6),
        children: <Widget>[content],
      ),
    );
  }

  Future<void> _refresh() =>
      ref.read(merchantStoresProvider.notifier).refresh();

  /// 空态「去开启」：先弹系统定位授权框，弹不动了才打开系统设置页。
  ///
  /// 2026-12-03 收口：附近门店不再在进页时申请定位权限（见
  /// `merchant_stores_notifier.dart` 的 `load`），授权入口只剩这个用户主动动作，
  /// 与全 App「使用时申请」的口径一致。分流：
  /// * 已授权（或从设置页开回来后）→ 直接重新定位、重拉列表；
  /// * 当前是 `permissionDenied` 且本页还没弹过框 → 弹系统授权框，结果由空态 /
  ///   定位行自己反映；
  /// * `deniedForever` / 定位服务关闭 → 打开对应的系统设置页
  ///   （Android 走 `app_settings_launcher.dart` 的 Activity intent，iOS 走 App 设置页）。
  Future<void> _enableLocation() async {
    if (_enablingLocation) return;
    _enablingLocation = true;
    try {
      final service = ref.read(activityLocationServiceProvider);
      final check = await service.ensureLocationAccess();
      if (!mounted) return;
      if (check.isReady) {
        await ref.read(merchantStoresProvider.notifier).refreshLocation();
        return;
      }
      if (check.status == PhoneLocationStatus.permissionDenied &&
          !_permissionAsked) {
        _permissionAsked = true;
        final after = await service.ensureLocationAccess(
          requestPermission: true,
        );
        if (!mounted) return;
        if (after.isReady) {
          await ref.read(merchantStoresProvider.notifier).refreshLocation();
        }
        return;
      }
      final opened = await service.openSettings(check);
      if (opened && mounted) _awaitingSettingsReturn = true;
    } finally {
      _enablingLocation = false;
    }
  }

  String _failureMessage(
    MerchantFailureKind? failure,
    MerchantMessages messages,
  ) {
    if (failure == null) return messages.storesFailed;
    final text = messages.failureText(failure);
    return text.isEmpty ? messages.storesFailed : text;
  }

  void _openStore(MerchantStore store, MerchantStoresState state) {
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => MerchantStorePage(
            request: MerchantStoreRequest(
              storeId: store.storeId,
              latitude: state.latitude,
              longitude: state.longitude,
            ),
            fallbackStore: store,
          ),
        ),
      ),
    );
  }

  /// 未定位 / 拒绝授权时的城市兜底（契约 §4.1-2）。
  Future<void> _pickCity() async {
    final messages = ref.read(merchantMessagesProvider);
    final city = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (_) => _CitySheet(
        messages: messages,
        initialCity: ref.read(merchantStoresProvider).city,
      ),
    );
    if (city == null || !mounted) return;
    await ref.read(merchantStoresProvider.notifier).searchCity(city);
  }

  /// 排序筛选：弹层里改选中项，收起后按新排序重拉第一页。
  Future<void> _pickSort() async {
    final messages = ref.read(merchantMessagesProvider);
    final sort = await showModalBottomSheet<MerchantSort>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (_) => _SortSheet(
        messages: messages,
        selected: ref.read(merchantStoresProvider).sort,
      ),
    );
    if (sort == null || !mounted) return;
    await ref.read(merchantStoresProvider.notifier).selectSort(sort);
  }

  /// 标签筛选：空串 = 全部标签，与服务端的 `storeTag` 口径一致。
  Future<void> _pickTag() async {
    final messages = ref.read(merchantMessagesProvider);
    final state = ref.read(merchantStoresProvider);
    final tag = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      builder: (_) => _TagSheet(
        messages: messages,
        tags: state.availableStoreTags,
        selected: state.selectedStoreTag,
      ),
    );
    if (tag == null || !mounted) return;
    await ref.read(merchantStoresProvider.notifier).selectStoreTag(tag);
  }
}

/// 定位行：已定位给「附近 N 家可约」，城市模式给城市名 + 说明，未定位给两个出口。
class _LocationLine extends StatelessWidget {
  const _LocationLine({
    required this.state,
    required this.messages,
    required this.onRetryLocation,
    required this.onPickCity,
  });

  final MerchantStoresState state;
  final MerchantMessages messages;
  final VoidCallback onRetryLocation;
  final VoidCallback onPickCity;

  @override
  Widget build(BuildContext context) {
    final String text;
    if (state.isLocating) {
      text = messages.locating;
    } else if (state.usesCity) {
      text = '${state.city} · ${messages.nearbyCount(state.total)}';
    } else if (state.locationDenied) {
      text = messages.locationDenied;
    } else {
      text = messages.nearbyCount(state.total);
    }
    // 2026-11-17 用户口径（逐字）：「为啥上面的定位服务暂不可用的右边还有按城市找店
    // 和重试按钮」——未定位时这两个小动作下线：页面已有的居中提示 + 「去开启」是唯一
    // 出口；只有「按城市展示」模式（用户手动选过城市）还保留换城市 / 重新定位。
    final showActions = !state.isLocating && state.usesCity;
    return Row(
      children: <Widget>[
        const Icon(LucideIcons.mapPin, size: 14, color: PetColors.textTertiary),
        const SizedBox(width: PetSpacing.s1),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.textTertiary,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        if (showActions) ...<Widget>[
          _TextAction(label: messages.useCityInstead, onTap: onPickCity),
          const SizedBox(width: PetSpacing.s2),
          _TextAction(label: messages.retry, onTap: onRetryLocation),
        ],
      ],
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.xs,
      onTap: onTap,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: PetSpacing.s1,
          vertical: PetSpacing.s1,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: PetType.fixedTextScaler,
          style: const TextStyle(
            color: PetColors.coral,
            fontSize: PetTextSize.micro,
            height: PetTextHeight.single,
            fontWeight: PetTextWeight.heavy,
          ),
        ),
      ),
    );
  }
}

/// 类目 tab：服务端字典 + 「全部」，横向滚动。
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.state,
    required this.messages,
    required this.onSelect,
  });

  final MerchantStoresState state;
  final MerchantMessages messages;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final categories = state.categories;
    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: PetSpacing.s2),
        itemBuilder: (context, index) {
          if (index == 0) {
            return MerchantPillChip(
              label: messages.allCategories,
              selected: state.selectedCategoryCode == 0,
              onTap: () => onSelect(0),
            );
          }
          final category = categories[index - 1];
          return MerchantPillChip(
            label: category.name,
            selected: state.selectedCategoryCode == category.code,
            onTap: () => onSelect(category.code),
          );
        },
      ),
    );
  }
}

/// 筛选条：把原来的「门店标签」与「排序」两排胶囊收成一排下拉触发，
/// 形式对齐电商列表（一条筛选栏 + 弹层选项），页面不再铺一长串同形胶囊。
///
/// 触发条始终显示排序；只有服务端下发的门店带过标签时才追加标签一项。
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.state,
    required this.messages,
    required this.onSort,
    required this.onTag,
  });

  final MerchantStoresState state;
  final MerchantMessages messages;
  final VoidCallback onSort;
  final VoidCallback onTag;

  @override
  Widget build(BuildContext context) {
    final tags = state.availableStoreTags;
    final sortLabel = messages.sortLabel(state.sort);
    final tagLabel = state.selectedStoreTag.isEmpty
        ? messages.allStoreTags
        : state.selectedStoreTag;
    return Container(
      height: PetSizes.controlSmall,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PetColors.taskSkinSurface,
        borderRadius: BorderRadius.circular(PetRadius.sm),
        border: Border.all(color: PetColors.taskSkinBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _FilterTrigger(
              label: sortLabel,
              active: state.sort != MerchantSort.distance,
              semanticLabel: '${messages.filterSortTitle}：$sortLabel',
              onTap: onSort,
            ),
          ),
          if (tags.isNotEmpty) ...<Widget>[
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: PetColors.taskSkinBorder,
            ),
            Expanded(
              child: _FilterTrigger(
                label: tagLabel,
                active: state.selectedStoreTag.isNotEmpty,
                semanticLabel: '${messages.filterTagTitle}：$tagLabel',
                onTap: onTag,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 筛选条里的一枚下拉触发：文字 + 下箭头，非默认选中时用珊瑚色标出。
class _FilterTrigger extends StatelessWidget {
  const _FilterTrigger({
    required this.label,
    required this.active,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final bool active;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.xs,
      clip: false,
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: TextStyle(
                  color: active ? PetColors.coral : PetColors.textSecondary,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.heavy,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              LucideIcons.chevronDown,
              size: 18,
              color: active ? PetColors.coral : PetColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 排序弹层：一行一档，选中档珊瑚淡底 + 勾选，收起后立即重排列表。
class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.messages, required this.selected});

  final MerchantMessages messages;
  final MerchantSort selected;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      padding: EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _FilterSheetTitle(title: messages.filterSortTitle),
          const SizedBox(height: PetSpacing.s2),
          for (final option in MerchantSort.values)
            Padding(
              padding: const EdgeInsets.only(bottom: PetSpacing.s1),
              child: _SortOption(
                label: messages.sortLabel(option),
                selected: option == selected,
                onTap: () => Navigator.of(context).pop(option),
              ),
            ),
        ],
      ),
    );
  }
}

class _SortOption extends StatelessWidget {
  const _SortOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      borderRadius: PetRadius.sm,
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: PetSizes.controlMedium,
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s3),
        decoration: BoxDecoration(
          // 2026-11-27 列表选中：白底 + 1.5dp 珊瑚发丝框；
          // 行尾原有勾选指示器保留，文字不再随选中换珊瑚色 / 加粗。
          color: selected ? PetListSelectStyle.face : null,
          border: selected ? PetListSelectStyle.border : null,
          borderRadius: BorderRadius.circular(PetRadius.sm),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: PetType.fixedTextScaler,
                style: const TextStyle(
                  color: PetColors.text,
                  fontSize: PetTextSize.caption,
                  height: PetTextHeight.single,
                  fontWeight: PetTextWeight.bold,
                ),
              ),
            ),
            if (selected)
              const Icon(LucideIcons.check, size: 18, color: PetColors.coral),
          ],
        ),
      ),
    );
  }
}

/// 标签弹层：首项「全部标签」，其余来自已加载门店的 `storeTags`。
///
/// 标签只增不减（见 [MerchantStoresState.availableStoreTags]），切换筛选后仍能切回全部。
class _TagSheet extends StatelessWidget {
  const _TagSheet({
    required this.messages,
    required this.tags,
    required this.selected,
  });

  final MerchantMessages messages;
  final List<String> tags;
  final String selected;

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      padding: EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _FilterSheetTitle(title: messages.filterTagTitle),
          const SizedBox(height: PetSpacing.s2),
          // 标签数量由门店数据决定，给一个上限后滚动，避免弹层顶到状态栏。
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.45,
            ),
            child: SingleChildScrollView(
              child: Wrap(
                spacing: PetSpacing.s2,
                runSpacing: PetSpacing.s2,
                children: <Widget>[
                  MerchantPillChip(
                    label: messages.allStoreTags,
                    selected: selected.isEmpty,
                    onTap: () => Navigator.of(context).pop(''),
                  ),
                  for (final tag in tags)
                    MerchantPillChip(
                      label: tag,
                      selected: selected == tag,
                      onTap: () => Navigator.of(context).pop(tag),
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

/// 两枚筛选弹层共用的标题行（与城市弹层同一档字号 / 字重）。
class _FilterSheetTitle extends StatelessWidget {
  const _FilterSheetTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      textScaler: PetType.fixedTextScaler,
      style: const TextStyle(
        color: PetColors.text,
        fontSize: PetTextSize.body,
        height: PetTextHeight.title,
        fontWeight: PetTextWeight.heavy,
      ),
    );
  }
}

/// 门店卡（2026-11-05 精简版）：封面 + 店名 / 营业状态 + 距离 + 服务介绍 +
/// 位置 + 营业时间。
///
/// 用户口径（2026-11-05，第二轮）：「列表高度太高」「附近门店不要展示有价格相关
/// 的东西」，只保留门店标题、营业状态、距离、大致服务介绍、位置和营业时间。
/// 因此这一版删掉评分 / 评价数 / 标签 / 起价 / 价目预告，封面从 96×144 收到
/// 88×88，右侧信息压成四行，卡片高度不再被竖版大图撑高。
///
/// 距离统一走 [CareStoreDistanceText]（12dp / w800 + 定位图标），`320m` /
/// `1.2km` 由服务端下发的米数格式化，未定位时整段不画。
class _MerchantStoreCard extends StatelessWidget {
  const _MerchantStoreCard({
    required this.store,
    required this.messages,
    required this.onTap,
  });

  /// 列表封面尺寸：方图 88，与右侧四行信息的高度基本齐平。
  static const double _coverSize = 88;

  final MerchantStore store;
  final MerchantMessages messages;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 服务介绍：类目 + 前三个服务名，回答「这家店大概能做什么」。
    // 类目为空时只留服务名，缺字段不留空点。
    final serviceLine = <String>[
      if (store.category.trim().isNotEmpty) store.category.trim(),
      ...store.serviceNames
          .map((name) => name.trim())
          .where((name) => name.isNotEmpty)
          .take(3),
    ].join(' · ');
    // 位置：服务端没下发地址时退回城市，至少让用户知道在哪个城市（不猜商圈）。
    final addressLine = store.address.trim().isNotEmpty
        ? store.address.trim()
        : store.city.trim();
    final hours = store.businessHours.trim();
    final distance = store.distanceLabel;
    final statusLabel = messages.openStatusLabel(store.openStatus);
    const metaStyle = TextStyle(
      color: PetColors.textSecondary,
      fontSize: PetTextSize.caption,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.bold,
    );
    const hintStyle = TextStyle(
      color: PetColors.textTertiary,
      fontSize: PetTextSize.micro,
      height: PetTextHeight.title,
      fontWeight: PetTextWeight.medium,
    );
    return PetPressable(
      borderRadius: PetRadius.card,
      onTap: onTap,
      clip: false,
      semanticLabel: <String>[
        store.name,
        if (statusLabel.isNotEmpty) statusLabel,
        if (distance.isNotEmpty) distance,
        if (serviceLine.isNotEmpty) serviceLine,
        if (addressLine.isNotEmpty) addressLine,
        if (hours.isNotEmpty) hours,
      ].join(messages.isEnglish ? ', ' : '，'),
      child: Container(
        padding: const EdgeInsets.all(PetSpacing.s3),
        decoration: BoxDecoration(
          color: PetColors.taskSkinSurface,
          borderRadius: BorderRadius.circular(PetRadius.card),
          border: Border.all(color: PetColors.taskSkinBorder),
          boxShadow: PetShadows.careCard,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // 封面（入驻门头照）为空时用门店头像兜底；两只都没有仍走包内占位插画。
            // 封面语义不变：有门头照就显示门头照（更像门店）。
            MerchantStoreCover(
              coverUrl: store.coverUrl.isNotEmpty
                  ? store.coverUrl
                  : store.avatarUrl,
              storeCode: store.storeCode,
              width: _coverSize,
              height: _coverSize,
            ),
            const SizedBox(width: PetSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          store.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.body,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: PetSpacing.s1),
                      MerchantOpenStatusPill(
                        status: store.openStatus,
                        messages: messages,
                      ),
                    ],
                  ),
                  if (serviceLine.isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s1 + 2),
                    Text(
                      serviceLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: PetType.fixedTextScaler,
                      style: metaStyle,
                    ),
                  ],
                  if (addressLine.isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s1 + 2),
                    Row(
                      children: <Widget>[
                        const Icon(
                          LucideIcons.mapPin,
                          size: 12,
                          color: PetColors.textTertiary,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            addressLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: PetType.fixedTextScaler,
                            style: hintStyle,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (distance.isNotEmpty || hours.isNotEmpty) ...[
                    const SizedBox(height: PetSpacing.s1 + 2),
                    Row(
                      children: <Widget>[
                        if (distance.isNotEmpty)
                          CareStoreDistanceText(distance: distance),
                        if (distance.isNotEmpty && hours.isNotEmpty)
                          const SizedBox(width: PetSpacing.s2),
                        if (hours.isNotEmpty)
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: <Widget>[
                                const Icon(
                                  LucideIcons.clock,
                                  size: 12,
                                  color: PetColors.textTertiary,
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    hours,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    textScaler: PetType.fixedTextScaler,
                                    style: hintStyle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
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

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({
    required this.loading,
    required this.failed,
    required this.messages,
    required this.onLoadMore,
  });

  final bool loading;
  final bool failed;
  final MerchantMessages messages;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: PetSpacing.s3),
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: PetSpacing.s3),
      child: Center(
        child: MerchantOutlineButton(
          label: failed ? messages.loadMoreFailed : messages.loadMore,
          onTap: onLoadMore,
        ),
      ),
    );
  }
}

/// 未定位空态：页面居中一句「定位暂时不可用」+ 一个「去开启」按钮。
///
/// 2026-11-17 用户口径（逐字）：「我点击禁止，怎么还是弹出来了输入框和定位服务暂
/// 不可用，应该不会弹出来输入框，然后页面中间显示定位服务暂不可用的提示文案，下面
/// 是一个去开启的按钮，点击后到对应的应用权限页面」——不再自动弹城市输入弹层，
/// 也不在这里放「按城市找店 / 重试」两个出口（城市入口留在定位行右侧）。
///
/// 2026-12-03 起按钮先弹系统授权框（还能弹时），弹不动了才去设置页，见
/// `_enableLocation`；本组件只负责视觉与回调，不自己判断权限。
class _NoLocationView extends StatelessWidget {
  const _NoLocationView({
    required this.messages,
    required this.onEnableLocation,
  });

  final MerchantMessages messages;
  final VoidCallback onEnableLocation;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('merchant-stores-no-location'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // 与养宠政策页的权限空态同款：毛小球 + 一句结论 + 一枚「去开启」小胶囊按钮。
        // 2026-11-17 用户口径（逐字）：「去开启和上面的文案咋那么远」——组件默认
        // 自带 32dp 底部留白，叠加原来的 8dp 间距变成 40dp；这里把组件留白归零，
        // 只留 12dp，按钮紧跟在文案下面。
        MaoqiuOrbEmptyState(
          message: messages.locationDenied,
          messageFontSize: 15,
          padding: EdgeInsets.zero,
          keyPrefix: 'merchant-stores-no-location',
        ),
        const SizedBox(height: PetSpacing.s3),
        // 2026-11-17 用户口径（逐字）：「去开启的按钮有点太宽了吧左右」→ 收窄后又
        // 「咋那么窄呀」——给一个居中的固定宽度：内容区约 358dp 的三分之一档
        // （180dp），比纯内容宽度舒展、又不顶到两边。
        SizedBox(
          width: 180,
          child: PetFlatButton(
            key: const ValueKey('merchant-stores-open-settings'),
            label: messages.openLocationSettings,
            onTap: onEnableLocation,
          ),
        ),
      ],
    );
  }
}

/// 城市输入弹层（契约 §4.1-2 的「选城市」）。
///
/// 服务端没有下发城市字典，这里只收一个城市名（不做硬编码城市白名单）；
/// 确定后按 `city` 重新请求门店列表。
class _CitySheet extends StatefulWidget {
  const _CitySheet({required this.messages, required this.initialCity});

  final MerchantMessages messages;
  final String initialCity;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialCity,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final city = _controller.text.trim();
    if (city.isEmpty) return;
    Navigator.of(context).pop(city);
  }

  @override
  Widget build(BuildContext context) {
    return PetBottomSheetSurface(
      padding: EdgeInsets.fromLTRB(
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4,
        PetSpacing.s4 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              widget.messages.citySheetTitle,
              textScaler: PetType.fixedTextScaler,
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.body,
                height: PetTextHeight.title,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.caption,
                fontWeight: PetTextWeight.bold,
              ),
              decoration: InputDecoration(
                hintText: widget.messages.cityFieldHint,
                labelText: widget.messages.cityFieldLabel,
                filled: true,
                fillColor: PetColors.taskSkinCanvas,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PetRadius.sm),
                  borderSide: const BorderSide(color: PetColors.taskSkinBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PetRadius.sm),
                  borderSide: const BorderSide(color: PetColors.taskSkinBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PetRadius.sm),
                  borderSide: const BorderSide(color: PetColors.coral),
                ),
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            Row(
              children: <Widget>[
                Expanded(
                  child: CarePrimaryButton(
                    label: widget.messages.cancel,
                    secondary: true,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: PetSpacing.s3),
                Expanded(
                  child: CarePrimaryButton(
                    label: widget.messages.cityConfirm,
                    onTap: _submit,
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
