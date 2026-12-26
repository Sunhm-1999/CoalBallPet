// 毛球摄像机「全能 AI」数据源。
//
// 生产装配当前走 [MockCameraAiRepository]（部署环境暂不具备时序/向量库，用户要求
// 先用 mock 数据，契约见 `docs/全能AI链路接口契约.md`）；搜索/事件日历、自定义关注
// 与 AI 日总结报告的真实后端接口已冻结契约并按链路预留独立装配
// （cameraAiSearch/Focus/SummaryRepositoryProvider），环境就绪后把对应 production
// provider 切到 [RemoteCameraAiRepository] 即可，页面/控制器无需改动。

import 'dart:async';

import '../auth/session_store.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import 'camera_ai_api.dart';
import 'camera_ai_mock_data.dart';
import 'camera_ai_models.dart';
import 'device_repository.dart';

/// 摄像机「全能 AI」能力。
abstract interface class CameraAiRepository {
  /// 查询有 AI 事件的 UTC 自然日（日历标记）。
  Future<DeviceResult<AiMessageEventDays>> getEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  });

  /// 查询选中日 AI 事件（分页，时间倒序）。
  Future<DeviceResult<AiMessageEventPage>> getEvents({
    required String license,
    required DateTime date,
    int page = 1,
    int pageSize = 20,
    int serviceId = 0,
    String? focusId,
    RequestCancellation? cancellation,
  });

  /// AI 关键词搜索（仅已开通设备可用）。
  Future<DeviceResult<List<AiMessageEvent>>> searchMessages({
    required String license,
    required DateTime date,
    required String content,
    RequestCancellation? cancellation,
  });

  /// 查询选中日 AI 总结报告列表。
  Future<DeviceResult<List<AiDailySummary>>> querySummaries({
    required String license,
    required DateTime date,
    RequestCancellation? cancellation,
  });

  /// 查询有 AI 总结报告的 UTC 自然日（日历标记）。
  Future<DeviceResult<AiSummaryReportDays>> getSummaryReportDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  });

  /// 今日剩余生成次数。
  Future<DeviceResult<AiSummaryQuota>> querySummaryQuota({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 今日总结生成调度状态。
  Future<DeviceResult<AiSummarySchedule>> querySummarySchedule({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 触发今日总结生成。
  Future<DeviceResult<AiSummarySchedule>> triggerSummary({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 查询总结报告某个「重点关注」段落的关键事件。
  Future<DeviceResult<List<AiMessageEvent>>> queryPrimaryMessages({
    required String license,
    required String summaryId,
    required String paragraph,
    RequestCancellation? cancellation,
  });

  /// 查询自定义关注配置。
  Future<DeviceResult<AiCustomFocusConfig>> queryFocus({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 新增自定义关注（上限 10 条）。
  Future<DeviceResult<AiCustomFocusItem>> addFocus({
    required String license,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  });

  /// 编辑自定义关注。
  Future<DeviceResult<AiCustomFocusItem>> editFocus({
    required String id,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  });

  /// 删除自定义关注。
  Future<DeviceResult<void>> deleteFocus({
    required String id,
    required String license,
    RequestCancellation? cancellation,
  });

  /// 开关单个自定义关注。
  Future<DeviceResult<AiCustomFocusItem>> setFocusEnabled({
    required String id,
    required bool enabled,
    RequestCancellation? cancellation,
  });

  /// 保存自定义关注排序。
  Future<DeviceResult<AiCustomFocusConfig>> reorderFocus({
    required String license,
    required List<String> ids,
    RequestCancellation? cancellation,
  });

  /// 查询设备 AI 权益状态。
  Future<DeviceResult<AiDeviceState>> queryDeviceState({
    required String license,
    RequestCancellation? cancellation,
  });

  /// 提交消息反馈 / 举报。
  Future<DeviceResult<void>> submitFeedback({
    required String messageId,
    required AiMessageFeedbackType type,
    required String content,
    RequestCancellation? cancellation,
  });
}

/// 真实后端实现（契约见 `docs/全能AI链路接口契约.md`）。
final class RemoteCameraAiRepository implements CameraAiRepository {
  const RemoteCameraAiRepository(this._api);

  final CameraAiApi _api;

  @override
  Future<DeviceResult<AiMessageEventDays>> getEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryEventDays(
          license: license,
          startDateUtc: startDateUtc,
          endDateUtc: endDateUtc,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiMessageEventPage>> getEvents({
    required String license,
    required DateTime date,
    int page = 1,
    int pageSize = 20,
    int serviceId = 0,
    String? focusId,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryEvents(
          license: license,
          date: date,
          page: page,
          pageSize: pageSize,
          serviceId: serviceId,
          focusId: focusId,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<List<AiMessageEvent>>> searchMessages({
    required String license,
    required DateTime date,
    required String content,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .searchMessages(
          license: license,
          date: date,
          content: content,
          cancellation: cancellation,
        )
        .then(
          (dtos) => List<AiMessageEvent>.unmodifiable(
            dtos.map((dto) => dto.toDomain()),
          ),
        ),
  );

  @override
  Future<DeviceResult<List<AiDailySummary>>> querySummaries({
    required String license,
    required DateTime date,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .querySummaries(
          license: license,
          date: date,
          cancellation: cancellation,
        )
        .then(
          (dtos) => List<AiDailySummary>.unmodifiable(
            dtos.map((dto) => dto.toDomain()),
          ),
        ),
  );

  @override
  Future<DeviceResult<AiSummaryReportDays>> getSummaryReportDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .querySummaryReportDays(
          license: license,
          startDateUtc: startDateUtc,
          endDateUtc: endDateUtc,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiSummaryQuota>> querySummaryQuota({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .querySummaryQuota(license: license, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiSummarySchedule>> querySummarySchedule({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .querySummarySchedule(license: license, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiSummarySchedule>> triggerSummary({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .triggerSummary(license: license, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<List<AiMessageEvent>>> queryPrimaryMessages({
    required String license,
    required String summaryId,
    required String paragraph,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryPrimaryMessages(
          license: license,
          summaryId: summaryId,
          paragraph: paragraph,
          cancellation: cancellation,
        )
        .then(
          (dtos) => List<AiMessageEvent>.unmodifiable(
            dtos.map((dto) => dto.toDomain()),
          ),
        ),
  );

  @override
  Future<DeviceResult<AiCustomFocusConfig>> queryFocus({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryFocus(license: license, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiCustomFocusItem>> addFocus({
    required String license,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .addFocus(
          license: license,
          title: title,
          content: content,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiCustomFocusItem>> editFocus({
    required String id,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .editFocus(
          id: id,
          title: title,
          content: content,
          cancellation: cancellation,
        )
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<void>> deleteFocus({
    required String id,
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(
    () =>
        _api.deleteFocus(id: id, license: license, cancellation: cancellation),
  );

  @override
  Future<DeviceResult<AiCustomFocusItem>> setFocusEnabled({
    required String id,
    required bool enabled,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .setFocusEnabled(id: id, enabled: enabled, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiCustomFocusConfig>> reorderFocus({
    required String license,
    required List<String> ids,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .reorderFocus(license: license, ids: ids, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<AiDeviceState>> queryDeviceState({
    required String license,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api
        .queryDeviceState(license: license, cancellation: cancellation)
        .then((dto) => dto.toDomain()),
  );

  @override
  Future<DeviceResult<void>> submitFeedback({
    required String messageId,
    required AiMessageFeedbackType type,
    required String content,
    RequestCancellation? cancellation,
  }) => _perform(
    () => _api.submitFeedback(
      messageId: messageId,
      type: type,
      content: content,
      cancellation: cancellation,
    ),
  );

  Future<DeviceResult<T>> _perform<T>(Future<T> Function() request) async {
    try {
      return DeviceSucceeded<T>(await request());
    } on ApiException catch (error, stackTrace) {
      return DeviceFailed<T>(_mapApiFailure(error, stackTrace));
    } on FormatException catch (error, stackTrace) {
      return DeviceFailed<T>(
        DeviceFailure(
          kind: DeviceFailureKind.contract,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    } on SessionStoreException catch (error) {
      return DeviceFailed<T>(
        DeviceFailure(
          kind: DeviceFailureKind.sessionStorage,
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      );
    } on Object catch (error, stackTrace) {
      return DeviceFailed<T>(
        DeviceFailure(
          kind: DeviceFailureKind.unknown,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }
  }

  DeviceFailure _mapApiFailure(ApiException error, StackTrace stackTrace) {
    return switch (error.failure) {
      ApiCancelledFailure() => const DeviceFailure(
        kind: DeviceFailureKind.cancelled,
      ),
      ApiTimeoutFailure() => DeviceFailure(
        kind: DeviceFailureKind.timeout,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiConnectionFailure() => DeviceFailure(
        kind: DeviceFailureKind.connection,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiUnsupportedFailure() => DeviceFailure(
        kind: DeviceFailureKind.unsupportedPlatform,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiContractFailure() => DeviceFailure(
        kind: DeviceFailureKind.contract,
        cause: error,
        stackTrace: stackTrace,
      ),
      ApiServerFailure(:final statusCode, :final code) => DeviceFailure(
        kind: _serverFailureKind(statusCode, code),
        serverCode: code,
        cause: error,
        stackTrace: stackTrace,
      ),
    };
  }

  DeviceFailureKind _serverFailureKind(int statusCode, String? code) {
    return switch (code) {
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' ||
      'COMMON_UNAUTHENTICATED' => DeviceFailureKind.unauthenticated,
      'AUTH_PERMISSION_DENIED' ||
      'DEVICE_ACCESS_DENIED' ||
      'AI_SUMMARY_NOT_ENTITLED' ||
      'AI_SEARCH_NOT_ENTITLED' => DeviceFailureKind.permissionDenied,
      'DEVICE_NOT_FOUND' || 'RESOURCE_NOT_FOUND' => DeviceFailureKind.notFound,
      'AI_EVENT_NOT_FOUND' => DeviceFailureKind.notFound,
      _ when statusCode == 401 => DeviceFailureKind.unauthenticated,
      _ when statusCode == 403 => DeviceFailureKind.permissionDenied,
      _ when statusCode == 404 => DeviceFailureKind.notFound,
      _ => DeviceFailureKind.unknown,
    };
  }
}

/// Mock 实现：模拟后端接口的响应形状与延迟，供生产/预览/测试使用。
///
/// - AI 事件/总结/搜索数据来自 `camera_ai_mock_data.dart`；
/// - 自定义关注配置保存在内存中（按 license 区分）；
/// - 总结生成模拟 3 秒后完成（轮询期间返回 generating）。
final class MockCameraAiRepository implements CameraAiRepository {
  MockCameraAiRepository({
    this.delay = const Duration(milliseconds: 200),
    this.language = AppLanguage.chinese,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// 模拟网络往返延迟；测试可传 [Duration.zero]。
  final Duration delay;

  /// 演示数据（AI 事件 / 总结 / 搜索 / 关注）的文案语言；缺省中文。
  ///
  /// 装配侧从 `appLanguageProvider` 取当前语言传入（`MockCameraAiRepository`
  /// 自身不订阅 Riverpod，测试与预览可直接构造）。
  final AppLanguage language;

  final DateTime Function() _now;
  final Map<String, AiCustomFocusConfig> _focusByLicense =
      <String, AiCustomFocusConfig>{};
  final Set<String> _generatingLicenses = <String>{};

  /// Mock 新增关注项的自增序号，用于生成唯一字符串 id（UUID v7 风格）。
  int _focusIdCounter = 0;

  /// 已提交的反馈记录（供测试断言）。
  final List<({String messageId, AiMessageFeedbackType type, String content})>
  feedbackCalls =
      <({String messageId, AiMessageFeedbackType type, String content})>[];

  bool _cancelled(RequestCancellation? cancellation) {
    return cancellation?.isCancelled ?? false;
  }

  Future<T> _afterDelay<T>(T value) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return value;
  }

  @override
  Future<DeviceResult<AiMessageEventDays>> getEventDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiMessageEventDays>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<AiMessageEventDays>(
      await _afterDelay(
        AiMessageEventDays(
          license: license.trim(),
          days: mockAiEventDays(_now()),
        ),
      ),
    );
  }

  @override
  Future<DeviceResult<AiMessageEventPage>> getEvents({
    required String license,
    required DateTime date,
    int page = 1,
    int pageSize = 20,
    int serviceId = 0,
    String? focusId,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiMessageEventPage>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    var events = mockAiEventsForDate(date, language: language);
    if (serviceId != 0) {
      events = events.where((event) => event.serviceId == serviceId).toList();
    }
    if (focusId != null) {
      final focusItems = _focusConfig(
        license.trim(),
      ).items.where((item) => item.id == focusId);
      if (focusItems.isNotEmpty) {
        final focus = focusItems.first;
        events = events
            .where((event) => event.focusTitles.contains(focus.title))
            .toList();
      }
    }
    final start = (page - 1) * pageSize;
    final pageEvents = start >= events.length
        ? const <AiMessageEvent>[]
        : events.sublist(
            start,
            start + pageSize > events.length ? events.length : start + pageSize,
          );
    return DeviceSucceeded<AiMessageEventPage>(
      await _afterDelay(
        AiMessageEventPage(
          license: license.trim(),
          page: page,
          hasMore: start + pageSize < events.length,
          events: List<AiMessageEvent>.unmodifiable(pageEvents),
        ),
      ),
    );
  }

  @override
  Future<DeviceResult<List<AiMessageEvent>>> searchMessages({
    required String license,
    required DateTime date,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<List<AiMessageEvent>>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<List<AiMessageEvent>>(
      await _afterDelay(mockAiSearchResults(date, content, language: language)),
    );
  }

  @override
  Future<DeviceResult<List<AiDailySummary>>> querySummaries({
    required String license,
    required DateTime date,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<List<AiDailySummary>>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<List<AiDailySummary>>(
      await _afterDelay(mockAiSummariesForDate(date, language: language)),
    );
  }

  @override
  Future<DeviceResult<AiSummaryReportDays>> getSummaryReportDays({
    required String license,
    required DateTime startDateUtc,
    required DateTime endDateUtc,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiSummaryReportDays>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<AiSummaryReportDays>(
      await _afterDelay(
        AiSummaryReportDays(
          license: license.trim(),
          days: mockAiSummaryDays(_now()),
        ),
      ),
    );
  }

  @override
  Future<DeviceResult<AiSummaryQuota>> querySummaryQuota({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiSummaryQuota>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<AiSummaryQuota>(
      await _afterDelay(const AiSummaryQuota(remaining: 1)),
    );
  }

  @override
  Future<DeviceResult<AiSummarySchedule>> querySummarySchedule({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiSummarySchedule>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final generating = _generatingLicenses.contains(license.trim());
    return DeviceSucceeded<AiSummarySchedule>(
      await _afterDelay(
        AiSummarySchedule(
          status: generating
              ? AiSummaryTaskStatus.generating
              : AiSummaryTaskStatus.idle,
        ),
      ),
    );
  }

  @override
  Future<DeviceResult<AiSummarySchedule>> triggerSummary({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiSummarySchedule>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final key = license.trim();
    if (_generatingLicenses.contains(key)) {
      return DeviceSucceeded<AiSummarySchedule>(
        await _afterDelay(
          const AiSummarySchedule(status: AiSummaryTaskStatus.generating),
        ),
      );
    }
    _generatingLicenses.add(key);
    unawaited(
      Future<void>.delayed(const Duration(seconds: 3), () {
        _generatingLicenses.remove(key);
      }),
    );
    return DeviceSucceeded<AiSummarySchedule>(
      await _afterDelay(
        const AiSummarySchedule(status: AiSummaryTaskStatus.generating),
      ),
    );
  }

  @override
  Future<DeviceResult<List<AiMessageEvent>>> queryPrimaryMessages({
    required String license,
    required String summaryId,
    required String paragraph,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<List<AiMessageEvent>>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final summaries = mockAiSummariesForDate(_now(), language: language);
    final matched = summaries.where((item) => item.summaryId == summaryId);
    final summary = matched.isEmpty ? null : matched.first;
    return DeviceSucceeded<List<AiMessageEvent>>(
      await _afterDelay(
        summary == null
            ? const <AiMessageEvent>[]
            : mockAiPrimaryMessages(summary, paragraph, language: language),
      ),
    );
  }

  @override
  Future<DeviceResult<AiCustomFocusConfig>> queryFocus({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiCustomFocusConfig>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<AiCustomFocusConfig>(
      await _afterDelay(_focusConfig(license.trim())),
    );
  }

  @override
  Future<DeviceResult<AiCustomFocusItem>> addFocus({
    required String license,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiCustomFocusItem>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final key = license.trim();
    final config = _focusConfig(key);
    if (config.items.length >= 10) {
      return const DeviceFailed<AiCustomFocusItem>(
        DeviceFailure(
          kind: DeviceFailureKind.validation,
          serverCode: 'AI_FOCUS_LIMIT_REACHED',
        ),
      );
    }
    final nextId = _nextFocusId();
    final item = AiCustomFocusItem(
      id: nextId,
      title: title.trim(),
      content: content.trim(),
      enabled: true,
    );
    _focusByLicense[key] = AiCustomFocusConfig(
      items: List<AiCustomFocusItem>.unmodifiable([...config.items, item]),
    );
    return DeviceSucceeded<AiCustomFocusItem>(await _afterDelay(item));
  }

  /// 生成 Mock 新增关注项的唯一字符串 id（UUID v7 风格前缀 + 自增序号）。
  String _nextFocusId() {
    _focusIdCounter += 1;
    return '0198f2e1-7d8a-7074-8000-00000000020$_focusIdCounter';
  }

  @override
  Future<DeviceResult<AiCustomFocusItem>> editFocus({
    required String id,
    required String title,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiCustomFocusItem>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final config = _focusConfig(licenseOfId(id));
    final items = config.items
        .map(
          (item) => item.id == id
              ? AiCustomFocusItem(
                  id: item.id,
                  title: title.trim(),
                  content: content.trim(),
                  enabled: item.enabled,
                )
              : item,
        )
        .toList(growable: false);
    _focusByLicense[licenseOfId(id)] = AiCustomFocusConfig(items: items);
    return DeviceSucceeded<AiCustomFocusItem>(
      await _afterDelay(items.firstWhere((item) => item.id == id)),
    );
  }

  @override
  Future<DeviceResult<void>> deleteFocus({
    required String id,
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<void>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final key = license.trim();
    final config = _focusConfig(key);
    _focusByLicense[key] = AiCustomFocusConfig(
      items: List<AiCustomFocusItem>.unmodifiable(
        config.items.where((item) => item.id != id),
      ),
    );
    return DeviceSucceeded<void>(await _afterDelay<void>(null));
  }

  @override
  Future<DeviceResult<AiCustomFocusItem>> setFocusEnabled({
    required String id,
    required bool enabled,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiCustomFocusItem>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final key = licenseOfId(id);
    final config = _focusConfig(key);
    final items = config.items
        .map(
          (item) => item.id == id
              ? AiCustomFocusItem(
                  id: item.id,
                  title: item.title,
                  content: item.content,
                  enabled: enabled,
                )
              : item,
        )
        .toList(growable: false);
    _focusByLicense[key] = AiCustomFocusConfig(items: items);
    return DeviceSucceeded<AiCustomFocusItem>(
      await _afterDelay(items.firstWhere((item) => item.id == id)),
    );
  }

  @override
  Future<DeviceResult<AiCustomFocusConfig>> reorderFocus({
    required String license,
    required List<String> ids,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiCustomFocusConfig>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    final key = license.trim();
    final config = _focusConfig(key);
    final byId = <String, AiCustomFocusItem>{
      for (final item in config.items) item.id: item,
    };
    final reordered = <AiCustomFocusItem>[];
    for (final id in ids) {
      final item = byId[id];
      if (item != null) reordered.add(item);
    }
    for (final item in config.items) {
      if (!reordered.contains(item)) reordered.add(item);
    }
    _focusByLicense[key] = AiCustomFocusConfig(
      items: List<AiCustomFocusItem>.unmodifiable(reordered),
    );
    return DeviceSucceeded<AiCustomFocusConfig>(
      await _afterDelay(_focusConfig(key)),
    );
  }

  @override
  Future<DeviceResult<AiDeviceState>> queryDeviceState({
    required String license,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<AiDeviceState>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    return DeviceSucceeded<AiDeviceState>(
      await _afterDelay(
        AiDeviceState(
          hasAllRoundAi: isMockAiDemoLicense(license),
          hasAiAndCloud: false,
          openDay: isMockAiDemoLicense(license) ? mockAiOpenDay : 0,
        ),
      ),
    );
  }

  @override
  Future<DeviceResult<void>> submitFeedback({
    required String messageId,
    required AiMessageFeedbackType type,
    required String content,
    RequestCancellation? cancellation,
  }) async {
    if (_cancelled(cancellation)) {
      return const DeviceFailed<void>(
        DeviceFailure(kind: DeviceFailureKind.cancelled),
      );
    }
    feedbackCalls.add((messageId: messageId, type: type, content: content));
    return DeviceSucceeded<void>(await _afterDelay(null));
  }

  AiCustomFocusConfig _focusConfig(String license) {
    return _focusByLicense.putIfAbsent(
      license,
      () => mockAiFocusConfig(language: language),
    );
  }

  /// Mock 按 id 定位 license 的辅助：关注项 id 全局唯一，直接按当前
  /// 唯一缓存定位（单设备演示场景足够）。
  String licenseOfId(String id) {
    for (final entry in _focusByLicense.entries) {
      if (entry.value.items.any((item) => item.id == id)) return entry.key;
    }
    return '';
  }
}
