import 'package:flutter/material.dart';

import 'pet_illustration_background.dart';

/// 首页（毛球小屋）页底：与其余页面共用「清白」主题的中性浅灰纯色画布。
/// 保留类名供首页既有调用点与预览键名使用。
class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return const PetIllustrationBackground();
  }
}
