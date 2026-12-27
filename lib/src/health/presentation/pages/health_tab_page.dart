import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/providers/app_providers.dart';
import '../../../app/providers/navigation_providers.dart';
import '../../../data/pet_demo_data.dart';
import '../../../device/device_list_controller_notifier.dart';
import '../../../home/home_controller_notifier.dart';
import '../../../home/home_messages.dart';
import '../../../home/home_models.dart';
import '../../../home/home_repository.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../theme/pet_tokens.dart';
import '../../../widgets/common_messages.dart';
import '../../../widgets/home_sheets.dart';
import '../../../widgets/pet_illustration_background.dart';
import '../../../widgets/pet_row_avatar.dart';
import '../../../widgets/prototype_pull_to_refresh.dart';
import '../../../widgets/tab_shell_bridge.dart';
import '../health_report_request_builder.dart';
import '../providers/health_history_provider.dart';
import '../providers/health_pet_provider.dart';
import '../providers/health_report_providers.dart';
import '../providers/health_trend_providers.dart';
import '../widgets/health_entry_links.dart';
import 'health_data_section.dart';
import 'report_center_page.dart';

/// 「健康」Tab：首屏健康报告入口 + 六个维度的趋势数据区。
///
/// 内容与结构沿用 v2 的 `feature/health-report-redesign`：报告是健康页最重要的
/// 产出，因此置于顶部主卡；下方按「运动 / 饮食 / 睡眠 / 如厕 / 体征 / 摄像头」
/// 六个分签给 7 天趋势、个体基线带与周对周对比。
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
    // 健康历史是健康页 / 报告的唯一数据源；重新读一次本地记录与品种标准表。
    ref.invalidate(healthHistoryProvider);
    ref.invalidate(petBaselineCatalogProvider);
  }

  void _openReport(HomePet? pet) {
    final int deviceCount = ref.read(deviceListStateProvider).devices.length;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ReportCenterPage(
          request: buildHealthReportRequest(
            profile: pet,
            deviceCount: deviceCount,
          ),
        ),
      ),
    );
  }

  void _openHomeTab() {
    ref.read(selectedTabProvider.notifier).select(MainTabIndex.home);
  }

  Future<void> _showPetSwitcher(HomePet? pet) async {
    final List<HomePet> pets = ref.read(homePageStateProvider).pets;
    if (pets.isEmpty || pet == null) return;
    final List<PetDemoProfile> options = <PetDemoProfile>[
      for (final HomePet item in pets) petDemoProfileFromHomePet(item),
    ];
    PetDemoProfile? selected;
    for (final PetDemoProfile option in options) {
      if (option.petId == pet.petId) {
        selected = option;
        break;
      }
    }
    selected ??= petDemoProfileFromHomePet(pet);
    final HomePetSheetResult? result =
        await showModalBottomSheet<HomePetSheetResult>(
          context: context,
          isScrollControlled: true,
          useSafeArea: false,
          backgroundColor: Colors.transparent,
          barrierColor: const Color(0x3B0F172A),
          constraints: const BoxConstraints(maxWidth: 600),
          builder: (_) => PetSwitchSheet(
            pets: options,
            selected: selected!,
            messages: ref.read(homeMessagesProvider),
          ),
        );
    if (!mounted || result == null) return;
    final PetDemoProfile? next = result.pet;
    if (next == null) return;
    HomePet? target;
    for (final HomePet item in pets) {
      if (item.petId == next.petId) {
        target = item;
        break;
      }
    }
    if (target == null || target.petId == pet.petId) return;
    final HomeFailure? failure = await ref
        .read(homePageStateProvider.notifier)
        .selectPet(target);
    if (!mounted || failure == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(ref.read(homeMessagesProvider).presentFailure(failure)),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final HomePet? pet = ref.watch(healthPetProvider);
    final int recordedDays = ref.watch(healthRecordedDaysProvider);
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
                _PetHeader(
                  pet: pet,
                  fallbackName: l10n.healthTrendPetFallback,
                  onTap: () => _showPetSwitcher(pet),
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
                          children: <Widget>[
                            HealthReportHero(
                              recordedDays: recordedDays,
                              onTap: () => _openReport(pet),
                            ),
                            const SizedBox(height: PetSpacing.s4),
                            const HealthDataSection(),
                          ],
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

class _PetHeader extends ConsumerWidget {
  const _PetHeader({
    required this.pet,
    required this.fallbackName,
    required this.onTap,
  });

  final HomePet pet;
  final String fallbackName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HomeMessageCatalog messages = ref.watch(homeMessagesProvider);
    final bool cat = pet.species == HomePetSpecies.cat;
    final String name = pet.name.trim().isEmpty ? fallbackName : pet.name;
    final String age = pet.ageYears == null
        ? ''
        : messages.ageYearsLabel(pet.ageYears!);
    final List<String> meta = <String>[
      if ((pet.breed ?? '').trim().isNotEmpty) pet.breed!.trim(),
      if (age.isNotEmpty) age,
    ];
    return Semantics(
      button: true,
      label: messages.switchPetSemantic,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            PetSizes.pageGutter,
            PetSpacing.s2,
            PetSizes.pageGutter,
            PetSpacing.s3,
          ),
          child: Row(
            children: <Widget>[
              PetRowAvatar(
                size: 40,
                asset: cat ? PetAssets.petCat : PetAssets.petSamoyed,
                networkUrl: pet.avatarUrl,
                imageKey: const ValueKey<String>('health-pet-avatar'),
              ),
              const SizedBox(width: PetSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: PetColors.text,
                            ),
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronDown,
                          size: 20,
                          color: PetColors.textSecondary,
                        ),
                      ],
                    ),
                    if (meta.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        meta.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: PetColors.textSecondary,
                        ),
                      ),
                    ],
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
