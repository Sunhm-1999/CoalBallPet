import 'package:flutter/material.dart';

import 'pet_app_background.dart';

/// 页面骨架：**模糊插画底 + 透明 Scaffold**。
///
/// 全 App 的页面底统一是 [PetAppBackground]（用户口径 2026-10-15：草坪插画 + σ16
/// 高斯模糊 + 暖白蒙层，与设备页 / 毛球小屋 / 福利中心 / 我的同一张；此前是纯绘制的
/// 极光底）。页面自己铺底（`Positioned.fill`）会漏掉 **AppBar 那一条**（AppBar 在
/// body 之外），这个骨架把页面底铺在 **整个 Scaffold 之下**：页面只要把 Scaffold 与
/// AppBar 的底色设成透明，底图就从顶栏一直透到底。
///
/// 与 `Scaffold(extendBodyBehindAppBar: true)` 的区别：那种做法会让 body 钻到
/// AppBar 后面、打乱既有版式；这里**一行布局都不动**（Scaffold 仍是标准排布，
/// 只是底透明），因此对带 AppBar 的二级页是零风险的接法。
///
/// 尚未接入的页面按同一套接法逐个迁移（见 `docs/ui调整日志.md` 的接入率审计）。
class PetAuroraScaffold extends StatelessWidget {
  const PetAuroraScaffold({
    required this.body,
    this.appBar,
    this.resizeToAvoidBottomInset,
    this.extendBody = false,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.background,
    super.key,
  });

  /// 页面内容。
  final Widget body;

  /// 顶栏；接入的页面必须把它的 `backgroundColor` 设成透明，否则会挡住页面底。
  final PreferredSizeWidget? appBar;

  final bool? resizeToAvoidBottomInset;
  final bool extendBody;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;

  /// 页面底；不传时用全 App 的 [PetAppBackground]（薄荷白平涂）。
  ///
  /// 专属形象页传 `PetIllustrationBackground`——用户口径 2026-10-26：「专属形象页的
  /// 页面背景怎么也没有使用图片➕模糊的那个页面背景」。只改这一处，其余 12 个调用点
  /// 的底色不动。
  final Widget? background;

  @override
  Widget build(BuildContext context) {
    return Stack(
      // **必须 `expand`**：默认的 `loose` 会把 Scaffold 的约束放松，body 拿到的就不再是
      // 原来那套紧约束——`Column` 这类会从「铺满」变成「按内容收缩」，窄屏溢出/列数
      // 断言会跟着变。`expand` 下 Scaffold 仍拿原样约束，行为与直接写 `Scaffold` 一致。
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: background ?? const PetAppBackground()),
        Scaffold(
          // 透明：可见底由下面那层 [PetAppBackground] 负责。
          backgroundColor: Colors.transparent,
          appBar: appBar,
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
          extendBody: extendBody,
          bottomNavigationBar: bottomNavigationBar,
          floatingActionButton: floatingActionButton,
          body: body,
        ),
      ],
    );
  }
}
