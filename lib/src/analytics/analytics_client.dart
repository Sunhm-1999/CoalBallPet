// 公开构造参数刻意保留 appContextSource / commonContextSource 等可读名称，
// 不能写成 this._appContextSource；该 lint 只针对构造赋值形式，不影响行为。
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_log.dart';
import 'analytics_app_context.dart';
import 'analytics_common_context.dart';
import 'analytics_event.dart';
import 'analytics_flow_scope.dart';
import 'analytics_identity.dart';
import 'analytics_page_tracker.dart';
import 'analytics_queue.dart';
import 'analytics_registry.dart';
import 'analytics_sampler.dart';

/// 埋点 SDK 的业务侧唯一入口（docs/埋点方案/06 §4）。
///
/// 不变量（写代码前先记住）：
///   1. [track] 同步部分只做组装与入队：不序列化、不落盘、不 await 网络；
///   2. 任何异常都不抛回业务链路；
///   3. 埋点不是业务流程前置条件，禁止 `await flush()` 之后再跳页；
///   4. 未同意隐私协议（没有 clientId）时所有方法直接 no-op；
///   5. 事件缺少流程归属时丢弃并只写 debug 日志，绝不退化成「无前缀全局事件」。
final class AnalyticsClient {
  AnalyticsClient({
    required AnalyticsAppContextSource appContextSource,
    required AnalyticsCommonContextSource commonContextSource,
    required AnalyticsIdentityStore identityStore,
    required AnalyticsQueue queue,
    AnalyticsSampler sampler = const AnalyticsSampler(),
    DateTime Function()? clock,
    bool enabled = true,
  }) : _appContextSource = appContextSource,
       _commonContextSource = commonContextSource,
       _identityStore = identityStore,
       _queue = queue,
       _sampler = sampler,
       _clock = clock ?? DateTime.now,
       _enabled = enabled;

  final AnalyticsAppContextSource _appContextSource;
  final AnalyticsCommonContextSource _commonContextSource;
  final AnalyticsIdentityStore _identityStore;
  final AnalyticsQueue _queue;
  final AnalyticsSampler _sampler;
  final DateTime Function() _clock;

  final AnalyticsFlowScope _flows = AnalyticsFlowScope();
  final AnalyticsPageTracker _pages = AnalyticsPageTracker();

  bool _enabled;
  bool _initialized = false;
  bool _initializing = false;
  AnalyticsIdentity? _identity;
  AnalyticsAppContext? _appContext;
  AnalyticsCommonContext? _commonContext;
  int _triggerSequence = 0;

  /// SDK 是否启用（编译期总开关 + 远端/本地开关 + 同意门共同决定）。
  bool get isEnabled => _enabled && (_identity?.clientId.isNotEmpty ?? false);

  /// 是否已完成初始化（拿到 clientId 并回放了落盘队列）。
  bool get isInitialized => _initialized;

  /// 当前安装 ID；未初始化或未同意协议时为空串。
  String get clientId => _identity?.clientId ?? '';

  /// 当前前台会话 ID。
  String get sessionId => _identity?.sessionId ?? '';

  /// 当前流程栈（调试面板使用）。
  List<String> get activeFlows => _flows.snapshot;

  /// 当前页面 ID（调试面板使用）。
  String? get currentPageId => _pages.currentPageId;

  /// 初始化：生成/读取安装 ID、回放落盘队列并启动定时上报。
  ///
  /// 幂等且**可重试**：未同意隐私协议时 [AnalyticsIdentityStore] 返回空身份，
  /// 本方法不做初始化也不锁定状态——用户随后点「同意」时会再次调用并真正初始化。
  Future<void> initialize() async {
    if (_initialized || _initializing) return;
    _initializing = true;
    try {
      final AnalyticsIdentity identity;
      try {
        identity = await _identityStore.startSession();
      } on Object catch (error) {
        appLog('[analytics] 初始化身份失败，埋点将按 no-op 运行：$error');
        return;
      }
      if (identity.clientId.isEmpty) {
        // 未同意隐私协议：不生成任何标识、不建队列、不发请求（合规要求）。
        appLog('[analytics] 未同意隐私协议，埋点保持 no-op');
        return;
      }
      _identity = identity;
      _initialized = true;
      try {
        await _queue.restore();
        _queue.start();
      } on Object catch (error) {
        appLog('[analytics] 回放落盘队列失败（忽略）：$error');
      }
      // 启动即采集一次公共属性：首帧之后屏幕尺寸才稳定，采集失败不影响后续上报。
      unawaited(_warmUpContext());
    } finally {
      _initializing = false;
    }
  }

