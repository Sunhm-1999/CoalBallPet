// 「我的」主页头部与任务入口卡（从 profile_page_widgets.dart 按职责拆出）。
//
// 这两个组件与会员（铲屎官中心）无关，且不依赖原文件里的任何私有实现，
// 故单独成文件；`profile_page_widgets.dart` 以 barrel `export` 保持既有
// `import 'profile_page_widgets.dart'` 的可见性不变（AGENTS §5 巨型文件拆分）。
// 抽取为纯搬运：布局、样式、key、语义与回调逐字未改。

import 'package:flutter/material.dart';

import '../config/feature_flags.dart';
import '../profile/profile_messages.dart';
import '../theme/pet_tokens.dart';
import '../widgets/pet_bottom_nav.dart';
import '../widgets/profile_painters.dart';
import '../widgets/pet_pressable.dart';

import '../theme/pet_typography.dart';

class ProfileHeaderBar extends StatelessWidget {
  const ProfileHeaderBar({
    super.key,
    required this.nickname,
    required this.messages,
    this.onAddress,
  });

  final String nickname;
  final ProfileMessageCatalog messages;
  final VoidCallback? onAddress;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        key: const ValueKey('profile-page-header'),
        height: PetSizes.pageHeaderHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        nickname,
                        key: const ValueKey('profile-page-title'),
                        maxLines: 1,
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(
                          color: PetColors.text,
                          fontSize: PetTextSize.pageTitle,
                          height: PetTextHeight.title,
                          fontWeight: PetTextWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (kShowShippingAddressEntry)
                SizedBox.square(
                  key: const ValueKey('profile-address-button'),
                  dimension: 40,
                  child: PetPressable(
                    onTap: onAddress,
                    semanticLabel: messages.shippingAddressSemantic,
                    borderRadius: 14,
                    child: const PetPrimaryGlassControl(
                      borderRadius: 14,
                      borderWidth: 0,
                      insetTopHighlight: true,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x1C754734),
                          offset: Offset(0, 9),
                          blurRadius: 20,
                        ),
                      ],
                      child: Center(
                        child: SizedBox.square(
                          dimension: 22,
                          child: CustomPaint(painter: AddressPainter()),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
