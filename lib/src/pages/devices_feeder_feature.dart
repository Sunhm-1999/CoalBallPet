// ignore_for_file: unused_element, unused_field, unused_element_parameter, prefer_final_fields

// 喂食器功能面板与交互状态。

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_client.dart';
import '../analytics/analytics_event.dart';
import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../data/content_safety.dart';
import '../device/device_control_models.dart';
import '../device/device_gateway_repository.dart';
import '../device/device_idempotency_key_pool.dart';
import '../device/device_list_controller_notifier.dart';
import '../device/device_messages.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import '../device/feeding_record_models.dart';
import '../theme/pet_page_transitions.dart';
import '../theme/pet_tokens.dart';
import '../widgets/maoqiu_orb_empty_state.dart';
import '../widgets/furball_confirm_dialog.dart';
import '../widgets/pet_app_background.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_segment_tabs.dart';
import '../widgets/pet_sticker_icon.dart';
import '../widgets/pet_chevron.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common.dart';
import 'devices_feeder_controls.dart';
import 'devices_feeder_litter_providers.dart';
import 'devices_feeder_plans.dart';
import 'devices_feeder_records.dart';
import 'devices_feeder_settings.dart';
import 'devices_feeder_storage_controller_notifier.dart';
import 'devices_feeder_stats_card.dart';
import 'devices_feeder_time_scatter_card.dart';
import 'devices_feeder_types.dart';
import 'devices_smart_feeding_controller_notifier.dart';
import 'devices_smart_feeding_plan_card.dart';
import 'devices_smart_feeding_prompt.dart';
import 'devices_feeding_records_controller_notifier.dart';
import 'devices_firmware_page.dart';
import 'feed_voice_sheet.dart';
import 'feeding_stats_page.dart';
import 'devices_schedule_mapping.dart';
import 'devices_schedules_controller_notifier.dart';
import 'devices_settings_widgets.dart';

import '../theme/pet_typography.dart';

/// 设备 accessToken 的账号兜底：新登录会话可能还没有用户资料快照，
/// 与摄像头/语音对讲链路使用同一编译期常量。
const _fallbackDeviceTokenUserId = String.fromEnvironment(
  'WEBRTC_DEVICE_TOKEN_USER_ID',
  defaultValue: '15662166152',
);

/// 一次立即喂食下行所需的设备身份与账号。
final class _FeedGatewayTarget {
  const _FeedGatewayTarget({
    required this.userId,
    required this.companyId,
    required this.productId,
    required this.license,
  });

  final String userId;
  final String companyId;
  final String productId;
  final String license;
}

/// 新建喂食计划时，默认执行时间相对「打开新增页那一刻」向后偏移的量。
///
/// 2026-11-18 用户口径（逐字）：「新增喂食计划时，执行时间应该要比当前时间往后
/// 5 分钟，现在是当前时间，请修改一下」——默认值从「现在」改成「现在 + 5 分钟」，
/// 给填写与保存留出余量。
const _newFeedingPlanTimeLead = Duration(minutes: 5);

class FeederFeatureContent extends ConsumerStatefulWidget {
  const FeederFeatureContent({
    super.key,
    required this.kind,
    required this.safeBottom,
    required this.onClose,
    required this.onNotice,
    required this.onUnbound,
    this.device,
    this.embedded = false,
  });

  final DeviceFeatureKind kind;
  final double safeBottom;
  final VoidCallback onClose;
  final ValueChanged<String> onNotice;
  final Future<bool> Function() onUnbound;
  final DeviceSummary? device;

  /// 是否嵌在设备详情页里（2026-11-12：无摄像头喂食器详情页的「喂食记录」模块）。
  /// 嵌入时不渲染记录页自己的页头与背景，只保留分段筛选 + 记录列表。
  final bool embedded;

  @override
  ConsumerState<FeederFeatureContent> createState() =>
      FeederFeatureContentState();
}

class FeederFeatureContentState extends ConsumerState<FeederFeatureContent> {
  Timer? _timer;
  int _feedPortions = 1;
  final DeviceIdempotencyKeyPool _manualFeedIdempotencyKeys =
      DeviceIdempotencyKeyPool();

  /// 兜底幂等键的签名序号（每次点击一个新签名）。
  int _manualFeedSerial = 0;
  DeviceFeatureProgressStage _feedStage = DeviceFeatureProgressStage.idle;

  /// 计划页顶部周几分签当前选中的星期 id。
  ///
  /// 2026-11-17 用户口径（逐字）：「我进入喂食计划的时候应该是默认进入到今天，
  /// 比如说今天是周二，那我应该默认用到周二的这个列表，而不是进入到周一的列表」
  /// ——初次进入按**本地当天**落在对应分签（原来写死 `mon`，周二进来看到的是周一
  /// 的空列表）；进入后用户点什么就停在什么，不受此默认值影响。
  /// 新建计划仍沿用「默认勾当前选中那一天」的口径（见 `_openPlanEditor`）。
  String _selectedDay = dayIdOfDateTime(DateTime.now());

  /// 计划编辑页（独立路由）的重建通知：页面内每次编辑状态变化都要 `value++`，
  /// 独立路由本身不监听 state 的 setState。
  final ValueNotifier<int> _editorRev = ValueNotifier<int>(0);

  /// 计划编辑页路由是否已打开（只有它打开时 `_closePlanEditor` 才 pop）。
  bool _planEditorOpen = false;
  FeederPlan? _editingPlan;
  Set<String> _editorDays = {};
  int _editorPortions = 4;
  String _editorTime = '12:30';
  late final TextEditingController _planNameController;
  FixedExtentScrollController? _hourController;
  FixedExtentScrollController? _minuteController;
  int _pickerHour = 12;
  int _pickerMinute = 30;
  bool _timePickerVisible = false;
  bool _firmwareVisible = false;

  /// 本次停留在计划页期间是否已弹过「新建计划后是否开启智能喂食」的二次提醒。
  bool _smartFeedingAfterPlanPrompted = false;

  String? _firmwareVersionOverride;
  bool _renameVisible = false;
  bool _unbindVisible = false;
  bool _unbinding = false;
  bool _savingName = false;

  /// 喂食记录列表的滚动控制器：滑到接近底部时自动翻页。
  ///
  /// 2026-11-11 用户口径（逐字）：「喂食记录页面，底部滑动自动加载更多，而不是有个
  /// 点击加载更多加载」——原来底部是一行「加载更多」按钮行，现在改成滚动触发；
  /// 失败时那一行仍可点重试，未加载时只留一行「上滑加载更多」的提示。
  ScrollController? _recordsScrollController;

  late final TextEditingController _renameController;

  /// 当前设备业务 ID；原型/预览模式为空。
  String get _deviceId => widget.device?.deviceId.trim() ?? '';

  /// 当前设备物理标识（不是 deviceId）；预览/演示态为空串。
  String get _feederLicense => widget.device?.license ?? '';

  /// 是否可执行控制/写操作：分享成员只能看，由页面先行禁用入口。
  bool get _canControlDevice => widget.device?.isOwner ?? true;

  /// 喂食计划的云端查询键；无真实设备时不查询，页面回退本地演示状态。
  DeviceScheduleQuery? get _feedingScheduleQuery {
    final deviceId = _deviceId;
    if (deviceId.isEmpty) return null;
    return DeviceScheduleQuery(
      deviceId: deviceId,
      kind: DeviceScheduleKind.feeding,
    );
  }