  /// 预热 App 属性与公共属性（失败静默，flush 时会再次尝试）。
  Future<void> _warmUpContext() async {
    try {
      _appContext = _appContext ?? await _appContextSource.read();
      if (_commonContext == null && _identity != null) {
        _commonContext = await _commonContextSource.read(
          sdkEnabled: _enabled,
          isFirstLaunch: _identity!.isFirstLaunch,
          appSessionIndex: _identity!.appSessionIndex,
        );
      }
    } on Object catch (error) {
      appLog('[analytics] 预热公共属性失败（忽略）：$error');
    }
  }

  /// 开关埋点（远端/设置页）。
  void setEnabled(bool value) {
    _enabled = value;
    if (!value) {
      // 关闭时不再补发，但保留落盘队列：重新打开后继续。
      _queue.stop();
      return;
    }
    _queue.start();
  }

  /// 上报一条普通事件。
  ///
  /// [etype] 缺省时按注册表声明推断，注册表也没有时按事件名兜底。
  /// [flowId] / [flowIds] 显式给出时优先；否则取流程栈栈顶；页面事件再回落到页面默认流程。
  void track(
    String eventKey, {
    AnalyticsEtype? etype,
    String? pageId,
    String? flowId,
    Iterable<String>? flowIds,
    Map<String, Object?> params = const <String, Object?>{},
    bool flushNow = false,
  }) {
    if (!isEnabled) return;
    try {
      final AnalyticsEtype resolvedEtype =
          etype ??
          analyticsEtypeForEventKey(eventKey) ??
          inferAnalyticsEtype(eventKey);
      final List<String> flows = _resolveFlows(
        flowId: flowId,
        flowIds: flowIds,
        pageId: pageId,
        etype: resolvedEtype,
      );
      if (flows.isEmpty) {
        appLog('[analytics] 丢弃埋点（缺流程归属）：$eventKey page=${pageId ?? '-'}');
        return;
      }
      final DateTime now = _clock();
      if (!_sampler.shouldSample(
        etype: resolvedEtype,
        clientId: clientId,
        eventKey: eventKey,
        occurredAt: now,
      )) {
        return;
      }
      final String? resolvedPageId = pageId ?? _pages.currentPageId;
      final List<AnalyticsEventPayload> events = <AnalyticsEventPayload>[
        for (final String flow in flows)
          AnalyticsEventPayload(
            flowId: flow,
            eventKey: eventKey,
            etype: resolvedEtype,
            pageId: resolvedPageId,
            params: params,
          ),
      ];
      _enqueue(
        AnalyticsReportPayload(
          triggerId: composeAnalyticsTriggerId(now, _triggerSequence++),
          occurredAtMs: now.toUtc().millisecondsSinceEpoch,
          events: events,
        ),
      );
      if (flushNow) unawaited(_queue.flush(force: true));
    } on Object catch (error) {
      // 埋点异常绝不能影响业务。
      appLog('[analytics] 上报事件失败（已忽略）：$eventKey $error');
    }
  }

  /// 开始一次请求型事件：自动发 `submit`，返回的操作对象负责配对 `result` 与计时。
  AnalyticsOperation begin(
    String eventKey, {
    String? resultEventKey,
    AnalyticsEtype etype = AnalyticsEtype.submit,
    String? pageId,
    String? flowId,
    Iterable<String>? flowIds,
    Map<String, Object?> params = const <String, Object?>{},
  }) {
    final AnalyticsPageTracker pages = _pages;
    final String? resolvedPageId = pageId ?? pages.currentPageId;
    final List<String> flows = _resolveFlows(
      flowId: flowId,
      flowIds: flowIds,
      pageId: resolvedPageId,
      etype: etype,
    );
    if (!isEnabled || flows.isEmpty) {
      return AnalyticsOperation._disabled();
    }
    track(
      eventKey,
      etype: etype,
      pageId: resolvedPageId,
      flowIds: flows,
      params: params,
    );
    return AnalyticsOperation._(
      client: this,
      flowIds: flows,
      pageId: resolvedPageId,
      resultEventKey: resultEventKey ?? _deriveResultKey(eventKey),
      startedAt: _clock(),
      watch: Stopwatch()..start(),
      attemptIndex: 1,
    );
  }

