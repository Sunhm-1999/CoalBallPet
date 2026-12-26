import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'analytics_event.dart';
import 'analytics_transport.dart';

/// 队列落盘存储：把未上报的报告写到本地文件，重启后回放。
abstract interface class AnalyticsQueueStorage {
  /// 读取上次未上报的报告（坏行跳过，不整份丢弃）。
  Future<List<AnalyticsReportPayload>> load();

  /// 覆盖写入当前队列（空列表即清空文件）。
  Future<void> save(List<AnalyticsReportPayload> reports);
}

/// 不落盘实现（只读文件系统或桌面预览环境使用）。
final class NoopAnalyticsQueueStorage implements AnalyticsQueueStorage {
  const NoopAnalyticsQueueStorage();

  @override
  Future<List<AnalyticsReportPayload>> load() async =>
      const <AnalyticsReportPayload>[];

  @override
  Future<void> save(List<AnalyticsReportPayload> reports) async {}
}

/// 落盘实现：`<应用支持目录>/analytics/queue.jsonl`，一行一个 report。
///
/// 约束（docs/埋点方案/06 §6.2）：
///   - 最多 2 MB / 2000 条，先到先限，超限丢最旧；
///   - 写入用临时文件 + 原子 rename，避免半行；
///   - 启动回放逐行解析，坏行跳过。
final class FileAnalyticsQueueStorage implements AnalyticsQueueStorage {
  FileAnalyticsQueueStorage({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  /// 单份队列文件体积上限（2 MB）。
  static const int maxBytes = 2 * 1024 * 1024;

  /// 单份队列文件条数上限。
  static const int maxReports = 2000;

  final Future<Directory> Function() _directoryProvider;

  @override
  Future<List<AnalyticsReportPayload>> load() async {
    try {
      final File file = await _file();
      if (!file.existsSync()) return const <AnalyticsReportPayload>[];
      final String content = await file.readAsString();
      final List<AnalyticsReportPayload> reports = <AnalyticsReportPayload>[];
      for (final String line in const LineSplitter().convert(content)) {
        final String trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        try {
          final Object? decoded = jsonDecode(trimmed);
          if (decoded is! Map<String, dynamic>) continue;
          final AnalyticsReportPayload? report = _decodeReport(decoded);
          if (report != null) reports.add(report);
        } on Object catch (error) {
          // 单行损坏只丢这一行，不整份丢弃：弱网下写入中断很常见。
          debugPrint('[analytics] 跳过损坏的队列行：$error');
        }
      }
      if (reports.length > maxReports) {
        return reports.sublist(reports.length - maxReports);
      }
      return reports;
    } on Object catch (error) {
      // 落盘目录不可用时退化为纯内存队列（仍上报）。
      debugPrint('[analytics] 读取落盘队列失败，按空队列启动：$error');
      return const <AnalyticsReportPayload>[];
    }
  }

  @override
  Future<void> save(List<AnalyticsReportPayload> reports) async {
    try {
      final File file = await _file();
      await file.parent.create(recursive: true);
      final StringBuffer buffer = StringBuffer();
      int bytes = 0;
      final List<AnalyticsReportPayload> kept = <AnalyticsReportPayload>[];
      for (int index = reports.length - 1; index >= 0; index--) {
        final String line = jsonEncode(reports[index].toJson());
        final int lineBytes = utf8.encode(line).length + 1;
        if (bytes + lineBytes > maxBytes || kept.length >= maxReports) break;
        bytes += lineBytes;
        kept.insert(0, reports[index]);
      }
      for (final AnalyticsReportPayload report in kept) {
        buffer.writeln(jsonEncode(report.toJson()));
      }
      final File temp = File('${file.path}.tmp');
      await temp.writeAsString(buffer.toString(), flush: true);
      await temp.rename(file.path);
    } on Object catch (error) {
      debugPrint('[analytics] 写入落盘队列失败（退化为纯内存）：$error');
    }
  }

  /// 队列文件句柄；目录不可用时抛错，由调用方降级。
  Future<File> _file() async {
    final Directory support = await _directoryProvider();
    return File(
      '${support.path}${Platform.pathSeparator}analytics'
      '${Platform.pathSeparator}queue.jsonl',
    );
  }

  /// 把一行 JSON 还原成报告；结构不完整的行返回 null。
  AnalyticsReportPayload? _decodeReport(Map<String, dynamic> json) {
    final Object? events = json['events'];
    final Object? triggerId = json['triggerId'];
    final Object? occurredAt = json['occurredAt'];
    if (events is! List || triggerId is! String || occurredAt is! num) {
      return null;
    }
    final List<AnalyticsEventPayload> parsed = <AnalyticsEventPayload>[];
    for (final Object? item in events) {
      if (item is! Map<String, dynamic>) continue;
      final Object? flowId = item['flowId'];
      final Object? eventKey = item['eventKey'];
      final Object? etypeName = item['etype'];
      if (flowId is! String || eventKey is! String) continue;
      AnalyticsEtype etype = AnalyticsEtype.step;
      for (final AnalyticsEtype candidate in AnalyticsEtype.values) {
        if (candidate.wireName == etypeName) {
          etype = candidate;
          break;
        }
      }
      final Object? params = item['params'];
      parsed.add(
        AnalyticsEventPayload(
          flowId: flowId,
          eventKey: eventKey,
          etype: etype,
          pageId: item['pageId'] as String?,
          params: params is Map<String, dynamic>
              ? Map<String, Object?>.from(params)
              : const <String, Object?>{},
        ),
      );
    }
    if (parsed.isEmpty) return null;
    final Object? params = json['params'];
    return AnalyticsReportPayload(
      triggerId: triggerId,
      occurredAtMs: occurredAt.toInt(),
      events: parsed,
      params: params is Map<String, dynamic>
          ? Map<String, Object?>.from(params)
          : const <String, Object?>{},
    );
  }
}

/// 有界内存队列 + 批量上报 + 退避重试（docs/埋点方案/06 §6）。
///
/// 关键约束：
///   - `track()` 只入队，绝不在这里做 IO；
///   - 队列满时丢最旧并计数，不无界增长；
///   - 429/5xx 退避重试 3 次后丢弃；网络层失败保留落盘等下次；
///   - 连续 5 次失败进入熔断，暂停上报 10 分钟，避免弱网反复打接口耗电。
final class AnalyticsQueue {
  AnalyticsQueue({
    required AnalyticsTransport transport,
    required Future<Map<String, Object?>> Function(
      List<AnalyticsReportPayload> reports,
    )
    buildBatch,
    AnalyticsQueueStorage? storage,
    this.batchEventLimit = 30,
    this.maxReports = 500,
    this.flushInterval = const Duration(seconds: 15),
    this.flushThresholdReports = 20,
  }) : _transport = transport,
       _buildBatch = buildBatch,
       _storage = storage ?? const NoopAnalyticsQueueStorage();

  /// 单批最多事件数（服务端上限 200，客户端取 30 留补发余量）。
  final int batchEventLimit;

  /// 内存队列报告数上限。
  final int maxReports;

  /// 定时 flush 间隔。
  final Duration flushInterval;

  /// 达到该报告数立即 flush。
  final int flushThresholdReports;

  /// 退避阶梯（秒）。
  static const List<Duration> retryBackoff = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 8),
    Duration(seconds: 30),
  ];

