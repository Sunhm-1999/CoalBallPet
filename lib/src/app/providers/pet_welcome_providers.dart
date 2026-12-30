import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../first_use/first_use_models.dart';

/// 刚极速创建、等待在根导航上展示一次「欢迎吊牌」的宠物。
///
/// 由 `PetCreationFlowPage` 在成功 pop 后写入，根部的 `PetWelcomeHost` 取走并展示；
/// 这样首页、我的、设备页等所有添加宠物入口都会得到同一次入场，不依赖入口自己
/// 是否还在前台。
final pendingPetWelcomeProvider =
    NotifierProvider<PendingPetWelcomeNotifier, FirstUsePet?>(
      PendingPetWelcomeNotifier.new,
    );

final class PendingPetWelcomeNotifier extends Notifier<FirstUsePet?> {
  @override
  FirstUsePet? build() => null;

  void show(FirstUsePet pet) {
    state = pet;
  }

  void take() {
    state = null;
  }
}
