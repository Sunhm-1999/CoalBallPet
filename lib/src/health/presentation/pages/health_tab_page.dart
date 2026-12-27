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
import '../../../widgets/tab_shell_bridge.dart';
import '../providers/health_pet_provider.dart';

/// 「健康」Tab。
///
/// 当前只保留顶部宠物切换条与无宠物空态，中间内容区等待整体重做。
class HealthTabPage extends ConsumerStatefulWidget {
  const HealthTabPage({this.tabShellBridge, super.key});

  /// 主 Tab 外壳桥：非空表示本页作为 [MainTabPage] 的健康 Tab 内嵌。
  final TabShellBridge? tabShellBridge;

  @override
  ConsumerState<HealthTabPage> createState() => _HealthTabPageState();
}

class _HealthTabPageState extends ConsumerState<HealthTabPage>
    with AutomaticKeepAliveClientMixin {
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
    widget.tabShellBridge?.attach(routePopAllowed: _allowsPop);
  }

  bool _allowsPop() => true;

  @override
  void dispose() {
    widget.tabShellBridge?.detach();
    super.dispose();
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
                    : const SizedBox.expand(),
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
