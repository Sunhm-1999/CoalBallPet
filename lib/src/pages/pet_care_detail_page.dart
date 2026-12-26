import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/infrastructure_providers.dart';
import '../app/providers/pet_care_providers.dart';
import '../activity/activity_location_service.dart';
import '../care/care_item_plan.dart';
import '../home/home_controller_notifier.dart';
import '../home/home_models.dart';
import '../pet_archive/pet_reminder_models.dart';
import '../pet_care/pet_care_manual_record_sheet.dart';
import '../pet_care/pet_care_messages.dart';
import '../pet_care/pet_care_models.dart';
import '../pet_care/pet_care_store_tasks.dart';
import '../store_task/nearby_store_models.dart';
import '../store_task/store_booking_target.dart';
import '../store_task/store_task_controller_notifier.dart';
import '../theme/pet_tokens.dart';
import '../widgets/care_store_dock_bar.dart';
import '../widgets/comic_icon.dart';
import '../widgets/home_detail_frame.dart';
import '../widgets/nearby_store_row.dart';
import '../widgets/partner_empty_notice.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'care_note_page.dart';
import 'store_task_common.dart';

import '../theme/pet_typography.dart';

/// 本页字号的整体上浮档（用户口径 2026-10-27：「日常护理详情页的字号，整体大2号」）。
///
/// 只加在**这一页自己写的**样式上（hero / 护理知识 / 底部置底条），字号基数仍是
/// 全局 token（[PetType]）；顶栏标题、奖励领取卡、门店弹层这些跨页面共用的组件
/// 不跟着变——否则同一个组件在别的页面也会被这一页拖大，违反「一处视觉口径一处改」。
///
/// 汇总后的档位：micro 11→13、caption 12→14、label 14→16、section 20→22。
const double _fontBoost = 2;

/// 正文（描述 / 说明文字）在 [_fontBoost] 之上**再**上浮的档位（用户口径 2026-10-28：
/// 「正文部分，平均在增大2个字号」）。
///
/// 只加在正文那一族上：副标题、上次护理那组、护理知识的卡标题 / 序号 / 条目名 /
/// 条目正文。三处**不跟**：
/// * 护理项大标题（[PetType.section] + [_fontBoost] = 22）：它是这一页的标题，再涨就
///   和顶栏 18 的「护理详情」拉开不成比例；
/// * 「手动记录」按钮文字：那是操作文字，且按钮高固定 44dp，字号涨了会顶到内边距；
/// * 底部「附近门店」悬浮条：条内字号由本页传入，但条身总高是跨页常量
///   [careStoreDockTotalHeight]（护理笔记页与这一页的正文底部留白都按它算），
///   条内字号一动，两页的留白都要跟着改，不属于「这一页正文」的范围。
///
/// 汇总后的正文档位：micro 11→15、caption 12→16、label 14→18。
const double _bodyBoost = _fontBoost + 2;

/// 护理详情入口（兼容外壳）。
///
/// 2026-10-30 用户口径（图 1「护理详情」要与图 2「洗澡美容」一致）：能对上护理笔记
/// 类目的护理项，一律渲染 [CareNotePage]——也就是日常护理列表点进来那一页。这样首页
/// 护理气泡、洗澡记录页、待领取奖励、推送深链四个入口进到的都是同一页，不再各长一版。
///
/// 只有「梳毛」还没有护理笔记类目（护理笔记的类目表里没有这一项），继续走下面的原版
/// 详情 [_LegacyCareDetailPage]。
class PetCareDetailPage extends StatelessWidget {
  const PetCareDetailPage({required this.kind, super.key});

  final PetCareKind kind;

  @override
  Widget build(BuildContext context) {
    final category = careNoteCategoryOf(kind);
    if (category != null) return CareNotePage(category: category);
    return _LegacyCareDetailPage(
      key: const ValueKey('pet-care-detail-legacy'),
      kind: kind,
    );
  }
}

class _LegacyCareDetailPage extends ConsumerStatefulWidget {
  const _LegacyCareDetailPage({required this.kind, super.key});

  final PetCareKind kind;

  @override
  ConsumerState<_LegacyCareDetailPage> createState() =>
      _LegacyCareDetailPageState();
}

class _LegacyCareDetailPageState extends ConsumerState<_LegacyCareDetailPage> {
  String? _loadedPetId;