  /// 上报页面曝光；返回本次访问序号（0 表示被节流合并，未上报）。
  int pageView(
    String pageId, {
    String? entry,
    String? referrer,
    bool tabPage = false,
    String? flowId,
  }) {
    if (!isEnabled) return 0;
    try {
      final String? from = _pages.previousPageId;
      final int visitIndex = _pages.enter(
        pageId,
        flowId: flowId,
        tabPage: tabPage,
      );
      if (visitIndex == 0) return 0;
      track(
        'page_view',
        etype: AnalyticsEtype.page,
        pageId: pageId,
        flowId: flowId,
        params: <String, Object?>{
          if (from != null && from.isNotEmpty) 'from': from,
          if (entry != null && entry.isNotEmpty) 'entry': entry,
          'visitIndex': visitIndex,
          if (referrer != null && referrer.isNotEmpty) 'referrer': referrer,
        },
      );
      return visitIndex;
    } on Object catch (error) {
      appLog('[analytics] 页面曝光失败（已忽略）：$pageId $error');
      return 0;
    }
  }

  /// 上报页面离开（与最近一次曝光配对，带停留时长）。
  void pageLeave(String pageId, {String leave = 'back'}) {
    if (!isEnabled) return;
    try {
      final AnalyticsPageLeave? result = _pages.leave(
        pageId,
        leaveReason: leave,
      );
      if (result == null) return;
      track(
        'page_leave',
        etype: AnalyticsEtype.page,
        pageId: pageId,
        params: <String, Object?>{
          'durationMs': result.durationMs,
          'visitIndex': result.visitIndex,
          'viewedAtMs': result.viewedAtMs,
          'leave': leave,
        },
      );
    } on Object catch (error) {
      appLog('[analytics] 页面离开失败（已忽略）：$pageId $error');
    }
  }

  /// 进入一条流程（可嵌套）。
  void enterFlow(String flowId) => _flows.enter(flowId);

  /// 退出流程；给出 [flowId] 时只退匹配的那一层。
  void exitFlow([String? flowId]) => _flows.exit(flowId);

  /// 在一条流程内执行一段异步逻辑，退出时自动出栈（异常也保证出栈）。
  Future<T> flow<T>(String flowId, Future<T> Function() body) async {
    _flows.enter(flowId);
    try {
      return await body();
    } finally {
      _flows.exit(flowId);
    }
  }

  /// App 启动（`onboard_startup.app_launch`）。
  void appLaunch({
    String launchMode = 'cold',
    Map<String, Object?> extra = const <String, Object?>{},
  }) {
    track(
      'app_launch',
      etype: AnalyticsEtype.step,
      flowId: AnalyticsFlowId.onboardStartup,
      params: <String, Object?>{'launchMode': launchMode, ...extra},
    );
  }

  /// 回到前台：刷新会话 ID，恢复退后台时暂停的页面曝光，并上报 `app_foreground`。
  void appForeground({int? awayMs}) {
    final AnalyticsIdentity? identity = _identity;
    if (identity != null && identity.clientId.isNotEmpty) {
      _identity = _identityStore.renewSession(identity);
    }
    _resumePages();
    track(
      'app_foreground',
      etype: AnalyticsEtype.step,
      flowId: AnalyticsFlowId.authSession,
      params: <String, Object?>{'awayMs': ?awayMs},
    );
  }

  /// 退到后台：先结束当前可见页面的停留计时，再上报 `app_background` 并补发。
  ///
  /// 为什么必须暂停：Stopwatch 在后台会继续走，若不发 page_leave，用户切出去 10 分钟
  /// 再回来，这 10 分钟会被算成页面停留。这里把当前页面栈里的可见层逐个结束；
  /// 回前台时再按原顺序恢复，跨会话的停留因此不会被累加。
  void appBackground({int? foregroundMs}) {
    _suspendPages();
    track(
      'app_background',
      etype: AnalyticsEtype.step,
      flowId: AnalyticsFlowId.authSession,
      params: <String, Object?>{'foregroundMs': ?foregroundMs},
      flushNow: true,
    );
  }

  /// 后台期间被暂停的页面 ID（按从底到顶的顺序），回前台时依次恢复。
  List<String> _suspendedPageIds = <String>[];

