import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/providers/app_providers.dart';
import '../../../app/providers/app_foreground_provider.dart';
import '../../../app/providers/infrastructure_providers.dart';
import '../../../app/providers/navigation_providers.dart';
import '../../../home/home_controller_notifier.dart';
import '../../../home/home_models.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/health_dashboard_tokens.dart';
import '../../../theme/pet_header_identity_tokens.dart';
import '../../../theme/pet_tokens.dart';
import '../../../theme/pet_typography.dart';
import '../../../widgets/pet_header_switcher.dart';
import '../../../widgets/tab_shell_bridge.dart';
import '../../domain/health_goals.dart';
import '../../domain/health_models.dart';
import '../../domain/health_summary_models.dart';
import '../health_messages.dart';
import '../providers/health_goals_provider.dart';
import '../providers/health_overview_provider.dart';
import '../providers/health_pet_provider.dart';
import '../providers/health_summary_provider.dart';
import '../widgets/health_domain_cards.dart';
import '../widgets/health_goal_sheet.dart';
import '../widgets/health_hero_card.dart';
import '../widgets/health_summary_section.dart';
import 'health_domain_detail_page.dart';

/// 「健康」Tab。
///
/// 页面只展示记录下来的实际值：顶部三态是今日数据，下方领域卡按“最近一次
/// 有数据的快照”位置展示；健康摘要走独立接口，按周期日均值展示环比变化。
/// 页面不判断正常 / 关注 / 异常。
class HealthTabPage extends ConsumerStatefulWidget {
  const HealthTabPage({this.tabShellBridge, super.key});

  final TabShellBridge? tabShellBridge;

  @override
  ConsumerState<HealthTabPage> createState() => _HealthTabPageState();
}