  /// 已触发高德补全的「护理项关键词 + 定位坐标」：同一组合只触发一次，
  /// 换护理项或定位变了都会重新检索。
  String? _searchedNearbyKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(storeTaskStateProvider.notifier).load());
      unawaited(ref.read(phoneLocationProvider.notifier).refresh());
    });
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(petCareMessagesProvider);
    final (selectedPet, pets) = ref.watch(
      homePageStateProvider.select(
        (state) => (state.snapshot?.pet, state.pets),
      ),
    );
    final pet = _currentPet(selectedPet, pets);
    final petId = pet?.petId ?? 'current-pet';
    if (_loadedPetId != petId) {
      _loadedPetId = petId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _loadedPetId != petId) return;
        unawaited(ref.read(petCareRecordsProvider.notifier).load(petId));
      });
    }
    final plan = messages
        .planFor(pet?.breed)
        .firstWhere((item) => item.kind == widget.kind);
    final localRecord = ref.watch(
      petCareRecordsProvider.select(
        (state) => state.recordFor(petId, widget.kind),
      ),
    );
    final nearby = ref.watch(nearbyPetCareStoresProvider(widget.kind));
    final location = ref.watch(phoneLocationProvider);
    final stores = nearby.stores;
    final hasPartnerTasks = ref.watch(
      storeTaskStateProvider.select(
        (state) =>
            matchingPetCareStoreTasks(widget.kind, state.tasks).isNotEmpty,
      ),
    );
    // 账号级合作门店目录里有没有门店（不限护理项）：用来区分两种空态（用户口径
    // 2026-10-12）——目录为空 = 平台还没有合作门店，置底条与弹层沿用「严选合作门店」
    // 提示色块；目录有门店、只是都不支持当前护理项时，标题仍是「附近支持XX的门店」，
    // 正文写「附近暂无支持XX的门店」（见 `_NearbyCareStoresSheet`）。
    final hasPartnerStores = ref.watch(
      storeTaskStateProvider.select((state) => state.tasks.isNotEmpty),
    );
    if (hasPartnerTasks) {
      _scheduleNearbySearch(location.asData?.value);
    }
    // 账号级门店任务未携带 petId，不能作为这只宠物的护理历史。
    final lastCareAt = localRecord?.occurredAtUtc;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // 「附近门店」从正文末尾改成常驻底部（用户口径 2026-10-27）；2026-10-28 按用户
    // 口径「参考图 2 的样式」改成四周留白的悬浮条：条上只留模块名 + **最近一家**门店
    // （或加载 / 空态 / 失败那句），整条点开完整名单。
    final nearestStore = stores.isEmpty ? null : stores.first;
    final noNearbyPartnerStores =
        nearby.status == StoreTaskLoadStatus.ready &&
        stores.isEmpty &&
        !hasPartnerStores;
    // 条上可见标题用短的那句（「附近门店」，见 nearbyStoresBarTitle）；完整模块名
    // （「附近支持XX的门店」/「严选合作门店」）只留给读屏与弹层表头——16dp 下完整
    // 标题在 360dp 宽的机型上会被省略号切掉。
    final nearbyBarSemanticTitle = noNearbyPartnerStores
        ? messages.nearbyPartnerStoresTitle
        : messages.nearbyStores(widget.kind);
    final nearbyBarDetail = nearestStore == null
        ? switch (nearby.status) {
            StoreTaskLoadStatus.loading => messages.nearbyStoreLoading,
            StoreTaskLoadStatus.error => messages.nearbyStoreUnavailable,
            // 目录里没有合作门店 / 有合作门店但都不支持这一项，是两种空态。
            StoreTaskLoadStatus.ready =>
              noNearbyPartnerStores
                  ? messages.nearbyPartnerStoreEmpty
                  : messages.nearbyStoreEmpty(widget.kind),
          }
        : switch (nearestStore.distanceMeters) {
            final double distance =>
              '${nearestStore.name} · ${messages.storeDistance(distance)}',
            // 无定位 / 门店无坐标时不伪造距离，只报门店名（与列表行口径一致）。
            _ => nearestStore.name,
          };

    return HomeDetailFrame(
      title: messages.detailTitle,
      messages: ref.watch(homeMessagesProvider),
      backSemanticLabel: messages.detailBackSemantic,
      child: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(
              PetSizes.pageGutter,
              PetSpacing.s4,
              PetSizes.pageGutter,
              // 悬浮条压在正文之上：条身 + 上下留白 + 安全区 + 一档间距，
              // 滚到最底时最后一张卡停在条的上方，不被盖住。
              safeBottom + careStoreDockTotalHeight + PetSpacing.s4,
            ),
            children: [
              _CareDetailHero(
                plan: plan,
                petName: pet?.name ?? '',
                breed: messages.breedLabel(pet?.breed),
                lastCareAt: lastCareAt,
                recordSource: localRecord?.source,
                messages: messages,
                onRecord: () => unawaited(
                  showPetCareManualRecordSheet(
                    context: context,
                    ref: ref,
                    petId: petId,
                    kind: widget.kind,
                    messages: messages,
                  ),
                ),
              ),
              const SizedBox(height: PetSpacing.s3),
              // 门店从正文里搬到底部置底条之后，护理知识就是正文最后一张卡，
              // 不再需要按入口分「门店在前 / 知识在前」两种次序。
              _CareKnowledgeCard(plan: plan, messages: messages),
            ],
          ),
          // 附近门店：四周留白的悬浮条（2026-10-28 按用户口径「参考图 2 的样式」，
          // 与护理笔记页共用同一份 `CareStoreDockBar`），整条点开完整名单弹层。
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: CareStoreDockBar(
              key: const ValueKey('pet-care-nearby-stores'),
              title: messages.nearbyStoresBarTitle,
              detail: nearbyBarDetail,
              semanticLabel: messages.nearbyStoresBarSemantic(
                nearbyBarSemanticTitle,
                nearbyBarDetail,
              ),
              titleStyle: const TextStyle(
                color: PetColors.text,
                fontSize: PetTextSize.label + _fontBoost,
                fontWeight: PetTextWeight.heavy,
              ),
              detailStyle: const TextStyle(
                color: PetColors.textSecondary,
                fontSize: PetTextSize.micro + _fontBoost,
                fontWeight: PetTextWeight.medium,
              ),
              onTap: () => unawaited(_openNearbyStoresSheet(petId)),
            ),
          ),
        ],
      ),
    );
  }

  /// 打开「附近门店」完整名单弹层（用户口径 2026-10-27：小模块改成常驻底部）。
  ///
  /// 弹层里保留改前那张卡的全部内容（定位提示 / 门店行 / 来源说明 / 查询附近），
  /// 门店数据按 provider 现算，加载与重试在弹层里即时更新；点门店仍走同一份
  /// 门店弹层（电话预约 / 导航 / 扫码）。
  Future<void> _openNearbyStoresSheet(String petId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: PetColors.modalScrim,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) => _NearbyCareStoresSheet(
        kind: widget.kind,
        onRetry: () => unawaited(_retryNearbyStores()),
        onLocate: () => unawaited(_locateAndSearch()),
        onOpen: (store) => unawaited(_openStore(store, petId)),
      ),
    );
  }

  /// 有合作门店时，取得定位后用高德补全同名门店资料；同一坐标只触发一次。
  void _scheduleNearbySearch(PhoneLocationSnapshot? location) {
    if (location == null || !_hasPartnerTasks) return;
    final key =
        '${amapNearbyKeywordsFor(widget.kind)}#'
        '${location.latitude},${location.longitude},${location.accuracyM}';
    if (key == _searchedNearbyKey) return;
    _searchedNearbyKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_searchNearbyStores(location));
    });
  }

  Future<void> _searchNearbyStores(PhoneLocationSnapshot location) {
    return ref
        .read(
          nearbyStoreSearchProvider(
            amapNearbyKeywordsFor(widget.kind),
          ).notifier,
        )
        .search(latitude: location.latitude, longitude: location.longitude);
  }

  /// 「查询附近」：重新取定位；坐标没变（值相等）也要再检索一次，
  /// 否则用户点它得不到任何反馈。
  ///
  /// 用户主动点按钮才允许弹系统定位权限框（`requestPermission: true`）；
  /// 进入页面时的自动取定位是静默检查（vivo 审核场景 7 口径，2026-11-11）。
  Future<void> _locateAndSearch() async {
    await ref
        .read(phoneLocationProvider.notifier)
        .refresh(requestPermission: true);
    if (!mounted) return;
    final location = ref.read(phoneLocationProvider).asData?.value;
    if (location == null || !_hasPartnerTasks) return;
    await _searchNearbyStores(location);
  }

  /// 失败重试：门店任务与附近商家两路都重来。
  Future<void> _retryNearbyStores() async {
    await ref.read(storeTaskStateProvider.notifier).load();
    if (!mounted || !_hasPartnerTasks) return;
    final location = ref.read(phoneLocationProvider).asData?.value;
    if (location != null) {
      await _searchNearbyStores(location);
      return;
    }
    await ref
        .read(phoneLocationProvider.notifier)
        .refresh(requestPermission: true);
    if (!mounted) return;
    final refreshed = ref.read(phoneLocationProvider).asData?.value;
    if (refreshed != null) await _searchNearbyStores(refreshed);
  }

  bool get _hasPartnerTasks => matchingPetCareStoreTasks(
    widget.kind,
    ref.read(storeTaskStateProvider).tasks,
  ).isNotEmpty;

  Future<void> _openStore(NearbyStore store, String petId) async {
    final target = StoreBookingTarget.fromNearbyStore(store);
    final messages = ref.read(storeTaskMessagesProvider);
    // 门店弹层的三段流程（门店信息 → 电话预约 → 记下到店时间）都在弹层内走完，
    // 与动作学习页的「周边宠物学校」、线下任务详情页共用同一份（AGENTS §56）；
    // 只有扫码核销属于本页自己的链路，因此这里只接管 scan。
    await showStoreBookingSheet(
      context,
      target: target,
      messages: messages,
      sheetKey: const ValueKey('pet-care-store-sheet'),
      mapSheetKey: const ValueKey('pet-care-map-picker'),
      mapOptionKeyPrefix: 'pet-care-map-option',
      // 这条预约落到**当前护理项**上：洗澡 / 驱虫复用档案页已有的两个 kind，
      // 其余四项走 storeCare + 护理项（见 storeBookingReminderKey）。
      onBookAppointment: (initial) {
        final key = storeBookingReminderKey(widget.kind);
        return bookStoreVisitAppointment(
          context,
          ref: ref,
          petId: petId,
          kind: key.kind,
          subject: key.subject,
          storeName: target.title,
          sheetTitle: messages.storeSheetBookTitle,
          failedMessage: messages.storeSheetBookFailed,
          initial: initial,
        );
      },
    );
  }
}