  /// 连续失败多少次后熔断。
  static const int circuitBreakerThreshold = 5;

  /// 熔断时长。
  static const Duration circuitBreakerDuration = Duration(minutes: 10);

  final AnalyticsTransport _transport;
  final Future<Map<String, Object?>> Function(
    List<AnalyticsReportPayload> reports,
  )
  _buildBatch;
  final AnalyticsQueueStorage _storage;

  final List<AnalyticsReportPayload> _reports = <AnalyticsReportPayload>[];

  Timer? _timer;
  bool _flushing = false;
  int _consecutiveFailures = 0;
  DateTime? _circuitOpenUntil;
  int _droppedReports = 0;

  /// 因队列溢出或重试耗尽而丢弃的报告数（调试面板与日志使用）。
  int get droppedReports => _droppedReports;

  /// 当前内存队列长度。
  int get length => _reports.length;

  /// 从落盘文件回放未上报报告；启动时调用一次。
  Future<void> restore() async {
    final List<AnalyticsReportPayload> restored = await _storage.load();
    if (restored.isEmpty) return;
    _reports.insertAll(0, restored);
    _trimToLimit();
    _scheduleFlushIfNeeded();
  }

  /// 把内存队列裁剪到上限（回放来自磁盘的旧数据时使用）。
  void _trimToLimit() {
    if (_reports.length <= maxReports) return;
    final int overflow = _reports.length - maxReports;
    _reports.removeRange(0, overflow);
    _droppedReports += overflow;
  }

  /// 启动定时 flush；重复调用无副作用。
  void start() {
    _timer ??= Timer.periodic(flushInterval, (_) => unawaited(flush()));
  }

  /// 停止定时器（进程退出前调用）。
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// 入队一条报告；超过上限时丢最旧。
  void add(AnalyticsReportPayload report) {
    _reports.add(report);
    if (_reports.length > maxReports) {
      final int overflow = _reports.length - maxReports;
      _reports.removeRange(0, overflow);
      _droppedReports += overflow;
      debugPrint('[analytics] 队列溢出丢弃 $overflow 条报告（当前 ${_reports.length}）');
    }
    _scheduleFlushIfNeeded();
  }