  /// 结束页面栈中所有可见页面的停留计时，记录顺序供回前台恢复。
  ///
  /// 一个页面可能同时有「路由级包装」和「页面内手写包装」两层，但 page tracker 对
  /// 同一 pageId 的短时间重复曝光会去重，所以这里最多只需遍历栈深度；加了 32 次上限
  /// 只是防御异常数据导致死循环。
  void _suspendPages() {
    if (_suspendedPageIds.isNotEmpty) return;
    final List<String> removed = <String>[];
    for (var index = 0; index < 32; index++) {
      final String? current = _pages.currentPageId;
      if (current == null) break;
      pageLeave(current, leave: 'background');
      if (_pages.currentPageId == current) break;
      removed.add(current);
    }
    _suspendedPageIds = removed.reversed.toList(growable: false);
  }

  /// 回前台：按退后台前的栈顺序恢复页面曝光（新的会话 ID 由调用方先刷新）。
  void _resumePages() {
    if (_suspendedPageIds.isEmpty) return;
    final List<String> suspended = _suspendedPageIds;
    _suspendedPageIds = <String>[];
    for (final String pageId in suspended) {
      pageView(pageId, entry: 'back');
    }
  }

  /// 未映射路由的事件名，同时充当它的流程归属。
  ///
  /// 注册表（`AnalyticsFlowId`）里没有 `app_unmapped_route` 的流程常量，而
  /// [track] 缺 flowId 会整条丢弃；服务端「未映射路由 Top」按事件统计，这里用事件
  /// 自身的标识串当 flowId 兜底——宁可自成一个流程，也不让事件落到空 flow。
  static const String unmappedRouteEventKey = 'app_unmapped_route';

  /// 路由未登记：只报一次 `app_unmapped_route`（带路由名，便于补齐注册表）。
  void markUnmappedRoute(String routeName) {
    if (_reportedUnmappedRoutes.contains(routeName)) return;
    _reportedUnmappedRoutes.add(routeName);
    track(
      unmappedRouteEventKey,
      etype: AnalyticsEtype.step,
      flowId: unmappedRouteEventKey,
      params: <String, Object?>{'routeName': routeName},
    );
  }

  final Set<String> _reportedUnmappedRoutes = <String>{};

  /// Tab 切换：先结束当前 Tab 页面再曝光新 Tab。
  void tabChanged(String fromPageId, String toPageId) {
    pageLeave(fromPageId, leave: 'tab');
    pageView(toPageId, entry: 'tab', tabPage: true);
  }

  /// 立即补发（退后台、关键交易事件、网络恢复、调试）。
  Future<void> flush({bool force = true}) => _queue.flush(force: force);

  /// 队列内报告数（调试面板）。
  int get queuedReports => _queue.length;

  /// 丢弃计数（调试面板）。
  int get droppedReports => _queue.droppedReports;

  /// 停止定时器（进程退出前调用，不等待网络）。
  void dispose() {
    _queue.stop();
    _pages.clear();
    _flows.clear();
    _suspendedPageIds = <String>[];
  }

  /// 入队一条报告（内部与操作对象共用）。
  void _enqueue(AnalyticsReportPayload report) {
    _queue.add(report);
    if (kDebugMode) {
      appLog(
        '[analytics] ${report.events.map((AnalyticsEventPayload e) => '${e.etype.wireName}:${e.eventId}').join(',')}',
      );
    }
  }

  /// 解析事件归属的流程列表。
  List<String> _resolveFlows({
    String? flowId,
    Iterable<String>? flowIds,
    String? pageId,
    required AnalyticsEtype etype,
  }) {
    final List<String> explicit = <String>[
      if (flowId != null && flowId.trim().isNotEmpty) flowId.trim(),
      if (flowIds != null)
        for (final String value in flowIds)
          if (value.trim().isNotEmpty) value.trim(),
    ];
    if (explicit.isNotEmpty) {
      return List<String>.unmodifiable(explicit.toSet());
    }
    final String? stacked = _flows.current;
    if (stacked != null && stacked.isNotEmpty) {
      return <String>[stacked];
    }
    if (pageId != null && pageId.isNotEmpty) {
      final String? fallback = _flows.resolveForPage(pageId);
      if (fallback != null && fallback.isNotEmpty) return <String>[fallback];
    }
    return const <String>[];
  }