class _HealthTabPageState extends ConsumerState<HealthTabPage>
    with AutomaticKeepAliveClientMixin {
  static const _domains = <HealthDomain>[
    HealthDomain.exercise,
    HealthDomain.feeding,
    HealthDomain.sleep,
    HealthDomain.weight,
    HealthDomain.temperature,
    HealthDomain.toilet,
    HealthDomain.camera,
    HealthDomain.gait,
  ];

  final ScrollController _scrollController = ScrollController();
  final Map<HealthDomain, GlobalKey> _domainKeys = <HealthDomain, GlobalKey>{
    for (final domain in _domains) domain: GlobalKey(),
  };

  HealthHeroLens _lens = HealthHeroLens.rings;
  DateTime? _lastRefreshDay;
  bool _healthOverviewLoadedOnce = false;
  bool _healthSummaryLoadedOnce = false;
  Timer? _midnightTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _attachBridge();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(selectedTabProvider) == MainTabIndex.health) {
        _refreshTodayIfNeeded();
      }
    });
    _scheduleMidnightRefresh();
    ref.listenManual<int>(selectedTabProvider, (previous, next) {
      if (next != MainTabIndex.health) return;
      _scheduleMidnightRefresh();
      _refreshTodayIfNeeded();
    });
    ref.listenManual<bool>(appForegroundProvider, (previous, next) {
      if (!next || ref.read(selectedTabProvider) != MainTabIndex.health) return;
      _refreshTodayIfNeeded();
      _scheduleMidnightRefresh();
    });
    ref.listenManual<HomePet?>(healthPetProvider, (previous, next) {
      if (previous?.petId == next?.petId) return;
      if (!mounted) return;
      setState(() {
        _lens = HealthHeroLens.rings;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
    });
  }

  @override
  void didUpdateWidget(covariant HealthTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabShellBridge != widget.tabShellBridge) {
      oldWidget.tabShellBridge?.detach();
      _attachBridge();
    }
  }

  void _attachBridge() {
    widget.tabShellBridge?.attach(
      scrollToTop: _scrollToTop,
      routePopAllowed: _allowsPop,
    );
  }

  /// 每日刷新一次：进入健康 Tab 或跨日后刷新首页快照，并让 mock 健康概览与
  /// 独立摘要重新取数。界面本身不轮询，符合“每日一刷新”的口径。
  void _refreshTodayIfNeeded() {
    if (!mounted) return;
    final now = ref.read(appClockProvider)();
    final day = DateTime(now.year, now.month, now.day);
    if (_lastRefreshDay == day) return;
    _lastRefreshDay = day;
    unawaited(ref.read(homePageStateProvider.notifier).refreshDashboard());
    if (_healthOverviewLoadedOnce) {
      ref.invalidate(healthOverviewProvider);
    } else {
      _healthOverviewLoadedOnce = true;
    }
    if (_healthSummaryLoadedOnce) {
      ref.invalidate(healthSummaryProvider);
    } else {
      _healthSummaryLoadedOnce = true;
    }
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final now = ref.read(appClockProvider)();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    final wait = nextDay.difference(now) + const Duration(seconds: 1);
    _midnightTimer = Timer(
      wait.isNegative ? const Duration(seconds: 1) : wait,
      () {
        _lastRefreshDay = null;
        if (!mounted) return;
        if (ref.read(selectedTabProvider) == MainTabIndex.health) {
          _refreshTodayIfNeeded();
        }
        _scheduleMidnightRefresh();
      },
    );
  }

  void _selectLens(HealthHeroLens lens) {
    if (lens == _lens) return;
    setState(() => _lens = lens);
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    unawaited(
      _scrollController.animateTo(
        0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : PetMotion.normal,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  bool _allowsPop() => true;

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    _midnightTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _openHomeTab() {
    ref.read(selectedTabProvider.notifier).select(MainTabIndex.home);
  }

  void _openDevices() {
    ref.read(selectedTabProvider.notifier).select(MainTabIndex.devices);
  }

  void _openDomainDetails(HealthDomain domain) {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => HealthDomainDetailPage(domain: domain),
        ),
      ),
    );
  }

  Future<void> _openGoalSheet(HomePet pet, HealthMessages messages) async {
    final key = (petId: pet.petId, species: pet.species);
    if (_lens == HealthHeroLens.petals) {
      final result = await showHealthDietGoalsSheet(
        context: context,
        initial: ref.read(healthDietGoalsProvider(key)),
        defaults: HealthDietGoals.defaultsFor(pet.species),
        messages: messages,
      );
      if (result == null || !mounted) return;
      final currentPet = ref.read(healthPetProvider);
      if (currentPet?.petId != pet.petId) return;
      await ref.read(healthDietGoalsProvider(key).notifier).save(result);
      return;
    }
    final result = await showHealthRingGoalsSheet(
      context: context,
      initial: ref.read(healthGoalsProvider(key)),
      defaults: HealthGoals.defaultsFor(pet.species),
      messages: messages,
    );
    if (result == null || !mounted) return;
    final currentPet = ref.read(healthPetProvider);
    if (currentPet?.petId != pet.petId) return;
    await ref.read(healthGoalsProvider(key).notifier).save(result);
  }

  void _scrollToDomain(HealthDomain domain) {
    final target = _domainKeys[domain]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : PetMotion.normal,
      curve: Curves.easeOutCubic,
      alignment: 0.06,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final pet = ref.watch(healthPetProvider);
    final commonMessages = ref.watch(commonMessagesProvider);
    final messages = HealthMessages(ref.watch(appLanguageProvider));
    final overviewAsync = ref.watch(healthOverviewProvider);
    final summaryAsync = ref.watch(healthSummaryProvider);
    final goals = pet == null
        ? null
        : ref.watch(
            healthGoalsProvider((petId: pet.petId, species: pet.species)),
          );
    final dietGoals = pet == null
        ? null
        : ref.watch(
            healthDietGoalsProvider((petId: pet.petId, species: pet.species)),
          );

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: HealthDashboardColors.pageBackground,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (pet != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PetSizes.pageGutter,
                ),
                child: _HealthActionBar(
                  leading: const PetHeaderSwitcher(
                    keyPrefix: 'health-header-pet',
                  ),
                  title: messages.todayShort,
                  moreLabel: messages.moreActions,
                  // 更多操作面板内容待定，先保留可点击入口。
                  onMore: () {},
                ),
              )
            else
              const SizedBox(height: 12),
            Expanded(
              child: pet == null
                  ? _NoPetState(
                      l10n: l10n,
                      homeLabel: commonMessages.navHome,
                      onOpenHome: _openHomeTab,
                    )
                  : overviewAsync.when(
                      data: (overview) => _buildDashboard(
                        context,
                        pet: pet,
                        overview: overview,
                        summary: summaryAsync.isLoading
                            ? null
                            : summaryAsync.value,
                        summaryHasError:
                            summaryAsync.hasError && summaryAsync.value == null,
                        goals: goals!,
                        dietGoals: dietGoals!,
                        messages: messages,
                      ),
                      loading: () => _HealthLoadingState(messages: messages),
                      error: (error, stackTrace) => _HealthErrorState(
                        messages: messages,
                        onRetry: () => ref.invalidate(healthOverviewProvider),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboard(
    BuildContext context, {
    required HomePet pet,
    required HealthOverview overview,
    required HealthSummary? summary,
    required bool summaryHasError,
    required HealthGoals goals,
    required HealthDietGoals dietGoals,
    required HealthMessages messages,
  }) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.5);
    final rowCount = (_domains.length + 1) ~/ 2;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            (constraints.maxWidth -
                PetSizes.pageGutter * 2 -
                HealthDashboardSpacing.domainCardGap) /
            2;
        final dataCardExtent =
            math.max(
              cardWidth * HealthDashboardSpacing.domainCardHeightRatio,
              HealthDashboardSpacing.domainCardMinHeight,
            ) +
            HealthDashboardSpacing.domainCardTextGrowth * (textScale - 1);
        return CustomScrollView(
          controller: _scrollController,
          key: ValueKey<String>('health-scroll-${pet.petId}'),
          // 八张卡都是固定数量；给一点点预取区，顶部“查看”和底部“查看详情”
          // 都能立即定位到已经挂载的目标卡，滚动路径不会因为 Sliver 回收而落空。
          scrollCacheExtent: const ScrollCacheExtent.pixels(1200),
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSizes.pageGutter,
              ),
              sliver: SliverToBoxAdapter(
                child: HealthHeroCard(
                  overview: overview,
                  goals: goals,
                  dietGoals: dietGoals,
                  lens: _lens,
                  messages: messages,
                  onLensChanged: _selectLens,
                  onEditGoals: () => unawaited(_openGoalSheet(pet, messages)),
                  onOpenDomain: _scrollToDomain,
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 14)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSizes.pageGutter,
              ),
              sliver: SliverList.builder(
                itemCount: rowCount,
                itemBuilder: (context, rowIndex) {
                  final start = rowIndex * 2;
                  final rowDomains = _domains
                      .skip(start)
                      .take(2)
                      .toList(growable: false);
                  final extents = rowDomains
                      .map(
                        (domain) => _domainCardExtent(
                          overview,
                          domain,
                          textScale,
                          dataCardExtent,
                        ),
                      )
                      .toList(growable: false);
                  final rowExtent = extents.reduce(math.max);
                  final children = <Widget>[];
                  for (var i = 0; i < rowDomains.length; i++) {
                    final domain = rowDomains[i];
                    if (i > 0) {
                      children.add(
                        const SizedBox(
                          width: HealthDashboardSpacing.domainCardGap,
                        ),
                      );
                    }
                    children.add(
                      Expanded(
                        child: SizedBox(
                          height: extents[i],
                          child: HealthDomainCard(
                            key: _domainKeys[domain],
                            domain: domain,
                            overview: overview,
                            messages: messages,
                            onAddDevice: _openDevices,
                            onOpenDetails: () {
                              _openDomainDetails(domain);
                            },
                          ),
                        ),
                      ),
                    );
                  }
                  if (rowDomains.length == 1) {
                    children.add(
                      const SizedBox(
                        width: HealthDashboardSpacing.domainCardGap,
                      ),
                    );
                    children.add(const Expanded(child: SizedBox.shrink()));
                  }
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: rowIndex == rowCount - 1
                          ? 0
                          : HealthDashboardSpacing.domainCardGap,
                    ),
                    child: SizedBox(
                      height: rowExtent,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: children,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: PetSizes.pageGutter,
              ),
              sliver: SliverToBoxAdapter(
                child: HealthSummarySection(
                  summary: summary,
                  hasError: summaryHasError,
                  petName: pet.name,
                  messages: messages,
                  onRetry: () => ref.invalidate(healthSummaryProvider),
                  onViewDetails: () => _scrollToDomain(HealthDomain.exercise),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height:
                    PetSizes.bottomNavigationFloatingExtent +
                    PetSizes.dockedBottomNavigationClearance +
                    bottomInset +
                    PetSpacing.s4,
              ),
            ),
          ],
        );
      },
    );
  }

  double _domainCardExtent(
    HealthOverview overview,
    HealthDomain domain,
    double textScale,
    double dataCardExtent,
  ) {
    if (overview.showsPromoFor(domain)) {
      final promoExtent =
          HealthDashboardSpacing.domainPromoCardMinHeight +
          HealthDashboardSpacing.domainPromoCardTextGrowth * (textScale - 1);
      return math.max(promoExtent, dataCardExtent);
    }
    return dataCardExtent;
  }
}