  /// 立即触发一次上报（弱网恢复、退后台、关键事件使用）。
  Future<void> flush({bool force = false}) async {
    if (_flushing) return;
    if (!force && _isCircuitOpen()) return;
    if (_reports.isEmpty) return;
    _flushing = true;
    try {
      while (_reports.isNotEmpty) {
        final List<AnalyticsReportPayload> batch = _takeBatch();
        if (batch.isEmpty) break;
        final _SendOutcome outcome = await _sendWithRetry(batch);
        if (outcome == _SendOutcome.retained) {
          // 失败：批次仍在队首，等待下一次触发（不阻塞调用方）。
          break;
        }
        _reports.removeRange(0, batch.length);
        if (outcome == _SendOutcome.dropped) {
          _droppedReports += batch.length;
        }
        await _storage.save(_reports);
      }
    } finally {
      _flushing = false;
    }
  }

  /// 取一批报告（按事件数上限截断，整份报告为单位）。
  List<AnalyticsReportPayload> _takeBatch() {
    final List<AnalyticsReportPayload> batch = <AnalyticsReportPayload>[];
    int events = 0;
    for (final AnalyticsReportPayload report in _reports) {
      if (batch.isNotEmpty && events + report.events.length > batchEventLimit) {
        break;
      }
      batch.add(report);
      events += report.events.length;
    }
    return batch;
  }

  /// 发送一批并处理退避重试。
  ///
  /// 返回语义：
  ///   - [sent]：已成功，调用方可以移出队列；
  ///   - [dropped]：不可重试或重试耗尽，调用方移出队列并计入丢弃；
  ///   - [retained]：网络不可用，保留在队列等下次，调用方停止本轮。
  Future<_SendOutcome> _sendWithRetry(
    List<AnalyticsReportPayload> batch,
  ) async {
    for (int attempt = 0; attempt <= retryBackoff.length; attempt++) {
      try {
        final Map<String, Object?> payload = await _buildBatch(batch);
        await _transport.send(payload);
        _consecutiveFailures = 0;
        _circuitOpenUntil = null;
        return _SendOutcome.sent;
      } on AnalyticsTransportFailure catch (failure) {
        if (failure.kind == AnalyticsTransportFailureKind.permanent) {
          // 4xx 契约错误：重试无意义，整批丢弃并计数。
          debugPrint('[analytics] 契约错误丢弃 ${batch.length} 条报告：${failure.code}');
          return _SendOutcome.dropped;
        }
        if (failure.kind == AnalyticsTransportFailureKind.transient) {
          // 网络层失败：保留落盘，等网络恢复或下次启动，不在这里死等。
          debugPrint(
            '[analytics] 网络不可用，保留 ${batch.length} 条报告待补发：${failure.code}',
          );
          return _SendOutcome.retained;
        }
        _consecutiveFailures++;
        if (_consecutiveFailures >= circuitBreakerThreshold) {
          _circuitOpenUntil = DateTime.now().add(circuitBreakerDuration);
          debugPrint(
            '[analytics] 连续失败进入熔断，暂停上报 ${circuitBreakerDuration.inMinutes} 分钟',
          );
        }
        if (attempt >= retryBackoff.length) {
          debugPrint('[analytics] 重试耗尽丢弃 ${batch.length} 条报告：${failure.code}');
          return _SendOutcome.dropped;
        }
        await Future<void>.delayed(retryBackoff[attempt]);
      } on Object catch (error) {
        // 组装失败（理论上不会发生）：整批丢弃，避免阻塞后续数据。
        debugPrint('[analytics] 组装上报载荷失败，丢弃 ${batch.length} 条：$error');
        return _SendOutcome.dropped;
      }
    }
    return _SendOutcome.retained;
  }

  /// 是否处于熔断窗口内。
  bool _isCircuitOpen() {
    final DateTime? until = _circuitOpenUntil;
    if (until == null) return false;
    if (DateTime.now().isBefore(until)) return true;
    _circuitOpenUntil = null;
    _consecutiveFailures = 0;
    return false;
  }

  /// 队列过长时立即 flush（关键事件与批量积压）。
  void _scheduleFlushIfNeeded() {
    if (_reports.length >= flushThresholdReports && !_flushing) {
      unawaited(flush());
    }
  }

  /// 队列内全部报告（调试面板使用）。
  List<AnalyticsReportPayload> get reports =>
      List<AnalyticsReportPayload>.unmodifiable(_reports);
}

/// 一批报告的发送结果。
enum _SendOutcome {
  /// 成功上报。
  sent,

  /// 不可重试或重试耗尽，丢弃并计数。
  dropped,

  /// 网络不可用，保留待补发。
  retained,
}