  /// 由 submit 事件名推导 result 事件名：`bind_submit` → `bind_result`，`submit` → `result`。
  static String _deriveResultKey(String submitKey) {
    if (submitKey.endsWith('_submit')) {
      return '${submitKey.substring(0, submitKey.length - '_submit'.length)}_result';
    }
    if (submitKey == 'submit') return 'result';
    return '${submitKey}_result';
  }

  /// 组装一批上报载荷（队列回调，异步只发生在序列化前后）。
  Future<Map<String, Object?>> buildBatch(
    List<AnalyticsReportPayload> reports,
  ) async {
    final AnalyticsAppContext app = _appContext ??= await _appContextSource
        .read();
    final AnalyticsIdentity? identity = _identity;
    final AnalyticsCommonContext common = _commonContext ??=
        await _commonContextSource.read(
          sdkEnabled: _enabled,
          isFirstLaunch: identity?.isFirstLaunch ?? false,
          appSessionIndex: identity?.appSessionIndex ?? 0,
        );
    return AnalyticsBatchPayload(
      clientId: identity?.clientId ?? '',
      sessionId: identity?.sessionId ?? '',
      app: app,
      common: common.toJson(),
      reports: reports,
    ).toJson();
  }
}

/// 一次请求型事件的配对对象：负责发 `result` 并测耗时。
///
/// 用 `Stopwatch`（单调时钟）而不是墙钟差值：用户改系统时间会算出负数。
final class AnalyticsOperation {
  AnalyticsOperation._({
    required AnalyticsClient client,
    required List<String> flowIds,
    required String? pageId,
    required String resultEventKey,
    required DateTime startedAt,
    required Stopwatch watch,
    required this.attemptIndex,
  }) : _client = client,
       _flowIds = flowIds,
       _pageId = pageId,
       _resultEventKey = resultEventKey,
       _startedAt = startedAt,
       _watch = watch;

  /// 未启用时的空操作对象：所有方法都不做任何事。
  AnalyticsOperation._disabled()
    : _client = null,
      _flowIds = const <String>[],
      _pageId = null,
      _resultEventKey = '',
      _startedAt = null,
      _watch = null,
      attemptIndex = 1;

  final AnalyticsClient? _client;
  final List<String> _flowIds;
  final String? _pageId;
  final String _resultEventKey;
  final DateTime? _startedAt;
  final Stopwatch? _watch;

  /// 同页第几次尝试（1 起），用于识别二次提交流失。
  final int attemptIndex;

  bool _completed = false;

  /// 结果耗时（毫秒，单调时钟）。
  int get costMs => _watch?.elapsedMilliseconds ?? 0;

  /// 成功：发 `result{ok:true, costMs}`。
  void ok({Map<String, Object?> extra = const <String, Object?>{}}) =>
      _finish(ok: true, extra: extra);

  /// 失败：发 `result{ok:false, code, costMs, httpStatus?}`。
  void fail({
    required String code,
    int? httpStatus,
    String? stage,
    Map<String, Object?> extra = const <String, Object?>{},
  }) => _finish(
    ok: false,
    code: code,
    httpStatus: httpStatus,
    stage: stage,
    extra: extra,
  );

  /// 用户取消：等价于 `ok:false + CLIENT_CANCELED`。
  void cancel({Map<String, Object?> extra = const <String, Object?>{}}) =>
      _finish(ok: false, code: AnalyticsClientCodes.canceled, extra: extra);

  /// 统一收尾；重复调用只生效一次（同一 target 只发一条 result）。
  void _finish({
    required bool ok,
    String? code,
    int? httpStatus,
    String? stage,
    required Map<String, Object?> extra,
  }) {
    if (_completed) return;
    _completed = true;
    final AnalyticsClient? client = _client;
    if (client == null) return;
    _watch?.stop();
    client.track(
      _resultEventKey,
      etype: AnalyticsEtype.result,
      pageId: _pageId,
      flowIds: _flowIds,
      params: <String, Object?>{
        'ok': ok,
        'costMs': costMs,
        if (!ok && code != null) 'code': code,
        'httpStatus': ?httpStatus,
        'stage': ?stage,
        'attemptIndex': attemptIndex,
        ...extra,
      },
    );
  }

  /// 开始时间（供业务侧计算总时长，例如登录成功动画前的整段耗时）。
  DateTime? get startedAt => _startedAt;
}