class _CareDetailHero extends StatelessWidget {
  const _CareDetailHero({
    required this.plan,
    required this.petName,
    required this.breed,
    required this.lastCareAt,
    required this.recordSource,
    required this.messages,
    required this.onRecord,
  });

  final PetCarePlanItem plan;
  final String petName;
  final String breed;
  final DateTime? lastCareAt;
  final PetCareRecordSource? recordSource;
  final PetCareMessageCatalog messages;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('pet-care-detail-hero'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            PetColors.taskHeroGradientStart,
            PetColors.taskHeroGradientEnd,
          ],
        ),
        borderRadius: BorderRadius.circular(PetRadius.cardLarge),
        border: Border.all(color: PetColors.surface),
        boxShadow: PetShadows.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: PetSizes.touchTarget,
                height: PetSizes.touchTarget,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: PetColors.surface,
                  shape: BoxShape.circle,
                ),
                child: ComicIcon(
                  petCareIcon(plan.kind),
                  color: PetColors.coral,
                  size: 23,
                ),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.title,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.text,
                        fontSize: PetTextSize.section + _fontBoost,
                        height: PetTextHeight.single,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      '${petName.isEmpty ? breed : '$petName · $breed'}｜${plan.cadence}',
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption + _bodyBoost,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PetSpacing.s4),
          Container(
            padding: const EdgeInsets.all(PetSpacing.s3),
            decoration: BoxDecoration(
              color: PetColors.surface.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(PetRadius.sm),
            ),
            child: Row(
              children: [
                const ComicIcon(
                  LucideIcons.history,
                  color: PetColors.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        messages.lastCareLabel,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.micro + _bodyBoost,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        lastCareAt == null
                            ? messages.noCareRecord
                            : messages.lastCareDate(lastCareAt!.toLocal()),
                        key: const ValueKey('pet-care-last-record'),
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.label + _bodyBoost,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      if (recordSource != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          recordSource == PetCareRecordSource.storeCheckIn
                              ? messages.verifiedRecord
                              : messages.manualRecordSource,
                          textScaler: PetType.fixedTextScaler,
                          style: const TextStyle(
                            color: PetColors.textTertiary,
                            fontSize: PetTextSize.micro + _bodyBoost,
                            fontWeight: PetTextWeight.medium,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // 材质换成全 App 唯一的珊瑚玻璃胶囊（[PetPrimaryActionButton]，
                // 用户口径 2026-10-15）：单行文案按钮直接走共享按钮。几何沿用原值
                // ——可见高 = 原 `minHeight` `PetSizes.touchTarget`、横向内边距
                // `PetSpacing.s3`、字号 `PetType.caption`、字重 w900；原
                // `minWidth: PetSizes.touchTarget` 由「文案 + 左右内边距」自然满足
                // （远超 44dp，不另加死约束），圆角并入规范的 [PetRadius.control]。
                // 原实现是 `PetPressable` 默认按压反馈，这里不覆盖 `feedback`。
                PetPrimaryActionButton(
                  key: const ValueKey('pet-care-manual-record'),
                  label: messages.manualRecord,
                  onTap: onRecord,
                  height: PetSizes.touchTarget,
                  fontSize: PetTextSize.caption + _fontBoost,
                  fontWeight: PetTextWeight.heavy,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: PetSpacing.s3,
                  ),
                  semanticLabel: messages.manualRecord,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CareKnowledgeCard extends StatelessWidget {
  const _CareKnowledgeCard({required this.plan, required this.messages});

  final PetCarePlanItem plan;
  final PetCareMessageCatalog messages;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('pet-care-knowledge'),
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: PetColors.surface,
        borderRadius: BorderRadius.circular(PetRadius.card),
        border: Border.all(color: PetColors.surfaceBorder),
        boxShadow: PetShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            messages.knowledgeTitle,
            textScaler: PetType.fixedTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.label + _bodyBoost,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          for (var index = 0; index < plan.sections.length; index++) ...[
            const SizedBox(height: PetSpacing.s3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: PetColors.peach,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.micro + _bodyBoost,
                      fontWeight: PetTextWeight.heavy,
                    ),
                  ),
                ),
                const SizedBox(width: PetSpacing.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.sections[index].title,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.caption + _bodyBoost,
                          fontWeight: PetTextWeight.heavy,
                        ),
                      ),
                      const SizedBox(height: PetSpacing.s1),
                      Text(
                        plan.sections[index].body,
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.caption + _bodyBoost,
                          height: PetTextHeight.body,
                          fontWeight: PetTextWeight.medium,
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
    );
  }
}

/// 底部置底条点开的「附近门店」完整名单（用户口径 2026-10-27）。
///
/// 内容与改前正文末尾那张卡一致（定位提示 / 门店行 / 来源说明 / 查询附近），
/// 只是外壳从卡面换成白底弹层；数据仍按 provider 现算，加载、重试、查询附近在
/// 弹层里都能即时看到变化。点门店行继续走原来那份门店弹层。
class _NearbyCareStoresSheet extends ConsumerWidget {
  const _NearbyCareStoresSheet({
    required this.kind,
    required this.onRetry,
    required this.onLocate,
    required this.onOpen,
  });

  final PetCareKind kind;
  final VoidCallback onRetry;
  final VoidCallback onLocate;
  final ValueChanged<NearbyStore> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(petCareMessagesProvider);
    final storeMessages = ref.watch(storeTaskMessagesProvider);
    final nearby = ref.watch(nearbyPetCareStoresProvider(kind));
    final location = ref.watch(phoneLocationProvider);
    final hasPartnerStores = ref.watch(
      storeTaskStateProvider.select((state) => state.tasks.isNotEmpty),
    );
    final stores = nearby.stores;
    final status = nearby.status;
    // 平台还没有任何合作门店：沿用「严选合作门店 → 暂无合作门店」提示色块。
    final noPartnerStores =
        status == StoreTaskLoadStatus.ready &&
        stores.isEmpty &&
        !hasPartnerStores;
    final locationHint = location.isLoading
        ? messages.locatingStores
        : location.asData?.value == null
        ? messages.locationUnavailable
        : messages.locationSorted;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return ConstrainedBox(
      // 名单可以很长：弹层最高到屏幕的八成，其余交给内部滚动。
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      child: PetBottomSheetSurface(
        key: const ValueKey('pet-care-nearby-stores-sheet'),
        padding: EdgeInsets.fromLTRB(18, 20, 18, 18 + safeBottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: PetSizes.controlSmall,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    noPartnerStores
                        ? messages.nearbyPartnerStoresTitle
                        : messages.nearbyStores(kind),
                    textAlign: TextAlign.center,
                    textScaler: PetType.fixedTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.body,
                      height: PetTextHeight.title,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: PrototypeDialogCloseButton(
                      semanticLabel: messages.nearbyStoresClose,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PetSpacing.s3),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      messages.nearbyStoreHint,
                      textScaler: PetType.fixedTextScaler,
                      style: const TextStyle(
                        color: PetColors.textSecondary,
                        fontSize: PetTextSize.caption,
                        height: PetTextHeight.title,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                    // 加载中整块等：不要先把已到的半张表渲染出来再补
                    // （见 nearbyPetCareStoresProvider）。
                    if (noPartnerStores) ...[
                      const SizedBox(height: PetSpacing.s3),
                      // 空名单提示块与动作学习「严选合作学校」共用一份实现
                      // （AGENTS §56 / §57）：浅桃底 + 桃色描边圆角块 = 桃底圆形
                      // 门店图 + 粗体标题 + 定位说明。
                      PartnerEmptyNotice(
                        panelKey: const ValueKey(
                          'pet-care-partner-stores-empty',
                        ),
                        icon: LucideIcons.store,
                        title: messages.nearbyPartnerStoreEmpty,
                        hint: locationHint,
                      ),
                    ] else if (status == StoreTaskLoadStatus.loading ||
                        stores.isEmpty) ...[
                      const SizedBox(height: PetSpacing.s3),
                      Text(
                        switch (status) {
                          StoreTaskLoadStatus.loading =>
                            messages.nearbyStoreLoading,
                          StoreTaskLoadStatus.error =>
                            messages.nearbyStoreUnavailable,
                          // 目录里有合作门店，只是都不支持当前护理项
                          // （用户口径 2026-10-12）。
                          StoreTaskLoadStatus.ready =>
                            messages.nearbyStoreEmpty(kind),
                        },
                        textScaler: PetType.fixedTextScaler,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.caption,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                      if (status == StoreTaskLoadStatus.error)
                        TextButton(
                          onPressed: onRetry,
                          child: Text(messages.retry),
                        ),
                    ] else
                      for (final store in stores) ...[
                        const SizedBox(height: PetSpacing.s3),
                        // 行骨架与动作学习页「周边宠物学校」共用（AGENTS §56）：
                        // 两处只有名称下方那行补充信息不同——这里放「距你约 X 公里」。
                        NearbyStoreRow(
                          key: ValueKey('pet-care-store-${store.id}'),
                          semanticLabel: storeMessages.nearbyStoreLine(store),
                          onTap: () => onOpen(store),
                          name: store.name,
                          address: store.address,
                          photos: store.photos,
                          meta: switch (store.distanceMeters) {
                            final double distance => Text(
                              messages.storeDistance(distance),
                              style: const TextStyle(
                                color: PetColors.textSecondary,
                                fontSize: PetTextSize.micro,
                              ),
                            ),
                            _ => null,
                          },
                        ),
                      ],
                    if (!noPartnerStores) ...[
                      const SizedBox(height: PetSpacing.s2),
                      Text(
                        locationHint,
                        style: const TextStyle(
                          color: PetColors.textSecondary,
                          fontSize: PetTextSize.micro,
                        ),
                      ),
                    ],
                    const SizedBox(height: PetSpacing.s1),
                    Text(
                      messages.nearbyStoreSourceNote,
                      style: const TextStyle(
                        color: PetColors.textTertiary,
                        fontSize: PetTextSize.micro,
                      ),
                    ),
                    TextButton(
                      onPressed: location.isLoading ? null : onLocate,
                      child: Text(messages.locateStores),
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

IconData petCareIcon(PetCareKind kind) => switch (kind) {
  PetCareKind.bath => LucideIcons.bath,
  PetCareKind.brushing => LucideIcons.sparkles,
  PetCareKind.ears => LucideIcons.ear,
  PetCareKind.dental => LucideIcons.brushCleaning,
  PetCareKind.nails => LucideIcons.scissors,
  PetCareKind.deworming => LucideIcons.shield,
};

HomePet? _currentPet(HomePet? selected, List<HomePet> pets) {
  if (selected != null) return selected;
  return pets.isEmpty ? null : pets.first;
}
