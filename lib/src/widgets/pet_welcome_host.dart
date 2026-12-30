import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../app/providers/pet_welcome_providers.dart';
import '../first_use/first_use_models.dart';
import '../home/home_models.dart';
import '../pages/pet_profile_completion_page.dart';
import '../theme/pet_page_transitions.dart';
import 'pet_welcome_overlay.dart';

enum PetWelcomeAction { complete, later }

/// 把所有添加爱宠入口触发的一次性欢迎吊牌接到根导航上。
class PetWelcomeHost extends ConsumerStatefulWidget {
  const PetWelcomeHost({
    required this.navigatorKey,
    required this.child,
    super.key,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<PetWelcomeHost> createState() => _PetWelcomeHostState();
}

class _PetWelcomeHostState extends ConsumerState<PetWelcomeHost> {
  bool _listening = false;
  bool _presenting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<FirstUsePet?>(pendingPetWelcomeProvider, (_, next) {
      if (next == null || _presenting) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_presenting) unawaited(_present(next));
      });
    }, fireImmediately: true);
  }

  Future<void> _present(FirstUsePet pet) async {
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) return;
    _presenting = true;
    ref.read(pendingPetWelcomeProvider.notifier).take();
    final messages = ref.read(firstUseMessagesProvider);
    final action = await navigator.push<PetWelcomeAction>(
      PageRouteBuilder<PetWelcomeAction>(
        opaque: false,
        barrierColor: null,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => PetWelcomeOverlay(
          pet: pet,
          messages: messages,
          completionSteps: petProfileCompletionStepCount,
          onContinue: () =>
              Navigator.of(context).pop(PetWelcomeAction.complete),
          onLater: () => Navigator.of(context).pop(PetWelcomeAction.later),
        ),
      ),
    );
    if (!mounted) return;
    if (action == PetWelcomeAction.complete) {
      await navigator.push<HomePet>(
        petSlideRoute<HomePet>(
          pageBuilder: (_) =>
              PetProfileCompletionPage(pet: homePetFromFirstUse(pet)),
        ),
      );
    }
    if (mounted) {
      _presenting = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
