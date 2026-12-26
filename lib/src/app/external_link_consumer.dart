import 'app_link_source.dart';

/// 外部深链的**启动期消费**：先注册监听、再补读初始链接，并把同一条链接在启动期内的
/// 重复投递压成一次。
///
/// 为什么需要它（用户反馈：从应用外打开分享链接，进来没有任何落地页）：
/// - 冷启动时原生可能**早于** Dart 注册 `onLink` handler 就投递事件——那条消息没人接收
///   就丢了；而同一条链接仍留在原生的 `getInitialLink` 里。所以必须「先监听、后补读」，
///   否则事件与初始链接两头都可能落空（原实现是先读、后监听）；
/// - 反过来，先监听之后同一条链接可能「事件一份 + 初始链接一份」各来一次，直接分发会把
///   同一个页面推两遍。
///
/// 因此启动期以**第一条链接**为准只分发一次；启动期结束（初始链接已补读、监听转入常态）
/// 后完全按事件分发——用户之后再次打开同一条链接仍能正常分发。
final class ExternalLinkConsumer {
  /// [source] 深链来源；[onLink] 每一条**该分发**的链接（启动期已去重）。
  ExternalLinkConsumer(this._source, this._onLink);

  final AppLinkSource _source;
  final void Function(String link) _onLink;

  bool _started = false;

  /// 仍在「先监听 → 补读初始链接」这段窗口内。
  bool _consumingStartupLinks = true;

  /// 启动期已经分发过的那条链接（用于压制事件与初始链接的重复）。
  String? _startupLink;

  /// 注册监听并补读初始链接（幂等：重复调用只生效一次）。
  Future<void> start() async {
    if (_started) return;
    _started = true;
    // 先监听：冷启动时原生事件可能比下面这行 await 更早到达。
    _source.listen(_handleEvent);
    final initial = await _source.readInitialLink();
    if (initial != null) _deliverStartupLink(initial);
    _consumingStartupLinks = false;
  }

  void _handleEvent(String link) {
    if (_consumingStartupLinks) {
      if (_startupLink == link) return;
      _startupLink = link;
    }
    _onLink(link);
  }

  void _deliverStartupLink(String link) {
    if (_startupLink == link) return;
    _startupLink = link;
    _onLink(link);
  }
}
