// 设备页共享功能壳层、说明面板与状态组件。

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common_constants.dart';
import 'devices_common_controls.dart';
import 'devices_common_painters.dart';

import '../theme/pet_typography.dart';

class DeviceFeaturePageShell extends StatelessWidget {
  const DeviceFeaturePageShell({
    super.key,
    required this.title,
    required this.onBack,
    required this.children,
    this.transparent = false,
  });

  final String title;
  final VoidCallback onBack;
  final List<Widget> children;

  /// 透明顶栏模式：顶栏不再绘制独立底色与底部分隔线，内容滚动区域被限制在
  /// 标题栏之下，内容不可穿过标题；供「设备设置」等二级页使用。
  /// 默认 false 保持各记录等页面的独立底色顶栏。
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    // 透明模式把内容滚动区整体下移到标题栏之下；否则沿用原布局。
    final contentTop = transparent ? safeTop + PetSizes.pageHeaderHeight : 0.0;
    final contentPaddingTop = transparent ? 8.0 : PetSizes.pageHeaderHeight + 8;
    return Stack(
      children: [
        const Positioned.fill(child: PetAppBackground()),
        Positioned(
          top: contentTop,
          right: 0,
          bottom: 0,
          left: 0,
          child: ListView(
            key: const ValueKey('devices-feature-scroll'),
            padding: EdgeInsets.fromLTRB(
              18,
              contentPaddingTop,
              18,
              36 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            children: children,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          left: 0,
          child: Container(
            height: transparent
                ? safeTop + PetSizes.pageHeaderHeight
                : PetSizes.pageHeaderHeight,
            padding: EdgeInsets.fromLTRB(
              12 + MediaQuery.paddingOf(context).left,
              transparent ? safeTop : 0,
              12 + MediaQuery.paddingOf(context).right,
              0,
            ),
            decoration: transparent
                ? null
                : const BoxDecoration(
                    color: PetColors.canvas,
                    border: Border(
                      bottom: BorderSide(color: PetColors.surfaceBorder),
                    ),
                  ),
            child: Row(
              children: [
                DevicePrototypeBackButton(onTap: onBack),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      // 2026-11-12：页头标题统一 20。
                      fontSize: PetTextSize.pageTitle,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                const SizedBox.square(dimension: 42),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class DeviceFeatureModalShell extends StatelessWidget {
  const DeviceFeatureModalShell({
    super.key,
    required this.safeBottom,
    required this.onClose,
    required this.title,
    required this.child,
  });

  final double safeBottom;
  final VoidCallback onClose;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: const ColoredBox(color: Color(0x61111827)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: PetBottomSheetSurface(
            constraints: const BoxConstraints(maxHeight: 690),
            padding: EdgeInsets.fromLTRB(
              18,
              16,
              18,
              28 + safeBottom + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox.square(dimension: 40),
                      Expanded(
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.pageTitle,
                            height: PetTextHeight.single,
                            fontWeight: PetTextWeight.bold,
                          ),
                        ),
                      ),
                      PrototypeDialogCloseButton(onPressed: onClose),
                    ],
                  ),
                  const SizedBox(height: 18),
                  child,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DeviceFeatureIntro extends StatelessWidget {
  const DeviceFeatureIntro(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 17),
      child: Text(
        text,
        textScaler: deviceTextScaler,
        style: const TextStyle(
          color: Color(0xFF4B5563),
          fontSize: PetTextSize.micro,
          height: PetTextHeight.body,
        ),
      ),
    );
  }
}

class DeviceCarePanel extends StatelessWidget {
  const DeviceCarePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            offset: Offset(0, 9),
            blurRadius: 20,
          ),
        ],
      ),
      child: child,
    );
  }
}

class DeviceFeatureRow extends StatelessWidget {
  const DeviceFeatureRow({
    super.key,
    required this.title,
    required this.detail,
    required this.trailing,
  });

  final String title;
  final String detail;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  textScaler: deviceTextScaler,
                  style: const TextStyle(
                    color: Color(0xFF4B5563),
                    fontSize: PetTextSize.micro,
                    height: PetTextHeight.single,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}

class DeviceFeatureSuccessIcon extends StatelessWidget {
  const DeviceFeatureSuccessIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 82,
      height: 82,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE8F2DF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const SizedBox.square(
        dimension: 42,
        child: CustomPaint(painter: DeviceCheckPainter()),
      ),
    );
  }
}

class DeviceCareSuccessMark extends StatelessWidget {
  const DeviceCareSuccessMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 74,
      height: 74,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFE4F1E7),
        shape: BoxShape.circle,
      ),
      child: const Text(
        '✓',
        textScaler: deviceTextScaler,
        style: TextStyle(
          color: Color(0xFF508A67),
          fontSize: PetTextSize.display,
          height: PetTextHeight.fixed,
          fontWeight: PetTextWeight.heavy,
        ),
      ),
    );
  }
}