  @override
  void initState() {
    super.initState();
    // 2026-11-13 用户口径（逐字）：「计划名称应该没有默认名称填写在输入框里面」
    // ——控制器先建空；2026-11-17 起新建计划在 `_openPlanEditor` 里按当前时间
    // 预填默认名（早餐 / 午餐 / 晚餐 / 加餐），编辑仍沿用该计划自己的名称。
    _planNameController = TextEditingController();
    _renameController = TextEditingController(
      text: widget.device?.name ?? ref.read(feederUiStateProvider).deviceName,
    );
    // 计划页打开时按 kind 拉一次云端计划；无数据源时保持本地演示状态。
    if (widget.kind == DeviceFeatureKind.feedingPlan) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final query = _feedingScheduleQuery;
        if (query == null) return;
        ref.read(deviceSchedulesStateProvider(query).notifier).load();
      });
    }
    // 喂食器功能页状态行展示真实粮仓余量：进入时拉一次（只读、不轮询；
    // 演示态无 license 时由控制器回退本地 Mock）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(feederStorageStateProvider(_feederLicense).notifier).load();
    });
    // 喂食记录页：进入时拉第一页真实记录（分页/筛选状态由控制器持有）；
    // 顶部统计卡（近 7 天）由它自己按 license 拉一轮，不在这里重复触发。
    if (widget.kind == DeviceFeatureKind.feedingRecord) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(feedingRecordsStateProvider(_feederLicense).notifier).load();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _planNameController.dispose();
    _renameController.dispose();
    _hourController?.dispose();
    _minuteController?.dispose();
    _recordsScrollController?.dispose();
    _editorRev.dispose();
    super.dispose();
  }

  void _startFeed() {
    // 控制按钮点击（04-A §16 `action_click`）：离线/无权限拦截也算一次点击。
    ref
        .read(analyticsClientProvider)
        .track(
          AnalyticsEventKey.actionClick,
          etype: AnalyticsEtype.click,
          pageId: AnalyticsPageId.deviceDetail,
          flowId: AnalyticsFlowId.deviceControl,
          params: const <String, Object?>{
            'deviceType': 'feeder',
            'action': 'feed',
          },
        );
    if (_feedStage != DeviceFeatureProgressStage.idle) return;
    final messages = ref.read(deviceMessagesProvider);
    final gateway = ref.read(deviceGatewayRepositoryProvider);
    final target = _feedGatewayTarget;
    if (gateway == null || target == null) {
      _startLocalFeed();
      return;
    }
    if (!_canControlDevice) {
      widget.onNotice(messages.deviceControlOwnerOnly);
      return;
    }
    // 设备离线时不下发 ManualFeed：否则要等到设备网关 10s 等待回执超时，再弹
    // 笼统的「设备服务暂时不可用」。这里先按设备清单的最新在线状态拦住。
    if (_feedStatusDevice?.onlineStatus == DeviceOnlineStatus.offline) {
      widget.onNotice(messages.deviceOfflineNotice);
      return;
    }
    unawaited(_dispatchFeedNow(gateway, target));
  }

  /// 立即喂食前用来判断在线状态的设备快照。
  ///
  /// 优先取设备清单里的最新状态（打开功能页后设备可能刚掉线/恢复），清单里没有
  /// 该 license 时回退到打开功能页时携带的设备；两者都没有时返回 null（预览态）。
  DeviceSummary? get _feedStatusDevice {
    final device = widget.device;
    final license = device?.license?.trim() ?? '';
    if (license.isEmpty) return device;
    for (final candidate in ref.read(deviceListStateProvider).devices) {
      if (candidate.license?.trim() == license) return candidate;
    }
    return device;
  }

  /// 立即喂食下行的设备身份；真实设备凭据或账号缺失时返回 null，
  /// 页面回退本地演示出粮（预览/测试路径）。
  _FeedGatewayTarget? get _feedGatewayTarget {
    final device = widget.device;
    if (device == null) return null;
    final license = device.license?.trim() ?? '';
    final companyId = device.companyId?.trim() ?? '';
    final productId = device.productId?.trim() ?? '';
    if (license.isEmpty || companyId.isEmpty || productId.isEmpty) return null;
    final profileUserId = ref.read(resolvedUserProfileProvider)?.userId.trim();
    final userId = (profileUserId == null || profileUserId.isEmpty)
        ? _fallbackDeviceTokenUserId
        : profileUserId;
    if (userId.isEmpty) return null;
    return _FeedGatewayTarget(
      userId: userId,
      companyId: companyId,
      productId: productId,
      license: license,
    );
  }

  /// 立即喂食：直连 device-gateway 下发 `ManualFeed`，同步等待设备确认。
  ///
  /// 不走 `device_rpc` 命令队列，也没有幂等键：一次点击就是一次真实下行。
  Future<void> _dispatchFeedNow(
    DeviceGatewayRepository gateway,
    _FeedGatewayTarget target,
  ) async {
    final portions = _feedPortions;
    setState(() => _feedStage = DeviceFeatureProgressStage.working);
    final AnalyticsOperation op = ref
        .read(analyticsClientProvider)
        .begin(
          AnalyticsEventKey.submit2,
          pageId: AnalyticsPageId.deviceDetail,
          flowId: AnalyticsFlowId.deviceControl,
          params: <String, Object?>{'action': 'feed', 'amount': portions},
        );
    final result = await gateway.feedNow(
      userId: target.userId,
      companyId: target.companyId,
      productId: target.productId,
      license: target.license,
      portion: portions,
    );
    if (!mounted) {
      op.cancel();
      return;
    }
    final messages = ref.read(deviceMessagesProvider);
    switch (result) {
      case DeviceSucceeded<ManualFeedReceipt>(:final value):
        op.ok();
        // 2026-11-11 用户口径：成功后不再切成功页，回待机态（按钮恢复「确认喂食」）
        // 并弹一条居中 toast。
        setState(() => _feedStage = DeviceFeatureProgressStage.idle);
        // 2026-11-11 用户口径（逐字）：「你的确认喂食成功后的toast提示里文案太多了，
        // 就出粮成功就好了」——成功只弹这一句，份数 / 克数不再塞进 toast。
        widget.onNotice(messages.feedSuccessToast);
        // 设备已受理（Code=0）：把这次手动喂食写入服务端喂食记录，
        // 失败不影响出粮结果。
        unawaited(_reportManualFeedRecord(value));
      case DeviceFailed<ManualFeedReceipt>(:final failure):
        op.fail(code: failure.serverCode ?? failure.kind.name);
        // 设备清单的在线状态可能陈旧（刚才还显示在线、实际已掉线）：网关失败后
        // 按 license 再查一次实时状态，确认离线时优先提示「设备离线」，不把
        // 笼统的「设备服务暂时不可用」甩给用户。状态查询本身失败时保留原错误。
        final offline = _mayBeOffline(failure) && await _isDeviceOfflineNow();
        if (!mounted) return;
        setState(() => _feedStage = DeviceFeatureProgressStage.idle);
        if (offline) {
          widget.onNotice(messages.deviceOfflineNotice);
          // 清单里的在线状态已经陈旧：顺手刷新一次设备清单，让卡片上的
          // 「在线 / 离线」与这条离线提示保持一致。
          unawaited(ref.read(deviceListStateProvider.notifier).refresh());
          return;
        }
        final message = messages.deviceCommandFailureMessage(failure);
        if (message.isNotEmpty) widget.onNotice(message);
    }
  }

  /// 这些下行失败可能是「设备实际已离线、但设备清单还显示在线」造成的，
  /// 值得失败后再查一次实时状态。
  bool _mayBeOffline(DeviceFailure failure) => switch (failure.kind) {
    DeviceFailureKind.serviceUnavailable ||
    DeviceFailureKind.timeout ||
    DeviceFailureKind.deviceRejected => true,
    _ => false,
  };

  /// 按 license 查询设备当前的实时在线状态；查询失败按「非离线」处理，
  /// 避免状态服务故障时把真正的服务错误也改写成离线。
  Future<bool> _isDeviceOfflineNow() async {
    final repository = ref.read(deviceRepositoryProvider);
    final license = widget.device?.license?.trim() ?? '';
    if (repository == null || license.isEmpty) return false;
    final result = await repository.getDeviceStatusByLicense(license);
    return switch (result) {
      DeviceSucceeded<DeviceOnlineStatus>(:final value) =>
        value == DeviceOnlineStatus.offline,
      DeviceFailed<DeviceOnlineStatus>() => false,
    };
  }

  /// 上报手动喂食记录：幂等键复用本次下行的 `SeqId`（同一次点击的重试同键）。
  ///
  /// 只写记录，不改变设备行为；失败只影响记录可见性，不提示、不回滚成功页。
  Future<void> _reportManualFeedRecord(ManualFeedReceipt receipt) async {
    final seqId = receipt.seqId?.trim() ?? '';
    final idempotencyKey = seqId.isNotEmpty
        ? seqId
        : _manualFeedIdempotencyKeys.keyFor(
            'manual-feed-${++_manualFeedSerial}',
          );
    await _writeManualFeedRecord(
      license: receipt.license,
      portion: receipt.portion,
      occurredAt: receipt.operatedAt,
      idempotencyKey: idempotencyKey,
    );
  }

  /// 写入一次喂食记录；成功（或无需重试）后释放本地兜底幂等键。
  Future<bool> _writeManualFeedRecord({
    required String license,
    required int portion,
    required DateTime occurredAt,
    required String idempotencyKey,
  }) async {
    final recorded = await ref
        .read(feedingRecordsStateProvider(license).notifier)
        .reportManualFeed(
          license: license,
          portion: portion,
          occurredAt: occurredAt,
          idempotencyKey: idempotencyKey,
        );
    if (recorded) _manualFeedIdempotencyKeys.clear();
    return recorded;
  }

  /// 原型/预览路径：没有真实设备与数据源时保持原有本地演示行为。
  void _startLocalFeed() {
    setState(() => _feedStage = DeviceFeatureProgressStage.working);
    _timer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      ref.read(feederUiStateProvider.notifier).completeFeed(_feedPortions);
      // 演示态同样写一条本地 Mock 喂食记录，行为与真实链路保持一致。
      unawaited(_reportLocalFeedRecord(_feedPortions));
      setState(() => _feedStage = DeviceFeatureProgressStage.idle);
      widget.onNotice(ref.read(deviceMessagesProvider).feedSuccessToast);
    });
  }

  /// 演示路径的手动喂食记录：写进进程内本地 Mock（不请求真实环境）。
  Future<void> _reportLocalFeedRecord(int portions) {
    final idempotencyKey = _manualFeedIdempotencyKeys.keyFor(
      'manual-feed-demo-${++_manualFeedSerial}',
    );
    return _writeManualFeedRecord(
      license: _feederLicense,
      portion: portions,
      occurredAt: DateTime.now().toUtc(),
      idempotencyKey: idempotencyKey,
    );
  }

  /// `HH:mm` 口径的本地时刻：新建计划的默认执行时间。
  ///
  /// 2026-11-17 用户口径（逐字）：「新增计划的时候，执行时间默认是当前时间，
  /// 计划名称也有一个默认值」——每次打开新增页都按打开那一刻重新取值，
  /// 编辑已有计划仍用它自己的执行时间。
  /// 2026-11-18 起默认时刻改为打开那一刻 **+5 分钟**（见
  /// [_newFeedingPlanTimeLead]）。
  String _clockOf(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  void _openPlanEditor([FeederPlan? plan]) {
    final messages = ref.read(deviceMessagesProvider);
    // 默认名与默认执行时间取同一个时刻（现在 + 5 分钟），避免跨过整点后两者
    // 对不上。
    final now = DateTime.now();
    final defaultRunAt = now.add(_newFeedingPlanTimeLead);
    setState(() {
      _editingPlan = plan;
      // `day.id` 是值（计划落库的星期 id），任何语言下都不变。
      //
      // 2026-11-12 用户口径（逐字）：「新增喂食计划，你选择了周几，然后点击新增，
      // 里面的执行日期默认选择周几，而不是全选」——新增时默认只勾当前计划页顶部
      // 选中的那一天（编辑已有计划仍用它自己的执行日期）。
      _editorDays = Set<String>.of(plan?.days ?? <String>{_selectedDay});
      _editorPortions = plan?.portions ?? 4;
      _editorTime = plan?.time ?? _clockOf(defaultRunAt);
      // 新建预填按默认执行时刻所在时段取的默认名；编辑沿用该计划自己的名称（服务端
      // `schedule.name`）。
      _planNameController.text =
          plan?.title ?? messages.defaultFeedingPlanName(defaultRunAt.hour);
    });
    _editorRev.value++;
    _planEditorOpen = true;
    // 2026-11-12 用户口径（逐字）：「点击新增喂食计划应该是要进入一个单独的页面」
    // ——编辑页从「页内替换计划列表」改为 push 一个独立路由（全屏页面）。
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => ValueListenableBuilder<int>(
            valueListenable: _editorRev,
            builder: (routeContext, _, _) {
              final query = _feedingScheduleQuery;
              final saving =
                  query != null &&
                  ref.read(deviceSchedulesStateProvider(query)).isBusy;
              // 安全区取**本路由当前**的窗口值（不是入口页构造时缓存的
              // `widget.safeBottom`）：键盘弹起后 Flutter 会把 `padding.bottom`
              // 归零（被 `viewInsets` 吃掉），底栏再由壳层的 `viewInsets` 顶起，
              // 这样「键盘高度 + 34dp 安全区」不会两份叠加。在 builder 里读它，
              // 本元素才会成为 `MediaQuery` 的依赖、键盘显隐时逐帧重建。
              final safeBottom = MediaQuery.paddingOf(routeContext).bottom;
              return Material(
                color: PetColors.canvas,
                // 2026-11-12 用户口径（逐字）：「点击新增喂食计划进入的页面，怎么页面
                // 背景没有覆盖全屏呢」——背景放最底层铺满全屏（含状态栏 / 底部安全区），
                // 内容再套 SafeArea；编辑页外壳不再自己铺背景。
                //
                // 2026-11-17 用户口径（逐字）：「新增智能喂食计划的页面，底部的按钮
                // 为什么没有吸底」——SafeArea 只留顶部（以及横屏左右）安全区，
                // **底部安全区交给底栏自己让出**（`FeederBottomBar` 内边距已含
                // `safeBottom`）。改前两层各让一次 34dp 的 Home Indicator，保存按钮
                // 因此比屏幕底边高出约 84dp，看起来像「浮在半空没吸底」。
                child: Stack(
                  children: [
                    const Positioned.fill(child: PetAppBackground()),
                    SafeArea(
                      bottom: false,
                      child: _buildPlanEditor(
                        saving: saving,
                        safeBottom: safeBottom,
                      ),
                    ),
                    // 2026-11-18 用户口径（逐字）：「选择执行时间的弹窗的遮罩，还没有
                    // 覆盖到全屏」——时间弹窗原来挂在 `SafeArea` 里面的编辑页 Stack 上，
                    // 遮罩只铺到安全区内；挪到路由级 Stack 顶层后铺满全屏
                    //（含状态栏与底部安全区）。
                    if (_timePickerVisible) _buildTimePicker(safeBottom),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 是否允许计划写操作回退到本地演示态。
  ///
  /// 只在**没有装配真实计划数据源**时成立（预览 / 原型演示）。装配了数据源却拿不到
  /// 设备上下文（房间入口没带设备、设备清单未就位）时必须明确失败：落回本地演示态
  /// 会提示「已保存 / 已更新」，但服务端一个请求都没收到，退出页面即丢
  /// （走查报告 F3/N1）。
  bool get _allowsLocalDemoPlan =>
      ref.read(deviceControlRepositoryProvider) == null;

  Future<void> _savePlan() async {
    final messages = ref.read(deviceMessagesProvider);
    final query = _feedingScheduleQuery;
    final schedulesState = query == null
        ? null
        : ref.read(deviceSchedulesStateProvider(query));
    // 保存进行中（用户连点）：忽略重入，同一次操作只发一个写请求。
    if (schedulesState?.isBusy ?? false) return;
    final name = _planNameController.text.trim();
    if (name.isEmpty) {
      widget.onNotice(messages.planNameRequiredNotice);
      return;
    }
    // 计划名称是公开展示的 UGC：命中内容安全词库时不保存（不发请求）。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(name)) {
      widget.onNotice(messages.planNameSensitive);
      return;
    }
    if (_editorDays.isEmpty) {
      widget.onNotice(messages.planDayRequiredNotice);
      return;
    }
    final trimmedName = name.characters.take(4).toString();
    final editing = _editingPlan;
    if (query != null && schedulesState != null && schedulesState.isLive) {
      if (!_canControlDevice) {
        widget.onNotice(
          ref.read(deviceMessagesProvider).deviceControlOwnerOnly,
        );
        return;
      }
      // 编辑时原样复用列表返回的服务端 scheduleId，新增不本地生成 ID。
      final draft = feedingScheduleDraft(
        deviceId: query.deviceId,
        scheduleId: editing?.id ?? '',
        name: trimmedName,
        dayIds: Set<String>.of(_editorDays),
        clock: _editorTime,
        portions: _editorPortions,
        enabled: editing?.enabled ?? true,
      );
      _editorRev.value++;
      final failure = await ref
          .read(deviceSchedulesStateProvider(query).notifier)
          .save(draft);
      if (!mounted) return;
      _editorRev.value++;
      if (failure != null) {
        final message = ref
            .read(deviceMessagesProvider)
            .deviceScheduleFailureMessage(failure, saving: true);
        if (message.isNotEmpty) widget.onNotice(message);
        return;
      }
      if (!_editorDays.contains(_selectedDay)) {
        _selectedDay = _editorDays.first;
      }
      _closePlanEditor();
      // 2026-11-17 用户口径（逐字）：「保存成功后的toast不需要」——保存成功直接
      // 回到计划列表，不再弹「已保存 / 已更新」；失败提示仍保留（见上）。
      // 新建计划回到列表：未开通智能喂食时再提醒一次是否开启（见下方方法）。
      if (editing == null) {
        unawaited(_maybePromptSmartFeedingAfterNewPlan());
      }
      return;
    }
    if (!_allowsLocalDemoPlan) {
      // 有真实数据源却没有设备上下文：不发请求，也不假装成功。
      widget.onNotice(messages.planDeviceUnavailableNotice);
      return;
    }
    ref
        .read(feederUiStateProvider.notifier)
        .savePlan(
          id: editing?.id,
          days: Set<String>.of(_editorDays),
          time: _editorTime,
          title: trimmedName,
          portions: _editorPortions,
        );
    if (!_editorDays.contains(_selectedDay)) {
      _selectedDay = _editorDays.first;
    }
    _closePlanEditor();
    // 保存成功不弹 toast，与云端分支同口径（2026-11-17 用户口径）。
    if (editing == null) {
      unawaited(_maybePromptSmartFeedingAfterNewPlan());
    }
  }

  /// 新建计划回到列表后，如果智能喂食还没开通，再提醒一次是否开启。
  ///
  /// 2026-11-17 用户口径（逐字）：「用户不打开，当用户在新建计划以后，回到列表，
  /// 在提醒用户是否需要开启，用户点击确认后跳转落地页」——只在设备支持、设备主人、
  /// 未开通时弹；本次停留在计划页期间最多提醒一次，避免每次保存都重复打扰。
  Future<void> _maybePromptSmartFeedingAfterNewPlan() async {
    if (_smartFeedingAfterPlanPrompted) return;
    final license = _feederLicense.trim();
    final deviceId = _deviceId;
    final deviceName = widget.device?.name ?? '';
    if (!_canControlDevice ||
        license.isEmpty ||
        deviceId.isEmpty ||
        widget.device?.cameraAbility != true) {
      return;
    }
    final provider = smartFeedingStateProvider(license);
    var state = ref.read(provider);
    if (state.status == null) {
      await ref.read(provider.notifier).refresh();
      if (!mounted) return;
      state = ref.read(provider);
    }
    final status = state.status;
    if (status == null || !status.deviceSupported || status.entitled) return;
    // 编辑页是独立路由：等它的退出转场结束再弹，避免弹窗盖在正在下滑的编辑页上。
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    await Future<void>.delayed(reduceMotion ? Duration.zero : PetMotion.slow);
    if (!mounted) return;
    _smartFeedingAfterPlanPrompted = true;
    await promptSmartFeedingPurchase(
      context,
      messages: ref.read(deviceMessagesProvider),
      license: license,
      deviceId: deviceId,
      deviceName: deviceName,
      canPurchase: _canControlDevice,
      afterNewPlan: true,
    );
  }

  /// 删除计划：先确认，再按服务端响应刷新列表；本地演示状态直接移除。
  ///
  /// 返回「这条计划是否真的被移除」——列表卡片左滑删除靠它决定滑回原位还是收起
  /// （用户取消确认 / 删除失败 / 只读成员都是 false）。编辑页那颗「删除计划」按钮
  /// 忽略返回值，行为与改造前一致。
  Future<bool> _confirmDeletePlan(FeederPlan plan) async {
    if (!_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return false;
    }
    final messages = ref.read(deviceMessagesProvider);
    final query = _feedingScheduleQuery;
    final schedulesState = query == null
        ? null
        : ref.read(deviceSchedulesStateProvider(query));
    // 另一个写操作（保存 / 开关 / 删除）还在飞：不再叠加一次删除。
    if (schedulesState?.isBusy ?? false) return false;
    final confirmed = await showFurballConfirmDialog(
      context,
      title: messages.deletePlanTitle(plan.title),
      message: messages.deletePlanMessage,
      confirmLabel: messages.confirmDeleteLabel,
      danger: true,
    );
    if (!mounted || !confirmed) return false;
    if (query == null || schedulesState == null || !schedulesState.isLive) {
      if (!_allowsLocalDemoPlan) {
        // 有真实数据源却没有设备上下文：不发请求，也不假装删除成功。
        widget.onNotice(messages.planDeviceUnavailableNotice);
        return false;
      }
      ref.read(feederUiStateProvider.notifier).removePlan(plan.id);
      _closePlanEditor();
      widget.onNotice(messages.planDeletedNotice(plan.title));
      return true;
    }
    final failure = await ref
        .read(deviceSchedulesStateProvider(query).notifier)
        .delete(plan.id);
    if (!mounted) return false;
    if (failure != null) {
      final message = ref
          .read(deviceMessagesProvider)
          .deviceScheduleFailureMessage(failure, saving: true);
      if (message.isNotEmpty) widget.onNotice(message);
      return false;
    }
    _closePlanEditor();
    widget.onNotice(messages.planDeletedNotice(plan.title));
    return true;
  }

  void _closePlanEditor() {
    if (!mounted) return;
    setState(() {
      _timePickerVisible = false;
      _editingPlan = null;
    });
    _editorRev.value++;
    // 编辑页是 push 出来的独立路由：只有它打开时才 pop（保存成功 / 编辑页内删除 /
    // 返回共用）；列表左滑删除等场景不能误关当前页面。
    if (_planEditorOpen) {
      _planEditorOpen = false;
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
    }
  }

  /// 编辑器内的状态更新：同时通知独立路由重建（路由不监听 state 的 setState）。
  void _editorSetState(VoidCallback fn) {
    setState(fn);
    _editorRev.value++;
  }

  void _openTimePicker() {
    final parts = _editorTime.split(':');
    _pickerHour = int.tryParse(parts.first) ?? 12;
    _pickerMinute = int.tryParse(parts.last) ?? 30;
    _hourController?.dispose();
    _minuteController?.dispose();
    _hourController = FixedExtentScrollController(initialItem: _pickerHour);
    _minuteController = FixedExtentScrollController(initialItem: _pickerMinute);
    _editorSetState(() => _timePickerVisible = true);
  }

  void _confirmTimePicker() {
    _editorSetState(() {
      _editorTime =
          '${_pickerHour.toString().padLeft(2, '0')}:${_pickerMinute.toString().padLeft(2, '0')}';
      _timePickerVisible = false;
    });
  }

  Future<void> _saveDeviceName() async {
    final nextName = _renameController.text.trim();
    if (nextName.isEmpty) {
      widget.onNotice(
        ref.read(deviceMessagesProvider).deviceNameRequiredNotice,
      );
      return;
    }
    // 设备名称是公开展示的 UGC：命中内容安全词库提示并留在编辑态，**不发请求**。
    // 词库与宠物昵称 / 专属形象名字同一份（`data/content_safety.dart`）；
    // 服务端 `device_rpc` 会用同一套词表独立判定。
    if (shortNameContainsSensitive(nextName)) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceNameSensitive);
      return;
    }
    final repository = ref.read(deviceRepositoryProvider);
    if (repository == null) {
      _saveDeviceNameLocally(nextName);
      return;
    }
    final device = widget.device;
    final license = device?.license ?? '';
    if (license.isEmpty || !(device?.isOwner ?? true)) {
      widget.onNotice(
        ref
            .read(deviceMessagesProvider)
            .deviceRenameFailureMessage(
              const DeviceFailure(kind: DeviceFailureKind.permissionDenied),
            ),
      );
      return;
    }
    if (_savingName) return;
    setState(() => _savingName = true);
    final result = await repository.updateDeviceName(
      license: license,
      name: nextName,
    );
    if (!mounted) return;
    setState(() => _savingName = false);
    switch (result) {
      case DeviceSucceeded<DeviceRenameResult>(:final value):
        final previous = ref.read(feederUiStateProvider).deviceName;
        ref.read(feederUiStateProvider.notifier).saveDeviceName(value.name);
        setState(() => _renameVisible = false);
        final messages = ref.read(deviceMessagesProvider);
        widget.onNotice(
          value.name == previous
              ? messages.deviceNameUnchangedNotice
              : messages.deviceNameUpdatedNotice,
        );
        unawaited(ref.read(deviceListStateProvider.notifier).refresh());
      case DeviceFailed<DeviceRenameResult>(:final failure):
        if (failure.kind == DeviceFailureKind.cancelled) return;
        widget.onNotice(
          ref.read(deviceMessagesProvider).deviceRenameFailureMessage(failure),
        );
    }
  }

  /// 预览/未注入数据源时的本地改名效果（沿用原语义）。
  void _saveDeviceNameLocally(String nextName) {
    final previous = ref.read(feederUiStateProvider).deviceName;
    final clipped = nextName.characters.take(10).toString();
    ref.read(feederUiStateProvider.notifier).saveDeviceName(clipped);
    ref
        .read(deviceListStateProvider.notifier)
        .renameDevice(widget.device?.deviceId ?? '', clipped);
    setState(() => _renameVisible = false);
    final messages = ref.read(deviceMessagesProvider);
    widget.onNotice(
      previous == clipped
          ? messages.deviceNameUnchangedNotice
          : messages.deviceNameUpdatedNotice,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(feederUiStateProvider);
    final scheduleQuery = _feedingScheduleQuery;
    final schedulesState = scheduleQuery == null
        ? null
        : ref.watch(deviceSchedulesStateProvider(scheduleQuery));
    return switch (widget.kind) {
      DeviceFeatureKind.immediateFeed => _buildImmediateFeed(state),
      DeviceFeatureKind.feedingPlan => _buildPlans(state, schedulesState),
      DeviceFeatureKind.feedingRecord => _buildRecords(),
      DeviceFeatureKind.settings =>
        _firmwareVisible ? _buildFirmwarePage() : _buildSettings(state),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _buildImmediateFeed(FeederUiState state) {
    final messages = ref.watch(deviceMessagesProvider);
    final working = _feedStage == DeviceFeatureProgressStage.working;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      // 2026-11-09 用户口径（逐字）：「删除立即喂食弹窗顶部的设备模块，
      // 也不要喂食份数的标题」——顶部那行 `FeederDeviceStatusRow`
      // （设备名 + 标识）与「喂食份数」标题整块下线，弹窗直接从份数步进器
      // 开始；份数上下限与按钮一概不动。
      children: [
        FeederPortionStepper(
          key: const ValueKey('feeder-immediate-stepper'),
          portions: _feedPortions,
          enabled: !working,
          // 2026-11-09 用户口径（逐字）：「不要 2 份下面的约多少 g，只要留
          // 确认喂食右边括号里面的约多少 g 就好了」——按钮文案
          // `feedConfirmLabel` 已带「（约 X g）」，这里不再重复一行。
          showGrams: false,
          messages: messages,
          onChanged: (value) => setState(() => _feedPortions = value),
        ),
        const SizedBox(height: 22),
        FeederPrimaryButton(
          label: messages.feedConfirmLabel(_feedPortions),
          loading: working,
          loadingLabel: messages.feedDispatchingLabel,
          onTap: working ? null : _startFeed,
        ),
      ],
    );
    // 2026-11-12 用户口径（逐字）：「功能里面有个喂食按钮」——嵌进无摄像头喂食器
    // 详情页的「功能」tab 时不再套一层弹窗壳，直接是份数 + 喂食按钮。
    if (widget.embedded) {
      // 2026-11-12：嵌进详情页「功能」tab 时直接返回内容列（外层页面负责滚动），
      // 下方还要接「喂食计划」入口。
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        child: body,
      );
    }
    return DeviceFeatureModalShell(
      safeBottom: widget.safeBottom,
      onClose: widget.onClose,
      title: messages.feedNowTitle,
      // 2026-11-11 用户口径（逐字）：「点在点击后，整个按钮都变为灰色了，应该就是还是红色，
      // 然后文案变为出粮中，左边是转圈，然后成功后页面来个中间的toast提示，然后按钮恢复为
      // 初始的确认喂食的按钮」——
      // * 出粮中：按钮仍是珊瑚玻璃（走 `loading` 档），内容变成「左侧白圈 + 出粮中…」，
      //   不再置灰、也不再在按钮下面挂进度条；
      // * 成功：不切成功页，回到待机态 + 居中 toast（`onNotice` 就是全局居中卡片），
      //   按钮随 `_feedStage == idle` 自动恢复成「确认喂食（约 X g）」。
      child: body,
    );
  }

  List<FeederPlan> _visiblePlans(
    FeederUiState state,
    DeviceSchedulesState? schedulesState,
  ) {
    if (schedulesState != null && schedulesState.isLive) {
      return schedulesState.schedules.map(feederPlanOfSchedule).toList();
    }
    // 没有真实设备上下文时不拿本地演示计划冒充真实数据（见 `unavailable`）。
    return _allowsLocalDemoPlan ? state.plans : const <FeederPlan>[];
  }

  Widget _buildPlans(
    FeederUiState state,
    DeviceSchedulesState? schedulesState,
  ) {
    final messages = ref.watch(deviceMessagesProvider);
    // 装配了真实计划数据源、却拿不到设备上下文（如设备页没带 device、deviceId 为空）：
    // 既读不到服务端计划，也不能拿演示计划顶上；入口一并给明确提示，不打开一个
    // 存不了的表单。
    final unavailable = schedulesState == null && !_allowsLocalDemoPlan;
    // `day.id` 是值（计划落库的星期 id），只有 `label` 随语言变化。
    final selectedLabel = feederWeekDaysFor(
      messages.language,
    ).firstWhere((day) => day.id == _selectedDay).label;
    final plans =
        _visiblePlans(
            state,
            schedulesState,
          ).where((plan) => plan.days.contains(_selectedDay)).toList()
          ..sort((a, b) => a.time.compareTo(b.time));
    final loadingPlans =
        schedulesState != null &&
        schedulesState.isLive &&
        schedulesState.isLoading &&
        schedulesState.schedules.isEmpty;
    final failedPlans =
        schedulesState != null &&
        schedulesState.isLive &&
        schedulesState.phase == DeviceSchedulesPhase.error &&
        schedulesState.schedules.isEmpty;
    // 2026-11-16 用户口径：智能喂食只对「带摄像头的喂食器」生效，主入口放在
    // 「喂食计划」链路顶部；无摄像头喂食器 / 预览态（无 license 或 deviceId）不展示。
    final smartFeedingLicense = widget.device?.license?.trim() ?? '';
    final smartFeedingDeviceId = widget.device?.deviceId.trim() ?? '';
    final showSmartFeeding =
        widget.device?.cameraAbility == true &&
        smartFeedingLicense.isNotEmpty &&
        smartFeedingDeviceId.isNotEmpty;
    return FeederFixedPageShell(
      title: messages.feederPlansTitle,
      onBack: widget.onClose,
      safeBottom: widget.safeBottom,
      // 2026-11-12：无摄像头喂食器详情页把计划页做成底栏 tab 时嵌入（详情页自己
      // 有顶栏与背景，这里只留内容）。
      showHeader: !widget.embedded,
      showBackground: !widget.embedded,
      // 2026-11-10 用户口径（逐字）：「感觉喂食计划页顶部的周几的切换有点太上面了，
      // 参考进食详情页顶部切换模块的高度」——撤销上一轮的 12dp 上提，页头下沿到
      // 切换器改为与进食详情一致的 16dp（见下面列表顶部内边距），不再压进标题栏。
      footer: FeederBottomBar(
        safeBottom: widget.safeBottom,
        // 2026-11-12 用户口径（逐字）：「新增喂食计划不要带白色卡片背景」。
        showBackground: false,
        child: FeederPrimaryButton(
          key: const ValueKey('feeder-add-plan'),
          label: messages.feederPlanAddLabel,
          // 分享成员只能查看计划：入口给统一提示，不靠接口 403 兜底。
          onTap: !_canControlDevice
              ? () => widget.onNotice(messages.deviceControlOwnerOnly)
              : unavailable
              ? () => widget.onNotice(messages.planDeviceUnavailableNotice)
              : _openPlanEditor,
        ),
      ),
      child: ListView(
        key: const ValueKey('feeder-plan-scroll'),
        primary: false,
        // 2026-11-10 用户口径（逐字）：「这有点太下面了吧」——顶部内边距 16 → **8dp**
        // （进食详情那档 16dp 放在这条 44 高的周几切换器上仍显空），左右 18 / 底部 24
        // 不动。
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          // 2026-11-16：智能喂食入口 / 已开通状态卡（仅带摄像头的喂食器）。
          if (showSmartFeeding) ...[
            SmartFeedingPlanCard(
              license: smartFeedingLicense,
              deviceId: smartFeedingDeviceId,
              deviceName: widget.device?.name ?? '',
              canPurchase: widget.device?.isOwner ?? true,
            ),
            const SizedBox(height: 14),
          ],
          // 2026-11-10 用户口径（逐字）：「删除顶部的两段文案，就是选择日期查看当天
          // 计划那两段」——计划页顶部那两行说明（选择日期查看当天计划… + 手势提示）
          // 整块下线，周几切换器直接接在列表顶部（2026-11-16 起，带摄像头喂食器的
          // 智能喂食入口 / 状态卡排在它上面）；手势交互本身不变。
          FeederWeekSelector(
            selectedDay: _selectedDay,
            language: messages.language,
            onSelected: (day) => setState(() => _selectedDay = day),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xE6FFFFFF),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A0F172A),
                  offset: Offset(0, 10),
                  blurRadius: 22,
                ),
              ],
            ),
            child: Column(
              children: [
                // 2026-11-13 用户口径（逐字）：「删除周一计划的左边的多少项那个文案」
                // ——列表头的「N 项」计数整块下线，只留「<周几>计划」这一行标题。
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    messages.feederPlanDayTitle(selectedLabel),
                    textScaler: deviceTextScaler,
                    style: const TextStyle(
                      color: PetColors.text,
                      fontSize: PetTextSize.bodyLarge,
                      height: PetTextHeight.single,
                      fontWeight: PetTextWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (loadingPlans)
                  _buildPlanPlaceholder(messages.plansLoadingLabel)
                else if (failedPlans)
                  _buildPlanPlaceholder(
                    messages.plansLoadFailedLabel,
                    onTap: () {
                      final query = _feedingScheduleQuery;
                      if (query == null) return;
                      unawaited(
                        ref
                            .read(deviceSchedulesStateProvider(query).notifier)
                            .refresh(),
                      );
                    },
                  )
                else if (unavailable)
                  _buildPlanPlaceholder(messages.planDeviceUnavailableNotice)
                else if (plans.isEmpty)
                  SizedBox(
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          messages.feederPlanEmptyLabel(selectedLabel),
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: PetTextSize.caption,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < plans.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    FeederPlanCard(
                      plan: plans[i],
                      dayLabel: selectedLabel,
                      messages: messages,
                      onEdit: () => _editPlan(plans[i]),
                      onToggle: () => unawaited(_togglePlan(plans[i])),
                      // 左滑删除：确认 / 下发都在卡片自己那次手势里完成，
                      // 返回值决定卡片滑回原位还是被列表移除。
                      onDelete: () => _confirmDeletePlan(plans[i]),
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 加载中 / 加载失败占位：沿用空态容器样式，只替换文案与点击行为。
  Widget _buildPlanPlaceholder(String label, {VoidCallback? onTap}) {
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: DeviceTapTarget(
          onTap: onTap,
          semanticLabel: label,
          pressedColor: const Color(0x14E87E58),
          borderRadius: 15,
          child: Center(
            child: Text(
              label,
              textScaler: deviceTextScaler,
              style: const TextStyle(
                color: Color(0xFF6B7280),
                fontSize: PetTextSize.caption,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _editPlan(FeederPlan plan) {
    if (!_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    _openPlanEditor(plan);
  }

  /// 计划启用开关：云端计划没有独立开关接口，按同类型计划重新保存。
  Future<void> _togglePlan(FeederPlan plan) async {
    final query = _feedingScheduleQuery;
    final schedulesState = query == null
        ? null
        : ref.read(deviceSchedulesStateProvider(query));
    if (query == null || schedulesState == null || !schedulesState.isLive) {
      if (!_allowsLocalDemoPlan) {
        // 有真实数据源却没有设备上下文：不发请求，也不假装开关已生效。
        widget.onNotice(
          ref.read(deviceMessagesProvider).planDeviceUnavailableNotice,
        );
        return;
      }
      ref.read(feederUiStateProvider.notifier).togglePlan(plan.id);
      return;
    }
    if (!_canControlDevice) {
      widget.onNotice(ref.read(deviceMessagesProvider).deviceControlOwnerOnly);
      return;
    }
    // 写操作进行中：忽略重入（连点开关会按同一目标值发两次同键请求）。
    if (schedulesState.isBusy) return;
    DeviceSchedule? target;
    for (final schedule in schedulesState.schedules) {
      if (schedule.scheduleId == plan.id) {
        target = schedule;
        break;
      }
    }
    if (target == null) return;
    final failure = await ref
        .read(deviceSchedulesStateProvider(query).notifier)
        .setEnabled(target, enabled: !target.enabled);
    if (!mounted || failure == null) return;
    final message = ref
        .read(deviceMessagesProvider)
        .deviceScheduleFailureMessage(failure, saving: true);
    if (message.isNotEmpty) widget.onNotice(message);
  }

  Widget _buildPlanEditor({required bool saving, required double safeBottom}) {
    final messages = ref.watch(deviceMessagesProvider);
    final editing = _editingPlan;
    return Stack(
      children: [
        FeederFixedPageShell(
          title: editing == null
              ? messages.newFeederPlanTitle
              : messages.editFeederPlanTitle,
          onBack: _closePlanEditor,
          safeBottom: safeBottom,
          showBackground: false,
          footer: FeederBottomBar(
            safeBottom: safeBottom,
            child: FeederPrimaryButton(
              label: editing == null
                  ? messages.saveFeederPlanLabel
                  : messages.saveChangesLabel,
              // 保存进行中：按钮转圈并挡住点击（对齐设备改名那颗按钮的状态口径）。
              loading: saving,
              onTap: _savePlan,
            ),
          ),
          child: ListView(
            key: const ValueKey('feeder-plan-editor-scroll'),
            primary: false,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              // 2026-11-18 用户口径（逐字）：「新增喂食计划页面，填写内容的地方，整体
              // 用一个模块卡片，里面去分」——计划名称 / 执行日期 / 执行时间 / 喂食份数
              // 四段收进**同一张模块卡**，段与段之间压一条发丝线；每段仍是「左上角小标题
              // + 控件」，控件不再各自套白框（白底 / 描边换成卡内嵌入底，见
              // [FeederEditorDays] / [FeederPortionStepper] 与下面的字段构建方法）。
              // 「删除计划」是破坏性操作，仍留在卡外，不与填写区混在一起。
              _buildPlanFormCard(messages),
              // 编辑已存在的计划时才提供删除入口（新增时无可删对象）。
              if (editing != null) ...[
                const SizedBox(height: 22),
                FeederDangerButton(
                  key: const ValueKey('feeder-plan-delete'),
                  label: messages.deletePlanLabel,
                  onTap: _canControlDevice
                      ? () => unawaited(_confirmDeletePlan(editing))
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 喂食计划表单的**唯一模块卡**：暖白卡面（[DeviceSettingsPanel] 那套 20 圆角 +
  /// 发丝描边 + 软落影），内部四段 + 三条发丝线。
  ///
  /// 2026-11-18 用户口径（逐字）：「填写内容的地方，整体用一个模块卡片，里面去分」——
  /// 卡内顺序沿用 2026-11-13 定下的「计划名称 → 执行日期 → 执行时间 → 喂食份数」。
  Widget _buildPlanFormCard(DeviceMessageCatalog messages) {
    return DeviceSettingsPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _buildPlanFormSection(_buildPlanNameField(messages)),
          _buildPlanFormDivider(),
          _buildPlanFormSection(_buildPlanDaysField(messages)),
          _buildPlanFormDivider(),
          _buildPlanFormSection(_buildPlanTimeField(messages)),
          _buildPlanFormDivider(),
          _buildPlanFormSection(_buildPlanPortionsField(messages)),
        ],
      ),
    );
  }

  /// 卡内一段：左右 14 / 上下 14。
  ///
  /// 左右只留 14 而不是 16：320 宽下卡内可用宽度 = 320-36(页边距)-28 = 256，
  /// 执行日期要在这个宽度里并排放下七枚「周一…周日」（见 [FeederEditorDays]）。
  Widget _buildPlanFormSection(Widget child) {
    return Padding(padding: const EdgeInsets.all(14), child: child);
  }

  /// 段间发丝线：左右各让 14，与段内文字同宽（不把卡面切成两半）。
  Widget _buildPlanFormDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 14),
      child: Divider(
        height: 1,
        thickness: 1,
        color: PetColors.deviceFormDivider,
      ),
    );
  }

  /// 执行时间：左上角标题 + 卡内嵌入底的一行（左侧时间、右侧箭头），点击打开时间轮。
  ///
  /// 2026-11-13 用户口径（逐字）：「执行日期也要改为有个左上角标题，然后输入框里面
  /// 左边就是时间，右边是箭头」——标题从框内挪到框外左上角，框内只留时间与箭头。
  /// 2026-11-18 收进模块卡后，这一行不再套白底 + 描边，几何与计划名称输入框同档：
  /// 46 高、12 圆角、横向 12 内边距，14 号字（原来 13 号是为了配合白色描边框的密度）。
  Widget _buildPlanTimeField(DeviceMessageCatalog messages) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeederFieldLabel(messages.planTimeLabel),
        const SizedBox(height: 7),
        DeviceTapTarget(
          key: const ValueKey('feeder-plan-time'),
          onTap: _openTimePicker,
          semanticLabel: messages.planTimeLabel,
          color: PetColors.deviceFormFieldFill,
          pressedColor: PetColors.deviceFormFieldPressed,
          borderRadius: 12,
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _editorTime,
                      maxLines: 1,
                      textScaler: deviceTextScaler,
                      style: const TextStyle(
                        color: Color(0xFF1F2937),
                        fontSize: PetTextSize.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: PetProfileSettingsStyle.rowTrailingGap),
                  // 2026-11-20 用户口径（逐字）：「设备设置的下面卡片右边的箭头的样式和
                  // 大小和位置都不一样，需要统一一下，参考设置页面的，然后箭头都是右对齐」——
                  // 原来是 14dp / 笔宽 1.4 / 深棕，换成设置页那枚共享 `PetChevron`
                  // （13dp / 笔宽 1.1 / 三级墨），行尾间距也跟设置页的 8dp 一致。
                  const PetChevron(
                    height: PetProfileSettingsStyle.chevronHeight,
                    color: PetColors.textNeutralTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 执行日期：左上角标题 + 直接铺开的周一到周日按钮（点击切换勾选）。
  ///
  /// 2026-11-13 用户口径（逐字）：「执行日期改为一样的左上角标题，然后下面就是周一到
  /// 周日的按钮直接显示出来」——上一版「执行日期行 + 底部弹窗勾选」下线，恢复为页面内
  /// 直接点选的星期按钮；至少保留一天，取消最后一天时给统一提示。
  Widget _buildPlanDaysField(DeviceMessageCatalog messages) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeederFieldLabel(messages.planDaysLabel),
        const SizedBox(height: 7),
        FeederEditorDays(
          selectedDays: _editorDays,
          language: messages.language,
          onToggle: (day) {
            if (_editorDays.length == 1 && _editorDays.contains(day)) {
              widget.onNotice(messages.planDayRequiredNotice);
              return;
            }
            _editorSetState(() {
              if (!_editorDays.remove(day)) _editorDays.add(day);
            });
          },
        ),
      ],
    );
  }

  /// 喂食份数：左上角标题 + 页面内直接可调的份数步进器。
  ///
  /// 2026-11-13 用户口径（逐字）：「喂食份数不要点击弹窗了，一样是有个左上角的标题，
  /// 然后下面就是弹窗里面的东西」——底部弹窗整块下线，弹窗里的
  /// [FeederPortionStepper]（减 / 加份数 + 「约 X g」）直接铺在标题下面，改动即时
  /// 写回 `_editorPortions`，不再有「确认」这一步。2026-11-18 起步进器嵌进模块卡，
  /// 传 `inModuleCard: true` 换掉它自己的白底 + 描边（立即喂食弹窗仍用默认白卡）。
  Widget _buildPlanPortionsField(DeviceMessageCatalog messages) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeederFieldLabel(messages.feederPortionsLabel),
        const SizedBox(height: 7),
        FeederPortionStepper(
          portions: _editorPortions,
          messages: messages,
          inModuleCard: true,
          onChanged: (value) => _editorSetState(() => _editorPortions = value),
        ),
      ],
    );
  }

  /// 计划名称输入框：左上角标题 + 直接可编辑输入框（点击即拉起键盘）。
  ///
  /// 2026-11-13 用户口径（逐字）：「新增喂食计划页面，计划名称直接改为输入框，点击
  /// 直接拉起键盘输入，左上角增加计划名称的标题」——不再走「点行 → 命名弹窗」，
  /// 输入上限仍是 4 个字符，计数在输入框内右侧随输入实时更新。
  Widget _buildPlanNameField(DeviceMessageCatalog messages) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FeederFieldLabel(messages.planNameLabel),
        const SizedBox(height: 7),
        // 2026-11-18 起名称输入框不再套 `deviceInputDecoration` 的白底 + 15 圆角描边
        // （那是「一叠独立白卡」的口径），改用卡内嵌入底：整格 46 高、横向 12 内边距，
        // 输入热区铺满整格（`stretch`），计数在格内右侧。
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: PetColors.deviceFormFieldFill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: deviceTextScaler),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _planNameController,
              builder: (context, value, _) => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('feeder-plan-name'),
                      controller: _planNameController,
                      maxLines: 1,
                      textAlignVertical: TextAlignVertical.center,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [LengthLimitingTextInputFormatter(4)],
                      // 点输入框外的空白处收键盘：底部「保存喂食计划」固定贴底，键盘
                      // 不顶起它（2026-11-12 口径），收起键盘即可点到保存。
                      onTapOutside: (_) =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      style: const TextStyle(
                        color: Color(0xFF1F2937),
                        fontSize: PetTextSize.body,
                        fontWeight: PetTextWeight.heavy,
                      ),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        // 新建计划已按当前时段预填默认名（早餐 / 午餐 / 晚餐 / 加餐，
                        // 2026-11-17 口径），这句灰色占位只在用户把名称清空后出现，
                        // 保证输入框里始终有内容可读。
                        hintText: messages.planNameHint,
                        hintStyle: const TextStyle(
                          color: Color(0xFFB3A7A1),
                          fontSize: PetTextSize.label,
                          fontWeight: PetTextWeight.medium,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Center(
                    child: Text(
                      '${value.text.characters.length}/4',
                      style: const TextStyle(
                        color: Color(0xFFA18F86),
                        fontSize: PetTextSize.caption,
                        fontWeight: PetTextWeight.medium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimePicker(double safeBottom) {
    final messages = ref.watch(deviceMessagesProvider);
    return Positioned.fill(
      key: const ValueKey('feeder-time-picker'),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _editorSetState(() => _timePickerVisible = false),
              child: const ColoredBox(color: Color(0x61111827)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: PetBottomSheetSurface(
              // 安全区与底栏同源（同一份 `safeBottom`）：编辑页外层的 `SafeArea`
              // 已不再让出底部安全区，时间轮面板自己让一次即可。
              padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + safeBottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      // 2026-11-12 用户口径（逐字）：「弹窗没有标题」——恢复时间弹窗
                      // 顶部标题（居中「选择时间」）+ 右上角关闭按钮，与日期弹窗一致。
                      const SizedBox.square(dimension: 40),
                      Expanded(
                        child: Text(
                          messages.pickTimeTitle,
                          textAlign: TextAlign.center,
                          textScaler: deviceTextScaler,
                          style: const TextStyle(
                            color: PetColors.text,
                            fontSize: PetTextSize.section,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      PrototypeDialogCloseButton(
                        semanticLabel: messages.closeTimePickerSemantics,
                        onPressed: () =>
                            _editorSetState(() => _timePickerVisible = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FeederTimeWheel(
                          controller: _hourController!,
                          count: 24,
                          selected: _pickerHour,
                          // 2026-11-18 用户口径（逐字）：「时、分应该是放在对应
                          // 高亮的数值的右边」——单位不再单独占上面一行。
                          unitLabel: messages.hourWheelLabel,
                          onSelected: (value) =>
                              _editorSetState(() => _pickerHour = value),
                        ),
                      ),
                      const SizedBox(
                        width: 28,
                        child: Text(
                          ':',
                          textAlign: TextAlign.center,
                          textScaler: deviceTextScaler,
                          style: TextStyle(
                            color: Color(0xFF4B5563),
                            fontSize: PetTextSize.page,
                            fontWeight: PetTextWeight.heavy,
                          ),
                        ),
                      ),
                      Expanded(
                        child: FeederTimeWheel(
                          controller: _minuteController!,
                          count: 60,
                          selected: _pickerMinute,
                          unitLabel: messages.minuteWheelLabel,
                          onSelected: (value) =>
                              _editorSetState(() => _pickerMinute = value),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FeederPrimaryButton(
                    label: messages.confirmLabel,
                    onTap: _confirmTimePicker,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 记录页滚动到「距底部 160dp 以内」时自动请求下一页。
  ///
  /// 用 `ref.read` 而不是 `watch`：滚动回调里只判断当前状态，不参与重建。
  void _onRecordsScroll() {
    final controller = _recordsScrollController;
    if (controller == null || !controller.hasClients) return;
    final position = controller.position;
    if (position.pixels < position.maxScrollExtent - 160) return;
    final state = ref.read(feedingRecordsStateProvider(_feederLicense));
    if (!state.hasMore || state.loadingMore) return;
    // 失败后不自动重试，等用户点那一行；否则断网时会反复触发。
    if (state.loadMoreFailure != null) return;
    unawaited(
      ref.read(feedingRecordsStateProvider(_feederLicense).notifier).loadMore(),
    );
  }

  ScrollController get _recordsScroll {
    final existing = _recordsScrollController;
    if (existing != null) return existing;
    final controller = ScrollController()..addListener(_onRecordsScroll);
    _recordsScrollController = controller;
    return controller;
  }

  /// 打开「喂养统计」页（统计卡整卡点击 / 标题旁箭头）。
  ///
  /// 用 `petSlideRoute` 推入同级页面，返回直接 pop（§35）。
  void _openFeedingStats() {
    if (!mounted) return;
    unawaited(
      Navigator.of(context).push<void>(
        petSlideRoute<void>(
          pageBuilder: (_) => FeedingStatsPage(
            license: _feederLicense,
            safeBottom: widget.safeBottom,
            // 「进食时段」标题旁那枚头像跟着**这台喂食器绑定的宠物**走。
            petId: widget.device?.petId,
          ),
        ),
      ),
    );
  }

  Widget _buildRecords() {
    final recordsState = ref.watch(feedingRecordsStateProvider(_feederLicense));
    final recordsNotifier = ref.read(
      feedingRecordsStateProvider(_feederLicense).notifier,
    );
    final messages = ref.watch(deviceMessagesProvider);
    final records = recordsState.records;
    // 2026-11-11 用户口径（逐字）：「喂食记录页顶部的全部、计划喂食和自动喂食的切换
    // 按钮怎么没有使用统一的那种」——原来这里虽然用了 `PetSegmentTabs`，但走的是默认
    // 构造（玻璃轨道 + 珊瑚胶囊），和任务中心 / 如厕记录 / 进食详情那几处的
    // 「任务中心皮肤」（白轨道 + 浅薄荷描边 + 3D 珊瑚底座）不是同一套；改为具名构造
    // `taskCenterSkin`，三档等宽、高度 44。
    final tabs = PetSegmentTabs<FeedingRecordKind?>.taskCenterSkin(
      value: recordsState.kind,
      height: 44,
      tabKeyBuilder: (kind) =>
          ValueKey('feeder-record-filter-${kind?.name ?? 'all'}'),
      tabs: [
        (null, messages.allLabel),
        (FeedingRecordKind.plan, messages.feederRecordScheduledFilter),
        (FeedingRecordKind.manual, messages.feederRecordManualFilter),
      ],
      onChanged: recordsNotifier.selectKind,
    );
    // 2026-11-19：顶部那行「今日喂食 N 次 / 跳过 M 次」文案整行下线（用户口径：
    // 「今日喂食0次这个文案直接去掉」），近 7 天的趋势、计划/手动构成与跳过次数
    // 统一交给记录列表上方的 [FeederFeedingStatsCard]。嵌入详情页时不放统计卡，
    // 详情页顶部本来就有余粮 / 今日喂食 / 下次喂食三枚圆。
    // 首屏三态（只在列表为空时用得上）：
    // * 空态：服务端**成功**回过一页（`loaded`）且确实 0 条 —— 毛球 + 文案在页面上下居中；
    // * 失败态：首屏失败、没有可展示的旧列表 —— 给「点击重试」；
    // * 其余（尚未开始加载的第一帧 / 刷新中）都算加载中。
    //
    // 2026-11-13 修：此前全屏记录页只按 `records.isEmpty` 判「加载失败」，
    // 服务端正常返回空列表（`{"records":[],"total":"0"}`，见客户端日志 [39]）也被
    // 渲染成「喂食记录加载失败，点击重试」，点重试永远是同一个错——空态被吞掉了。
    final emptyState =
        records.isEmpty &&
        recordsState.loaded &&
        !recordsState.loading &&
        recordsState.failure == null;
    final failedState =
        !emptyState && records.isEmpty && recordsState.failure != null;
    if (widget.embedded) {
      // 2026-11-12 用户口径（逐字）：「喂食记录的下面应该不能够滑动，滑动也是整个
      // 页面上下滑动」——嵌入详情页时记录列表不独立滚动（shrinkWrap +
      // NeverScrollable），高度随内容，滚动交给详情页整页。
      //
      // 2026-11-18 用户口径（逐字）：「这个页面底下应该是一个大的板块，中间是记录，
      // 而不是现在这样一个一个分开的」——记录收进同一块 [DeviceCarePanel] 面板里
      // （白面 / 描边 / 柔影由面板给），面板高度随内容；行与行之间不再画发丝线
      // （2026-11-23 用户口径：「每两个数据之间的横线去掉」）。
      final Widget panelBody;
      if (emptyState) {
        panelBody = SizedBox(
          height: 240,
          child: Center(child: _recordsEmptyOrb(messages)),
        );
      } else if (records.isEmpty) {
        panelBody = failedState
            ? _recordsPlaceholderRow(
                text: messages.feedingRecordsLoadFailed,
                onRetry: recordsNotifier.refresh,
              )
            : _recordsPlaceholderRow(text: messages.feedingRecordsLoading);
      } else {
        panelBody = Column(
          children: _recordRows(records: records, messages: messages),
        );
      }
      return ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
        children: [
          _embeddedRecordsHeader(messages),
          const SizedBox(height: 10),
          tabs,
          const SizedBox(height: 14),
          DeviceCarePanel(padding: EdgeInsets.zero, child: panelBody),
        ],
      );
    }
    // 全屏记录页：顶部是当日摘要（喂食 / 跳过 / 异常计数）+ 分段筛选，其余整块交给
    // 记录面板——面板从分段下方一直撑到页面底部，记录在面板里滚动（滑到底自动翻页）。
    //
    // 2026-11-18 用户口径（逐字）：「这个页面底下应该是一个大的板块，中间是记录，
    // 而不是现在这样一个一个分开的」——原来一条记录一张小卡（各自描边 + 圆角 + 8dp
    // 间距）改成一块 [DeviceCarePanel] 里的若干行，行间只留一条发丝线；面板高度撑满
    // 筛选栏以下的剩余空间，记录少时下方也不会露出一片背景。
    final Widget panelBody;
    if (emptyState) {
      // 2026-11-11 用户口径（逐字）：「暂无喂食记录的提示应该是那种页面中间的毛小球
      // 加提示文案呀」——全 App 唯一的 [MaoqiuOrbEmptyState]，居中放在面板里。
      panelBody = Center(child: _recordsEmptyOrb(messages));
    } else if (records.isEmpty) {
      // 走到这里只剩「加载中」与「加载失败」两态（真空态走上面的居中版），
      // 失败保留点击重试。
      panelBody = Center(
        child: failedState
            ? _recordsPlaceholderRow(
                text: messages.feedingRecordsLoadFailed,
                onRetry: recordsNotifier.refresh,
              )
            : _recordsPlaceholderRow(text: messages.feedingRecordsLoading),
      );
    } else {
      panelBody = ClipRRect(
        // 面板圆角 20、描边 1：内容按内圆角裁一刀——滚动时行间的发丝线会经过面板
        // 上沿，不裁的话会在圆角外的透明区里露出一小截线头。
        borderRadius: BorderRadius.circular(14),
        child: ListView(
          key: const ValueKey('feeder-records-scroll'),
          primary: false,
          controller: _recordsScroll,
          padding: const EdgeInsets.symmetric(vertical: 4),
          children: [
            ..._recordRows(records: records, messages: messages),
            // 滑到底部会自动翻页（见 `_onRecordsScroll`）：加载中给一行「正在加载」，
            // 失败给可重试的一行，其余情况只留一行「上滑加载更多」的提示。
            if (recordsState.hasMore && recordsState.loadingMore)
              _recordsPlaceholderRow(text: messages.feedingRecordsLoadingMore)
            else if (recordsState.hasMore &&
                recordsState.loadMoreFailure != null)
              _recordsPlaceholderRow(
                text: messages.feedingRecordsLoadMoreFailed,
                onRetry: recordsNotifier.loadMore,
              )
            else if (recordsState.hasMore)
              _recordsPlaceholderRow(text: messages.feedingRecordsScrollHint)
            else if (recordsState.loadMoreFailure != null ||
                recordsState.failure != null)
              _recordsPlaceholderRow(
                text: messages.feedingRecordsLoadFailed,
                onRetry: recordsNotifier.refresh,
              ),
          ],
        ),
      );
    }
    final recordsBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 2026-11-19：记录列表上方放「近 7 天喂养」统计卡（趋势 / 计划与手动构成 /
        // 跳过次数）。原来顶部那行「共记录 N 次喂食」「今日喂食 N 次」的文案都已下线。
        FeederFeedingStatsCard(
          license: _feederLicense,
          onOpenDetails: _openFeedingStats,
        ),
        // 2026-11-19：统计卡下方再加一张「每日喂食时间」散点卡——设备每报一次
        // 喂食、服务端就落一条记录，这里把近 7 天的记录时刻画成「日期 × 时刻」。
        FeederTimeScatterCard(license: _feederLicense),
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 0), child: tabs),
        const SizedBox(height: 12),
        Expanded(
          child: Padding(
            // 面板底边让出底部安全区 + 12dp，不贴到手势条上。
            padding: EdgeInsets.fromLTRB(18, 0, 18, 12 + widget.safeBottom),
            child: DeviceCarePanel(padding: EdgeInsets.zero, child: panelBody),
          ),
        ),
      ],
    );
    return FeederFixedPageShell(
      title: messages.feederRecordsTitle,
      onBack: widget.onClose,
      safeBottom: widget.safeBottom,
      // 嵌入态（详情页「设备」tab）已在上面提前返回；这里只服务全屏记录页。
      // 原先这里还留着一份「全屏版」的重复列表实现，它没有空态分支——服务端
      // 正常返回空列表时因此被渲染成「加载失败」，与 `recordsBody` 的口径分裂。
      child: recordsBody,
    );
  }

  /// 嵌入设备详情页时，记录模块左上角的「图标 + 喂食记录」标题行。
  ///
  /// 2026-11-12 用户口径（逐字）：「为啥喂食记录模块没有左上角的标题和图标」。
  Widget _embeddedRecordsHeader(DeviceMessageCatalog messages) {
    return Padding(
      // 水平内距由外层嵌入列表统一给（18），这里不再叠一层，否则图标/标题会
      // 比下方记录卡片右缩 18dp、看起来没有左对齐。
      padding: const EdgeInsets.fromLTRB(0, 2, 0, 4),
      child: Row(
        children: [
          // 2026-11-12 用户口径（逐字）：「怎么喂食记录的图标那么大，小一点」——
          // 36 → 28dp。
          const PetStickerIcon(PetAssets.deviceFeedRecordIcon, size: 28),
          const SizedBox(width: 8),
          Text(
            messages.feederRecordsTitle,
            textScaler: deviceTextScaler,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.section,
              height: PetTextHeight.single,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  /// 记录面板里的记录行。
  ///
  /// 记录行是面板里的「一条」，卡片面由面板统一给：这样整页只有一块白面，而不是
  /// 一叠各自描边的小卡（2026-11-18 用户口径）。行与行之间**不画横线**——
  /// 2026-11-23 用户口径（逐字）：「每两个数据之间的横线去掉」。
  List<Widget> _recordRows({
    required List<FeedingRecord> records,
    required DeviceMessageCatalog messages,
  }) {
    // 时间基准取一次：同一屏记录都按同一个「现在」算「今天 / 昨天」。
    final now = DateTime.now();
    return [
      for (final record in records)
        FeedingRecordCard(record: record, messages: messages, now: now),
    ];
  }

  /// 暂无记录时面板里的「毛球 + 文案」（全 App 唯一的 [MaoqiuOrbEmptyState]）。
  Widget _recordsEmptyOrb(DeviceMessageCatalog messages) {
    return MaoqiuOrbEmptyState(
      message: messages.feedingRecordsEmpty,
      padding: EdgeInsets.zero,
      keyPrefix: 'feeder-records-empty',
    );
  }

  /// 记录页的加载中 / 空态 / 失败重试行。
  ///
  /// 行已经坐在记录面板里，所以不再套一层描边小盒（否则是「盒中盒」）。失败行仍可
  /// 整行点击重试。
  Widget _recordsPlaceholderRow({required String text, VoidCallback? onRetry}) {
    final label = Text(
      text,
      textAlign: TextAlign.center,
      textScaler: deviceTextScaler,
      style: const TextStyle(
        color: Color(0xFF6B7280),
        fontSize: PetTextSize.caption,
      ),
    );
    final content = SizedBox(height: 54, child: Center(child: label));
    return KeyedSubtree(
      key: const ValueKey('feeder-records-placeholder'),
      child: onRetry == null
          ? content
          : DeviceTapTarget(
              onTap: onRetry,
              semanticLabel: text,
              pressedColor: const Color(0x14E87E58),
              borderRadius: 15,
              child: content,
            ),
    );
  }

  Widget _buildSettings(FeederUiState state) {
    final messages = ref.watch(deviceMessagesProvider);
    return Stack(
      children: [
        const Positioned.fill(child: PetAppBackground()),
        // 顶部统一使用标准 AppBar 作为标题栏：由 AppBar 自动预留状态栏安全区，
        // 内容滚动区位于标题栏之下，内容不穿过标题。
        Positioned.fill(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DeviceSettingsAppBar(
                key: const ValueKey('feeder-settings-header'),
                title: messages.settingsTitle,
                onBack: widget.onClose,
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('feeder-settings-scroll'),
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    10,
                    18,
                    32 + widget.safeBottom,
                  ),
                  children: [
                    DeviceSettingsOverviewCard(
                      imageAsset: PetAssets.deviceFeeder,
                      deviceName: widget.device?.name ?? state.deviceName,
                      onlineStatus:
                          widget.device?.onlineStatus ??
                          DeviceOnlineStatus.unknown,
                      onEditName: () {
                        _renameController.text = state.deviceName;
                        setState(() => _renameVisible = true);
                      },
                      onCopy: _copyInfo,
                      keyPrefix: 'feeder',
                      messages: messages,
                      infoRows: [
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceIdLabel,
                          value: _infoLicense(),
                          // 2026-11-19 用户口径（逐字）：「设备编号和产品型号之间的分割线
                          // 去掉」——设备编号这行下方不再画发丝线，产品型号那行本来就没有。
                          showDivider: false,
                        ),
                        DeviceSettingsOverviewInfo(
                          label: messages.deviceModelLabel,
                          value: _infoModel('MQ-Feed F1'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 2026-11-19 用户口径（逐字）：「喂食器的设备设置里面，出粮语音、分享
                    // 设备和固件版本的按钮应该要在一个卡片里面」——三行合并进同一张设置卡：
                    // 出粮语音（有 license 才显示）→ 分享设备（仅所有者）→ 固件版本。
                    DeviceCarePanel(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          if ((widget.device?.license ?? '').isNotEmpty)
                            FeedVoiceSettingsTile(
                              license: widget.device?.license ?? '',
                              messages: messages,
                              // 2026-11-19 用户口径（逐字）：「一张卡片，但是不要有
                              // 分隔线呀」——三行同卡、全部不画行底分割线。
                              last: true,
                            ),
                          DeviceInfoRow(
                            label: messages.firmwareVersionLabel,
                            value: _infoFirmware(),
                            messages: messages,
                            onTap: () =>
                                setState(() => _firmwareVisible = true),
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FeederSettingsActions(
                      messages: messages,
                      onUnbind: () => setState(() => _unbindVisible = true),
                      leave: widget.device?.isOwner == false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_renameVisible) _buildRenameDialog(messages),
        if (_unbindVisible) _buildUnbindDialog(state.deviceName, messages),
      ],
    );
  }

  String _infoModel(String fallback) =>
      widget.device?.productModelOr(fallback) ?? fallback;

  String _infoFirmware() {
    final firmwareVersion =
        _firmwareVersionOverride ?? widget.device?.firmwareVersion;
    return (firmwareVersion == null || firmwareVersion.isEmpty)
        ? ref.read(deviceMessagesProvider).firmwareFallbackVersion
        : firmwareVersion;
  }

  void _onFirmwareUpgraded(String version) {
    setState(() => _firmwareVersionOverride = version);
    ref
        .read(deviceListStateProvider.notifier)
        .updateFirmwareVersion(widget.device?.deviceId ?? '', version);
  }

  String _infoLicense() {
    final license = widget.device?.license;
    return (license == null || license.isEmpty) ? 'MQ-2026-0718' : license;
  }

  Future<void> _copyInfo(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      widget.onNotice(ref.read(deviceMessagesProvider).infoCopiedNotice);
    }
  }

  Widget _buildRenameDialog(DeviceMessageCatalog messages) {
    return Positioned.fill(
      key: const ValueKey('feeder-rename-dialog'),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _renameVisible = false),
              child: const ColoredBox(color: Color(0x6B111827)),
            ),
          ),
          // 2026-10-26 用户口径「不应该跟着底部移动出来，应该是固定在上方的」：
          // 与 `DeviceNameEditor` 同口径——固定在顶部安全区下方，键盘弹出时不再跟随
          // `viewInsets` 上下移动。
          Positioned(
            top: MediaQuery.paddingOf(context).top + 76,
            left: 0,
            right: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F8FC),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x290F172A),
                        offset: Offset(0, 18),
                        blurRadius: 46,
                      ),
                    ],
                  ),
                  // 2026-11-12 用户口径（逐字）：「修改设备名称，输入框应该在弹窗
                  // 上下居中」——弹窗固定高度，输入框用 Expanded + Center 垂直居中。
                  child: SizedBox(
                    height: 200,
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Row(
                          children: [
                            const SizedBox.square(dimension: 40),
                            Expanded(
                              child: Text(
                                messages.renameDeviceTitle,
                                textAlign: TextAlign.center,
                                textScaler: deviceTextScaler,
                                style: const TextStyle(
                                  color: PetColors.text,
                                  fontSize: PetTextSize.section,
                                  fontWeight: PetTextWeight.bold,
                                ),
                              ),
                            ),
                            PrototypeDialogCloseButton(
                              semanticLabel:
                                  messages.closeRenameDeviceSemantics,
                              onPressed: () =>
                                  setState(() => _renameVisible = false),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // 2026-11-12 用户口径（逐字）：「输入框的左上角还有设备名称的
                        // 标题，删除」。
                        Expanded(
                          child: Center(
                            child: Container(
                              height: 52,
                              padding: const EdgeInsets.only(left: 14),
                              decoration: BoxDecoration(
                                color: PetColors.surface,
                                border: Border.all(
                                  color: const Color(0xFFE5E7EB),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const ValueKey(
                                        'feeder-device-name-input',
                                      ),
                                      controller: _renameController,
                                      autofocus: true,
                                      maxLines: 1,
                                      inputFormatters: [
                                        LengthLimitingTextInputFormatter(10),
                                      ],
                                      onChanged: (_) => setState(() {}),
                                      style: const TextStyle(
                                        color: PetColors.text,
                                        fontSize: PetTextSize.cardTitle,
                                        fontWeight: PetTextWeight.bold,
                                      ),
                                      decoration: const InputDecoration(
                                        border: InputBorder.none,
                                        isCollapsed: true,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${_renameController.text.characters.length}/10',
                                    textScaler: deviceTextScaler,
                                    style: const TextStyle(
                                      color: Color(0xFF4B5563),
                                      fontSize: PetTextSize.micro,
                                      fontWeight: PetTextWeight.bold,
                                    ),
                                  ),
                                  // 2026-11-12 用户口径（逐字）：「输入框右边的一键清除按钮
                                  // 删掉」——保留右侧字数的 12dp 呼吸。
                                  const SizedBox(width: 12),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: FeederNeutralButton(
                                label: messages.cancelLabel,
                                onTap: () =>
                                    setState(() => _renameVisible = false),
                              ),
                            ),
                            const SizedBox(width: 9),
                            // 2026-11-12 用户口径（逐字）：「取消和保存按钮不一样大」。
                            Expanded(
                              child: FeederPrimaryButton(
                                label: messages.saveLabel,
                                loading: _savingName,
                                onTap: _saveDeviceName,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnbindDialog(String deviceName, DeviceMessageCatalog messages) {
    final leave = widget.device?.isOwner == false;
    return Positioned.fill(
      key: const ValueKey('feeder-unbind-dialog'),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _unbinding
                  ? null
                  : () => setState(() => _unbindVisible = false),
              child: const ColoredBox(color: Color(0x6B111827)),
            ),
          ),
          DeviceUnbindBoardCard(
            deviceName: deviceName,
            leave: leave,
            messages: messages,
            busy: _unbinding,
            onCancel: () => setState(() => _unbindVisible = false),
            onConfirm: () {
              // 点击即关弹窗 + 页面中转圈（用户口径 2026-11-25）：不再用
              // 650ms 定时器模拟，也不在按钮上转圈。
              unawaited(
                runUnbindWithLoadingOverlay(
                  context,
                  closeDialog: () => setState(() => _unbindVisible = false),
                  action: () async {
                    final ok = await widget.onUnbound();
                    if (mounted) setState(() => _unbinding = false);
                    return ok;
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFirmwarePage() {
    return FirmwareUpgradePage(
      currentVersion: _infoFirmware(),
      license: widget.device?.license ?? '',
      onUpgradeSucceeded: _onFirmwareUpgraded,
      onBack: () => setState(() => _firmwareVisible = false),
    );
  }
}
