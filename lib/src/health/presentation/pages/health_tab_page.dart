import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/providers/app_providers.dart';
import '../../../app/providers/navigation_providers.dart';
import '../../../home/home_models.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/pet_tokens.dart';
import '../../../widgets/common_messages.dart';
import '../../../widgets/pet_illustration_background.dart';
import '../../../widgets/pet_header_switcher.dart';
import '../../../widgets/prototype_pull_to_refresh.dart';
import '../../../widgets/tab_shell_bridge.dart';
import '../providers/health_baseline_providers.dart';
import '../providers/health_history_provider.dart';
import '../providers/health_pet_provider.dart';
import 'health_data_section.dart';

/// 「健康」Tab：六个维度的趋势数据区。
///
/// 按「运动 / 饮食 / 睡眠 / 如厕 / 体征 / 摄像头」六个分签给 7 天趋势、
/// 个体基线带与周对周对比。
class HealthTabPage extends ConsumerStatefulWidget {
  const HealthTabPage({this.tabShellBridge, super.key});

  /// 主 Tab 外壳桥：非空表示本页作为 [MainTabPage] 的健康 Tab 内嵌。
  final TabShellBridge? tabShellBridge;

  @override
  ConsumerState<HealthTabPage> createState() => _HealthTabPageState();
}

class _HealthTabPageState extends ConsumerState<HealthTabPage>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _attachBridge();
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

  bool _allowsPop() => true;

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(0);
      return;
    }
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    // 健康历史是健康页的唯一数据源；重新读一次本地记录与品种标准表。
    ref.invalidate(healthHistoryProvider);
    ref.invalidate(petBaselineCatalogProvider);
  }

  void _openHomeTab() {
    ref.read(selectedTabProvider.notifier).select(MainTabIndex.home);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HomePet? pet = ref.watch(healthPetProvider);
    final CommonMessageCatalog commonMessages = ref.watch(
      commonMessagesProvider,
    );

    return Stack(
      children: <Widget>[
        const Positioned.fill(child: PetIllustrationBackground()),
        SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (pet != null)
                const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: PetSizes.pageGutter,
                  ),
                  child: PetHeaderSwitcher(keyPrefix: 'health-header-pet'),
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
                    : PrototypePullToRefresh(
                        keyPrefix: 'health-pull-refresh',
                        onRefresh: _refresh,
                        child: ListView(
                          controller: _scrollController,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            PetSizes.pageGutter,
                            PetSpacing.s3,
                            PetSizes.pageGutter,
                            MediaQuery.paddingOf(context).bottom +
                                PetSizes.bottomNavigationFloatingExtent +
                                PetSizes.dockedBottomNavigationClearance,
                          ),
                          children: <Widget>[const HealthDataSection()],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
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
              size: 44,
              color: PetColors.textSecondary,
            ),
            const SizedBox(height: PetSpacing.s4),
            Text(
              l10n.healthNoPetTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: PetColors.text,
              ),
            ),
            const SizedBox(height: PetSpacing.s2),
            Text(
              l10n.healthNoPetBody,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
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