final class _HealthActionBar extends StatelessWidget {
  const _HealthActionBar({
    required this.leading,
    required this.title,
    required this.moreLabel,
    required this.onMore,
  });

  final Widget leading;
  final String title;
  final String moreLabel;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: PetHeaderSwitcher.heightFor(context),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool showTitle =
              constraints.maxWidth >=
                  PetHeaderIdentityStyle.healthTitleMinWidth &&
              MediaQuery.textScalerOf(context).scale(PetTextSize.cardTitle) <=
                  PetTextSize.page;
          return Row(
            children: <Widget>[
              Expanded(child: leading),
              if (showTitle) ...<Widget>[
                const SizedBox(width: PetSpacing.s2),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: PetHeaderIdentityStyle.healthTitleMaxWidth,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: PetTypography.cardTitle.copyWith(
                        color: PetColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: PetSpacing.s2),
              Semantics(
                button: true,
                label: moreLabel,
                child: Tooltip(
                  message: moreLabel,
                  child: SizedBox.square(
                    dimension: PetSizes.touchTarget,
                    child: Material(
                      color: PetColors.surface.withValues(alpha: 0),
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onMore,
                        customBorder: const CircleBorder(),
                        child: const Icon(
                          LucideIcons.ellipsis,
                          size: 24,
                          color: PetColors.text,
                        ),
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

final class _HealthLoadingState extends StatelessWidget {
  const _HealthLoadingState({required this.messages});

  final HealthMessages messages;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        label: messages.loading,
        child: const SizedBox(
          width: PetSpacing.s7,
          height: PetSpacing.s7,
          child: CircularProgressIndicator(
            strokeWidth: 2.6,
            color: HealthDashboardColors.move,
          ),
        ),
      ),
    );
  }
}

final class _HealthErrorState extends StatelessWidget {
  const _HealthErrorState({required this.messages, required this.onRetry});

  final HealthMessages messages;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              LucideIcons.cloudOff,
              size: PetSizes.touchTarget,
              color: PetColors.textSecondary,
            ),
            const SizedBox(height: PetSpacing.s4),
            Text(
              messages.loadFailed,
              textAlign: TextAlign.center,
              style: PetTypography.body.copyWith(
                color: PetColors.textSecondary,
              ),
            ),
            const SizedBox(height: PetSpacing.s5),
            FilledButton(onPressed: onRetry, child: Text(messages.retry)),
          ],
        ),
      ),
    );
  }
}

class _NoPetState extends StatelessWidget {
  const _NoPetState({
    required this.l10n,
    required this.homeLabel,
    required this.onOpenHome,
  });

  final AppLocalizations l10n;
  final String homeLabel;
  final VoidCallback onOpenHome;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              LucideIcons.heartPulse,
              size: PetIconSize.hero,
              color: PetColors.textSecondary,
            ),
            const SizedBox(height: PetSpacing.s4),
            Text(
              l10n.healthNoPetTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: PetTextSize.section,
                fontWeight: FontWeight.w700,
                color: PetColors.text,
              ),
            ),
            const SizedBox(height: PetSpacing.s2),
            Text(
              l10n.healthNoPetBody,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: PetTextSize.label,
                height: 1.5,
                color: PetColors.textSecondary,
              ),
            ),
            const SizedBox(height: PetSpacing.s5),
            FilledButton(onPressed: onOpenHome, child: Text(homeLabel)),
          ],
        ),
      ),
    );
  }
}
