import 'package:flutter/widgets.dart';

/// 「内容正在滚动」——全工程唯一一份信号（AGENTS §57）。
///
/// ## 谁生产
///
/// 主 Tab 外壳（`main_tab_page.dart`）：它监听内嵌页冒泡上来的
/// `ScrollNotification` —— `ScrollStart` 立刻置真、`ScrollEnd` 之后 160ms 置假
/// （收尾延时就与底栏玻璃降档共用一个口径，见那边的 `_scrollSettleDelay`）。
/// 底栏自己直接听那个 `ValueNotifier`；页面内的组件通过本作用域读同一个值，
/// **不再各写一份滚动监听**。
///
/// ## 谁消费
///
/// 目前两处，都是方案文档 P0-3「改法 C」的落地：滚动期间冻结**装饰性**常驻动效
/// （宠物卡待机星点、任务卡礼包漂浮）。判据只在滚动那 1~2 秒生效——那段整屏都在
/// 动，星星少闪两下肉眼不可辨；停手 160ms 后从当前相位接着播，静止态画面与改前
/// 逐帧一致。**宠物主体的帧动画不在其中**：那是主体表现，滚动时照常播。
///
/// 语义只回答「内容动没动」，不区分方向、不区分哪个 Tab（底栏玻璃降档也是同一个
/// 口径：四个 Tab 滚动都算）。
class ContentScrollActivityScope
    extends InheritedNotifier<ValueNotifier<bool>> {
  const ContentScrollActivityScope({
    required ValueNotifier<bool> scrolling,
    required super.child,
    super.key,
  }) : super(notifier: scrolling);

  /// 内容是否正在滚动；没有外层作用域时返回 `null`（调用方按「没在滚」处理，
  /// 与接入本作用域之前逐字一致）。
  ///
  /// 取值方在 `didChangeDependencies` 里读一次即可：翻转时本节点的通知会让依赖它的
  /// State 重新走 `didChangeDependencies`（`InheritedNotifier` 的通知语义）。
  static bool? maybeScrollingOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ContentScrollActivityScope>()
        ?.notifier
        ?.value;
  }
}
