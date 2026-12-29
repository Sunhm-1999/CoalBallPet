import '../config/app_config.dart';
import '../orders/device_service_package_models.dart';
import 'device_product_names.dart';
import 'device_models.dart';
import 'feeding_record_models.dart';
import 'smart_feeding_models.dart';
import 'device_repository.dart';

final class DeviceMessageCatalog {
  const DeviceMessageCatalog(this.language);

  const DeviceMessageCatalog.chinese() : language = AppLanguage.chinese;

  const DeviceMessageCatalog.english() : language = AppLanguage.english;

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  // ---------------------------------------------------------------------------
  // 重复失败串的公共口径
  //
  // 同一句中文在本文件里被多个 `xxxFailureMessage()` 各译了一遍，曾经漂移出
  // **带 please** 与**不带 please** 两派 `try again` 文案。按 AGENTS §56，
  // 同一「中文 → 英文」配对只写一次，各失败分支直接复用；中文逐字不变。
  // ---------------------------------------------------------------------------

  /// 「登录状态已失效，请重新登录」。
  String get _sessionExpired =>
      _english ? 'Your session has expired. Sign in again' : '登录状态已失效，请重新登录';

  /// 「登录状态读取失败，请重新登录」。
  String get _sessionUnreadable => _english
      ? 'Your session could not be restored. Sign in again'
      : '登录状态读取失败，请重新登录';

  /// 「网络连接失败，请检查网络后重试」。
  String get _networkUnreachable =>
      _english ? 'Unable to connect. Check your network' : '网络连接失败，请检查网络后重试';

  /// 「网络连接异常，请稍后重试」（瞬时抖动，与「网络连接失败」区分）。
  String get _networkGlitch =>
      _english ? 'Network problem. Try again later' : '网络连接异常，请稍后重试';

  /// 「操作过于频繁，请稍后再试」。
  String get _tooManyRequests =>
      _english ? 'Too many requests. Try again later' : '操作过于频繁，请稍后再试';

  /// 「设备状态已变化，请刷新后重试」。
  String get _deviceStateChanged => _english
      ? 'Device data changed. Refresh and try again'
      : '设备状态已变化，请刷新后重试';

  /// 「设备服务暂时不可用，请稍后重试」。
  String get _deviceServiceUnavailable => _english
      ? 'Device service is temporarily unavailable'
      : '设备服务暂时不可用，请稍后重试';

  /// 「设备数据暂时无法读取」。
  String get _deviceDataUnreadable =>
      _english ? 'Device data could not be read' : '设备数据暂时无法读取';

  /// 「设备不存在或已解绑」。
  String get _deviceGone =>
      _english ? 'The device no longer exists' : '设备不存在或已解绑';

  String onlineStatus(DeviceOnlineStatus status) => switch (status) {
    DeviceOnlineStatus.online => _english ? 'Online' : '在线',
    DeviceOnlineStatus.offline => _english ? 'Offline' : '离线',
    DeviceOnlineStatus.sleep => _english ? 'Sleeping' : '休眠',
    DeviceOnlineStatus.unknown => _english ? 'Unavailable' : '状态未知',
  };

  /// 设备官方产品名（来自唯一字典，不使用后端返回的自定义名称）。
  String productNameFor(DeviceType type) => deviceProductName(type, language);

  /// 信号图标的读屏文案。
  String signalSemantics({required bool cellular, required int level}) {
    final maxLevel = cellular ? 4 : 3;
    if (_english) {
      return '${cellular ? '4G' : 'Wi-Fi'} signal, $level of $maxLevel bars';
    }
    return '${cellular ? '4G' : 'Wi-Fi'} 信号，$level 格';
  }

  /// 电池组件的读屏文案。
  String batterySemantics({required int? percent, required bool charging}) {
    if (_english) {
      final value = percent == null ? 'unknown' : '$percent%';
      return 'Battery $value${charging ? ', charging' : ''}';
    }
    final value = percent == null ? '未知' : '$percent%';
    return '电量 $value${charging ? '，充电中' : ''}';
  }

  String get devicesSyncing => _english ? 'Syncing devices…' : '正在同步设备…';

  /// 设备列表加载失败的展示文案。
  ///
  /// 与 [presentFailure] 同口径，但保证**非空**：列表错误态必须给出可读原因 +
  /// 重试入口。`cancelled` 在通用口径里是空串（那是给「用户主动取消、不该提示」
  /// 的场景用的），而列表侧走到 `cancelled` 只剩服务端 `REQUEST_CANCELED`
  /// 这种需要用户重试的情况。
  String deviceListFailureMessage(DeviceFailure failure) {
    final message = presentFailure(failure);
    if (message.isNotEmpty) return message;
    return _english ? 'Device sync was interrupted. Try again' : '设备同步已中断，请重试';
  }

  String get retryLabel => _english ? 'Retry' : '重试';

  String get deviceShareRefreshed =>
      _english ? 'Device share QR code refreshed' : '分享二维码已刷新';

  String get deviceShareInviteSent =>
      _english ? 'Device invitation sent' : '设备邀请已发送';

  String get deviceShareMemberRemoved =>
      _english ? 'Shared member removed' : '已删除共享成员';

  String get deviceShareMemberPending =>
      _english ? 'Invitation sent · waiting for confirmation' : '邀请中 · 等待对方确认';

  String get deviceShareInvitationInvalid => _english
      ? 'This device invitation is invalid or expired'
      : '二维码已失效，请让对方刷新分享二维码';

  String get deviceShareJoinSelf =>
      _english ? 'You cannot join a device you shared yourself' : '不能加入自己分享的设备';

  /// 账号邀请（所有者侧）：把邀请发给了自己的账号。
  ///
  /// 与 [deviceShareJoinSelf]（接收者侧扫码加入自己的设备）区分：同一条「自己 ↔ 自己」
  /// 的关系，在两条链路上的动作不同（发邀请 / 加入），提示也就不能共用一句。
  String get deviceShareInviteSelf =>
      _english ? 'You cannot invite yourself' : '不能邀请自己加入分享';

  /// 账号邀请（所有者侧）：按账号或手机号没找到可邀请的账号。
  String get deviceShareInviteAccountMissing => _english
      ? 'No Furball account matches this account or phone number'
      : '没有找到该毛球账号，请确认账号或手机号后重试';

  /// 账号邀请（所有者侧）：该账号已经在分享列表里。
  String get deviceShareInviteAccountExists =>
      _english ? 'This account is already on the share list' : '该账号已在分享列表中';

  /// 加入成功后的标题（用户口径 2026-10-13：「设备已加入」+「设备已加入，稍后返回
  /// 设备列表」两句；原先这里是「已加入设备」，语序与验收口径不一致）。
  String get deviceShareJoined => _english ? 'Device joined' : '设备已加入';

  /// 设备事件类型数值枚举 -> 用户可见文案（以设备词表为准，当前为常用枚举）。
  String cameraEventTypeLabel(int eventType) => switch (eventType) {
    1 => _english ? 'Motion detected' : '移动侦测',
    2 => _english ? 'Pet appeared' : '宠物出现',
    3 => _english ? 'Person detected' : '人形出现',
    4 => _english ? 'Sound detected' : '声音侦测',
    5 => _english ? 'Pet feeding' : '宠物投喂',
    _ => _english ? 'Device event' : '设备事件',
  };

  /// 录像点播失败码（WebRTCPlaybackState Reason：1004/1005/1007）-> 用户文案。
  String playbackFailureMessage(String? reason) {
    return switch (reason) {
      '1004' => _english ? 'No recording at this time' : '当前时间段无录像',
      '1005' =>
        _english ? 'Recording parameters mismatch' : '录像参数与设备不一致，暂时无法播放',
      '1007' => _english ? 'Playback source failed to open' : '回放源打开失败，请稍后重试',
      _ => _english ? 'Playback failed. Try again' : '回放失败，请稍后重试',
    };
  }

  /// relay 分享观看：平台媒体汇聚未部署/升级中，已自动回退直连。
  String get relayServiceUpgrading => _english
      ? 'Live service is upgrading, switched to direct view'
      : '直播服务升级中，已切换为直连观看';

  /// relay 分享观看：平台媒体汇聚未部署/升级中（观众侧不回退）。
  String get relayServiceUnavailable =>
      _english ? 'Live service is upgrading. Try again later' : '直播服务升级中，请稍后再试';

  /// relay 分享观看：发布会话观众数已达上限。
  String get relayViewerFull =>
      _english ? 'Live viewer limit reached' : '直播人数已满';

  /// relay 分享观看：直播已结束 / 发布会话已回收。
  String get relayLiveEnded => _english ? 'The live stream has ended' : '直播已结束';

  /// relay 点播分享：回放分享已结束。
  String get relayPlaybackEnded =>
      _english ? 'The playback share has ended' : '回放分享已结束';

  /// relay 点播分享：观众只读跟随房主进度。
  String get relayFollowingHost =>
      _english ? 'Following the host…' : '跟随房主观看中…';

  /// 直播分享入口/面板文案。
  String get shareLiveTitle => _english ? 'Share live stream' : '分享直播';

  /// 直播分享面板说明：观众用自己的账号打开链接观看。
  String get shareLiveHint => _english
      ? 'Viewers open the link and watch with their own account'
      : '观众打开链接后用自己的账号观看';

  String get shareCopyLabel => _english ? 'Copy link' : '复制链接';

  String get shareLinkCopied => _english ? 'Share link copied' : '分享链接已复制';

  String get relayShareViewerTitle => _english ? 'Live share' : '直播分享';

  String get relayPlaybackShareViewerTitle =>
      _english ? 'Playback share' : '回放分享';

  String get relayShareInvalid =>
      _english ? 'This share link is invalid' : '分享链接无效';

  String get relayShareNeedLogin => _english
      ? 'Please log in first to watch the shared stream'
      : '请先登录后再观看分享内容';

  String get relayConnecting =>
      _english ? 'Connecting to the shared stream…' : '正在连接直播…';

  String get relayWatchingHint =>
      _english ? 'Watching via platform media service' : '分享观看中，对端为平台媒体服务';

  String get shareRetryLabel => _english ? 'Retry' : '重试';

  String get shareBackLabel => _english ? 'Back' : '返回';

  String get shareLoginLabel => _english ? 'Log in' : '去登录';

  /// 录像点播连接/缓冲等过程提示。
  String get playbackConnecting =>
      _english ? 'Connecting to playback…' : '正在连接回放…';

  String get playbackBuffering => _english ? 'Loading…' : '加载中…';

  String get playbackPaused => _english ? 'Paused' : '已暂停';

  String get playbackEnded => _english ? 'Playback ended' : '播放结束';

  /// 时间轴拖到已确认无录像的时刻（本地判定，不请求设备）。
  String get playbackNoVideoAtTime =>
      _english ? 'No video at this time' : '当前时间无视频';

  String presentFailure(DeviceFailure failure) {
    return switch (failure.serverCode) {
      'DEVICE_ACCESS_DENIED' || 'AUTH_PERMISSION_DENIED' =>
        _english ? 'You cannot view this device' : '你没有权限查看该设备',
      'DEVICE_SHARE_FORBIDDEN' || 'DEVICE_SHARE_NOT_OWNER' =>
        _english
            ? 'Only the device owner can share this device'
            : '只有设备所有者可以分享该设备',
      'DEVICE_RESOURCE_NOT_FOUND' => deviceShareInvitationInvalid,
      'DEVICE_STATE_CONFLICT' => deviceShareJoinSelf,
      'DEVICE_IDEMPOTENCY_CONFLICT' =>
        _english ? 'Device join is already in progress' : '设备加入状态冲突，请稍后重试',
      'DEVICE_REQUEST_FIELD_INVALID' || 'REQUEST_INVALID' =>
        _english ? 'The device request is invalid' : '设备请求有误，请稍后重试',
      'DEVICE_DEPENDENCY_FAILED' =>
        _english
            ? 'Device status is temporarily unavailable'
            : '设备状态暂时无法同步，请稍后重试',
      'DEVICE_QUERY_REJECTED' =>
        _english
            ? 'The device rejected this query. Try again later'
            : '设备拒绝了本次查询，请稍后重试',
      _ => switch (failure.kind) {
        DeviceFailureKind.unauthenticated => _sessionExpired,
        DeviceFailureKind.permissionDenied =>
          _english ? 'You cannot view these devices' : '你没有权限查看这些设备',
        DeviceFailureKind.notFound =>
          _english ? 'The device no longer exists' : '设备不存在或已被移除',
        DeviceFailureKind.validation ||
        DeviceFailureKind.conflict => _deviceStateChanged,
        DeviceFailureKind.rateLimited => _tooManyRequests,
        DeviceFailureKind.timeout =>
          _english ? 'Device sync timed out' : '设备同步超时，请稍后重试',
        DeviceFailureKind.deviceRejected =>
          _english
              ? 'The device rejected this query. Try again later'
              : '设备拒绝了本次查询，请稍后重试',
        DeviceFailureKind.connection => _networkUnreachable,
        DeviceFailureKind.serviceUnavailable => _deviceServiceUnavailable,
        DeviceFailureKind.contract => _deviceDataUnreadable,
        DeviceFailureKind.unsupportedPlatform =>
          _english ? 'Device sync is unavailable here' : '当前平台暂不支持设备同步',
        DeviceFailureKind.sessionStorage => _sessionUnreadable,
        DeviceFailureKind.cancelled => '',
        DeviceFailureKind.unknown =>
          _english ? 'Device sync failed' : '设备同步失败，请稍后重试',
      },
    };
  }

  /// 所有者侧「账号邀请」失败文案。
  ///
  /// 必须与 [presentFailure] 分开：同一批服务端错误码在「扫码加入设备」和「按账号发
  /// 邀请」两条链路上语义不同。`DEVICE_RESOURCE_NOT_FOUND` 在扫码链路是「邀请不存在 /
  /// 已过期 / 已被刷新撤销」（就是二维码失效），在账号邀请链路是「按账号或手机号没找到
  /// 这个人」——用户 2026-10-13 截图反馈：在分享页「账号分享」给自己账号发邀请，弹的却是
  /// 「二维码已失效，请让对方刷新分享二维码」，这个页面根本没有二维码。
  String presentDeviceShareInviteFailure(DeviceFailure failure) {
    return switch (failure.serverCode) {
      'DEVICE_RESOURCE_NOT_FOUND' => deviceShareInviteAccountMissing,
      'DEVICE_STATE_CONFLICT' => deviceShareInviteAccountExists,
      _ => presentFailure(failure),
    };
  }

  /// 设备改名失败提示（按后端错误码/失败分支映射）。
  String deviceRenameFailureMessage(DeviceFailure failure) {
    // 命中内容安全词表（服务端 400 `DEVICE_NAME_SENSITIVE`）：与本地预检同一句。
    // 正常路径本地已经拦住，这一条只在旧包 / 词库未覆盖时兜底。
    if (failure.serverCode == 'DEVICE_NAME_SENSITIVE') {
      return deviceNameSensitive;
    }
    return switch (failure.kind) {
      DeviceFailureKind.unauthenticated => _sessionExpired,
      DeviceFailureKind.permissionDenied =>
        _english
            ? 'Only the device owner can rename this device'
            : '仅设备所有者可修改设备名称',
      DeviceFailureKind.notFound => _deviceGone,
      DeviceFailureKind.validation =>
        _english ? 'The device name is invalid' : '设备名称不合法，请重新填写',
      DeviceFailureKind.conflict => _deviceStateChanged,
      DeviceFailureKind.rateLimited => _tooManyRequests,
      DeviceFailureKind.timeout =>
        _english ? 'Device rename timed out' : '修改超时，请稍后重试',
      DeviceFailureKind.connection => _networkUnreachable,
      DeviceFailureKind.serviceUnavailable => _deviceServiceUnavailable,
      DeviceFailureKind.contract => _deviceDataUnreadable,
      DeviceFailureKind.unsupportedPlatform =>
        _english ? 'Device rename is unavailable here' : '当前平台暂不支持修改设备名称',
      DeviceFailureKind.sessionStorage => _sessionUnreadable,
      DeviceFailureKind.cancelled => '',
      DeviceFailureKind.deviceRejected =>
        _english
            ? 'The device rejected this request. Try again later'
            : '设备拒绝了本次请求，请稍后重试',
      DeviceFailureKind.unknown =>
        _english ? 'Rename failed. Try again' : '修改设备名称失败，请稍后重试',
    };
  }

  /// 项圈地图页还没有任何启用中的安全围栏时，
  /// 点击「安全围栏」展示的引导提示。
  String get noSafetyFenceHint => _english
      ? 'No safety fence yet — draw a cozy home for your pet first'
      : '还没有安全围栏，先给毛球画一个安心的家吧～';

  /// 分享成员没有控制权限的统一提示（控制/写操作只有设备所有者可做）。
  String get deviceControlOwnerOnly =>
      _english ? 'Only the device owner can do this' : '仅设备所有者可以操作';

  /// 设备离线时点击「立即喂食」等控制入口的提示。
  ///
  /// 离线时不下发指令：设备网关对离线设备只会拖到等待回执超时，客户端拿到的是
  /// 笼统的「设备服务暂时不可用」，容易误导用户去重试。这里在点击时先按设备清单
  /// 的在线状态拦住，直接告诉用户设备离线。
  String get deviceOfflineNotice => _english
      ? 'The device is offline. Keep it online and try again'
      : '设备离线，请保持设备在线后重试';

  /// 通用设备命令受理成功文案。
  ///
  /// 命令只写入服务端队列，客户端不得提示「设备已执行」。
  String deviceCommandQueuedMessage(String detail) => _english
      ? '$detail sent. Check the device page after the device runs it.'
      : '$detail已下发，设备执行后可在设备页查看';

  /// 立即喂食直连下行成功文案。
  ///
  /// 该链路同步等待设备 `set_thing_reply`，`Code=0` 代表设备已受理本次出粮，
  /// 与只入队的 [deviceCommandQueuedMessage] 区分开。
  /// 立即喂食成功后那条 toast 的文案（2026-11-11 用户口径（逐字）：「你的确认喂食
  /// 成功后的toast提示里文案太多了，就出粮成功就好了」）。
  String get feedSuccessToast => _english ? 'Dispensed' : '出粮成功';

  String deviceManualFeedDispatchedMessage(int portions) => _english
      ? 'Feed $portions portion(s) (~${portions * 5} g) accepted by the device'
      : '喂食 $portions 份（约 ${portions * 5} g）已下发，设备已确认';

  /// 通用设备命令（立即喂食 / 立即清洁）失败提示。
  String deviceCommandFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.unauthenticated => _sessionExpired,
      DeviceFailureKind.permissionDenied =>
        _english ? 'Only the device owner can do this' : '仅设备所有者可以下发指令',
      DeviceFailureKind.notFound => _deviceGone,
      DeviceFailureKind.validation =>
        _english
            ? 'The device does not support this action'
            : '该设备不支持本次操作，请检查参数',
      DeviceFailureKind.conflict => _deviceStateChanged,
      DeviceFailureKind.rateLimited => _tooManyRequests,
      DeviceFailureKind.timeout =>
        _english ? 'The request timed out' : '指令下发超时，请稍后重试',
      DeviceFailureKind.connection => _networkUnreachable,
      DeviceFailureKind.deviceRejected =>
        _english ? 'The device is offline. Try again later' : '设备暂时无法响应，请稍后重试',
      DeviceFailureKind.serviceUnavailable => _deviceServiceUnavailable,
      DeviceFailureKind.contract => _deviceDataUnreadable,
      DeviceFailureKind.unsupportedPlatform =>
        _english ? 'This action is unavailable here' : '当前平台暂不支持该操作',
      DeviceFailureKind.sessionStorage => _sessionUnreadable,
      DeviceFailureKind.cancelled => '',
      DeviceFailureKind.unknown =>
        _english ? 'The command failed. Try again' : '指令下发失败，请稍后重试',
    };
  }

  /// 设备计划失败提示；[saving] 区分「保存/删除」与「加载」两套文案。
  String deviceScheduleFailureMessage(
    DeviceFailure failure, {
    bool saving = false,
  }) {
    // 计划名称命中内容安全词表（服务端 400 `DEVICE_SCHEDULE_NAME_SENSITIVE`）：
    // 与本地预检同一句；本地已经拦住时这条只是兜底。
    if (failure.serverCode == 'DEVICE_SCHEDULE_NAME_SENSITIVE') {
      return planNameSensitive;
    }
    if (failure.kind == DeviceFailureKind.permissionDenied) {
      return _english
          ? 'Only the device owner can manage schedules'
          : '仅设备所有者可以设置计划';
    }
    if (failure.kind == DeviceFailureKind.notFound) {
      return saving
          ? (_english ? 'This schedule no longer exists' : '该计划已不存在，请刷新后重试')
          : _deviceGone;
    }
    if (saving) {
      return _english
          ? 'Saving the schedule failed. Try again'
          : '计划保存失败，请稍后重试';
    }
    return switch (failure.kind) {
      DeviceFailureKind.unauthenticated => _sessionExpired,
      DeviceFailureKind.validation =>
        _english ? 'The schedule is invalid' : '计划内容不合法，请检查后重试',
      DeviceFailureKind.rateLimited => _tooManyRequests,
      DeviceFailureKind.timeout =>
        _english ? 'Loading schedules timed out' : '计划加载超时，请重试',
      DeviceFailureKind.connection => _networkUnreachable,
      DeviceFailureKind.deviceRejected ||
      DeviceFailureKind.serviceUnavailable =>
        _english
            ? 'Schedule service is temporarily unavailable'
            : '计划服务暂时不可用，请稍后重试',
      DeviceFailureKind.contract =>
        _english ? 'Schedule data could not be read' : '计划数据暂时无法读取',
      _ =>
        saving
            ? (_english
                  ? 'Saving the schedule failed. Try again'
                  : '计划保存失败，请稍后重试')
            : (_english
                  ? 'Could not load the schedules. Try again'
                  : '计划加载失败，请重试'),
    };
  }

  /// 项圈报警开关失败提示。
  String collarAlarmFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.permissionDenied =>
        _english ? 'Only the device owner can do this' : '仅设备所有者可以操作报警开关',
      DeviceFailureKind.notFound => _deviceGone,
      DeviceFailureKind.validation =>
        _english
            ? 'This device does not support the alarm switch'
            : '该设备不支持报警开关',
      _ => deviceCommandFailureMessage(failure),
    };
  }

  // ---------------------------------------------------------------------------
  // 喂食器粮仓余量（真实上报值，单位固定克）
  // ---------------------------------------------------------------------------

  /// 粮仓余量指标名。
  String get feederStorageLabel => _english ? 'Remaining food' : '当前余粮';

  /// 无数据时的标题（`hasData=false` 时使用，不展示 0 g）。
  String get feederStorageEmpty => _english ? 'No data yet' : '暂无数据';

  /// 正在同步余量。
  String get feederStorageLoading => _english ? 'Syncing…' : '正在同步…';

  /// 余量同步失败。
  String get feederStorageFailed => _english ? 'Sync failed' : '同步失败';

  /// 失败态的重试引导（点击该区域重新拉取）。
  String get feederStorageRetry => _english ? 'Tap to retry' : '点击重试';

  /// 数据新鲜度前缀：超过 6 小时后提示这是最近一次同步值。
  ///
  /// 设备列表卡片已不再展示「最近上报 / 刚刚」这类新鲜度文案（2026-09-10 需求），
  /// 卡片上只在数据超过 6 小时时用它作为一句简短提示；喂食器功能页的状态行
  /// 仍展示相对的同步时间（[feederStorageReportedAt]）。
  String get feederStorageStaleLabel =>
      _english ? 'Last synced value' : '最近一次同步';

  /// 失败态读屏文案：同步失败 + 点击重试。
  String get feederStorageFailureSemantics => _english
      ? '$feederStorageFailed, $feederStorageRetry'
      : '$feederStorageFailed，$feederStorageRetry';

  /// 粮仓余量展示值：单位固定克（g）；与百分比同屏展示，让折算口径有据可查。
  String feederStorageWeight(double grams) {
    final rounded = grams.roundToDouble();
    final text = (grams - rounded).abs() < 0.05
        ? rounded.toStringAsFixed(0)
        : grams.toStringAsFixed(1);
    return '$text g';
  }

  /// 粮仓余量百分比展示值（按 [FeederStorage.nominalCapacityGrams] 折算）。
  String feederStoragePercent(int percent) => '$percent%';

  /// 粮仓「满仓折算基准」展示值（例：`满仓 2000 g`）：
  /// 与百分比同屏展示，让折算口径有据可查。
  String feederStorageCapacity(int capacityGrams) =>
      _english ? 'Full $capacityGrams g' : '满仓 $capacityGrams g';

  /// 上报时刻的相对时间（数据新鲜度展示）。
  String feederStorageReportedAt(DateTime now, DateTime reportedAt) =>
      relativeReportedAt(now, reportedAt);

  /// 喂食器卡片读屏文案：`查看毛球宠物喂食器详情，<状态描述>`。
  String feederStorageSemantics(String status) =>
      _english ? 'View the feeder details, $status' : '查看毛球宠物喂食器详情，$status';

  /// 读屏用状态描述：真实余量 + 折算百分比 + 折算基准 + 新鲜度。
  String feederStorageDataSemantics({
    required double grams,
    required int? percent,
    required String freshness,
  }) {
    final parts = <String>[
      if (percent != null)
        '$feederStorageLabel ${feederStoragePercent(percent)}'
      else
        '$feederStorageLabel ${feederStorageWeight(grams)}',
      if (percent != null) feederStorageWeight(grams),
      if (percent != null)
        feederStorageCapacity(FeederStorage.nominalCapacityGrams),
      freshness,
    ];
    return parts.join(_english ? ', ' : '，');
  }

  // ---------------------------------------------------------------------------
  // 饮水机水位（真实上报值，单位固定毫升；水温/水质为协议可选字段）
  // ---------------------------------------------------------------------------

  /// 水箱余量指标名。
  String get waterLevelLabel => _english ? 'Water tank' : '水箱余量';

  /// 水温指标名。
  String get waterLevelTemperatureLabel => _english ? 'Water temp' : '水温';

  /// 水质指标名。
  String get waterLevelQualityLabel => _english ? 'Water quality' : '水质';

  /// 无数据时的标题（`hasData=false` 时使用，不展示 0 ml）。
  String get waterLevelEmpty => _english ? 'No data yet' : '暂无数据';

  /// 正在同步水位。
  String get waterLevelLoading => _english ? 'Syncing…' : '正在同步…';

  /// 水位同步失败。
  String get waterLevelFailed => _english ? 'Sync failed' : '同步失败';

  /// 失败态的重试引导（点击该区域重新拉取）。
  String get waterLevelRetry => _english ? 'Tap to retry' : '点击重试';

  /// 数据新鲜度前缀：数据仍在 6 小时阈值内。
  String get waterLevelReportedLabel => _english ? 'Last report' : '最近上报';

  /// 数据新鲜度前缀：超过 6 小时后提示这是最近一次同步值。
  String get waterLevelStaleLabel => _english ? 'Last synced value' : '最近一次同步';

  /// 失败态读屏文案：同步失败 + 点击重试。
  String get waterLevelFailureSemantics => _english
      ? '$waterLevelFailed, $waterLevelRetry'
      : '$waterLevelFailed，$waterLevelRetry';

  /// 时间占位符：数据已上报但没有采样时刻时，状态行里的新鲜度位置用它。
  ///
  /// 水量 / 百分比 / 水温 / 水质四个数值不再用它：加载中 / 无数据 / 失败时按
  /// `0 ml` / `0%` / `0 ℃` 展示。
  String get waterLevelPlaceholder => '—';

  /// 设备协议里可选字段缺省（`waterTemp`/`quality` 为 0）时的文案。
  String get waterLevelUnsupported => _english ? 'Not supported' : '暂不支持';

  /// 水箱剩余水量展示值：真实毫升数（单位固定 ml，接口原样上报）。
  String waterLevelVolume(int milliliters) => '$milliliters ml';

  /// 水箱余量百分比展示值：按 [WaterLevel.nominalCapacityMilliliters] 标称容量
  /// 折算的 0–100 整数。
  String waterLevelVolumePercent(int percent) => '$percent%';

  /// 水箱「剩余水量 / 折算基准容量」展示值（例：`800 / 1500 ml`）：
  /// 与百分比同屏展示，让折算口径有据可查。
  String waterLevelCapacity(int milliliters, int capacityMilliliters) =>
      '$milliliters / $capacityMilliliters ml';

  /// 水温展示值：单位固定摄氏度（℃），协议按整数上报。
  String waterLevelTemperature(int celsius) =>
      _english ? '$celsius °C' : '$celsius ℃';

  /// 水质展示值：0–100 的百分比整数。
  String waterLevelQuality(int percent) => '$percent%';

  /// 上报时刻的相对时间（数据新鲜度展示）。
  String waterLevelReportedAt(DateTime now, DateTime reportedAt) =>
      relativeReportedAt(now, reportedAt);

  /// 饮水机卡片读屏文案：`查看毛球宠物饮水机详情，<状态描述>`。
  String waterLevelSemantics(String status) => _english
      ? 'View the water fountain details, $status'
      : '查看毛球宠物饮水机详情，$status';

  /// 读屏用状态描述：真实水量（+ 折算百分比、水温、水质）与新鲜度。
  String waterLevelDataSemantics({
    required int volumeMilliliters,
    required int? volumePercent,
    required String? temperature,
    required String? quality,
    required String freshness,
  }) {
    final parts = <String>[
      if (volumePercent != null)
        '$waterLevelLabel ${waterLevelVolumePercent(volumePercent)}'
      else
        '$waterLevelLabel ${waterLevelVolume(volumeMilliliters)}',
      waterLevelCapacity(
        volumeMilliliters,
        WaterLevel.nominalCapacityMilliliters,
      ),
      if (temperature != null) '$waterLevelTemperatureLabel $temperature',
      if (quality != null) '$waterLevelQualityLabel $quality',
      freshness,
    ];
    return parts.join(_english ? ', ' : '，');
  }

  /// 上报类指标的相对时间（喂食器余量 / 饮水机水位共用）。
  String relativeReportedAt(DateTime now, DateTime reportedAt) {
    final elapsed = now.toUtc().difference(reportedAt.toUtc());
    if (elapsed.isNegative || elapsed.inMinutes < 1) {
      return _english ? 'Just now' : '刚刚';
    }
    if (elapsed.inMinutes < 60) {
      return _english
          ? '${elapsed.inMinutes} min ago'
          : '${elapsed.inMinutes} 分钟前';
    }
    if (elapsed.inHours < 24) {
      return _english ? '${elapsed.inHours} h ago' : '${elapsed.inHours} 小时前';
    }
    return _english ? '${elapsed.inDays} d ago' : '${elapsed.inDays} 天前';
  }

  // ---------------------------------------------------------------------------
  // 喂食记录（计划喂食 / 手动喂食）
  // ---------------------------------------------------------------------------

  /// 记录卡片左上角类型标签（未知类型按中性「喂食」展示，不猜成手动）。
  String feedingRecordKindBadge(FeedingRecordKind kind) => switch (kind) {
    FeedingRecordKind.manual => _english ? 'Manual' : '手动',
    FeedingRecordKind.plan => _english ? 'Plan' : '计划',
    FeedingRecordKind.unknown => _english ? 'Feed' : '喂食',
  };

  /// 服务端未下发标题时的兜底标题。
  String feedingRecordTitle(FeedingRecordKind kind, String title) {
    if (title.trim().isNotEmpty) return title;
    return switch (kind) {
      FeedingRecordKind.manual => _english ? 'Manual feeding' : '手动喂食',
      FeedingRecordKind.plan => _english ? 'Scheduled feeding' : '计划喂食',
      FeedingRecordKind.unknown => _english ? 'Feeding' : '喂食',
    };
  }

  /// 记录明细里的来源描述（排在仓标识之后）。
  String feedingRecordSourceLabel(
    FeedingRecordSource source,
  ) => switch (source) {
    FeedingRecordSource.appManual => _english ? 'Fed from the app' : 'App 远程喂食',
    FeedingRecordSource.deviceReport =>
      _english ? 'Reported by device' : '设备上报',
    FeedingRecordSource.schedule => _english ? 'Schedule executed' : '自动喂食成功',
    FeedingRecordSource.unknown => _english ? 'Feeding recorded' : '喂食完成',
  };

  /// 手动喂食的操作人（计划喂食没有操作人，返回空串不展示）。
  String feedingRecordOperatorLabel(String displayName) {
    final name = displayName.trim();
    if (name.isEmpty) return '';
    return _english ? 'Fed by $name' : '$name 喂的';
  }

  /// 出粮量：设备回传克数时用实际值，否则按每份 5 g 近似并带「约」。
  String feedingRecordAmount(double? weightGrams, int approximateGrams) {
    if (weightGrams == null) {
      return _english ? '~$approximateGrams g' : '约 $approximateGrams g';
    }
    return '${_gramsNumber(weightGrams)} g';
  }

  /// 克数的数字部分（整数优先，非整数保留 1 位小数）：与 [feedingRecordAmount]
  /// 同一套取整口径，供统计卡把「数字」与「单位」分成两档字号渲染。
  String _gramsNumber(double grams) {
    final rounded = grams.roundToDouble();
    return (grams - rounded).abs() < 0.05
        ? rounded.toStringAsFixed(0)
        : grams.toStringAsFixed(1);
  }

  /// 记录发生时间：今天/昨天/本周周几/具体日期 + 本地时间。
  String feedingRecordTime(DateTime now, DateTime occurredAt) {
    final local = occurredAt.toLocal();
    final today = now.toLocal();
    final at = DateTime(local.year, local.month, local.day);
    final base = DateTime(today.year, today.month, today.day);
    final clock =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    final diffDays = base.difference(at).inDays;
    if (diffDays == 0) return _english ? 'Today $clock' : '今天 $clock';
    if (diffDays == 1) return _english ? 'Yesterday $clock' : '昨天 $clock';
    if (diffDays > 1 && diffDays < 7) {
      return '${_weekdayLabel(local.weekday)} $clock';
    }
    return _english
        ? '${local.month}/${local.day} $clock'
        : '${local.month}月${local.day}日 $clock';
  }

  String _weekdayLabel(int weekday) {
    const labels = <String>['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    const englishLabels = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    final index = (weekday - 1).clamp(0, 6);
    return _english ? englishLabels[index] : labels[index];
  }

  /// 记录页头部说明（总数来自服务端）。
  String feedingRecordsIntro(int total) => _english
      ? '$total feedings recorded, including scheduled and manual ones.'
      : '共记录 $total 次喂食，包含自动计划和手动喂食。';

  String get feedingRecordsEmpty =>
      _english ? 'No feeding records yet' : '暂无喂食记录';

  String get feedingRecordsLoading =>
      _english ? 'Loading feeding records…' : '正在加载喂食记录…';

  String get feedingRecordsLoadFailed => _english
      ? 'Could not load feeding records. Tap to retry'
      : '喂食记录加载失败，点击重试';

  String get feedingRecordsLoadMore => _english ? 'Load more' : '加载更多';

  String get feedingRecordsLoadingMore => _english ? 'Loading…' : '正在加载…';

  /// 喂食记录列表底部的提示行（2026-11-11 用户口径：滑到底部自动加载，不再放按钮）。
  String get feedingRecordsScrollHint =>
      _english ? 'Scroll up to load more' : '上滑加载更多';

  String get feedingRecordsLoadMoreFailed =>
      _english ? 'Could not load more. Tap to retry' : '加载更多失败，点击重试';

  // ---------------------------------------------------------------------------
  // 记录页顶部「近 7 天喂养」统计卡
  // ---------------------------------------------------------------------------

  /// 统计卡标题。
  String get feedingStatsTitle => _english ? 'Last 7 days' : '近 7 天喂养';

  /// 统计窗口日期范围（如「11.13 – 11.19」）。
  String feedingStatsRange(DateTime start, DateTime end) =>
      '${start.month}.${start.day} – ${end.month}.${end.day}';

  /// 日均出粮克数（按窗口天数平均）。
  String feedingStatsAverage(double grams) =>
      _english ? 'Avg ${_gramsNumber(grams)} g' : '日均 ${_gramsNumber(grams)} g';

  /// 克数的数字部分（统计卡的主指标把数字与单位分成两档字号）。
  String feedingStatsWeightValue(double grams) => _gramsNumber(grams);

  /// 克数单位。
  String get feedingStatsGramUnit => 'g';

  /// 计划喂食次数（图例）。
  String feedingStatsPlan(int count) =>
      _english ? 'Plan $count' : '计划 $count 次';

  /// 手动喂食次数（图例）。
  String feedingStatsManual(int count) =>
      _english ? 'Manual $count' : '手动 $count 次';

  /// 被跳过的次数（碗满等前置检查拦下，那次没有出粮）。
  String feedingStatsSkipped(int count) =>
      _english ? '$count skipped' : '跳过 $count 次';

  /// 窗口内一条记录都没有时的提示。
  String get feedingStatsEmpty =>
      _english ? 'No feedings in the last 7 days' : '近 7 天还没有喂食记录';

  /// 指定窗口内一条记录都没有时的提示（统计页用，跟着档位变天数）。
  String feedingStatsEmptyIn(int days) =>
      _english ? 'No feedings in the last $days days' : '近 $days 天还没有喂食记录';

  /// 统计加载失败的提示（整行可点重试）。
  String get feedingStatsLoadFailed =>
      _english ? 'Could not load stats. Tap to retry' : '统计加载失败，点击重试';

  /// 柱状图下方的一天标签：今天显示「今」，其余显示周几的单字 / 三字母缩写。
  String feedingStatsWeekdayShort(DateTime now, DateTime date) {
    final localNow = now.toLocal();
    final localDate = date.toLocal();
    final base = DateTime(localNow.year, localNow.month, localNow.day);
    final at = DateTime(localDate.year, localDate.month, localDate.day);
    if (base == at) return _english ? 'Today' : '今';
    if (_english) {
      const englishLabels = <String>[
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun',
      ];
      return englishLabels[(localDate.weekday - 1).clamp(0, 6)];
    }
    const labels = <String>['一', '二', '三', '四', '五', '六', '日'];
    return labels[(localDate.weekday - 1).clamp(0, 6)];
  }

  /// 柱子读屏文案：周几 + 克数 + 次数（+ 跳过次数）。
  String feedingStatsDaySemantics({
    required DateTime now,
    required DateTime date,
    required double grams,
    required int feeds,
    required int skipped,
  }) {
    final weekday = feedingStatsWeekdayShort(now, date);
    final parts = <String>[
      weekday,
      '${_gramsNumber(grams)} g',
      _english ? '$feeds feeds' : '$feeds 次',
      if (skipped > 0) _english ? '$skipped skipped' : '跳过 $skipped 次',
    ];
    return parts.join(' · ');
  }

  // ---------------------------------------------------------------------------
  // 记录页「每日喂食时间」散点卡
  // ---------------------------------------------------------------------------

  /// 散点卡标题。
  String get feedingTimeTitle => _english ? 'Daily feeding times' : '每日喂食时间';

  /// 散点卡副标题里的出粮次数（与日期范围拼在同一行）。
  String feedingTimeCount(int count) =>
      _english ? '$count feedings' : '共 $count 次出粮';

  /// 散点图底部说明：每个点代表一次出粮。
  String get feedingTimeHint =>
      _english ? 'Each dot is one feeding' : '每个点是一次出粮';

  /// 散点卡加载中。
  String get feedingTimeLoading =>
      _english ? 'Loading feeding times…' : '正在加载喂食时间…';

  /// 散点卡加载失败（整行可点重试）。
  String get feedingTimeLoadFailed =>
      _english ? 'Could not load feeding times. Tap to retry' : '喂食时间加载失败，点击重试';

  /// 散点图分档：今日（横轴 0–24 小时，纵轴出粮克数）。
  String get feedingTimeToday => _english ? 'Today' : '今日';

  /// 散点图分档：本周（横轴周一–周日，纵轴时刻）。
  String get feedingTimeWeek => _english ? 'This week' : '本周';

  /// 今日散点图还没有出粮时的提示。
  String get feedingTimeEmptyToday =>
      _english ? 'No feedings today' : '今天还没有喂食记录';

  /// 今日散点图底部说明：横轴时刻、纵轴克数。
  String get feedingTimeTodayHint => _english ? 'Time × grams' : '横轴时间 · 纵轴克数';

  /// 今日散点图的读屏摘要：今天所有出粮时刻 + 克数（+ 计划 / 手动次数）。
  String feedingTimeTodaySemantics({
    required List<String> entries,
    required int plan,
    required int manual,
  }) {
    if (entries.isEmpty) {
      return _english ? 'No feedings today' : '今天没有喂食';
    }
    final parts = <String>[
      _english ? 'Today' : '今天',
      entries.join(_english ? ', ' : '、'),
      if (plan > 0) _english ? '$plan planned' : '计划 $plan 次',
      if (manual > 0) _english ? '$manual manual' : '手动 $manual 次',
    ];
    return parts.join(_english ? '; ' : '；');
  }

  /// 一天一枚读屏节点：周几 + 当天所有出粮时刻（+ 计划 / 手动次数）。
  String feedingTimeDaySemantics({
    required DateTime now,
    required DateTime date,
    required List<String> times,
    required int plan,
    required int manual,
  }) {
    final weekday = feedingStatsWeekdayShort(now, date);
    if (times.isEmpty) {
      return _english ? '$weekday: no feedings' : '$weekday：没有喂食';
    }
    final parts = <String>[
      weekday,
      times.join(_english ? ', ' : '、'),
      if (plan > 0) _english ? '$plan planned' : '计划 $plan 次',
      if (manual > 0) _english ? '$manual manual' : '手动 $manual 次',
    ];
    return parts.join(_english ? '; ' : '；');
  }

  // ---------------------------------------------------------------------------
  // 「喂养统计」页
  // ---------------------------------------------------------------------------

  /// 统计页标题。
  String get feedingStatsPageTitle => _english ? 'Feeding stats' : '喂养统计';

  /// 统计页加载中。
  String get feedingStatsLoading =>
      _english ? 'Loading feeding stats…' : '正在加载喂养统计…';

  /// 「次」的单位（概览四格的喂养次数）。
  String get feedingStatsFeedsUnit => _english ? 'feeds' : '次';

  /// 概览卡整卡读屏 / 可点提示。
  String get feedingStatsOpenDetails =>
      _english ? 'View feeding stats' : '查看喂养统计';

  /// 统计窗口分签：近 7 天。
  String get feedingStatsRangeWeek => _english ? '7 days' : '近 7 天';

  /// 统计窗口分签：近 30 天。
  String get feedingStatsRangeMonth => _english ? '30 days' : '近 30 天';

  /// 概览四格：出粮总量。
  String get feedingStatsKpiGrams => _english ? 'Food served' : '出粮总量';

  /// 概览四格：喂养次数。
  String get feedingStatsKpiFeeds => _english ? 'Feedings' : '喂养次数';

  /// 概览四格：计划完成率。
  String get feedingStatsKpiCompletion =>
      _english ? 'Plan completion' : '计划完成率';

  /// 概览四格：单日最高出粮量（余粮已从统计页移除）。
  String get feedingStatsKpiPeak => _english ? 'Peak day' : '单日最高';

  /// 百分比文案（四舍五入到整数）。
  String feedingStatsPercent(double ratio) =>
      '${(ratio.clamp(0, 1) * 100).round()}%';

  /// 没有任何计划时的完成率占位提示。
  String get feedingStatsNoPlan => _english ? 'No plans' : '暂无计划';

  /// 计划完成率下面的辅助行：已执行 / 应执行。
  String feedingStatsCompletionHint(int executed, int planned) =>
      _english ? '$executed of $planned done' : '已执行 $executed / 应执行 $planned';

  /// 每日出粮面板标题。
  String get feedingStatsTrendTitle => _english ? 'Served per day' : '每日出粮';

  /// 每日出粮图例：出粮。
  String get feedingStatsLegendGrams => _english ? 'Served' : '出粮';

  /// 图区下方的峰值标签。
  String feedingStatsPeak(double grams) =>
      _english ? 'max ${_gramsNumber(grams)} g' : '最高 ${_gramsNumber(grams)} g';

  /// 计划执行图每个点的读屏文案：周几 + 按时 / 应执行（+ 跳过）。
  String feedingStatsPlanDaySemantics({
    required DateTime now,
    required DateTime date,
    required int planned,
    required int executed,
    required int skipped,
  }) {
    final weekday = feedingStatsWeekdayShort(now, date);
    if (planned <= 0) {
      return _english ? '$weekday: no plan' : '$weekday：没有计划';
    }
    final parts = <String>[
      weekday,
      _english ? '$executed of $planned on time' : '$executed/$planned 按时',
      if (skipped > 0) _english ? '$skipped skipped' : '跳过 $skipped 次',
    ];
    return parts.join(' · ');
  }

  /// 进食时段图每个点的读屏文案：时段 + 克数 + 次数。
  String feedingStatsSlotSemantics({
    required String slot,
    required double grams,
    required int feeds,
  }) {
    final parts = <String>[
      slot,
      '${_gramsNumber(grams)} g',
      _english ? '$feeds feeds' : '$feeds 次',
    ];
    return parts.join(' · ');
  }

  /// 进食时段图下方的汇总：本窗口共多少次 / 多少克。
  String feedingStatsSlotSummary({required int feeds, required double grams}) =>
      _english
      ? '$feeds feeds · ${_gramsNumber(grams)} g'
      : '共 $feeds 次 · ${_gramsNumber(grams)} g';

  /// 计划执行面板标题。
  String get feedingStatsPlanTitle => _english ? 'Plan execution' : '计划执行';

  /// 计划执行图例：按时出粮。
  String get feedingStatsExecuted => _english ? 'On time' : '已执行';

  /// 计划执行图例：未执行。
  String get feedingStatsMissed => _english ? 'Missed' : '未执行';

  /// 时段分布面板标题。
  String get feedingStatsSlotTitle => _english ? 'Feeding times' : '进食时段';

  /// 时段分布标题旁那枚宠物头像的读屏文案（「毛球的头像」）。
  String feedingStatsSlotPetAvatar(String name) =>
      _english ? '$name avatar' : '$name的头像';

  /// 时段：早上。
  String get feedingStatsSlotMorning => _english ? 'Morning' : '早上';

  /// 时段：中午。
  String get feedingStatsSlotNoon => _english ? 'Noon' : '中午';

  /// 时段：晚上。
  String get feedingStatsSlotEvening => _english ? 'Evening' : '晚上';

  /// 时段：深夜。
  String get feedingStatsSlotNight => _english ? 'Night' : '深夜';

  /// 30 天趋势图的横轴日期（`M.D` / `M/D`）：跨度长时用日期代替周几。
  String feedingStatsAxisDate(DateTime date) {
    final local = date.toLocal();
    return _english
        ? '${local.month}/${local.day}'
        : '${local.month}.${local.day}';
  }

  /// 记录卡的状态徽标；`null` 表示不展示（成功 / 服务端未下发状态）。
  String? feedingRecordStatusBadge(FeedingRecordStatus status) =>
      switch (status) {
        FeedingRecordStatus.unspecified ||
        FeedingRecordStatus.succeeded => null,
        FeedingRecordStatus.skipped => _english ? 'Skipped' : '已跳过',
        FeedingRecordStatus.failed => _english ? 'Failed' : '失败',
        FeedingRecordStatus.unknown => _english ? 'Unknown' : '未知',
      };

  /// 跳过 / 失败原因（后端稳定机器码 -> 文案）。
  ///
  /// 未识别的原因给通用文案，不把机器码直接暴露给用户；空串表示没有原因可展示。
  String feedingRecordSkipReason(String reason) => switch (reason
      .trim()
      .toUpperCase()) {
    'BOWL_FULL' => _english ? 'The bowl still has food' : '盘中还有粮',
    'DEVICE_REJECTED' =>
      _english ? 'The device did not dispense food' : '设备未出粮',
    'NO_RESULT' => _english ? 'No result from the device' : '未收到设备结果',
    // 余粮检测：错过决策窗口或决策没送达时，设备按协议照常出粮，只是失去了跳过能力。
    'DECISION_EXPIRED' =>
      _english ? 'Decision window missed — fed as planned' : '错过决策时间，已按计划出粮',
    'DECISION_FAILED' =>
      _english ? 'Decision not delivered — fed as planned' : '决策未送达，已按计划出粮',
    '' => '',
    _ => _english ? 'This feeding was not completed' : '本次未完成喂食',
  };

  // ---------------------------------------------------------------------------
  // 「今日吃播」时间轴 · 今日喂食计划
  // ---------------------------------------------------------------------------

  /// 计划行标题：计划名 + 出粮动作。
  ///
  /// 计划名是用户数据（可能已经带「出粮」/「feeding」），这里只补缺失的动作词，
  /// 不重复拼成「早餐出粮出粮」。
  String feederPlanTimelineTitle(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return _english ? 'Scheduled feeding' : '喂食计划出粮';
    }
    if (_english) {
      return trimmed.toLowerCase().contains('feed')
          ? trimmed
          : '$trimmed feeding';
    }
    return trimmed.contains('出粮') ? trimmed : '$trimmed出粮';
  }

  /// 计划行的执行状态徽标。
  String feederPlanTimelineStatus(FeedingPlanExecutionState state) =>
      switch (state) {
        FeedingPlanExecutionState.pending => _english ? 'Scheduled' : '待出粮',
        FeedingPlanExecutionState.missed => _english ? 'Not run' : '未执行',
        FeedingPlanExecutionState.dispensed => _english ? 'Dispensed' : '已出粮',
        FeedingPlanExecutionState.skipped => _english ? 'Skipped' : '已跳过',
        FeedingPlanExecutionState.failed => _english ? 'Failed' : '执行失败',
        FeedingPlanExecutionState.unknown => _english ? 'Unknown' : '结果未知',
        FeedingPlanExecutionState.syncing => _english ? 'Pending' : '待同步',
      };

  /// 计划份数（计划值）。
  String feederPlanTimelinePortions(int portions) {
    final value = portions < 1 ? 1 : portions;
    return _english ? '$value portion${value == 1 ? '' : 's'}' : '共 $value 份';
  }

  /// 实际出粮份数（只在和计划份数不一致时追加）。
  String feederPlanTimelineActualPortions(int portions) {
    final value = portions < 0 ? 0 : portions;
    return _english
        ? '$value portion${value == 1 ? '' : 's'} dispensed'
        : '实际 $value 份';
  }

  /// 计划已出粮：`12:30 出粮` / `Dispensed at 12:30`。
  String feederPlanTimelineDispensedAt(DateTime at) =>
      _english ? 'Dispensed at ${_clockLabel(at)}' : '${_clockLabel(at)} 出粮';

  /// 计划被前置检查跳过：`12:30 判定跳过` / `Skipped at 12:30`。
  String feederPlanTimelineSkippedAt(DateTime at) =>
      _english ? 'Skipped at ${_clockLabel(at)}' : '${_clockLabel(at)} 判定跳过';

  /// 计划执行失败：`12:30 执行失败` / `Failed at 12:30`。
  String feederPlanTimelineFailedAt(DateTime at) =>
      _english ? 'Failed at ${_clockLabel(at)}' : '${_clockLabel(at)} 执行失败';

  /// 计划执行结果未知：`12:30 结果未知` / `Result unknown at 12:30`。
  String feederPlanTimelineUnknownAt(DateTime at) => _english
      ? 'Result unknown at ${_clockLabel(at)}'
      : '${_clockLabel(at)} 结果未知';

  /// 计划时刻未到：`到点自动出粮`。
  String get feederPlanTimelinePendingHint =>
      _english ? 'Runs automatically at the scheduled time' : '到点自动出粮';

  /// 计划时刻已过、但没有执行记录。
  String get feederPlanTimelineMissedHint =>
      _english ? 'No dispensing record around the scheduled time' : '到点未收到出粮记录';

  /// 喂食记录还没就绪（加载中 / 加载失败）。
  String get feederPlanTimelineSyncingHint =>
      _english ? 'Feeding records are not available yet' : '喂食记录待同步';

  /// 按仓聚合的出粮明细：`[01仓 ×1、02仓 ×1]`。
  String feederPlanTimelineBins(List<FeedingPlanBinPortion> bins) {
    final parts = <String>[
      for (final bin in bins)
        if (bin.label.trim().isNotEmpty && bin.portion > 0)
          '${bin.label.trim()} ×${bin.portion}',
    ];
    if (parts.isEmpty) return '';
    return _english ? '[${parts.join(', ')}]' : '[${parts.join('、')}]';
  }

  String _clockLabel(DateTime value) {
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------------------
  // 智能喂食（喂食器详情卡 / 开通浮层）
  // ---------------------------------------------------------------------------

  String get smartFeedingTitle => _english ? 'Smart feeding' : '智能喂食';

  /// 状态行：已开通。
  String get smartFeedingStatusActive => _english ? 'Active' : '已开通';

  /// 状态行：未开通（从未购买）。
  String get smartFeedingStatusInactive => _english ? 'Not activated' : '未开通';

  /// 状态行：已到期（有到期时刻且已经过去）。
  String get smartFeedingStatusExpired => _english ? 'Expired' : '已到期';

  /// 状态行：设备不支持（当前卡片不展示这一行，保留给设置页等入口）。
  String get smartFeedingStatusUnsupported =>
      _english ? 'Not supported' : '设备不支持';

  /// 配置尚未同步到设备。
  String get smartFeedingNotSynced => _english ? 'Device not synced' : '设备未同步';

  /// 配置同步提示（`configSynced=false` 时跟在状态行后面）。
  String get smartFeedingSyncPendingHint =>
      _english ? 'Takes effect once the device is online' : '设备联网后自动生效';

  String get smartFeedingLoading => _english ? 'Syncing…' : '正在同步…';

  String get smartFeedingLoadFailed =>
      _english ? 'Could not load smart feeding status' : '智能喂食状态加载失败';

  String get smartFeedingRetry => _english ? 'Tap to retry' : '点击重试';

  /// 最近一次执行的标题。
  String get smartFeedingLastExecutionLabel => _english ? 'Last run' : '最近一次执行';

  /// 最近一次执行的结论：已喂 N 份 / 已跳过 / 执行失败 / 结果未知。
  String smartFeedingExecutionSummary(
    SmartFeedingExecutionStatus status,
    int portion,
  ) => switch (status) {
    SmartFeedingExecutionStatus.executed =>
      _english ? 'Fed $portion portion(s)' : '已喂 $portion 份',
    SmartFeedingExecutionStatus.skipped => _english ? 'Skipped' : '已跳过',
    SmartFeedingExecutionStatus.failed => _english ? 'Failed' : '执行失败',
    SmartFeedingExecutionStatus.unknown => _english ? 'Result unknown' : '结果未知',
  };

  /// 最近一次执行的跳过 / 失败原因（与喂食记录的机器码同一套）。
  String smartFeedingExecutionReason(String reason) => switch (reason
      .trim()
      .toUpperCase()) {
    'BOWL_FULL' => _english ? 'The bowl still has food' : '盘中还有粮',
    'DEVICE_REJECTED' =>
      _english ? 'The device did not dispense food' : '设备未出粮',
    'NO_RESULT' => _english ? 'No result from the device' : '未收到设备结果',
    // 余粮检测：错过决策窗口或决策没送达时，设备按协议照常出粮，只是失去了跳过能力。
    'DECISION_EXPIRED' =>
      _english ? 'Decision window missed — fed as planned' : '错过决策时间，已按计划出粮',
    'DECISION_FAILED' =>
      _english ? 'Decision not delivered — fed as planned' : '决策未送达，已按计划出粮',
    '' => '',
    _ => _english ? 'Not executed' : '未执行',
  };

  /// 从未执行过。
  String get smartFeedingNoExecution => _english ? 'No runs yet' : '暂无执行记录';

  /// 开关读屏标签（开关本身只读「开/关」，需要说明它控制什么）。
  String get smartFeedingSwitchSemantics =>
      _english ? 'Smart feeding switch' : '智能喂食开关';

  String get smartFeedingEnabledToast => _english
      ? 'Smart feeding is on. It takes effect once the device is online'
      : '智能喂食已开启，设备联网后自动生效';

  /// 开启成功且配置已同步到设备（此时不能再提「联网后生效」）。
  String get smartFeedingEnabledSyncedToast =>
      _english ? 'Smart feeding is on' : '智能喂食已开启';

  String get smartFeedingDisabledToast =>
      _english ? 'Smart feeding is off' : '智能喂食已关闭';

  String get smartFeedingToggleFailed =>
      _english ? 'That did not work. Try again later' : '操作失败，请稍后重试';

  String get smartFeedingNotEntitledToast =>
      _english ? 'Smart feeding is not activated' : '尚未开通智能喂食';

  String get smartFeedingUnsupportedToast =>
      _english ? 'This device does not support smart feeding' : '当前设备不支持智能喂食';

  /// 未开通时的开通入口。
  String get smartFeedingPurchaseAction =>
      _english ? 'Activate smart feeding' : '开通智能喂食';

  String get smartFeedingPurchaseTitle =>
      _english ? 'Activate smart feeding' : '开通智能喂食';

  String get smartFeedingPurchaseSubtitle => _english
      ? 'Skips a meal when food is left, feeds when the bowl is empty'
      : '碗里还有粮就跳过，吃空了照常喂';

  String get smartFeedingPurchaseLoading =>
      _english ? 'Loading plans…' : '正在加载套餐…';

  String get smartFeedingPurchaseLoadFailed =>
      _english ? 'Could not load plans. Tap to retry' : '套餐加载失败，点击重试';

  String get smartFeedingPurchaseEmpty =>
      _english ? 'No smart feeding plan is available' : '暂无可购买的智能喂食套餐';

  String get smartFeedingPurchaseClose => _english ? 'Close' : '关闭';

  String get smartFeedingPurchaseSuccess => _english
      ? 'Activated. It takes effect once the device is online'
      : '开通成功，设备联网后自动生效';

  // ---------------------------------------------------------------------------
  // 智能喂食 · 「立即购买」底部弹层（2026-11-17）
  //
  // 用户口径（逐字）：「底部的按钮一定不会第一时间展示价格，是一个立即购买的按钮，
  // 其次点击后才是选择套餐，支付方式，然后支付」。
  // 落地页底栏因此只有一颗不带价格的 CTA；套餐 / 支付方式 / 支付价都只在弹层里出现。
  // ---------------------------------------------------------------------------

  /// 落地页底栏的主行动文案（不带价格）。
  String get smartFeedingBuyNowAction => _english ? 'Buy now' : '立即购买';

  /// 下单 + 拉起支付期间的按钮文案。
  String get smartFeedingPurchasePaying =>
      _english ? 'Processing payment…' : '支付处理中…';

  /// 弹层里的支付方式分区标题。
  String get smartFeedingPaymentTitle => _english ? 'Payment method' : '支付方式';

  /// 弹层底栏的支付按钮文案（价格单独显示在左侧）。
  String get smartFeedingPayNowAction => _english ? 'Pay now' : '立即支付';

  /// 支付渠道矩阵为空且不是「该档位未上架 App Store」时的说明。
  String get smartFeedingPaymentUnavailable => _english
      ? 'No payment method is available for this account'
      : '当前账号暂无可用的支付方式';

  /// 设备信息缺失（无 deviceId，无法取套餐目录 / 下单）。
  String get smartFeedingPurchaseDeviceMissing => _english
      ? 'Device information is missing. Go back and try again'
      : '未获取到设备信息，请返回后重试';

  String get smartFeedingPurchasePlanMissing =>
      _english ? 'Plans were updated. Choose again' : '套餐已更新，请重新选择';

  String get smartFeedingPurchasePriceChanged =>
      _english ? 'The price changed. Please confirm again' : '套餐价格已更新，请重新确认';

  String get smartFeedingPurchaseDeviceMismatch =>
      _english ? 'This plan is not available for the device' : '该设备暂不支持购买此套餐';

  // ---------------------------------------------------------------------------
  // 智能喂食 · 喂食计划页入口 / 服务介绍页（2026-11-16）
  //
  // 口径：智能喂食只作用于「计划喂食」，因此主入口放在喂食计划链路；
  // 服务介绍页承担营销解释（怎么工作、为什么值得、标准档位、常见问题）。
  // ---------------------------------------------------------------------------

  /// 计划页入口副标题（未开通时讲价值，不讲状态）。
  String get smartFeedingPlanEntryHint => _english
      ? 'Skips a meal if food is left, feeds as usual when the bowl is empty'
      : '碗里还有粮就跳过这一顿，吃空了照常喂';

  // ---------------------------------------------------------------------------
  // 智能喂食 · 大开关购买确认（2026-11-17，2026-11-18 改 A 版营销化弹窗）
  //
  // 口径（用户逐字）：「智能喂食，需要有一个大的开关，在外面，默认不打开，用户点击后
  // 提示是否想购买喂食计划，然后点击确认后进入落地页，用户不打开，当用户在新建计划
  // 以后，回到列表，在提醒用户是否需要开启，用户点击确认后跳转落地页」。
  // 两条路径共用同一张弹窗（`pages/devices_smart_feeding_prompt.dart`），只有标题按
  // 「点开关」与「新建计划后」区分。
  //
  // 2026-11-17 用户口径「改成图文形式的，图为主，阐述智能喂食的好处」→ 2026-11-18
  // 用户口径（逐字）：「这个弹窗我觉得始终还是差点意思，可以去参考一下美团会员的那种
  // 营销弹窗的内容，你做几个版本让我选一下」——四版设计样张里用户选定 A 版
  // （权益宫格：品牌渐变头图 + 白色服务卡 + 三宫格利益点 + 通栏 CTA + 文字「暂不」）。
  // 标题也从「是否购买…？」的确认口气改成一句好处；弹窗的好处与落地页的
  // `smartFeedingBenefit1..2` 是两套口径：落地页讲两句完整的人话，弹窗要能塞进三宫格，
  // 因此这里另立三条「五个字的短标题」，不复用落地页那两条。
  //
  // 2026-11-18 第二轮用户口径（逐字）：「弹窗的文案精简一些，去掉无效文案」——
  // 三条好处原来各配一行六字注脚（「新粮不压旧粮」「每顿都查得到」只是把标题换句话说），
  // 连服务卡上的「服务卡」与「1 台喂食器适用」（作用范围下面那行信任小字已经写过）
  // 一起撤掉；解释句也去掉了「摄像头先看一眼碗：」这段机制说明，只留结果。
  // ---------------------------------------------------------------------------

  /// 未开通时点击「智能喂食」大开关：弹窗大标题（一句好处，不是问句）。
  String get smartFeedingPurchasePromptTitle =>
      _english ? 'Made just right, every meal' : '让每一顿，都喂得刚刚好';

  /// 新建计划回到列表后的二次提醒标题。
  String get smartFeedingAfterPlanPromptTitle =>
      _english ? 'Plan saved. Turn on smart feeding?' : '计划已保存，开启智能喂食？';

  /// A 版弹窗标题下的一句解释：只说结果，不解释「摄像头怎么判断」。
  String get smartFeedingPromptSubtitle => _english
      ? 'Skip a meal if food is left, feed as usual when it is empty'
      : '有粮就跳过，吃空了照常喂';

  /// 三宫格第 1 条：碗里不叠粮。
  String get smartFeedingPromptBenefit1Title =>
      _english ? 'No piled-up food' : '碗里不叠粮';

  /// 三宫格第 2 条：跳过有记录。
  String get smartFeedingPromptBenefit2Title =>
      _english ? 'Every skip logged' : '跳过有记录';

  /// 三宫格第 3 条：断网也出粮（看不清 / 连不上时按原计划投喂）。
  String get smartFeedingPromptBenefit3Title =>
      _english ? 'Feeds offline too' : '断网也出粮';

  /// 三宫格下面那行信任小字：作用范围 + 可逆。
  String get smartFeedingPromptTrustNote => _english
      ? 'Only for this feeder · Turn it off anytime'
      : '只对这一台喂食器生效 · 随时可关';

  /// 两条购买确认弹窗共用的取消 / 确认文案。
  String get smartFeedingPurchasePromptCancel => _english ? 'Not now' : '暂不';
  String get smartFeedingPurchasePromptConfirm =>
      _english ? 'View plans' : '去开通';

  /// 已开通状态里的有效期。
  String smartFeedingValidUntil(DateTime expiresAt) {
    final local = expiresAt.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    final date = '${local.year}-${two(local.month)}-${two(local.day)}';
    return _english ? 'Valid until $date' : '有效期至 $date';
  }

  /// 计划页「智能喂食」开关状态。
  String get smartFeedingPlanStatusOn => _english ? 'On' : '已开启';
  String get smartFeedingPlanStatusOff => _english ? 'Off' : '已关闭';

  /// 分享成员只读：可以看，不能购买 / 改开关。
  String get smartFeedingOwnerOnlyPurchase =>
      _english ? 'Only the device owner can subscribe' : '仅设备主人可开通';
  String get smartFeedingOwnerOnlyControl =>
      _english ? 'Only the device owner can change it' : '仅设备主人可操作';

  /// 计划页最近一次执行行的前缀。
  String get smartFeedingPlanLastRunLabel => _english ? 'Last run' : '最近一次';

  /// 已开通但还没有执行记录：告诉用户下一次计划会自动检查，而不是展示
  /// 「暂无执行记录」这种负向空态。
  String get smartFeedingPlanWaitingHint => _english
      ? 'The next planned meal will be checked automatically'
      : '下一次计划出粮前会自动检查余粮';

  /// 服务介绍页标题 / 返回读屏。
  String get smartFeedingServiceTitle => _english ? 'Smart feeding' : '智能喂食';
  String get smartFeedingServiceBackLabel => _english ? 'Back' : '返回';

  /// 服务介绍页主文案。
  ///
  /// 2026-11-17 用户口径（逐字）：「落地页里面有很多废话，你得先去掉」；「这一顿不倒」
  /// 不叫「倒」，叫「投喂」。因此这里只留一条**标题讲不到的信息**（看不清 / 断网也
  /// 照常投喂），删掉与标题重复的「碗里还有粮这顿先不倒 / 吃空了照常喂」和
  /// 「碗里不会越堆越多」——那两句既不添信息，又把同一件事说了三遍。
  String get smartFeedingServiceHeroSubtitle => _english
      ? 'Dim light or no network? It still feeds. Your pet never goes hungry.'
      : '看不清、网断了也照常投喂，不会让它饿着。';

  /// 服务介绍页头图下方、大标题上方的小标签：说明它管的是「计划喂食 + 余粮检测」。
  String get smartFeedingServiceHeroKicker =>
      _english ? 'Scheduled meals · Bowl check' : '计划喂食 · 余粮检测';

  /// 服务介绍页的大标题（图上的价值主张，比品牌名更像一句人话）。
  String get smartFeedingServiceHeroTitle =>
      _english ? 'Food left? Skip this meal' : '碗里有粮，这顿先不投喂';

  /// 余粮充足：跳过这一顿。
  String get smartFeedingDecisionFullBadge => _english ? 'Food left' : '碗里有粮';
  String get smartFeedingDecisionFullTitle =>
      _english ? 'Skip this meal' : '这顿先不投喂';
  String get smartFeedingDecisionFullDetail =>
      _english ? 'No waste, no old food piled up.' : '不浪费，也不把新粮压在旧粮上。';

  /// 碗已吃空：照常投喂。
  String get smartFeedingDecisionEmptyBadge => _english ? 'Bowl empty' : '碗吃空了';
  String get smartFeedingDecisionEmptyTitle =>
      _english ? 'Feed as planned' : '照常投喂';
  String get smartFeedingDecisionEmptyDetail =>
      _english ? 'Fed on schedule, never hungry.' : '按原计划投喂，不会饿肚子。';

  /// 服务介绍页的适用设备行（设备主人：为「XX」开通）。
  String smartFeedingServiceDevice(String deviceName) {
    final name = deviceName.trim();
    if (name.isEmpty) return _english ? 'For this feeder' : '为当前喂食器开通';
    return _english ? 'For $name' : '为「$name」开通';
  }

  /// 服务介绍页的适用设备行（分享成员只读：不写「开通」）。
  String smartFeedingServiceDeviceView(String deviceName) {
    final name = deviceName.trim();
    if (name.isEmpty) return _english ? 'This feeder' : '当前喂食器';
    return _english ? 'Device: $name' : '设备：「$name」';
  }

  /// 「它是怎么工作的」这一块：改问「它怎么知道该不该投喂」，用户会问的话当标题。
  ///
  /// 服务页用「碗里有粮 / 碗吃空了」两步图文讲判断，前面只用第 1 条（先拍照）当一句
  /// 引子；原来单独一行的第 3 条（看不清也照常喂）已经合进主文案
  /// [smartFeedingServiceHeroSubtitle]，不再重复一遍。第 2 条的两句话保留在文案表里，
  /// 供后续更细的步骤说明使用。
  String get smartFeedingHowItWorksTitle =>
      _english ? 'How does it know?' : '它怎么知道该不该投喂';

  String get smartFeedingStep1Title =>
      _english ? 'A look before the meal' : '快到点，先看一眼碗';
  String get smartFeedingStep1Detail => _english
      ? 'Just before a scheduled feed, the camera photographs the bowl.'
      : '快到投喂时间，摄像头先拍一张碗里的照片。';

  String get smartFeedingStep2Title =>
      _english ? 'Plenty left, skip it' : '剩得多，这顿就跳过';
  String get smartFeedingStep2Detail => _english
      ? 'Food still in the bowl, no meal this time. Bowl empty, it feeds on schedule.'
      : '碗里还剩粮，这一顿就先不投喂；碗吃空了，照常按计划投喂。';

  /// 两条好处的标题：每条本身已经是一句完整的人话，**不再配解释行**（2026-11-17
  /// 用户口径「落地页里有很多废话，先去掉」）。原来每条下面那句「每次只添该添的量，
  /// 碗里始终是新鲜的」「该跳过时才跳过…」只是把标题换句话说，已删除。
  ///
  /// 2026-11-17 用户口径（逐字）：「一袋量最多能吃几天好像没有，去掉这个」——原来的
  /// 第二条「一袋粮能多吃几天」与省粮的实际效果对不上，弹窗与落地页一并撤掉，剩下的
  /// 「跳过几次都有记录」顺延为 [smartFeedingBenefit2]。
  String get smartFeedingBenefitsTitle =>
      _english ? 'What you get' : '开通后，你会得到';

  String get smartFeedingBenefit1 =>
      _english ? 'No meal piled on the last' : '碗里不会一顿压一顿';
  String get smartFeedingBenefit2 =>
      _english ? 'Every skip is on record' : '跳过几次都有记录';

  String get smartFeedingPlansTitle => _english ? 'Choose a plan' : '选择套餐';
  String get smartFeedingPlansHint => _english
      ? 'Per feeder. Once it expires, meals run as before, just without the bowl check.'
      : '只对这一台喂食器生效。到期后定时喂食照旧，只是不再自动跳过。';

  /// 套餐区底部到支付栏的过桥文案：先选套餐，再选支付方式。
  String get smartFeedingPlansPayHint => _english
      ? 'Pick a plan, then pay below to turn it on'
      : '选好套餐后，用下方支付方式开通';

  /// 常见问题只留**两条真问题**（2026-11-17 用户口径「先去掉废话」）。
  ///
  /// 原来第三条「摄像头被挡住怎么办」的答案（当看不清、照常投喂）已经写进主文案
  /// [smartFeedingServiceHeroSubtitle]；第二条的答案与第一条重复，都已删除。
  String get smartFeedingFaqTitle => _english ? 'FAQ' : '常见问题';

  String get smartFeedingFaqQ1 =>
      _english ? 'Will it ever skip by mistake?' : '会不会漏投喂？';
  String get smartFeedingFaqA1 => _english
      ? 'No. It only skips when it clearly sees food left in the bowl.'
      : '不会。只有看清碗里确实还有粮，才会跳过这一顿。';

  String get smartFeedingFaqQ2 =>
      _english ? 'Can I turn it off, or let it expire?' : '可以关闭或让它到期吗？';
  String get smartFeedingFaqA2 => _english
      ? 'Yes, any time on the feeding plans page; paid time stays. When it expires, meals run as before.'
      : '可以，在「喂食计划」页随时关掉，已买时长不受影响；到期后照常定时投喂。';

  String get smartFeedingServicePayHint =>
      _english ? 'Takes effect once online' : '开通后联网自动生效';

  String get smartFeedingServiceOwnerNote => _english
      ? 'Family members you share with can view it, but only the owner can subscribe.'
      : '家人可以查看智能喂食，开通购买要设备主人本人操作。';

  // ---------------------------------------------------------------------------
  // 智能喂食 · 落地页支付协议勾选（2026-11-17）
  //
  // 用户口径（逐字）：「智能喂食的落地页立即购买的按钮下面，应该是一个协议的勾选」。
  // 协议正文以线上 H5 为唯一真源（与云回看 / 全能 AI 同一套），这里只放文案；
  // 未勾选时由 `requireServiceAgreement` 拦下、不放行下单。
  // ---------------------------------------------------------------------------

  /// 协议勾选行文案（协议名由 [smartFeedingAgreementLinkText] 单独渲染成链接）。
  String get smartFeedingAgreementNotice => _english
      ? 'I agree to the Smart Feeding Service Agreement'
      : '我已阅读并同意《智能喂食服务协议》';

  /// [smartFeedingAgreementNotice] 里渲染成**可点链接**的那一段原文。
  String get smartFeedingAgreementLinkText =>
      _english ? 'Smart Feeding Service Agreement' : '《智能喂食服务协议》';

  /// 协议页（App 内 H5）顶栏标题。
  String get smartFeedingAgreementTitle =>
      _english ? 'Smart Feeding Service Agreement' : '智能喂食服务协议';

  /// 勾选行的读屏标签（勾选态）。
  String get smartFeedingAgreementCheckedSemantic =>
      _english ? 'Smart Feeding Service Agreement accepted' : '已同意《智能喂食服务协议》';

  /// 勾选行的读屏标签（未勾选态）。
  String get smartFeedingAgreementUncheckedSemantic => _english
      ? 'Agree to the Smart Feeding Service Agreement'
      : '同意《智能喂食服务协议》';

  /// 未勾选协议就点「立即购买」时的提示（**不放行**）。
  String get smartFeedingAgreementRequiredHint => _english
      ? 'Read and accept the Smart Feeding Service Agreement first'
      : '请先阅读并同意《智能喂食服务协议》';

  // ---------------------------------------------------------------------------
  // 设备页（列表 / 详情 / 设置 / 实时定位 / 日期选择）
  //
  // 口径：设备种类枚举、画质档位、灯效档位与「快捷动作」标签里的中文是**值**
  // （`DeviceFeatureKind.fromLabel`、路由与 `ValueKey` 都按它匹配），不在这里翻译；
  // 它们的英文展示名见 `pages/devices_common_types.dart` 的 `displayXxx` /
  // `deviceActionLabel`。本节只放页面直接写死、且纯展示的中文。
  // ---------------------------------------------------------------------------

  /// 设备页页面标题。
  String get devicesPageTitle => _english ? 'My devices' : '我的设备';

  /// 设备页顶部当前设备入口的读屏文案与设备切换弹层标题。
  String get switchDeviceTitle => _english ? 'Switch device' : '切换设备';

  /// 设备切换弹层右上角关闭按钮的读屏文案。
  String get closeSwitchDeviceSemantics =>
      _english ? 'Close device switcher' : '关闭设备切换';

  /// 添加设备入口（按钮读屏 / 空态卡片标题共用）。
  String get addDeviceLabel => _english ? 'Add a device' : '添加设备';

  /// 设备页空态的吉祥物问候语。
  String get devicesEmptyGreeting => _english ? "Hi, I'm Meiqiu" : '你好，我是煤球';

  /// 设备页空态副标题。
  String get devicesEmptySubtitle =>
      _english ? 'Add a device to start smart care' : '添加设备，开启智能照护';

  /// 设备页空态「添加设备」卡副标题。
  String get deviceScanConnectHint =>
      _english ? 'Scan to connect a Furball device' : '扫描连接毛球智能设备';

  String viewDeviceDetailSemantics(String name) =>
      _english ? 'View $name details' : '查看$name详情';

  String deviceMoreActionsSemantics(String name) =>
      _english ? 'More actions for $name' : '$name更多操作';

  String deviceSettingsSemantics(String name) =>
      _english ? 'Settings for $name' : '$name设置';

  String get viewCollarLocationSemantics =>
      _english ? 'View the collar live location' : '查看毛球项圈实时位置';

  String playDeviceLiveSemantics(String name) =>
      _english ? 'Play the live video of $name' : '播放$name实时视频';

  /// 喂食器卡片圆形快捷按钮文案（窄容器，取短写法）。
  String get feedActionLabel => _english ? 'Feed' : '喂食';

  /// 猫砂盆卡片圆形快捷按钮文案（窄容器，取短写法）。
  String get cleanActionLabel => _english ? 'Clean' : '清理';

  /// 项圈电量读屏文案。
  String collarBatterySemantics(int percent) =>
      _english ? 'Collar battery $percent%' : '项圈电量 $percent%';

  /// 「全能AI」快捷按钮文案（按钮窄：320 宽屏下文字预算约 65 dp，
  /// `All-Round AI`（Roboto Bold 12 约 72 dp）会溢出，故保留最短品牌缩写）。
  String get allRoundAiLabel => _english ? 'AI' : '全能AI';

  /// 「全能AI」读屏标签（无宽度约束，用完整写法）。
  String get allRoundAiSemantics => _english ? 'All-Round AI' : '全能AI';

  /// 状态行的「全能AI已开启」小徽标。
  String get aiEnabledBadge => _english ? 'AI on' : '全能AI已开启';

  /// 设备列表下拉刷新进行中的提示。
  String get devicesRefreshingCopy =>
      _english ? 'Meiqiu is syncing devices…' : '煤球正在同步设备…';

  /// 设备列表下拉刷新完成的提示。
  String get devicesRefreshedCopy =>
      _english ? 'Device status updated' : '设备状态已更新';

  /// 详情层视频控制：清晰度按钮文案。
  String get clarityControlLabel => _english ? 'Quality' : '清晰度';

  /// 详情层视频控制：声音按钮文案。
  String get soundControlLabel => _english ? 'Sound' : '声音';

  /// 详情层视频控制：声音已开。
  String get soundOnControlLabel => _english ? 'Sound on' : '声音开';

  /// 详情层视频控制：声音已关。
  String get soundOffControlLabel => _english ? 'Sound off' : '声音关';

  /// 详情层视频控制：横屏按钮文案。
  String get landscapeControlLabel => _english ? 'Landscape' : '横屏';

  /// 详情层「今日动态」空态标题。
  String get feedEmptyTitle => _english ? 'No updates yet' : '暂无动态';

  /// 详情层「今日动态」加载中。
  String get feedLoadingLabel => _english ? 'Loading updates…' : '动态加载中…';

  /// 详情层「今日动态」加载失败的重试按钮。
  String get feedReloadLabel => _english ? 'Reload' : '重新加载';

  String messageDetailSemantics(String title) =>
      _english ? 'View details of $title' : '查看$title消息详情';

  /// 设备动态日期选择弹层标题。
  String get pickDateTitle => _english ? 'Pick a date' : '选择日期';

  /// 设备动态日期选择弹层的年月标题。
  String monthTitle(int year, int month) =>
      _english ? '$month/$year' : '$year 年 $month 月';

  /// 设备动态日期选择弹层的星期表头（英文用单字母，宽度与中文单字一致）。
  List<String> get calendarWeekdays => _english
      ? const <String>['S', 'M', 'T', 'W', 'T', 'F', 'S']
      : const <String>['日', '一', '二', '三', '四', '五', '六'];

  /// 设备动态日期选择弹层的单日读屏文案。
  String calendarDayLabel(DateTime date) =>
      _english ? '${date.month}/${date.day}' : '${date.month}月${date.day}日';

  String selectMessageDateSemantics(String date) =>
      _english ? 'Pick a date for updates, currently $date' : '选择动态日期，当前$date';

  // —— 设备设置页 ——

  /// 设备名称行标签。
  String get deviceNameLabel => _english ? 'Device name' : '设备名称';

  String editDeviceNameSemantics(String name) =>
      _english ? 'Rename the device, current name $name' : '修改设备名称，当前名称$name';

  /// 重命名弹窗标题。
  String get renameDeviceTitle => _english ? 'Rename device' : '修改设备名称';

  /// 设备名称命中内容安全词表时的提示（2026-11-17 新增）。
  ///
  /// 起名 / 改名共用：配网起名、首次设备设置、各设备详情页改名都走这一句。
  /// 判定口径见 `data/content_safety.dart` 的 `shortNameContainsSensitive`
  /// （与宠物昵称、专属形象名字同一份词库），服务端 `device_rpc` 独立判定。
  String get deviceNameSensitive => _english
      ? 'That name contains blocked words. Please pick another one'
      : '设备名称包含敏感词，请重新填写';

  /// 重命名弹窗关闭按钮读屏文案。
  String get closeRenameDeviceSemantics =>
      _english ? 'Close rename device' : '关闭修改设备名称';

  /// 重命名输入框清空按钮读屏文案。
  String get clearDeviceNameSemantics =>
      _english ? 'Clear the device name' : '清空设备名称';

  /// 概览卡右侧分享入口（窄胶囊，英文取短写法）。
  String get shareDeviceLabel => _english ? 'Share' : '分享设备';

  /// 分享设备读屏文案。
  String get shareDeviceSemantics => _english ? 'Share device' : '分享设备';

  /// 「分享方式选择」底部弹层的关闭按钮读屏文案。
  String get shareModeSheetCloseSemantics =>
      _english ? 'Close share options' : '关闭分享方式选择';

  String copySemantics(String label) => _english ? 'Copy $label' : '复制$label';

  String locationRefreshFrequencySemantics(String label) =>
      _english ? 'Location refresh rate $label' : '定位刷新频率 $label';

  String get leaveShareAction => _english ? 'Leave share' : '退出共享';

  String get unbindDeviceAction => _english ? 'Unbind device' : '解绑设备';

  String get cancelLabel => _english ? 'Cancel' : '取消';

  String get saveLabel => _english ? 'Save' : '保存';

  /// 解绑确认弹窗的标题（2026-11-25 用户口径（逐字）：「标题改为：解绑设备？」）。
  String get confirmUnbindTitle => _english ? 'Unbind device?' : '解绑设备？';

  String leaveDialogTitle(String deviceName) =>
      _english ? 'Leave $deviceName' : '退出共享$deviceName';

  String get leaveDialogHint => _english
      ? 'The device leaves your list; other members are unaffected.'
      : '退出后设备会从列表中移除，不影响其他成员。';

  String get unbindDialogHint => _english
      ? 'The device will be removed from the account and can no longer be used.'
      : '解绑后设备将从账号移除，无法使用。';

  String get confirmLeaveLabel => _english ? 'Leave' : '确认退出';

  String get confirmUnbindLabel => _english ? 'Unbind' : '确认解绑';

  /// 待确认共享成员的头像占位字（窄方块，英文取缩写）。
  String get inviteMark => _english ? 'Inv' : '邀';

  /// 共享成员行的「加入时间」（演示占位数据，按行序号取两档日期）。
  String shareMemberJoinedLabel(int index) => _english
      ? (index == 0 ? 'Family · Joined Jul 18' : 'Family · Joined Jul 20')
      : (index == 0 ? '家人 · 7月18日加入' : '家人 · 7月20日加入');

  String removeInvitationSemantics(String name) =>
      _english ? 'Delete the device invitation for $name' : '删除$name的设备邀请';

  String removePermissionSemantics(String name) =>
      _english ? 'Remove device access for $name' : '移除$name的设备权限';

  String get deleteLabel => _english ? 'Delete' : '删除';

  // —— 设备页 toast / 失败提示 ——

  String cameraQualitySwitched(String quality) =>
      _english ? 'Switched to $quality' : '已切换为$quality画质';

  String get cameraSoundEnabledNotice =>
      _english ? 'Live sound on' : '实时画面声音已开启';

  String get cameraSoundDisabledNotice =>
      _english ? 'Live sound off' : '实时画面声音已关闭';

  String get cameraTalkConnectedNotice => _english
      ? 'Two-way talk connected, say hi to your pet'
      : '语音对讲已连接，可以和毛球说话';

  String get cameraTalkStartedNotice =>
      _english ? 'Two-way talk on, say hi to your pet' : '语音对讲已开启，可以和毛球说话';

  String get cameraTalkEndedNotice =>
      _english ? 'Two-way talk ended' : '语音对讲已结束';

  String get cameraTalkTapAgainNotice =>
      _english ? 'Two-way talk started, tap again to end' : '语音对讲已开始，再次点击可结束';

  String get cameraPtzLowBatteryNotice => _english
      ? 'Battery below 35%. Charge the device before using pan-tilt'
      : '电量低于 35%，暂无法控制云台，请充电后再试';

  String get cameraPtzUnavailableNotice =>
      _english ? 'Pan-tilt control is unavailable' : '云台控制暂不可用';

  /// 云台指令失败提示（按失败类型映射）。
  String cameraPtzFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.timeout =>
        _english
            ? 'Pan-tilt command timed out. The device did not respond. Try again'
            : '云台指令超时，设备未响应，请重试',
      DeviceFailureKind.conflict =>
        _english ? 'This device does not support pan-tilt' : '该设备暂不支持云台控制',
      DeviceFailureKind.permissionDenied =>
        _english
            ? 'Only the device owner can control pan-tilt'
            : '只有设备所有者可以控制云台',
      DeviceFailureKind.notFound => _deviceGone,
      DeviceFailureKind.serviceUnavailable =>
        _english
            ? 'The pan-tilt service is temporarily unavailable. Try again later'
            : '云台服务暂不可用，请稍后重试',
      DeviceFailureKind.unauthenticated =>
        _english ? 'Your session has expired. Sign in again' : '登录已过期，请重新登录',
      _ =>
        _english
            ? 'Could not send the pan-tilt command. Try again'
            : '云台指令发送失败，请重试',
    };
  }

  /// 语音对讲开启失败提示（按设备侧错误码映射）。
  String cameraTalkFailureMessage(String code) {
    return switch (code) {
      'TALK_NOT_SUPPORTED' =>
        _english ? 'This device does not support two-way talk' : '该设备暂不支持语音对讲',
      'TALK_TIMEOUT' =>
        _english
            ? 'The device did not answer in time. Check the live stream and try again'
            : '设备对讲响应超时，请确认直播正常后重试',
      'TALK_PENDING' =>
        _english
            ? 'The previous talk switch is still in progress, please wait'
            : '上一次对讲切换尚未完成，请稍候再试',
      'TALK_CODEC_UNSUPPORTED' =>
        _english
            ? 'This version does not support the talk audio codec of this device'
            : '当前版本暂不支持该设备的对讲音频编码',
      'TALK_UNAVAILABLE' =>
        _english
            ? 'The live session is not ready, talk is unavailable'
            : '直播会话未就绪，暂时无法对讲',
      'TALK_ICE_NOT_READY' =>
        _english
            ? 'The live connection is not established yet, talk is unavailable'
            : '直播连接尚未建立，暂时无法对讲',
      'TALK_STATE_MISMATCH' =>
        _english
            ? 'The device talk state is out of sync. Try again'
            : '设备对讲状态未同步，请重试',
      'MIC_PERMISSION_DENIED' ||
      'MIC_PERMISSION_REQUIRED' ||
      'MIC_PERMISSION_CANCELLED' =>
        _english
            ? 'Microphone access is needed for two-way talk'
            : '需要麦克风权限才能使用语音对讲',
      _ =>
        _english ? 'Could not start two-way talk. Try again' : '语音对讲开启失败，请重试',
    };
  }

  /// 未映射到功能页的动作（如视频控制行透传的伪动作）的兜底提示。
  String deviceFeatureOpened(String label) =>
      _english ? '$label opened' : '$label已打开';

  String deviceUnboundNotice(String name) =>
      _english ? '$name has been unbound' : '$name已解绑';

  String deviceLeftShareNotice(String name) =>
      _english ? 'You left the shared $name' : '$name已退出共享';

  /// 解绑失败提示（设备页列表侧口径）。
  String deviceUnbindFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.conflict =>
        _english ? 'Only the device admin can unbind it' : '只有设备管理员才能解绑',
      DeviceFailureKind.notFound => _deviceGone,
      DeviceFailureKind.validation =>
        _english ? 'Invalid unbind request. Try again' : '解绑参数错误，请重试',
      _ => _english ? 'Unbind failed. Try again later' : '解绑失败，请稍后重试',
    };
  }

  /// 退出共享失败提示（设备页列表侧口径）。
  String deviceLeaveFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.conflict =>
        _english
            ? 'The device owner cannot leave the share. Unbind it instead'
            : '设备属主不能退出共享，请使用解绑',
      DeviceFailureKind.notFound =>
        _english ? 'The share no longer exists or was removed' : '分享关系不存在或已移除',
      DeviceFailureKind.validation =>
        _english ? 'Invalid leave request. Try again' : '退出请求参数错误，请重试',
      _ =>
        _english
            ? 'Could not leave the device share. Try again later'
            : '退出设备分享失败，请稍后重试',
    };
  }

  /// 实时定位加载浮层标题。
  String get locationLoadingTitle =>
      _english ? 'Getting the current location…' : '正在获取当前位置…';

  /// 实时定位加载浮层副标题。
  String get locationLoadingDetail =>
      _english ? 'The collar is reporting the latest GPS fix' : '项圈正在回传最新 GPS';

  /// 复制设备信息后的提示。
  String get deviceCodeCopied => _english ? 'Device ID copied' : '设备编号已复制';

  /// 实时定位失败提示（`pages/devices_common_actions.dart` 的共享口径）。
  String collarLocationFailureMessage(DeviceFailure failure) {
    return switch (failure.serverCode) {
      'DEVICE_LOCATION_OFFLINE_UNAVAILABLE' =>
        _english
            ? 'The device is offline, cannot get the current location'
            : '设备离线，无法获取当前位置',
      'DEVICE_TYPE_MISMATCH' =>
        _english
            ? 'This device is not a collar, live location is not supported'
            : '当前设备不是项圈，不支持实时定位',
      'DEVICE_ACCESS_DENIED' =>
        _english ? 'You cannot view this device location' : '暂无权限查看该设备位置',
      'DEVICE_NOT_FOUND' => _english ? 'The device no longer exists' : '设备不存在',
      'DEVICE_STATE_CONFLICT' =>
        _english ? 'The device rejected this location request' : '设备拒绝了本次定位请求',
      'DEVICE_DEPENDENCY_FAILED' =>
        _english
            ? 'The location service is temporarily unavailable. Try again later'
            : '定位服务暂不可用，请稍后重试',
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' ||
      'COMMON_UNAUTHENTICATED' => _sessionExpired,
      _ => switch (failure.kind) {
        DeviceFailureKind.unauthenticated => _sessionExpired,
        DeviceFailureKind.permissionDenied =>
          _english ? 'You cannot view this device location' : '暂无权限查看该设备位置',
        DeviceFailureKind.notFound =>
          _english ? 'The device no longer exists' : '设备不存在',
        DeviceFailureKind.validation =>
          _english
              ? 'Invalid location request, please check and try again'
              : '定位请求参数有误，请检查后重试',
        DeviceFailureKind.timeout =>
          _english
              ? 'Getting the location timed out. Try again later'
              : '获取位置超时，请稍后重试',
        DeviceFailureKind.connection => _networkGlitch,
        DeviceFailureKind.serviceUnavailable =>
          _english
              ? 'The location service is temporarily unavailable. Try again later'
              : '定位服务暂不可用，请稍后重试',
        DeviceFailureKind.contract =>
          _english ? 'Location data could not be read' : '定位数据暂时无法读取',
        DeviceFailureKind.sessionStorage => _sessionUnreadable,
        DeviceFailureKind.cancelled => '',
        _ =>
          _english
              ? 'Could not get the current location. Try again later'
              : '获取当前位置失败，请稍后重试',
      },
    };
  }

  /// 一键报警开关失败提示（`pages/devices_common_actions.dart` 的旧口径）。
  ///
  /// 与 [collarAlarmFailureMessage] 是**两套不同文案**（后者是设备控制页口径），
  /// 各自的中文逐字保持不变，因此这里另起一个方法名。
  String collarAlarmRequestFailureMessage(DeviceFailure failure) {
    return switch (failure.serverCode) {
      'DEVICE_NOT_FOUND' => _deviceGone,
      'DEVICE_DEPENDENCY_FAILED' =>
        _english
            ? 'The device is offline or the network is down. Try again later'
            : '设备不在线或网络异常，请稍后重试',
      'AUTH_UNAUTHENTICATED' ||
      'AUTH_REFRESH_TOKEN_INVALID' ||
      'COMMON_UNAUTHENTICATED' => _sessionExpired,
      _ => switch (failure.kind) {
        DeviceFailureKind.unauthenticated => _sessionExpired,
        DeviceFailureKind.notFound => _deviceGone,
        DeviceFailureKind.timeout ||
        DeviceFailureKind.connection ||
        DeviceFailureKind.serviceUnavailable =>
          _english
              ? 'The device is offline or the network is down. Try again later'
              : '设备不在线或网络异常，请稍后重试',
        DeviceFailureKind.sessionStorage => _sessionUnreadable,
        DeviceFailureKind.cancelled => '',
        _ => _english ? 'The action failed. Try again later' : '操作失败，请稍后重试',
      },
    };
  }

  // ---------------------------------------------------------------------------
  // 各设备设置页（喂食器 / 猫砂盆 / 饮水机）公共文案
  //
  // 口径同 §「设备设置页」：页面直接写死、纯展示的中文进词表；设备兜底名
  // （`DeviceKind.name`）、计划标题（服务端 `schedule.name`）、成员名等**值**
  // 保持中文，展示层另按语言取。
  // ---------------------------------------------------------------------------

  /// 设置二级页标题。
  String get settingsTitle => _english ? 'Device settings' : '设备设置';

  /// 设备主页产品图旁信息入口的气泡标题。
  String get deviceInfoTitle => _english ? 'Device info' : '设备信息';

  /// 产品图旁信息入口的读屏文案。
  String get deviceInfoActionSemantics =>
      _english ? 'View device info' : '查看设备信息';

  /// 关闭设备信息气泡的读屏 / 遮罩语义文案。
  String get deviceInfoDismissSemantics =>
      _english ? 'Close device info' : '关闭设备信息';

  /// 设备基础信息尚未上报时的展示占位。
  String get deviceInfoUnavailable => '—';

  /// 概览卡「设备编号」行标签（右侧为可复制的值）。
  String get deviceIdLabel => _english ? 'Device ID' : '设备编号';

  /// 概览卡「产品型号」行标签。
  String get deviceModelLabel => _english ? 'Model' : '产品型号';

  /// 设置页「固件版本」行标签。
  String get firmwareVersionLabel => _english ? 'Firmware' : '固件版本';

  /// 未上报固件版本时的兜底展示值。
  ///
  /// 该串同时被固件页当作 `currentVersion` 解析（剥离「已是最新」后缀），
  /// 改动需同步 `pages/devices_firmware_page.dart` 里的后缀正则。
  String get firmwareFallbackVersion =>
      _english ? 'v2.4.1 · Up to date' : 'v2.4.1 · 已是最新';

  /// 复制设备信息后的提示。
  String get infoCopiedNotice => _english ? 'Copied' : '已复制';

  /// 设备名称留空时的校验提示。
  String get deviceNameRequiredNotice =>
      _english ? 'Enter a device name' : '请输入设备名称';

  /// 设备改名成功提示。
  String get deviceNameUpdatedNotice =>
      _english ? 'Device name updated' : '设备名称已更新';

  /// 设备改名后名称未发生变化提示。
  String get deviceNameUnchangedNotice =>
      _english ? 'Device name unchanged' : '设备名称未更改';

  /// 通用「完成」按钮。
  String get doneLabel => _english ? 'Done' : '完成';

  /// 通用「确定」按钮。
  String get confirmLabel => _english ? 'Confirm' : '确定';

  /// 「确认删除」按钮。
  String get confirmDeleteLabel => _english ? 'Delete' : '确认删除';

  /// 「全部」筛选标签（窄容器，英文取短写法）。
  String get allLabel => _english ? 'All' : '全部';

  // —— 计划页（喂食计划 / 清理计划）公共文案 ——

  /// 计划列表加载中占位。
  String get plansLoadingLabel => _english ? 'Loading plans…' : '正在加载计划…';

  /// 计划列表加载失败占位（整行可点击重试）。
  String get plansLoadFailedLabel =>
      _english ? 'Could not load plans, tap to retry' : '计划加载失败，点击重试';

  /// 计划条数（列表头右侧）。
  String planCountLabel(int count) =>
      _english ? '$count ${count == 1 ? 'item' : 'items'}' : '$count 项';

  /// 时间滚轮「时」列标签（窄列，英文取缩写；与 [minuteWheelLabel] 同为小写缩写）。
  String get hourWheelLabel => _english ? 'hr' : '时';

  /// 时间滚轮「分」列标签（窄列，英文取缩写）。
  String get minuteWheelLabel => _english ? 'min' : '分';

  /// 时间选择弹层标题。
  String get pickTimeTitle => _english ? 'Pick a time' : '选择执行时间';

  String pickTimeSemantics(String time) =>
      _english ? 'Pick a time, currently $time' : '选择执行时间，当前 $time';

  String get closeTimePickerSemantics =>
      _english ? 'Close the time picker' : '关闭时间选择器';

  String planTimeSemantics(String time) =>
      _english ? 'Time $time' : '执行时间 $time';

  /// 计划编辑器：计划名称字段标签。
  String get planNameLabel => _english ? 'Plan name' : '计划名称';

  /// 计划名称为空时的校验提示。
  String get planNameRequiredNotice =>
      _english ? 'Enter a plan name' : '请输入计划名称';

  /// 计划名称命中内容安全词表时的提示（2026-11-17 新增）。
  ///
  /// 喂食计划与猫砂清洁计划共用；判定口径见 `data/content_safety.dart` 的
  /// `shortNameContainsSensitive`，服务端 `device_rpc` 用同一套词表独立判定。
  String get planNameSensitive => _english
      ? 'That plan name contains blocked words. Please pick another one'
      : '计划名称包含敏感词，请重新填写';

  /// 计划名称输入框的占位文案（用户把默认名清空后，框内留这句灰字）。
  ///
  /// 2026-11-13 用户口径（逐字）：「计划名称虽然没有默认名称了，但是输入框里面要有
  /// 内容呀」——占位提示与校验提示是两件事，这里单独留一个键，校验文案不挪作占位。
  /// 2026-11-17 起新建计划默认预填 [defaultFeedingPlanName]，占位只在清空后出现。
  String get planNameHint => _english ? 'Enter a plan name' : '请输入计划名称';

  /// 新建喂食计划的默认名称：按本地当前小时落到早餐 / 午餐 / 晚餐 / 加餐。
  ///
  /// 2026-11-17 用户口径（逐字）：「新增计划的时候，执行时间默认是当前时间，
  /// 计划名称也有一个默认值」——名称与执行时间取同一个时刻（2026-11-18 起该时刻
  /// 是打开新增页那一刻 +5 分钟）。计划名上限 4 字
  /// （见 [feederPlanNameLimitHint]），英文用 4 字母缩写，避免默认值一进输入框
  /// 就被截成前 4 个字符。
  String defaultFeedingPlanName(int hour) {
    if (hour >= 5 && hour < 11) return _english ? 'Bfst' : '早餐';
    if (hour >= 11 && hour < 14) return _english ? 'Lnch' : '午餐';
    if (hour >= 17 && hour < 21) return _english ? 'Dinr' : '晚餐';
    return _english ? 'Snck' : '加餐';
  }

  /// 未选任何执行日期时的校验提示。
  String get planDayRequiredNotice =>
      _english ? 'Pick at least one day' : '请至少选择一天';

  /// 计划编辑器：执行日期字段标签。
  String get planDaysLabel => _english ? 'Days' : '执行日期';

  /// 计划编辑器：执行时间字段标签。
  String get planTimeLabel => _english ? 'Time' : '执行时间';

  /// 计划编辑器：删除计划入口。
  String get deletePlanLabel => _english ? 'Delete plan' : '删除计划';

  /// 计划编辑器：编辑态保存按钮。
  String get saveChangesLabel => _english ? 'Save changes' : '保存修改';

  /// 删除计划确认弹窗标题（`title` 是服务端计划名，原样展示）。
  String deletePlanTitle(String title) =>
      _english ? 'Delete the "$title" plan?' : '删除「$title」计划？';

  /// 删除计划确认弹窗标题（计划还没有名字时）。
  String get deleteUntitledPlanTitle =>
      _english ? 'Delete this plan?' : '删除该计划？';

  /// 删除喂食计划确认弹窗说明。
  String get deletePlanMessage => _english
      ? 'It will be removed from the device plans and will no longer dispense on schedule.'
      : '删除后该计划将从设备计划中移除，不再按计划出粮。';

  /// 计划保存成功提示（`name` 是服务端计划名，原样展示）。
  String planSavedNotice(String name, int days) => _english
      ? '"$name" plan saved, runs on $days ${days == 1 ? 'day' : 'days'}'
      : '$name计划已保存，将在 $days 天执行';

  /// 计划更新成功提示。
  String planUpdatedNotice(String name) =>
      _english ? '$name plan updated' : '$name计划已更新';

  /// 计划删除成功提示。
  String planDeletedNotice(String title) =>
      _english ? 'Deleted the "$title" plan' : '已删除「$title」计划';

  /// 计划写操作拿不到设备上下文时的提示。
  ///
  /// 装配了真实计划数据源、却没能拿到当前设备的 deviceId（房间入口没带设备、
  /// 设备清单尚未就位）时不发请求：既不能假装成功，也不能落回本地演示态。
  String get planDeviceUnavailableNotice => _english
      ? 'Device info is not ready. Please try again in a moment'
      : '设备信息尚未就绪，请稍后重试';

  // ---------------------------------------------------------------------------
  // 喂食器功能页（`pages/devices_feeder_*.dart`）
  // ---------------------------------------------------------------------------

  /// 设置页「单份重量」标题。
  String get feederPortionWeightTitle => _english ? 'Portion weight' : '单份重量';

  /// 设置页「单份重量」说明。
  String get feederPortionWeightDetail =>
      _english ? 'About 5 g per portion' : '当前每份约 5 g';

  /// 设置页「设备童锁」标题。
  String get feederChildLockTitle => _english ? 'Child lock' : '设备童锁';

  /// 设置页「设备童锁」说明。
  String get feederChildLockDetail =>
      _english ? 'Locks the buttons on the device' : '开启后设备按键将暂时锁定';

  /// 出粮校准按钮的常态文案。
  String get feederCalibrationLabel =>
      _english ? 'Calibrate dispenser' : '出粮校准';

  /// 出粮校准进行中。
  String get feederCalibratingLabel => _english ? 'Calibrating…' : '校准中…';

  /// 出粮校准完成。
  String get feederCalibrationDoneLabel =>
      _english ? 'Calibration done' : '校准完成';

  /// 手动喂食（本地演示链路）成功提示。
  String feederFedNotice(int portions) => _english
      ? 'Done. Dispensed $portions portions (about ${portions * 5} g)'
      : '喂食完成，已出粮 $portions 份（约 ${portions * 5} g）';

  /// 计划页标题 / 计划管理入口。
  String get feederPlansTitle => _english ? 'Feeding plan' : '喂食计划';

  /// 喂食记录页标题。
  String get feederRecordsTitle => _english ? 'Feeding log' : '喂食记录';

  /// 计划页顶部说明。
  String get feederPlanIntro => _english
      ? 'Pick a day to see its plans. The feeder dispenses on schedule.'
      : '选择日期查看当天计划，设备将在设定时间自动出粮。';

  /// 计划页手势提示（跟在 [feederPlanIntro] 后一行，见 [feederPlanIntroWithGestures]）。
  ///
  /// 卡片上的编辑入口不再是一颗独立按钮（整张卡片可点），删除也从编辑页里提了出来，
  /// 两个手势都属于「看不见就发现不了」的那类，必须在页头写清楚。
  String get feederPlanGestureHint => _english
      ? 'Tap a plan to edit it, swipe left on it to delete.'
      : '点击计划卡片可编辑，左滑卡片可删除。';

  /// 计划页顶部说明（原文 + 手势提示，两行）。
  String get feederPlanIntroWithGestures =>
      '$feederPlanIntro\n$feederPlanGestureHint';

  /// 计划卡片左滑露出的删除动作短标签（红底窄条上只放得下一个短词）。
  String get planSwipeDeleteLabel => _english ? 'Delete' : '删除';

  /// 新增计划入口。
  ///
  /// 2026-11-10 用户口径（逐字）：「喂食计划页面，底部按钮不要带周几，就是新增喂食
  /// 计划」→ 同日再改「也不要前面的加号」——按钮文案只保留纯文字「新增喂食计划」，
  /// 既不带当前选中的星期（原来「＋ 新增周一喂食计划」），也不带前缀「＋」/「+」。
  /// 选中的星期仍由列表头「<周几>计划」与空态文案表达。
  String get feederPlanAddLabel => _english ? 'New feeding plan' : '新增喂食计划';

  /// 计划列表头「<周几>计划」。
  String feederPlanDayTitle(String dayLabel) =>
      _english ? '$dayLabel plans' : '$dayLabel计划';

  /// 当天没有喂食计划时的空态。
  String feederPlanEmptyLabel(String dayLabel) =>
      _english ? 'No feeding plans for $dayLabel' : '$dayLabel暂无喂食计划';

  /// 新增喂食计划弹层标题。
  String get newFeederPlanTitle => _english ? 'New feeding plan' : '新增喂食计划';

  /// 编辑喂食计划弹层标题。
  String get editFeederPlanTitle => _english ? 'Edit feeding plan' : '编辑喂食计划';

  /// 保存喂食计划按钮。
  String get saveFeederPlanLabel => _english ? 'Save feeding plan' : '保存喂食计划';

  /// 喂食计划编辑器说明。
  String get feederPlanEditorHint => _english
      ? 'Set the days, time and portions. The feeder dispenses on schedule.'
      : '设置执行日期、时间与份数，保存后设备会按计划自动出粮。';

  /// 喂食计划编辑器：计划名称长度上限提示。
  String get feederPlanNameLimitHint =>
      _english ? 'Up to 4 characters' : '最多 4 个字符';

  /// 喂食计划编辑器：喂食份数字段标签。
  String get feederPortionsLabel => _english ? 'Portions' : '喂食份数';

  /// 计划卡片主标题（`title` 是服务端计划名，原样展示）。
  String feederPlanSummary(String title, int portions) =>
      _english ? '$title · $portions portions' : '$title · $portions 份';

  /// 计划卡片副标题（出粮仓与克数）。
  String feederPlanAmount(int grams) =>
      _english ? 'Bin 01 · about $grams g' : '01 仓 · 约 $grams g';

  /// 计划卡片编辑按钮读屏文案。
  String feederPlanCardSemantics(String dayLabel, String title) => _english
      ? 'Edit the $dayLabel $title feeding plan'
      : '编辑$dayLabel$title喂食计划';

  /// 喂食记录筛选：计划喂食。
  String get feederRecordScheduledFilter => _english ? 'Scheduled' : '计划喂食';

  /// 喂食记录筛选：手动喂食。
  String get feederRecordManualFilter => _english ? 'Manual' : '手动喂食';

  /// 「立即喂食」确认层标题。
  String get feedNowTitle => _english ? 'Feed now' : '立即喂食';

  /// 播放器卡片底栏：今日出粮指标名（服务端当日实际出粮次数）。
  ///
  /// 2026-11-16 用户口径：原来的「今日已喂 0 次」改成「今日出粮 xx 份」；
  /// 同日参考图把这一行拆成「指标名 + 大号数字 + 单位」三段，文案因此拆成
  /// [feedTodayPortionsLabel] / [feedTodayCountValue] / [feedTodayPortionsUnit]。
  String get feedTodayPortionsLabel => _english ? 'Fed' : '今日出粮';

  /// 播放器卡片底栏：今日出粮单位（份）。英文跟数字单复数。
  String feedTodayPortionsUnit(int? count) =>
      _english ? (count == 1 ? 'portion' : 'portions') : '份';

  /// 播放器卡片底栏：今日进食指标名（今日吃播里的真实事件数）。
  ///
  /// 2026-11-16 起同时承担原先喂食器摘要卡「今日进食」那一档文案：摘要卡下线后
  /// 原 `feederTodayIntakeLabel` 已无引用，合并到本 getter，全仓只留这一处
  /// 「今日进食」的译名。英文取紧凑的 `Ate`——底栏一分为二，`Today's intake`
  /// 这类长句在窄屏放不下。
  String get feedTodayIntakeLabel => _english ? 'Ate' : '今日进食';

  /// 播放器卡片底栏：今日进食单位（次）。英文跟数字单复数。
  String feedTodayIntakeUnit(int? count) =>
      _english ? (count == 1 ? 'time' : 'times') : '次';

  /// 播放器卡片底栏：指标数字。
  ///
  /// 2026-11-19 用户口径：「默认空值的地方全部改成默认值 0 加单位」——未加载 /
  /// 无数据时不再留 `—`，按 `0` 展示（单位由 [feedTodayPortionsUnit] /
  /// [feedTodayIntakeUnit] 单独渲染）。
  String feedTodayCountValue(int? count) => count?.toString() ?? '0';

  // ---------------------------------------------------------------------------
  // 每日精彩（摄像头喂食器详情）
  //
  // 区块只展示最新生成 1 段云回看视频（2026-11-17 口径）；「更多」进「每日精彩」
  // 视频列表页（2026-11-25 起为纯列表排列：一行一条、按录制时间倒序、暂不分组），
  // 列表项再进竖屏播放页。数据与
  // 「今日吃播」同源（`GET /coalballpet/devices/events`）。
  // ---------------------------------------------------------------------------

  /// 「每日精彩」区块标题。
  String get dailyHighlightsTitle => _english ? 'Daily highlights' : '每日精彩';

  /// 区块右上角「更多」入口（2026-11-17 起进视频列表页，不再进「回看」页）。
  String get dailyHighlightsMore => _english ? 'More' : '更多';

  /// 「更多」入口读屏。
  String get dailyHighlightsMoreSemantics =>
      _english ? 'See all highlight videos' : '查看全部精彩视频';

  /// 区块加载中（云回看事件还没回来）。
  String get dailyHighlightsLoading =>
      _english ? 'Loading highlights…' : '正在加载精彩视频…';

  /// 区块空态主文案：云回看接口没有返回带视频的事件时，区块仍然展示。
  String get dailyHighlightsEmptyTitle =>
      _english ? 'No highlights yet today' : '今天还没有精彩视频';

  /// 云回看事件加载失败。
  String get dailyHighlightsLoadFailed =>
      _english ? 'Could not load highlights' : '精彩视频加载失败';

  /// 精彩卡片左下角的录制日期（与参考图同一口径：`录制时间 2026/11/16`）。
  String dailyHighlightsRecordedAt(DateTime localDay) {
    final date = '${localDay.year}/${localDay.month}/${localDay.day}';
    return _english ? 'Recorded $date' : '录制时间 $date';
  }

  /// 精彩卡片 / 播放页读屏：说明点开的是哪一天的哪段视频。
  String dailyHighlightsPlaySemantics(DateTime localDay) {
    final date = '${localDay.year}/${localDay.month}/${localDay.day}';
    return _english
        ? 'Play the highlight video recorded $date'
        : '播放 $date 的精彩视频';
  }

  /// 竖屏播放页画面右下角的录制时间（参考图口径：`该视频录制时间：2023/6/20`）。
  String dailyHighlightsPlaybackRecordedAt(DateTime localDay) {
    final date = '${localDay.year}/${localDay.month}/${localDay.day}';
    return _english ? 'Recorded on $date' : '该视频录制时间：$date';
  }

  /// 竖屏播放页右上角的序号（`2 / 3`），数字本身与语言无关。
  String dailyHighlightsPositionLabel(int current, int total) =>
      '$current / $total';

  /// 序号读屏：`第 2 段，共 3 段`。
  String dailyHighlightsPositionSemantics(int current, int total) =>
      _english ? 'Video $current of $total' : '第 $current 段，共 $total 段';

  /// 播放页分享按钮。
  String get shareLabel => _english ? 'Share' : '分享';

  /// 分享能力未开放时的提示（与消息详情同一口径，不做假分享）。
  String get dailyHighlightsShareHint =>
      _english ? 'Sharing is coming soon' : '分享功能即将开放';

  /// 立即喂食：真实链路已下发状态。
  String get feedDispatchedLabel => _english ? 'Sent' : '已下发';

  /// 立即喂食：本地演示完成状态。
  String get feedDoneLabel => _english ? 'Fed' : '喂食完成';

  /// 立即喂食：真实链路成功页文案。
  String feedDispatchedDoneCopy(int portions) => _english
      ? 'Sent $portions portions (about ${portions * 5} g)\nThe device confirmed it. Check the feeding log.'
      : '已下发喂食 $portions 份（约 ${portions * 5} g）\n设备已确认，可在喂食记录查看';

  /// 立即喂食：本地演示成功页文案。
  String feedLocalDoneCopy(int portions) => _english
      ? 'Bin 01 dispensed $portions portions (about ${portions * 5} g)\nThis entry is now in the feeding log.'
      : '已从 01 仓出粮 $portions 份（约 ${portions * 5} g）\n本次记录已同步到喂食记录';

  /// 立即喂食：下发进行中的按钮文案。
  String get feedDispatchingLabel => _english ? 'Dispensing…' : '出粮中…';

  /// 立即喂食：确认按钮文案。
  ///
  /// 2026-11-09 用户口径（逐字）：「确认喂食后面 不要带份数」——份数只在上面的
  /// 步进器里展示，按钮只留「确认喂食（约 X g）」；[portions] 仍用于折算克数。
  String feedConfirmLabel(int portions) =>
      _english ? 'Feed (about ${portions * 5} g)' : '确认喂食（约 ${portions * 5} g）';

  /// 喂食份数取值。
  String portionCountLabel(int portions) => _english
      ? '$portions ${portions == 1 ? 'portion' : 'portions'}'
      : '$portions 份';

  /// 份数折算克数。
  String portionGramsLabel(int grams) =>
      _english ? 'about $grams g' : '约 $grams g';

  /// 减少一份按钮读屏文案。
  String get decreasePortionSemantics => _english ? 'One portion less' : '减少一份';

  /// 增加一份按钮读屏文案。
  String get increasePortionSemantics => _english ? 'One portion more' : '增加一份';

  /// 喂食器卡片「今日喂食」指标名。
  String get feederTodayFeedLabel => _english ? "Today's meals" : '今日喂食';

  /// 喂食器卡片「下次喂食」指标名（详情摘要已不再使用，保留给其它展示位）。
  String get feederNextFeedLabel => _english ? 'Next meal' : '下次喂食';

  /// 喂食器卡片「今日喂食」次数取值。
  String feederFeedCountLabel(int count) =>
      _english ? '$count ${count == 1 ? 'time' : 'times'}' : '$count 次';

  /// 共享入口：扫码加入设备标题。
  String get scanToJoinTitle => _english ? 'Scan to join' : '扫描二维码加入设备';

  /// 分享设备页（`DeviceSharePage`）二维码档的二维码卡标题。
  ///
  /// 用户口径 2026-10-13：「删除扫描二维码加入设备下面的副标题文案，然后主标题改为：
  /// 添加设备扫描二维码」——这一句只服务分享设备页；喂食器分享面板仍用
  /// [scanToJoinTitle]（不在本轮范围内）。
  String get deviceShareQrTitle =>
      _english ? 'Add a device by scanning the QR code' : '添加设备扫描二维码';

  /// 共享入口：扫码加入设备说明。
  String get scanToJoinHint => _english
      ? 'Family members can scan this with the Meiqiu Pet app. The code is valid for 24 hours.'
      : '让家人使用煤球宠物 App 扫描，二维码 24 小时内有效';

  /// 共享入口：保存二维码按钮。
  String get saveQrCodeLabel => _english ? 'Save QR code' : '保存二维码';

  /// 共享入口：二维码保存成功提示。
  String get qrCodeSavedNotice => _english ? 'QR code saved' : '分享二维码已保存';

  /// 共享入口：二维码保存进行中文案（写相册期间按钮上的字）。
  String get savingQrCodeLabel => _english ? 'Saving' : '保存中';

  /// 共享入口：二维码保存失败提示（无相册权限 / 平台不支持 / 相册写入异常）。
  String get qrCodeSaveFailedNotice =>
      _english ? 'Could not save the QR code' : '保存二维码失败，请稍后重试';

  /// 共享入口：账号分享标题。
  ///
  /// 用户口径 2026-10-14：中文「通过账号邀请」→「输入账号邀请」；
  /// 2026-11-23 再次改口（逐字）：「上面的文案改为：输入账号分享」。
  /// 分享设备页与喂食器分享面板共用本键。
  String get inviteByAccountTitle =>
      _english ? 'Enter an account to share' : '输入账号分享';

  /// 共享入口：账号或手机号输入框提示。
  String get accountOrPhoneHint =>
      _english ? 'Enter a Furball account or phone number' : '请输入毛球账号或手机号';

  /// 共享入口的主行动按钮文案。
  ///
  /// 2026-11-23 用户口径（逐字）：「账号分享页面的不应该叫做发送邀请，而是分享设备」。
  String get sendInviteLabel => _english ? 'Share device' : '分享设备';

  /// 账号邀请：账号留空时的校验提示。
  String get inviteAccountRequiredNotice => _english
      ? 'Enter a family member account or phone number'
      : '请输入家人的账号或手机号';

  /// 共享成员删除确认标题（成员名是身份，原样展示）。
  String removeMemberTitle(String name) =>
      _english ? 'Remove $name?' : '删除$name？';

  /// 共享成员删除确认说明。
  String get removeMemberHint => _english
      ? 'They will no longer be able to view or use this device.'
      : '删除后，对方将无法继续查看和使用这台设备。';

  /// 设备分享面板：二维码分享页签。
  String get qrShareTabLabel => _english ? 'QR code' : '二维码分享';

  /// 设备分享面板：账号分享页签。
  String get accountShareTabLabel => _english ? 'Account' : '账号分享';

  /// 分享方式弹层：二维码分享选项说明。
  String get qrShareOptionHint =>
      _english ? 'Generate a QR code for them to scan' : '生成二维码，对方扫码即可加入';

  /// 分享方式弹层：账号分享选项说明。
  String get accountShareOptionHint => _english
      ? 'Invite by their Furball account or phone number'
      : '输入对方毛球账号或手机号，分享这台设备';

  /// 设备分享成员区标题。
  String get sharedWithTitle => _english ? 'Shared with' : '已分享给';

  /// 设备分享成员区说明。
  String get sharedWithHint =>
      _english ? 'They can view and use this device' : '这些家人可以查看和使用设备';

  /// 设备分享成员数量。
  String shareMemberCountLabel(int count) =>
      _english ? '$count ${count == 1 ? 'member' : 'members'}' : '$count 人';

  /// 设备分享成员为空时的占位。
  ///
  /// 用户口径 2026-10-14：「已分享给下面的文案改一下：就是还没有人加入设备分享」——
  /// 不再写「家人」（加入分享的不一定是家人，可能是朋友或临时协作的人）。
  /// 这条同时服务设备分享页与喂食器分享面板的成员区。
  String get noShareMembersHint =>
      _english ? 'No one has joined the device share yet' : '还没有人加入设备分享';

  /// 喂食器分享二维码的读屏文案。
  String get feederShareQrSemantics =>
      _english ? 'Furball Pet Feeder share QR code' : '毛球宠物喂食器分享二维码';

  // ---------------------------------------------------------------------------
  // 猫砂盆功能页（`pages/devices_litter_*.dart`）
  // ---------------------------------------------------------------------------

  /// 如厕记录页标题。
  String get litterRecordsTitle => _english ? 'Toilet log' : '如厕记录';

  /// 如厕记录页顶部说明。
  String get litterRecordsIntro => _english
      ? 'The device logs when your cat goes, how long it stays and weight changes.'
      : '设备会自动记录如厕时间、停留时长和体重变化。';

  /// 如厕记录筛选：今天。
  String get litterFilterToday => _english ? 'Today' : '今天';

  /// 如厕记录筛选：近 7 天。
  String get litterFilterLast7Days => _english ? 'Last 7 days' : '近 7 天';

  /// 清理计划页标题。
  String get litterPlansTitle => _english ? 'Cleaning plan' : '清理计划';

  /// 清理计划页顶部说明。
  String get litterPlanIntro => _english
      ? 'Pick a day to see its plans. The litter box cleans after your pet leaves.'
      : '选择日期查看当天计划，猫砂盆会在宠物离开后按设定自动清理。';

  /// 新增清理计划入口（`dayLabel` 为星期展示名）。
  String litterPlanAddLabel(String dayLabel) =>
      _english ? '+ New $dayLabel cleaning plan' : '＋ 新增$dayLabel清理计划';

  /// 清理计划列表头「<周几>计划」。
  String litterPlanDayTitle(String dayLabel) =>
      _english ? '$dayLabel plans' : '$dayLabel计划';

  /// 当天没有清理计划时的空态。
  String get litterPlanEmptyLabel =>
      _english ? 'No cleaning plans for this day' : '当天暂无清理计划';

  /// 删除清理计划确认弹窗说明。
  String get litterDeletePlanHint => _english
      ? 'It will be removed from the device plans and will no longer clean on schedule.'
      : '删除后该计划将从设备计划中移除，不再按计划清理。';

  /// 删除清理计划成功提示（计划还没有名字时）。
  String get litterPlanDeletedNotice =>
      _english ? 'Cleaning plan deleted' : '已删除清理计划';

  /// 新增清理计划弹层标题。
  String get newLitterPlanTitle => _english ? 'New cleaning plan' : '新增清理计划';

  /// 编辑清理计划弹层标题。
  String get editLitterPlanTitle => _english ? 'Edit cleaning plan' : '编辑清理计划';

  /// 保存清理计划按钮。
  String get saveLitterPlanLabel => _english ? 'Save cleaning plan' : '保存清理计划';

  /// 清理计划编辑器说明。
  String get litterPlanEditorHint => _english
      ? 'Set the days, time and cleaning delay. The litter box then cleans on schedule.'
      : '设置执行日期、时间与清理延迟，保存后猫砂盆会按计划自动清理。';

  /// 清理计划编辑器：清理延迟字段标签。
  String get litterDelayLabel => _english ? 'Cleaning delay' : '清理延迟';

  /// 清理计划卡片副标题（宠物离开后多少分钟执行）。
  String litterPlanDelayDetail(int minutes) => _english
      ? 'Runs $minutes min after your pet leaves'
      : '宠物离开 $minutes 分钟后执行';

  /// 清理延迟下拉项（宠物离开后多少分钟）。
  String litterPlanDelayOptionLabel(int minutes) =>
      _english ? '$minutes min after your pet leaves' : '宠物离开 $minutes 分钟后';

  /// 清理计划卡片编辑按钮读屏文案。
  String litterPlanCardSemantics(String dayLabel, String title) => _english
      ? 'Edit the $dayLabel $title cleaning plan'
      : '编辑$dayLabel$title清理计划';

  /// 「立即清理」弹层标题。
  String get cleanNowTitle => _english ? 'Clean now' : '立即清理';

  /// 「立即清理」弹层关闭按钮读屏文案。
  String get closeCleanNowSemantics =>
      _english ? 'Close the clean now dialog' : '关闭立即清理弹窗';

  /// 「立即清理」弹层的状态标题。
  String litterCleanStatusTitle({
    required bool working,
    required bool commandMode,
  }) {
    if (working) {
      return commandMode
          ? (_english ? 'Sending command' : '正在下发指令')
          : (_english ? 'Cleaning' : '正在清理');
    }
    return _english ? 'Litter box is clean' : '猫砂盆洁净可用';
  }

  /// 「立即清理」弹层的状态说明。
  String litterCleanStatusDetail({
    required bool working,
    required bool commandMode,
  }) {
    if (working) {
      return commandMode
          ? (_english
                ? 'Sending the cleaning command to the server, please wait.'
                : '正在把清理指令发送到服务端，请稍候。')
          : (_english
                ? 'The drum is separating clumps. Do not unplug.'
                : '滚筒正在分离结团，请勿断电');
    }
    return _english
        ? 'Make sure no pet is inside before you start.'
        : '开始前请确认猫砂盆内没有宠物。';
  }

  /// 「立即清理」弹层状态行的短标题。
  String litterCleanShortStatus({required bool commandMode}) => commandMode
      ? (_english ? 'Sending' : '指令下发中')
      : (_english ? 'Device is fine' : '设备运行正常');

  /// 「立即清理」弹层：上次清理时间（演示占位值）。
  String get litterLastCleanLabel =>
      _english ? 'Last cleaned at 09:14' : '上次清理于 09:14';

  /// 「开始清理」按钮。
  String get startCleanLabel => _english ? 'Start cleaning' : '开始清理';

  /// 清理指令已下发状态。
  String get litterCleanDispatchedLabel => _english ? 'Sent' : '已下发';

  /// 清理完成状态。
  String get litterCleanDoneLabel => _english ? 'Cleaning done' : '清理完成';

  /// 清理成功页说明。
  String litterCleanDoneCopy({required bool commandMode}) => commandMode
      ? (_english
            ? 'Cleaning command sent. Check the device page for progress.'
            : '清理指令已下发，设备执行后可在设备页查看')
      : (_english
            ? 'Took 48 seconds. Waste bin is at 36%.'
            : '本次用时 48 秒，集便仓当前 36%');

  /// 猫砂盆：清理指令名称（用于「指令已下发」提示的组成）。
  String get litterCleanCommandLabel => _english ? 'Cleaning command' : '清理指令';

  /// 猫砂盆卡片 / 弹层：排泄物存储量。
  String get litterWasteLabel => _english ? 'Waste storage' : '排泄物存储量';

  /// 猫砂盆卡片 / 弹层：猫砂余量。
  String get litterSandLabel => _english ? 'Litter left' : '猫砂余量';

  /// 猫砂盆：容量正常。
  String get litterWasteNormalDetail => _english ? 'Capacity is fine' : '容量正常';

  /// 猫砂盆：余量充足。
  String get litterSandEnoughDetail => _english ? 'Plenty left' : '余量充足';

  /// 猫砂盆卡片的读屏文案（演示占位数值）。
  String get litterStatusSemantics => _english
      ? 'Litter box status, waste storage 34%, litter left 76%'
      : '猫砂盆状态，排泄物存储量 34%，猫砂余量 76%';

  /// 猫砂盆卡片：今日如厕次数取值。
  String litterVisitCountLabel(int count) =>
      _english ? '$count ${count == 1 ? 'visit' : 'visits'}' : '$count 次';

  /// 猫砂盆卡片：今日如厕指标名。
  String get litterTodayVisitsLabel => _english ? "Today's visits" : '今日如厕';

  // ---------------------------------------------------------------------------
  // 项圈链路（详情卡 / 快捷功能 / 设置 / 地图 / tab）
  //
  // 口径同 §「设备页」：设备兜底名（`毛球项圈`）、宠物名、刷新档位值（`30 秒`）、
  // 围栏 id / 坐标 / 半径都是**值**，保持中文；此处只收录页面写死、纯展示的中文。
  // ---------------------------------------------------------------------------

  /// 项圈头像读屏：设备未关联宠物。
  String get collarLinkedPetPlaceholder => _english ? 'Collar pet' : '项圈关联宠物';

  /// 项圈头像读屏：已关联宠物。
  String collarLinkedPetSemantics(String name) =>
      _english ? 'Linked pet $name' : '关联宠物 $name';

  /// 项圈详情地图卡读屏。
  String get collarMapDetailSemantics =>
      _english ? 'View the pet map' : '查看毛球地图详情';

  /// 项圈详情地图卡上的「进入地图」胶囊。
  String get collarMapEnterLabel => _english ? 'Open map' : '进入地图';

  /// 地图加载中占位（项圈卡片 / 详情 / 轨迹 / 围栏共用）。
  String get mapLoadingLabel => _english ? 'Loading map…' : '地图加载中…';

  /// 项圈运动卡：正在同步统计。
  String get collarActivitySyncing => _english ? 'Syncing…' : '同步中…';

  /// 项圈运动卡：统计暂不可用。
  String get collarActivityUnavailable =>
      _english ? 'Activity stats unavailable' : '运动统计暂不可用';

  /// 项圈运动卡：副标题里的同步时刻。
  String collarActivitySyncedAt(String clock) =>
      _english ? 'Synced $clock' : '$clock 同步';

  /// 项圈运动卡标题。
  String get collarTodayActivityTitle => _english ? "Today's activity" : '今日运动';

  /// 项圈运动卡：运动时长指标名。
  String get collarDurationLabel => _english ? 'Duration' : '运动时长';

  /// 项圈运动卡：运动距离指标名。
  String get collarDistanceLabel => _english ? 'Distance' : '运动距离';

  /// 项圈运动卡：与昨日对比（多 / 少 / 持平）。
  String collarDurationMoreThanYesterday(int minutes) =>
      _english ? '$minutes min more than yesterday' : '较昨日多 $minutes 分钟';

  String collarDurationLessThanYesterday(int minutes) =>
      _english ? '$minutes min less than yesterday' : '较昨日少 $minutes 分钟';

  String get collarDurationSameAsYesterday =>
      _english ? 'Same as yesterday' : '与昨日持平';

  /// 时长展示：分钟 / 小时 / 小时+分钟。
  String collarDurationMinutes(int minutes) =>
      _english ? '$minutes min' : '$minutes 分钟';

  String collarDurationHours(int hours) => _english ? '$hours hr' : '$hours 小时';

  String collarDurationHoursMinutes(int hours, int minutes) =>
      _english ? '$hours hr $minutes min' : '$hours 小时 $minutes 分钟';

  /// 项圈当前体温卡标题。
  String get collarTemperatureTitle => _english ? 'Body temperature' : '当前体温';

  /// 项圈当前体温地图胶囊里的短标签（不单独成句）。
  String get collarTemperatureShortLabel => _english ? 'Temp' : '体温';

  /// 项圈体表温度卡：设备上报正常（无高温告警）。
  String get collarTemperatureNormal => _english ? 'Normal' : '正常';

  /// 项圈体表温度卡：设备当前处于高温告警状态。
  String get collarTemperatureHigh => _english ? 'High temp' : '高温中';

  /// 项圈体表温度卡：设备从未上报过体表温度。
  ///
  /// 2026-11-19 用户口径：地图胶囊里只写「暂无数据」看不出是哪一项没数据，
  /// 文案要把「体温」写全（胶囊短标签只有「体温」两字，前面还跟着 0.0℃）。
  String get collarTemperatureEmpty =>
      _english ? 'No temperature data' : '暂无体温数据';

  /// 项圈体表温度卡：正在同步。
  String get collarTemperatureLoading => _english ? 'Syncing…' : '正在同步…';

  /// 项圈体表温度卡：同步失败。
  String get collarTemperatureFailed => _english ? 'Sync failed' : '同步失败';

  /// 项圈体表温度卡：同步失败后的重试引导。
  String get collarTemperatureRetry => _english ? 'Tap to retry' : '点击重试';

  /// 项圈体表温度卡：没有采样时刻时的副标题占位符（时间不属于「0 + 单位」）。
  ///
  /// 主值不再用它：无数据 / 加载中 / 失败时按 [collarTemperatureCelsius] 的
  /// `0.0℃` / `0.0 °C` 展示。
  String get collarTemperaturePlaceholder => '—';

  /// 项圈体表温度主值：接口给原始 double，展示保留 1 位小数。
  String collarTemperatureCelsius(double celsius) {
    final value = celsius.toStringAsFixed(1);
    // 中文按用户口径贴紧单位（`38.6℃`），英文按英文排版留一个空格（`38.6 °C`）。
    return _english ? '$value °C' : '$value℃';
  }

  /// 项圈体表温度卡副标题里的采样时刻（`reportedAtMilliseconds` 的本地 HH:mm）。
  String collarTemperatureSyncedAt(String clock) =>
      _english ? 'Last synced $clock' : '$clock 最近同步';

  /// 项圈体表温度卡读屏：标题 + 数值 + 状态 + 采样时刻（没有的项自动略过）。
  String collarTemperatureSemantics({
    String? value,
    String? status,
    String? detail,
  }) {
    final parts = <String>[collarTemperatureTitle, ?value, ?status, ?detail];
    return parts.join(_english ? ', ' : '，');
  }

  /// 项圈体表温度卡失败态读屏：同步失败 + 点击重试。
  String get collarTemperatureFailureSemantics => _english
      ? '$collarTemperatureFailed, $collarTemperatureRetry'
      : '$collarTemperatureFailed，$collarTemperatureRetry';

  /// 项圈详情 tab 顶栏标题（顺序同 `DeviceKind.collar.detailActions` 的 4 个 tab）。
  List<String> get collarTabTitles => _english
      ? const ['Map', 'Movement route', 'Safety fence', 'Quick actions']
      : const ['地图', '运动轨迹', '安全围栏', '快捷功能'];

  /// 顶栏「选择运动轨迹日期」按钮读屏。
  String get selectCollarRouteDateSemantics =>
      _english ? 'Pick a movement route date' : '选择运动轨迹日期';

  /// 项圈快捷功能页：没有可用项圈设备。
  String get collarNoDeviceNotice =>
      _english ? 'No collar available' : '暂无可用项圈设备';

  /// 项圈快捷功能页：一键报警已发送。
  String get collarAlarmSentNotice => _english ? 'Alarm sent' : '声光报警已发送';

  /// 项圈快捷功能页：持续报警开关提示（预览态即时反馈）。
  String get collarContinuousAlarmOnNotice =>
      _english ? 'Continuous alarm on' : '已开启持续报警';

  String get collarContinuousAlarmOffNotice =>
      _english ? 'Continuous alarm off' : '已关闭持续报警';

  /// 项圈报警指令名（拼进「xx已下发」提示）。
  String get collarAlarmStartCommand => _english ? 'Start alarm' : '开启报警指令';

  String get collarAlarmStopCommand => _english ? 'Stop alarm' : '停止报警指令';

  /// 快捷功能页里的「设备设置」入口卡。
  String get deviceSettingsEntryDetail =>
      _english ? 'Name, linked pet, sharing and unbinding' : '设备名称、绑定宠物、分享与解绑';

  String deviceSettingsEntrySemantics(String deviceName) =>
      _english ? '$deviceName settings' : '$deviceName设置';

  /// 声光报警卡。
  String get collarAlarmCardTitle => _english ? 'Sound & light alarm' : '声光报警';

  String get collarAlarmCardDetail => _english
      ? 'Ring and flash the collar to find your pet fast'
      : '让项圈响铃并发光，快速找到毛球';

  String get collarAlarmStartLabel => _english ? 'Start alarm' : '开启声光报警';

  String get collarContinuousAlarmTitle =>
      _english ? 'Continuous alarm' : '持续报警';

  String get collarContinuousAlarmDetail =>
      _english ? 'Keeps alarming until you switch it off' : '开启后设备持续报警，关闭即停止';

  /// 项圈设置页：「绑定宠物」行。
  String get linkedPetTitle => _english ? 'Linked pet' : '绑定宠物';

  /// 项圈设置页「绑定宠物」行：未绑定时右侧的动作文案（用户口径 2026-10-14
  /// 要求去掉右箭头，因此用文字而不是「›」表达可点）。
  String get linkedPetBindAction => _english ? 'Link' : '去绑定';

  /// 「绑定宠物」整行的读屏文案。
  ///
  /// [bound] 用于「已绑定但宠物名字暂时取不到」的兜底（宠物列表还没加载完时）。
  String linkedPetRowSemantics(String? petName, {bool bound = false}) {
    final name = petName?.trim() ?? '';
    if (name.isNotEmpty) {
      return _english ? 'Linked pet $name. Tap to change' : '已绑定 $name，点击可更换';
    }
    if (bound) {
      return _english ? 'Pet linked. Tap to change' : '已绑定宠物，点击可更换';
    }
    return _english ? 'No pet linked. Tap to link one' : '尚未绑定宠物，点击去绑定';
  }

  /// 项圈设置页「绑定宠物」弹层：正在绑定。
  String get linkedPetBinding => _english ? 'Linking…' : '正在绑定…';

  /// 项圈设置页「绑定宠物」弹层：账号还没有宠物（标题）。
  String get linkedPetEmptyTitle => _english ? 'No pets yet' : '还没有宠物';

  /// 项圈设置页「绑定宠物」弹层：空态里的「去添加宠物」。
  String get linkedPetAddPetAction => _english ? 'Add a pet' : '去添加宠物';

  /// 项圈设置页「绑定宠物」弹层：标题。
  ///
  /// 用户口径 2026-12-02（逐字）：「列表条目给的特别小，也没有标题，头像也特别小」——
  /// 此前有宠物时弹层只有一枚关闭键，这次补上标题。
  String get linkedPetSheetTitle => _english ? 'Choose a pet' : '选择宠物';

  /// 项圈设置页「绑定宠物」弹层：账号还没有宠物时的说明。
  String get linkedPetEmptyHint => _english
      ? 'Add a pet first, then link it to this collar'
      : '先添加一只宠物，再把项圈绑定到它';

  /// 项圈设置页「绑定宠物」弹层：列表行副标题里的物种名（宠物没填品种时兜底）。
  String get linkedPetKindDog => _english ? 'Dog' : '狗狗';

  String get linkedPetKindCat => _english ? 'Cat' : '猫咪';

  String get linkedPetKindPet => _english ? 'Pet' : '宠物';

  /// 项圈设置页「绑定宠物」弹层：列表行副标题（品种 / 物种 · 年龄）。
  ///
  /// [kindLabel] 由调用方决定用品种展示名还是物种名；[ageYears] 缺失或为 0
  /// （服务端没填档案 / 不到一岁）时只输出前半段，不摆「年龄未知」「0 岁」这类占位。
  String linkedPetMeta(String kindLabel, {int? ageYears}) {
    final kind = kindLabel.trim();
    final years = ageYears;
    final age = years == null || years <= 0
        ? ''
        : (_english ? '$years yrs' : '$years 岁');
    if (kind.isEmpty) return age;
    if (age.isEmpty) return kind;
    return '$kind · $age';
  }

  /// 首次绑定宠物前的二次确认（标题）。
  ///
  /// 用户口径 2026-12-03（逐字）：「选择某只宠物时要增加二次确认是否绑定到 xx 上，
  /// 然后让用户点击确认或者取消，不要直接绑定防止误触」——此前只有「换绑」才确认，
  /// 首次绑定点了就发请求；现在两条路径都先确认。
  String get linkedPetBindConfirmTitle =>
      _english ? 'Link this pet?' : '确认绑定宠物？';

  /// 首次绑定宠物前的二次确认（正文）：用户口径里的「是否绑定到 xx 上」。
  ///
  /// [targetName] 为空（宠物列表还没拿到这只宠物）时退回不点名的说法。
  String linkedPetBindConfirmMessage(String targetName) {
    final target = targetName.trim();
    if (target.isEmpty) {
      return _english ? 'Link this collar to this pet?' : '确认把这台项圈绑定到这只宠物上吗？';
    }
    return _english ? 'Link this collar to $target?' : '确认把这台项圈绑定到「$target」上吗？';
  }

  /// 首次绑定宠物前的二次确认（确认按钮）。
  String get linkedPetBindConfirmAction => _english ? 'Link' : '确认绑定';

  /// 换绑宠物前的二次确认（标题）。
  String get linkedPetRebindConfirmTitle =>
      _english ? 'Change linked pet?' : '确认换绑宠物？';

  /// 换绑宠物前的二次确认（正文）：尽量把当前宠物与目标宠物都写清楚。
  String linkedPetRebindConfirmMessage(String currentName, String targetName) {
    final current = currentName.trim();
    final target = targetName.trim();
    if (current.isNotEmpty && target.isNotEmpty) {
      return _english
          ? 'This collar is linked to $current. Change it to $target?'
          : '这台项圈当前绑定「$current」，确认换绑到「$target」吗？';
    }
    if (target.isNotEmpty) {
      return _english
          ? 'Change this collar to $target?'
          : '确认把项圈的绑定宠物换到「$target」吗？';
    }
    if (current.isNotEmpty) {
      return _english
          ? 'This collar is linked to $current. Change it?'
          : '这台项圈当前绑定「$current」，确认换绑吗？';
    }
    return _english
        ? 'Change the pet linked to this collar?'
        : '确认换绑这台项圈的绑定宠物吗？';
  }

  /// 换绑宠物前的二次确认（确认按钮）。
  String get linkedPetRebindConfirmAction => _english ? 'Change' : '确认换绑';

  /// 绑定宠物成功的提示。
  String linkedPetBoundNotice(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return _english ? 'Pet linked' : '已绑定宠物';
    return _english ? 'Linked to $trimmed' : '已绑定到 $trimmed';
  }

  /// 绑定宠物失败的提示（按后端错误码 / 失败分支映射）。
  String linkedPetBindFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.unauthenticated => _sessionExpired,
      DeviceFailureKind.permissionDenied =>
        _english ? 'Only the device owner can link a pet' : '仅设备所有者可绑定宠物',
      DeviceFailureKind.notFound => _deviceGone,
      DeviceFailureKind.validation =>
        _english
            ? 'That pet is not valid. Choose another one'
            : '宠物信息不合法，请重新选择',
      DeviceFailureKind.conflict =>
        _english
            ? 'This device cannot be linked to a pet right now'
            : '这台设备暂时不能绑定宠物',
      DeviceFailureKind.rateLimited => _tooManyRequests,
      DeviceFailureKind.timeout =>
        _english ? 'Linking timed out. Try again' : '绑定超时，请稍后重试',
      DeviceFailureKind.connection => _networkUnreachable,
      DeviceFailureKind.serviceUnavailable => _deviceServiceUnavailable,
      DeviceFailureKind.contract => _deviceDataUnreadable,
      DeviceFailureKind.unsupportedPlatform =>
        _english ? 'Linking a pet is unavailable here' : '当前平台暂不支持绑定宠物',
      DeviceFailureKind.sessionStorage => _sessionUnreadable,
      DeviceFailureKind.cancelled => '',
      DeviceFailureKind.deviceRejected =>
        _english
            ? 'The device rejected this request. Try again later'
            : '设备拒绝了本次请求，请稍后重试',
      DeviceFailureKind.unknown =>
        _english ? 'Linking failed. Try again' : '绑定失败，请稍后重试',
    };
  }

  /// 添加设备流程的命名页：账号还没有宠物时的标题（友好空态，不是报错）。
  String get linkedPetAddFlowEmptyTitle => _english ? 'No pets yet' : '还没有添加宠物';

  /// 添加设备流程的命名页：账号还没有宠物时的说明（先绑设备、之后再补绑宠物）。
  ///
  /// 用户口径 2026-12-02：「不要给用户一个重试按钮，好像是报错了一样的感觉」
  /// ——空态只讲清楚「先绑设备也没关系」，重试只留给真正的列表加载失败。
  String get linkedPetAddFlowEmptyHint => _english
      ? 'That is okay — bind the device now, and add a pet right after'
      : '先绑定设备也没关系，绑定完成后再添加就可以啦';

  /// 添加设备流程的命名页：宠物列表加载失败时的说明（保留重试入口）。
  String get linkedPetAddFlowLoadFailedHint =>
      _english ? 'Your pet list did not load. Try again' : '宠物列表没加载出来，点这里再试一次';

  /// 添加设备流程的命名页：宠物列表还在加载。
  String get linkedPetListLoadingNotice =>
      _english ? 'Loading your pets. Try again shortly' : '宠物列表加载中，请稍候';

  /// 添加设备流程的命名页：宠物列表加载失败。
  String get linkedPetListLoadFailedNotice =>
      _english ? 'Could not load your pets. Try again' : '宠物列表加载失败，请重试';

  /// 设置页：「最近同步」行标签。
  String get lastSyncLabel => _english ? 'Last sync' : '最近同步';

  /// 同步时间：今天 / 月日 + 时刻。
  String todayAtTime(String time) => _english ? 'Today $time' : '今天 $time';

  String monthDayAtTime(int month, int day, String time) =>
      _english ? '$month/$day $time' : '$month月$day日 $time';

  /// 退出设备分享后的提示（`pages/devices_collar_settings.dart` 口径）。
  String get leftDeviceShareNotice =>
      _english ? 'You left the device share' : '已退出设备分享';

  // ---------------------------------------------------------------------------
  // 安全围栏（管理页 / 预览页 / 编辑器 / 名称弹层 / 围栏 controller）
  //
  // 围栏 id、坐标、半径数值、多边形点位都是**值**；这里只收录展示文案与
  // 失败提示（管理页与 controller 各自按自己的映射表取用）。
  // ---------------------------------------------------------------------------

  /// 围栏失败提示：设备不是项圈。
  String get collarFenceTypeMismatch => _english
      ? 'This device is not a collar, the safety fence is not supported'
      : '当前设备不是项圈，不支持安全围栏';

  /// 围栏失败提示：无权限。
  String get collarFencePermissionDenied =>
      _english ? 'You cannot manage safety fences' : '你没有权限管理安全围栏';

  /// 围栏失败提示：设备不存在。
  String get collarFenceDeviceMissing =>
      _english ? 'The device no longer exists' : '设备不存在';

  /// 围栏失败提示：围栏不存在。
  String get collarFenceMissing =>
      _english ? 'The fence no longer exists or was deleted' : '围栏不存在或已被删除';

  /// 围栏失败提示：数量超限 / 状态不允许。
  String get collarFenceLimitReached =>
      _english ? 'Too many fences, or the fence is busy' : '围栏数量超限或状态不允许';

  /// 围栏失败提示：幂等冲突。
  String get collarFenceConflict =>
      _english ? 'Conflicting action. Try again later' : '操作冲突，请稍后重试';

  /// 围栏失败提示：服务不可用。
  String get collarFenceUnavailable => _english
      ? 'The fence service is temporarily unavailable. Try again later'
      : '围栏服务暂时不可用，请稍后重试';

  /// 围栏失败提示：保存入参不合法（围栏管理页口径）。
  String get collarFenceSaveInvalidRequest => _english
      ? 'Save failed: invalid request. Check the fence name and radius, then try again'
      : '保存失败：请求参数有误，请检查围栏名称与半径后重试';

  /// 围栏失败提示：登录态失效。
  String get collarFenceAuthExpired => _sessionExpired;

  /// 围栏失败提示：参数有误。
  String get collarFenceInvalidParams => _english
      ? 'Invalid fence settings, please check and try again'
      : '围栏参数有误，请检查后重试';

  /// 围栏失败提示：状态已变化。
  String get collarFenceStateChanged => _english
      ? 'The fence state changed, please refresh and try again'
      : '围栏状态已变化，请刷新后重试';

  /// 围栏失败提示：网络异常。
  String get collarFenceNetworkError => _networkGlitch;

  /// 围栏失败提示：数据无法读取。
  String get collarFenceDataUnavailable =>
      _english ? 'Fence data could not be read' : '围栏数据暂时无法读取';

  /// 围栏失败提示：兜底。
  String get collarFenceActionFailed =>
      _english ? 'The action failed. Try again later' : '操作失败，请稍后重试';

  /// 围栏「最近更新」：今天 HH:mm（非同日走纯数字日期格式，无需翻译）。
  String collarFenceUpdatedToday(String clock) =>
      _english ? 'Today $clock' : '今天 $clock';

  /// 围栏管理页：空态 / 加载态 / 重新加载。
  String get collarFenceEmptyLabel =>
      _english ? 'No safety fence saved yet' : '还没有已保存的安全围栏';

  String get collarFenceLoadingLabel =>
      _english ? 'Loading safety fences…' : '安全围栏加载中…';

  String get collarFenceReloadLabel => _english ? 'Reload' : '重新加载';

  /// 围栏相关页顶栏标题。
  String get collarFenceTitle => _english ? 'Safety fence' : '安全围栏';

  String get collarFencePreviewTitle => _english ? 'Fence preview' : '围栏预览';

  String get collarFenceCreateTitle => _english ? 'New safety fence' : '新建安全围栏';

  String get collarFenceRadiusModeTitle => _english ? 'Radius' : '半径';

  /// 与上面的 [collarFenceRadiusModeTitle] 同为「半径 / 自定义」短标签：编辑页
  /// 顶栏标题、编辑器分段控件与围栏卡片类型标签三处共用（用户口径 2026-10-13）。
  String get collarFenceCustomModeTitle => _english ? 'Custom' : '自定义';

  /// 预览入口（胶囊 + 读屏）与删除入口读屏。
  String get collarFencePreviewLabel => _english ? 'Preview' : '预览';

  String get collarFenceDeleteSemantics =>
      _english ? 'Delete safety fence' : '删除安全围栏';

  /// 删除确认弹窗。
  String get collarFenceDeleteConfirmTitle =>
      _english ? 'Delete this fence?' : '确认是否删除？';

  String get collarFenceDeleteConfirmMessage => _english
      ? 'This cannot be undone. Delete this safety fence?'
      : '删除后无法恢复，确定要删除该安全围栏吗？';

  /// 围栏列表卡：开关状态。
  String get collarFenceEnabledLabel => _english ? 'On' : '已开启';

  String get collarFenceDisabledLabel => _english ? 'Off' : '已关闭';

  /// 半径展示单位（数值仍是值，只有单位翻译）。
  String collarFenceMeters(int meters) => _english ? '$meters m' : '$meters 米';

  String collarFenceKilometers(String value) =>
      _english ? '$value km' : '$value 公里';

  /// 编辑器：安全半径 / 重新设置 / 保存。
  String get collarFenceRadiusLabel => _english ? 'Safety radius' : '安全半径';

  String get collarFenceResetLabel => _english ? 'Reset' : '重新设置';

  /// 编辑器主行动按钮（用户口径 2026-10-13：由「保存围栏」缩成「保存」）；
  /// 同一条文案兼作读屏标签。
  String get collarFenceSaveLabel => _english ? 'Save' : '保存';

  /// 围栏名称字段与示例文案。
  String get collarFenceNameLabel => _english ? 'Name' : '名称';

  String get collarFenceNameHint => _english ? 'e.g. Near home' : '例如：家附近';

  String get collarFenceNameDialogTitle =>
      _english ? 'Name this fence' : '设置围栏名称';

  String get collarFenceNameDialogDetail => _english
      ? 'Give this safety fence a name you can recognize'
      : '给这个安全围栏起一个容易识别的名称';

  String get collarFenceNameFieldLabel => _english ? 'Name' : '名称';

  String get collarFenceNameFieldHint =>
      _english ? 'e.g. Home safety fence' : '例如：家庭安全围栏';

  String get collarFenceNameHudPlaceholder =>
      _english ? 'Set a fence name' : '设置围栏名称';

  /// 围栏名称命中内容安全词表时的提示（2026-11-17 新增）。
  ///
  /// 判定口径见 `data/content_safety.dart` 的 `shortNameContainsSensitive`；
  /// 服务端 `device_rpc` 的围栏创建 / 更新用同一套词表独立判定。
  String get collarFenceNameSensitive => _english
      ? 'That fence name contains blocked words. Please pick another one'
      : '围栏名称包含敏感词，请重新填写';

  /// 自定义围栏点位提示。
  String collarFencePointsFull(int max) =>
      _english ? 'All $max points used, that\'s the max!' : '点位已满，最多 $max 个呦～';

  String collarFencePointsRemaining(int remaining) =>
      _english ? '$remaining points left' : '还可添加 $remaining 个点位';

  String collarFencePointsLimitToast(int max) => _english
      ? 'You can only draw $max points, and they are all used!'
      : '最多只能画 $max 个点位呦，已经满啦～';

  /// 地图上的「家」标注。
  String get collarFenceHomeMarker => _english ? 'Home' : '家';

  /// 围栏 controller 提示。
  String get collarFenceEnabledNotice =>
      _english ? 'Safety fence on' : '已启用安全围栏';

  String get collarFenceDisabledNotice =>
      _english ? 'Safety fence off' : '已停用安全围栏';

  String get collarFenceNameRequiredNotice =>
      _english ? 'Enter a fence name' : '请输入围栏名称';

  String collarFenceTooSmallNotice(int radiusMeters) => _english
      ? 'This custom fence is too small (radius about $radiusMeters m). Make it larger before saving'
      : '自定义围栏过小，当前等效半径 $radiusMeters 米，请扩大范围后再保存';

  String get collarFenceSavedNotice =>
      _english ? 'Safety fence saved' : '安全围栏已保存';

  String get collarFenceDeletedNotice =>
      _english ? 'Safety fence deleted' : '已删除安全围栏';

  // ---------------------------------------------------------------------------
  // 项圈地图页 / 运动轨迹页
  // ---------------------------------------------------------------------------

  /// 地图宠物气泡的兜底文案。
  String get collarPetCurrentLocation =>
      _english ? "Your pet's location" : '毛球当前位置';

  /// 运动轨迹页顶栏标题。
  String get collarRouteTitle => _english ? 'Movement route' : '运动轨迹';

  /// 运动轨迹页：地图已先渲染、轨迹接口还在返回时的顶部提示。
  ///
  /// 用户口径 2026-12-10：「先加载地图，如果轨迹接口响应慢就提示一个正在绘制
  /// 轨迹，不要是一个白屏加载的界面效果」。
  String get collarRouteDrawingTrack =>
      _english ? 'Drawing the movement track…' : '正在绘制轨迹…';

  /// 运动轨迹页空态（今日没有轨迹数据）：告诉用户今天没有轨迹。
  ///
  /// 右侧还有 [collarRouteEmptySwitchDateAction]「切换日期」按钮，合起来就是
  /// 「今天没有运动轨迹，可切换日期查看其他日期」，整条只占一行。
  String get collarRouteEmptyTodayTitle =>
      _english ? 'No movement track today' : '今天没有运动轨迹';

  /// 运动轨迹页空态（所选历史日期没有轨迹数据）：中文 `8/12 没有运动轨迹`。
  ///
  /// 日期口径沿用工程既有数字式写法（`M/D`），不引 `intl` 的月份名。
  String collarRouteEmptyDateTitle(DateTime date) => _english
      ? 'No movement track on ${date.month}/${date.day}'
      : '${date.month}/${date.day} 没有运动轨迹';

  /// 运动轨迹页空态按钮：打开日期选择弹层。
  String get collarRouteEmptySwitchDateAction =>
      _english ? 'Switch date' : '切换日期';

  /// 历史轨迹未开通弹窗。
  String get collarRouteLockedTitle =>
      _english ? 'Route history not unlocked' : '历史轨迹未开通';

  String get collarRouteLockedDetail => _english
      ? 'The movement route for this date is not available yet.'
      : '该日期运动轨迹暂未开通。';

  /// 通用「知道了」按钮。
  String get gotItLabel => _english ? 'Got it' : '知道了';

  /// 地图右侧功能按钮的展示文案与读屏文案。
  String get collarMapPetLocateLabel => _english ? 'Pet' : '宠物定位';

  String get collarMapPetLocateSemantics =>
      _english ? 'Locate your pet' : '定位到宠物当前位置';

  String get collarMapTrackSemantics =>
      _english ? 'View the movement route' : '查看运动轨迹';

  String get collarMapFenceShowSemantics =>
      _english ? 'Show the safety fence' : '显示安全围栏';

  String get collarMapFenceHideSemantics =>
      _english ? 'Hide the safety fence' : '隐藏安全围栏';

  String get collarMapMyLocateLabel => _english ? 'Me' : '我的定位';

  String get collarMapMyLocateSemantics => _english ? 'Locate me' : '定位到我的当前位置';

  /// 地图页定位状态条：正在向设备要宠物的位置（设备侧要 7~9 秒才上报）。
  ///
  /// 用户口径 2026-12-02：「正在定位设备…」改成「正在定位宠物…」，并且在提示条
  /// 上常驻到后端受理，不再一闪而过。
  String get collarMapLocatingLabel =>
      _english ? 'Locating the pet…' : '正在定位宠物…';

  /// 地图页：触发接口返回 200（设备受理）后，提示条改成的文案。
  ///
  /// 用户口径 2026-12-02：显示「宠物位置已刷新」停留一小段再隐藏，不再弹
  /// 「定位已刷新」toast；设备随后上报的坐标可能与上一版完全相同。
  String get collarMapLocationRefreshed =>
      _english ? 'Pet location refreshed' : '宠物位置已刷新';

  /// 未绑定宠物时地图页的空态 / 常驻提示。
  ///
  /// 口径：未绑定宠物不是错误——设备位置仍按 license 取，缺的只是轨迹与实时触发。
  /// 文案只说明「绑定后能多看到什么」，不把责任推给用户，也不写成失败。
  String get collarMapDeviceNoPositionTitle =>
      _english ? 'No location reported yet' : '设备还没有上报位置';

  String get collarMapDeviceNoPositionSubtitle =>
      _english ? 'Link a pet for live location and tracks' : '绑定宠物后可看实时定位与轨迹';

  /// 设备已有位置、但没绑定宠物时的轻提示（轨迹入口已隐藏）。
  String get collarMapNoPetTrackHint =>
      _english ? 'Link a pet to see activity tracks' : '绑定宠物后可查看运动轨迹';

  String get collarMapBindPetAction => _english ? 'Link a pet' : '去绑定宠物';

  /// 未绑定宠物时，设备大头针/气泡的位置称谓（不能写成「宠物位置」）。
  String get collarMapDeviceLocationLabel =>
      _english ? 'Device location' : '设备位置';

  /// 导航地图选择弹层与导航失败提示。
  String get mapNavigationPickerTitle =>
      _english ? 'Choose a map app' : '选择导航地图';

  /// 导航地图选择弹层右上角关闭键的读屏文案（用户口径 2026-10-30：弹层要有
  /// 统一大小的叉号）。
  String get mapPickerCloseSemantics =>
      _english ? 'Close map picker' : '关闭导航地图选择';

  String get mapNavigationStartLabel => _english ? 'Start navigation' : '开始导航';

  String get mapNavigationAppMissingNotice =>
      _english ? 'No map app available on this device' : '未检测到可用的地图 App';

  String get mapNavigationOpenFailedNotice =>
      _english ? 'Could not open the map. Try again later' : '打开地图失败，请稍后重试';

  // ---------------------------------------------------------------------------
  // 固件升级页（`pages/devices_firmware_page.dart`）
  //
  // `DEVICE_OTA_STATUS_*` / `DEVICE_FIRMWARE_ALREADY_LATEST` 等服务端状态码是
  // **值**，不在这里翻译；本节成员只负责它们对应的展示文案。
  // ---------------------------------------------------------------------------

  /// 设备主页常用功能：OTA 升级入口（二级页暂未接入）。
  String get otaUpgradeAction => _english ? 'OTA update' : 'OTA升级';

  /// OTA 升级占位提示。
  String get otaUpgradeComingSoon =>
      _english ? 'OTA update is coming soon' : 'OTA升级功能即将开放';

  /// 固件页标题栏文案（同时作为各状态下的页面主标题）。
  String get firmwarePageTitle => _english ? 'Firmware update' : '固件升级';

  /// 首次自动检查中的整页占位。
  String get firmwareCheckingProgress =>
      _english ? 'Checking for firmware updates…' : '正在检查固件版本…';

  /// 信息行：当前版本。
  String get firmwareCurrentVersionLabel =>
      _english ? 'Current version' : '当前版本';

  /// 信息行：最新版本。
  String get firmwareLatestVersionLabel => _english ? 'Latest version' : '最新版本';

  /// 已是最新版本（页面主标题 / 提示共用）。
  String get firmwareUpToDateTitle => _english ? 'Up to date' : '已是最新版本';

  /// 发现新版本（页面主标题 / 提示共用）。
  String get firmwareUpdateFoundTitle =>
      _english ? 'New version available' : '发现新版本';

  /// 升级中（页面主标题 / 进度文案共用）。
  String get firmwareUpdatingTitle => _english ? 'Updating' : '升级中';

  /// 升级失败（页面主标题 / 进度文案共用）。
  String get firmwareFailedTitle => _english ? 'Update failed' : '升级失败';

  /// 服务端 6 ABANDONED（5 分钟预算到点放弃）的主标题。
  ///
  /// 状态接口把 6 映射成 `DEVICE_OTA_STATUS_FAILED`，只能靠 error_message 的
  /// `abandoned:` 前缀区分，所以单独给文案，不直接展示英文错误串。
  String get firmwareTimeoutTitle => _english ? 'Update timed out' : '升级超时';

  /// 连升级状态都查不到时的主标题（重试走状态查询，不直接调检查更新）。
  String get firmwareStatusUnavailableTitle =>
      _english ? 'Update status unavailable' : '无法获取升级状态';

  /// 「检查版本」按钮。
  String get firmwareCheckVersionLabel => _english ? 'Check version' : '检查版本';

  /// 「检查中」按钮（进行中）。
  String get firmwareCheckingLabel => _english ? 'Checking' : '检查中';

  /// 「开始升级」按钮。
  String get firmwareStartLabel => _english ? 'Start update' : '开始升级';

  /// 「启动中」按钮（下发中）。
  String get firmwareStartingLabel => _english ? 'Starting' : '启动中';

  /// 「重试」按钮（升级失败后）。
  String get firmwareRetryLabel => _english ? 'Retry' : '重试';

  /// OTA 进度：正在下载固件。
  String get firmwareDownloadingLabel =>
      _english ? 'Downloading firmware' : '正在下载固件';

  /// OTA 进度：正在安装固件。
  String get firmwareInstallingLabel =>
      _english ? 'Installing firmware' : '正在安装固件';

  /// OTA 进度：已下发但设备还没回报进度（progress=0，不画 0% 假进度条）。
  String get firmwareWaitingDeviceLabel =>
      _english ? 'Sent. Waiting for the device to report' : '已下发，等待设备回报';

  /// 5 分钟预算到点、服务端 sweeper 尚在收口时的进度提示。
  ///
  /// 只改文案，不本地判失败；仍以服务端返回的 4/5/6 为准。
  String get firmwareConfirmingStatusLabel =>
      _english ? 'Confirming device status…' : '正在确认设备状态';

  /// OTA 进度下方的预计耗时说明。
  String get firmwareEstimatedTimeLabel =>
      _english ? 'Takes about 2-5 minutes' : '预计需要2-5分钟';

  /// 6 ABANDONED 的失败结果文案（不直接展示英文 error_message）。
  String get firmwareTimeoutNotice => _english
      ? 'The update timed out. The device did not finish within 5 minutes. Try again'
      : '升级超时，设备未在 5 分钟内完成升级，请重试';

  /// 轮询失败后的重试提示。
  String get firmwareNetworkRetryingLabel =>
      _english ? 'Network issue, retrying' : '网络异常，正在重试';

  /// 升级成功提示。
  String get firmwareUpgradeSucceededNotice =>
      _english ? 'Update complete' : '升级成功';

  /// 复制成功提示。
  String get firmwareCopySucceededNotice => _english ? 'Copied' : '复制成功';

  /// 设备标识缺失提示。
  String get firmwareDeviceIdMissingNotice => _english
      ? 'Device ID unavailable. Refresh the device list and try again'
      : '无法获取设备标识，请刷新设备列表后重试';

  /// 长时间查不到升级任务。
  String get firmwareTaskUnavailableNotice => _english
      ? 'Could not get the update task. Try again later or restart the update'
      : '暂时无法获取升级任务，请稍后重试或重新发起升级';

  /// 轮询连续失败后的提示。
  String get firmwareProgressUnavailableNotice => _english
      ? 'Network issue. Update progress is unavailable right now. Try again later'
      : '网络异常，暂时无法获取升级进度，请稍后重试';

  /// 升级任务状态异常。
  String get firmwareTaskAbnormalNotice => _english
      ? 'The update task is in an unexpected state. Try again later'
      : '升级任务状态异常，请稍后重试';

  /// 升级状态查询失败（重试时重新查状态，不直接查版本）。
  String get firmwareStatusQueryFailedNotice => _english
      ? 'Could not get the update status. Try again later'
      : '升级状态查询失败，请稍后重试';

  /// 设备返回的失败原因文本缺失时的兜底。
  String get firmwareUpgradeGenericFailure =>
      _english ? 'Update failed. Try again later' : '升级失败，请稍后重试';

  /// 「升级失败: …」toast 前缀。
  String firmwareUpgradeFailureToast(String message) =>
      _english ? 'Update failed: $message' : '升级失败: $message';

  /// 「检查失败: …」toast 前缀。
  String firmwareCheckFailureToast(String message) =>
      _english ? 'Check failed: $message' : '检查失败: $message';

  /// 固件检查失败提示（按失败类型映射）。
  String firmwareCheckFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.unauthenticated => _sessionExpired,
      DeviceFailureKind.permissionDenied =>
        _english
            ? 'You do not have permission to check this device firmware'
            : '没有权限检查该设备固件',
      DeviceFailureKind.notFound =>
        _english
            ? 'The device no longer exists or was unbound. Refresh the device list'
            : '设备不存在或已解绑，请刷新设备列表',
      DeviceFailureKind.validation =>
        _english ? 'Invalid check parameters. Try again later' : '检查参数有误，请稍后重试',
      DeviceFailureKind.rateLimited => _tooManyRequests,
      DeviceFailureKind.timeout =>
        _english ? 'Device sync timed out. Try again later' : '设备同步超时，请稍后重试',
      DeviceFailureKind.connection => _networkUnreachable,
      DeviceFailureKind.serviceUnavailable =>
        _english
            ? 'The firmware service is temporarily unavailable. Try again later'
            : '固件服务暂时不可用，请稍后重试',
      _ => _english ? 'Check failed. Try again later' : '检查失败，请稍后重试',
    };
  }

  /// 固件升级失败提示（按失败类型映射）。
  String firmwareUpgradeFailureMessage(DeviceFailure failure) {
    return switch (failure.kind) {
      DeviceFailureKind.unauthenticated => _sessionExpired,
      DeviceFailureKind.permissionDenied =>
        _english
            ? 'You do not have permission to update this device firmware'
            : '没有权限升级该设备固件',
      DeviceFailureKind.notFound =>
        _english
            ? 'The device no longer exists or was unbound. Refresh the device list'
            : '设备不存在或已解绑，请刷新设备列表',
      DeviceFailureKind.validation =>
        _english
            ? 'The firmware info has expired. Check the version again'
            : '固件信息已过期，请重新检查版本后再试',
      DeviceFailureKind.deviceRejected =>
        _english
            ? 'The device is offline. Keep it online and try again'
            : '设备离线，请保持设备在线后重试',
      DeviceFailureKind.rateLimited => _tooManyRequests,
      DeviceFailureKind.timeout =>
        _english ? 'Device sync timed out. Try again later' : '设备同步超时，请稍后重试',
      DeviceFailureKind.connection => _networkUnreachable,
      DeviceFailureKind.serviceUnavailable =>
        _english
            ? 'The update service is temporarily unavailable. Try again later'
            : '升级服务暂时不可用，请稍后重试',
      DeviceFailureKind.conflict =>
        _english
            ? 'The device state changed. Check the version again'
            : '设备状态已变化，请重新检查版本后再试',
      _ =>
        _english
            ? 'Could not send the update task. Try again later'
            : '升级任务下发失败，请稍后重试',
    };
  }

  /// 设备解绑成功提示（各设备设置页解绑流程共用；与带设备名的
  /// [deviceUnboundNotice] 是两套口径，中文逐字保持不变）。
  String get deviceUnboundToast => _english ? 'Device unbound' : '设备已解绑';

  // ---------------------------------------------------------------------------
  // 云回看 / 云存储权益开通页（`pages/devices_cloud_service_widgets.dart`）
  //
  // 口径：套餐 `packageId` / App Store 商品 ID / 服务端周期枚举与角标机器码
  // （`recommended` / `best_value` / `save_xx`）都是**值**，不在这里翻译；
  // 本节只收录页面直接写死、纯展示的中文。
  // ---------------------------------------------------------------------------

  /// 云回看档位名（如「7 天云回看」）。
  String cloudRetentionLabel(int days) =>
      _english ? '$days-day cloud playback' : '$days 天云回看';

  /// 首屏套餐小卡主标题（如「7 天」）。
  String cloudComboDaysTitle(int days) => _english ? '$days days' : '$days 天';

  /// 服务端周期枚举对应的展示名（未知枚举按包月展示，沿用改造前口径）。
  String cloudCycleLabel(DeviceServicePackageCycleType cycle) {
    return switch (cycle) {
      DeviceServicePackageCycleType.monthly => _english ? 'Monthly' : '包月',
      DeviceServicePackageCycleType.quarterly => _english ? 'Quarterly' : '季度',
      DeviceServicePackageCycleType.continuousMonthly =>
        _english ? 'Monthly auto-renew' : '连续包月',
      DeviceServicePackageCycleType.yearly => _english ? 'Yearly' : '包年',
      DeviceServicePackageCycleType.unknown => _english ? 'Monthly' : '包月',
    };
  }

  /// 服务端营销角标机器码 → 展示文案；空串不展示。
  String cloudBadgeLabel(String badgeCode) {
    if (badgeCode.isEmpty) return '';
    return switch (badgeCode) {
      'recommended' => _english ? 'Recommended' : '推荐',
      'best_value' => _english ? 'Best value' : '最划算',
      _ when badgeCode.startsWith('save_') =>
        _english
            ? 'Save ${badgeCode.substring(5)}'
            : '省 ${badgeCode.substring(5)}',
      _ => '',
    };
  }

  /// 套餐有效期说明（如「有效 30 天」）。
  String cloudDurationLabel(int days) =>
      _english ? 'Valid $days days' : '有效 $days 天';

  /// 连续包月的续订说明。
  String cloudAutoRenewLabel(String price) => _english
      ? 'Auto-renews every 30 days at $price. Cancel anytime'
      : '每 30 天自动扣除 $price，可随时关闭';

  /// 非自动续订套餐的到期说明。
  String get cloudExpiryHint => _english
      ? 'Saving stops when the plan ends. You can renew manually'
      : '套餐到期后停止保存，可手动续费';

  /// Hero 主视觉角标。
  String get cloudHeroBadge =>
      _english ? 'Limited offer · Save on first order' : '限时特惠 · 首开立省';

  /// Hero 主标题。
  String get cloudHeroTitle =>
      _english ? 'Watch over your pet every day' : '云端守护宠物的每一天';

  /// Hero 副标题。
  String get cloudHeroSubtitle => _english
      ? 'Key moments saved to the cloud · Watch from anywhere'
      : '重要瞬间云端保存 · 出门在外随时回看';

  /// 信任条：官方保障。
  String get cloudTrustOfficial => _english ? 'Official support' : '官方保障';

  /// 信任条：随开随用。
  String get cloudTrustInstant => _english ? 'Start anytime' : '随开随用';

  /// 信任条：云端备份。
  String get cloudTrustBackup => _english ? 'Cloud backup' : '云端备份';

  /// 分节标题：云回看对比存储卡。
  String get cloudCompareTitle =>
      _english ? 'Cloud playback vs SD card' : '云回看对比存储卡';

  /// 分节副标题（带装饰破折号）。
  String get cloudCompareSubtitle =>
      _english ? '— every memory, kept safe —' : '— 让每一份回忆都被好好珍藏 —';

  /// 分节标题：为什么选云存储（用户口径 2026-11-25：居中并带问号）。
  String get cloudWhyTitle => _english ? 'Why Cloud Playback?' : '为什么选云回看？';

  /// 营销模块标题：热门评价。
  String get cloudReviewsTitle => _english ? 'What users say' : '热门评价';

  /// 营销模块副标题：已守护 10 万家庭的安心日常。
  String get cloudReviewsSubtitle =>
      _english ? 'Trusted by 100,000 families' : '已守护 10 万家庭的安心日常';

  /// 套餐区标题。
  String get cloudPlansTitle => _english ? 'Cloud playback plans' : '云回看套餐';

  /// 套餐区副标题。
  String get cloudPlansSubtitle =>
      _english ? 'Saved and rotated daily' : '按天滚动保存';

  /// 「为什么选云存储」那一行的正文（2026-11-25 用户口径（逐字，附素材）：
  /// 「喂食器摄像头录下的片段保存在云端，打开 App 就能回看。」）。
  String get cloudWhyBody => _english
      ? 'Clips recorded by the feeder camera are saved in the cloud — open the app to watch them anytime.'
      : '喂食器摄像头录下的片段保存在云端，打开 App 就能回看。';

  /// 「为什么选云回看」第二段正文（2026-11-25 用户口径（逐字）：「吃饭、打盹、
  /// 玩小鱼，录下的片段不用为存储空间做取舍。」）。
  String get cloudWhyBody2 => _english
      ? 'Eating, napping, playing with a fish — no need to pick and choose to save space.'
      : '吃饭、打盹、玩小鱼，录下的片段不用为存储空间做取舍。';

  /// 「为什么选云回看」第三段正文（2026-11-25 用户口径（逐字）：「通勤路上、
  /// 午休时，打开手机就能回看它在家的录像。」）。
  String get cloudWhyBody3 => _english
      ? 'On your commute or at lunch — open the app and watch the clips from home.'
      : '通勤路上、午休时，打开手机就能回看它在家的录像。';

  /// 「选择套餐」底部弹窗的标题（2026-11-25 用户口径：底栏「立即开通」点开后
  /// 的弹窗，顶部只要这一行标题）。
  String get cloudPlanSheetTitle => _english ? 'Choose a plan' : '选择套餐';

  /// 云回看服务页底栏「切换设备」那一行右侧的按钮文案。
  String get cloudSwitchDeviceLabel => _english ? 'Switch' : '切换';

  /// 云回看服务页「为什么选云存储」上方的宣传视频占位文案（视频地址未配置时）。
  String get cloudPromoVideoPending =>
      _english ? 'Intro video coming soon' : '云回看介绍视频即将上线';

  /// 宣传视频配的是**网页链接**（不是视频直链）时的按钮文案：点了用系统浏览器打开。
  String get cloudPromoVideoOpen =>
      _english ? 'Watch the intro video' : '点击观看介绍视频';

  /// 套餐区标语。
  String get cloudPlansSlogan => _english
      ? 'Missed moments can still be found in the cloud'
      : '错过的重要瞬间，云端都能找回';

  /// 套餐目录加载中。
  String get cloudPlansLoading => _english ? 'Loading plans…' : '正在加载套餐…';

  /// 套餐目录加载失败。
  String get cloudPlansLoadFailed =>
      _english ? 'Could not load plans' : '套餐加载失败';

  /// 适用设备行标签。
  String get cloudDeviceRowLabel => _english ? 'Applies to' : '适用设备';

  String cloudDeviceRowSemantics(String deviceLabel) => _english
      ? 'Applies to $deviceLabel, tap to choose a device'
      : '适用设备，$deviceLabel，点击选择设备';

  /// 云回看 / 云存储支付底栏的**协议行**（协议名做成可点链接，点了打开线上协议 H5）。
  ///
  /// 2026-11-28 用户口径：这条底栏原先**没有任何协议入口**，本次只补一行可点链接，
  /// **不加勾选框、不改下单门禁**（其余三个付费面各有自己的勾选口径，不在这里混）。
  String get cloudAgreementNotice => _english
      ? 'Paying means you agree to the Cloud Storage Service Agreement'
      : '支付即代表同意《云存储服务协议》';

  /// [cloudAgreementNotice] 里渲染成**可点链接**的那一段原文。
  String get cloudAgreementLinkText =>
      _english ? 'Cloud Storage Service Agreement' : '《云存储服务协议》';

  /// 未勾选协议就点支付渠道时的提示。
  ///
  /// 2026-11-25 用户口径（逐字）：「支付即代表那一行是个勾选协议模块」——底栏改成
  /// 勾选门禁后，未勾选直接点渠道按钮只提示、不放行（与智能喂食落地页同一条
  /// `requireServiceAgreement` 拦截）。
  String get cloudAgreementRequired => _english
      ? 'Agree to the Cloud Storage Service Agreement first'
      : '请先阅读并同意《云存储服务协议》';

  /// 协议页（App 内 H5）顶栏标题。
  String get cloudAgreementTitle =>
      _english ? 'Cloud Storage Service Agreement' : '云存储服务协议';

  /// 一年大礼包促销条。
  String get cloudYearBundleLabel => _english ? 'Yearly bundle' : '一年大礼包';

  /// 一年大礼包促销条的价格分隔符。
  String get cloudYearBundleSavingSeparator => _english ? ' · save ' : ' · 再省 ';

  /// 购买须知标题。
  String get cloudPurchaseNotesTitle => _english ? 'Before you buy' : '购买须知';

  /// 常见问题标题。
  String get cloudFaqTitle => _english ? 'FAQ' : '常见问题';

  /// 常见问题二级页顶栏标题（点开某一条问题后的那一页）。
  String get cloudFaqAnswerTitle => _english ? 'Answer' : '问题解答';

  /// 常见问题二级页返回键的读屏文案（返回问题列表，不是「返回卡回看」）。
  String get cloudFaqDetailBackLabel => _english ? 'Back to FAQ' : '返回常见问题';

  /// 常见问题列表/详情底部那条「帮助与反馈」入口的行文案。
  ///
  /// 与「我的 → 更多服务 → 帮助与反馈」是同一个页面、同一句文案
  /// （`ProfileMessageCatalog.helpFeedbackTitle`）；这里复用的是同一个中文词，
  /// 不另起译名。
  String get cloudFaqHelpEntry => _english ? 'Help & feedback' : '帮助与反馈';

  /// 常见问题底部入口的补充说明（进入帮助与反馈页前的一句引导）。
  String get cloudFaqHelpEntryHint =>
      _english ? 'Still stuck? Contact us or send feedback' : '还有疑问？联系我们或提交反馈';

  /// 云回看常见问题：`(问题, 答案段落列表)`。
  ///
  /// **内容口径（用户口径 2026-11-02）**：这 6 条按「用户开通云回看时真正会问什么」
  /// 重写，答案逐条对齐客户端与服务端的**真实链路**，不是网盘那一套通用文案——
  /// - 保存范围与滚动删除：`cloudSaveScopeValue`（活动与声音事件片段）+ 目录
  ///   `retentionDays`；
  /// - 权益挂在**设备关系**上、按 `device_service_packages`（`package_type=5`、
  ///   `status=2`、时间窗内）判定，同一台摄像机一份；
  /// - 时段：`durationDays`（包月 30 / 包年 365），`CloudServicePage` 的
  ///   「生效时间」行即「支付成功后立即生效」；
  /// - 续费叠加：续购从当前到期时刻往后顺延（服务端按各条 `end_at` 取最晚一条）；
  /// - 渠道与退款：渠道可见性由 `resolveServicePaymentChannels` 判定
  ///   （Android 固定微信 + 支付宝；iOS 白名单账号只走 App Store 支付），退款按支付
  ///   渠道原路退回、订单状态在「我的订单」可见。
  ///
  /// 为什么放文案目录而不是页面常量：全仓用户可见文案只有这一处目录，中英并列由
  /// 本文件的 `_english` 决定；页面只负责渲染（AGENTS §7–§28 的文案归属）。
  List<({String question, List<String> answer})> get cloudFaqItems => _english
      ? const <({String question, List<String> answer})>[
          (
            question: 'Do I still need an SD card?',
            answer: <String>[
              'No. Cloud playback saves the motion and sound event clips your camera records to the cloud, so a missing, full or broken SD card no longer means missing footage.',
              'If a card is inserted, recordings stay on the card as before. The two do not conflict.',
            ],
          ),
          (
            question: 'What is saved, and how long can I watch it?',
            answer: <String>[
              'The cloud keeps the motion and sound event clips; it is not a continuous 24-hour recording.',
              'How far back you can look is decided by the plan: a 7-day plan keeps the last 7 days. New clips keep coming in, and clips older than the window are removed automatically.',
              'To keep more history, choose a plan with a longer retention.',
            ],
          ),
          (
            question: 'Does one plan cover every camera at home?',
            answer: <String>[
              'One plan covers one camera. The benefit is tied to that camera\'s device relationship, so the plan you buy for the living room camera does not apply to the bedroom one.',
              'The "Applies to" row on this page is the camera the plan takes effect on, and you can switch it before paying.',
            ],
          ),
          (
            question:
                'How long does a plan last, and where do I see the expiry?',
            answer: <String>[
              'A monthly plan is valid for 30 days and a yearly plan for 365 days. The benefit starts as soon as the payment succeeds.',
              'The exact expiry moment is on the order and in My orders, so you can check it whenever you want.',
            ],
          ),
          (
            question: 'What happens if I buy again before it runs out?',
            answer: <String>[
              'You do not lose anything. A new purchase extends from your current expiry date instead of restarting today, and the remaining days stay untouched.',
              'For example, if 10 days are left on a monthly plan and you buy another month, you end up with 40 days.',
            ],
          ),
          (
            question: 'How do I pay, and can I get a refund?',
            answer: <String>[
              'On Android you can pay with WeChat Pay or Alipay. On iPhone, accounts with App Store purchases enabled pay through the App Store, and other accounts use WeChat Pay or Alipay.',
              'Refunds follow the channel you paid with: App Store purchases are requested through Apple, and WeChat Pay or Alipay payments are refunded to the original payment method.',
              'Open Help & feedback below and we will help you sort it out, or find the order in My orders.',
            ],
          ),
        ]
      : const <({String question, List<String> answer})>[
          (
            question: '不插存储卡也能用云回看吗？',
            answer: <String>[
              '可以。云回看把摄像机拍到的活动与声音事件片段存到云端，存储卡没插、存满或损坏，都不影响回看这些片段。',
              '插着存储卡时，卡里的录像照旧保存，两者互不影响。',
            ],
          ),
          (
            question: '云回看会保存什么？能回看多久？',
            answer: <String>[
              '云端保存的是活动与声音事件片段，不是 24 小时不间断的整段录像。',
              '能回看多久由套餐的回看天数决定：7 天档保留最近 7 天。新片段不断进来，超出天数的最早片段会自动清理。',
              '想回看更久，选择回看天数更长的套餐即可。',
            ],
          ),
          (
            question: '一个套餐能用几台摄像机？换设备要重新买吗？',
            answer: <String>[
              '一个套餐对应一台摄像机。权益挂在这台摄像机的设备关系上，给客厅摄像机买的套餐不会同时作用于卧室那台。',
              '本页「适用设备」一行就是本次开通生效的摄像机，付款前可以随时切换。',
            ],
          ),
          (
            question: '套餐有效期多久？到期时间在哪看？',
            answer: <String>[
              '包月有效 30 天，包年有效 365 天，支付成功后立即生效。',
              '具体到期时刻可以在订单里查看，也可以在「我的 - 我的订单」里随时核对。',
            ],
          ),
          (
            question: '还没到期就续费，前面的时长会作废吗？',
            answer: <String>[
              '不会作废。续费从当前到期时刻往后顺延，已有剩余时长原样保留。',
              '例如包月还剩 10 天时再买一个月，到期时间会变成 40 天后。',
            ],
          ),
          (
            question: '支持哪些支付方式？可以退款吗？',
            answer: <String>[
              '安卓手机可以使用微信支付或支付宝；iPhone 上已开通 App Store 支付的账号走 App Store 支付，其他账号同样使用微信或支付宝。',
              '退款按支付渠道原路退回：App Store 购买的在 Apple 侧申请退款，微信或支付宝支付的退回原支付账户。',
              '需要协助时，点击下方的「帮助与反馈」联系我们，也可以在「我的 - 我的订单」里找到这笔订单。',
            ],
          ),
        ];

  /// 购买须知：保存范围行标签。
  String get cloudSaveScopeLabel => _english ? 'Saves' : '保存范围';

  /// 购买须知：保存范围行的取值。
  String get cloudSaveScopeValue =>
      _english ? 'Motion and sound event clips' : '活动与声音事件片段';

  /// 支付方式行标签。
  String get cloudPaymentMethodLabel => _english ? 'Payment' : '支付方式';

  /// 支付方式行的取值：当前账号 + 所选档位没有任何可用渠道时的兜底。
  ///
  /// 只出现在 iOS 白名单账号 + 所选档位未上架 App Store 这一种组合（此时底栏不出
  /// 渠道按钮、改为「该套餐暂不支持 App Store 支付」提示）：购买须知不能继续写
  /// 「App Store 支付」，否则与实际可点的按钮自相矛盾。
  String get cloudPaymentUnavailableValue =>
      _english ? 'No payment method available' : '暂无可用的支付方式';

  /// 续费规则行标签。
  String get cloudRenewalRuleLabel => _english ? 'Renewal' : '续费规则';

  /// 生效时间行标签。
  String get cloudEffectiveTimeLabel => _english ? 'Takes effect' : '生效时间';

  /// 生效时间行的取值。
  String get cloudEffectiveTimeValue =>
      _english ? 'Right after payment' : '支付成功后立即生效';

  /// 渠道展示名：微信支付。
  String get cloudWechatPayLabel => _english ? 'WeChat Pay' : '微信支付';

  /// 渠道展示名：支付宝。
  String get cloudAlipayLabel => _english ? 'Alipay' : '支付宝';

  /// 渠道展示名：App Store 内购（iOS）。
  ///
  /// 用词依据（2026-10-12 查证）：这条链路是 **App Store 内购**（Apple 开发者中文站译作
  /// 「App 内购买项目」），不是 Apple Pay；「苹果支付」并非 Apple 官方中文名。中文取工程既有
  /// 口径「App Store 支付」（与 `ProfileMessageCatalog.applePayLabel` 同值），英文沿用
  /// `Subscribe`（与全部 iOS 内购入口一致）。
  String get applePayLabel => _english ? 'Subscribe' : 'App Store 支付';

  /// 「购买须知 · 支付方式」行里的微信短名。
  ///
  /// 该行是三个渠道横向并排的窄行，中文沿用改造前的「微信」（不是「微信支付」），
  /// 因此与渠道按钮的 [cloudWechatPayLabel] 分开两个成员。
  String get cloudWechatShortLabel => _english ? 'WeChat' : '微信';

  /// 确认订单浮层标题。
  String get cloudConfirmOrderTitle => _english ? 'Confirm order' : '确认订单';

  /// 确认订单浮层：服务内容行标签。
  String get cloudOrderPlanLabel => _english ? 'Plan' : '服务内容';

  /// 确认订单浮层：支付金额行标签。
  String get cloudOrderAmountLabel => _english ? 'Amount' : '支付金额';

  /// 确认订单浮层主按钮。
  String cloudConfirmPayLabel(String price) =>
      _english ? 'Pay $price' : '确认支付 $price';

  /// 开通成功弹窗标题。
  String get cloudActivatedTitle => _english ? 'Activated' : '开通成功';

  /// 开通成功弹窗说明。
  String cloudActivatedCopy(String retentionLabel, int days) => _english
      ? '$retentionLabel is active. You can watch the last $days days'
      : '$retentionLabel已开通，可查看最近 $days 天录像';

  /// 开通成功弹窗确认按钮。
  String get cloudActivatedConfirmLabel => _english ? 'Confirm' : '确认';

  /// 适用设备选择面板标题。
  String get cloudPickDeviceTitle => _english ? 'Choose a device' : '选择设备';

  /// 适用设备选择面板说明。
  ///
  /// 2026-11-12：云回看权益按设备的摄像头能力绑定，带摄像头的喂食器同样可选，
  /// 文案改口为「带摄像头的设备」。
  String get cloudPickDeviceHint => _english
      ? 'Cloud playback requires a camera-equipped device. The choice shows on the activation page'
      : '云回看仅支持带摄像头的设备，选择后展示在开通页';

  /// 适用设备面板空态标题。
  String get cloudNoCameraTitle => _english ? 'No compatible device' : '暂无可用设备';

  /// 适用设备面板空态说明。
  String get cloudNoCameraBody => _english
      ? 'This account has no camera-equipped device yet'
      : '当前账号暂无已绑定的带摄像头设备';

  /// 适用设备面板加载中。
  String get cloudDevicesLoading => _english ? 'Loading devices…' : '正在加载设备…';

  /// 适用设备面板加载失败标题。
  String get cloudDevicesLoadFailedTitle =>
      _english ? 'Could not load devices' : '设备列表加载失败';

  /// 适用设备面板加载失败说明。
  String get cloudDevicesLoadFailedBody =>
      _english ? 'Network hiccup. Try again' : '网络开小差了，请重试';

  /// 运动轨迹页右下角「回到宠物」按钮的可见标签。
  ///
  /// 用户口径 2026-12-10：这个按钮只把地图镜头移回宠物大头针（播放中为当前
  /// 播放位置），不会去获取实时定位，叫「宠物定位」会被理解成拉取实时位置。
  String get collarRouteRecenterPetLabel => _english ? 'Back to pet' : '回到宠物';

  /// 运动轨迹页右下角「回到宠物」按钮读屏。
  String get collarRouteLocateSemantics =>
      _english ? 'Move the map back to your pet' : '把地图镜头回到毛球';

  // ---------------------------------------------------------------------------
  // 设备消息详情层 / 云回看（`pages/devices_message_detail_*.dart`）
  //
  // 消息类型码、事件 id、设备 id、视频/图片 URL 都是**值**；这里只收录展示文案。
  // ---------------------------------------------------------------------------

  /// 动态详情媒体切换：图片 / 视频。
  String get messageMediaImageTab => _english ? 'Image' : '图片';

  String get messageMediaVideoTab => _english ? 'Video' : '视频';

  /// 15 秒消息视频的播放 / 暂停读屏。
  String get messageVideoPlaySemantics =>
      _english ? 'Play the 15-second video' : '播放 15 秒消息视频';

  String get messageVideoPauseSemantics =>
      _english ? 'Pause the 15-second video' : '暂停 15 秒消息视频';

  /// 云回看入口 / 标题。
  String get cloudPlaybackLabel => _english ? 'Cloud playback' : '云回看';

  /// 视频加载失败与重试。
  String get messageVideoLoadFailed =>
      _english ? 'Could not load the video' : '视频加载失败';

  /// 通用「点击重试」（与喂食器余量的同名文案并存，语义更泛）。
  String get tapToRetryLabel => _english ? 'Tap to retry' : '点击重试';

  /// 云端播放器控制按钮读屏。
  String get cloudPlaySemantics => _english ? 'Play' : '播放';

  String get cloudPauseSemantics => _english ? 'Pause' : '暂停';

  String get cloudMuteSemantics => _english ? 'Mute' : '静音';

  String get cloudUnmuteSemantics => _english ? 'Unmute' : '取消静音';

  String get cloudEnterFullscreenSemantics => _english ? 'Full screen' : '进入横屏';

  String get cloudExitFullscreenSemantics =>
      _english ? 'Exit full screen' : '退出横屏';

  String get cloudPlaybackProgressSemantics =>
      _english ? 'Playback progress' : '播放进度';

  /// 未开通云回看时的引导。
  String get cloudPlaybackNeededTitle =>
      _english ? 'Cloud playback needed' : '需要激活云回看';

  String get cloudPlaybackNeededDetail => _english
      ? 'Activate it to watch the clips your device saved automatically'
      : '激活后即可查看设备自动保存的活动视频';

  /// 「立即激活」按钮。
  String get activateNowLabel => _english ? 'Activate now' : '立即激活';

  /// 动态详情底部的云存储引导。
  String get cloudStorageNeededHint => _english
      ? 'Turn on cloud storage to watch the full video'
      : '查看完整视频需要开启云存储服务';

  /// 「立即开通」按钮。
  String get subscribeNowLabel => _english ? 'Subscribe now' : '立即开通';

  /// 已开通云存储的提示。
  String get cloudStorageActiveHint => _english
      ? 'Cloud storage is on, the full video is available'
      : '云存储已开通，完整视频可查看';

  /// 消息详情层返回按钮读屏。
  String get messageDetailBackSemantics =>
      _english ? 'Back to device detail' : '返回设备详情';

  /// 摄像头动态没有描述时的兜底说明。
  String get messageDetailFallbackDescription =>
      _english ? 'Something changed in view' : '画面出现了变化';

  // ---------------------------------------------------------------------------
  // 语音互动（实时传声 / 毛球魔音）
  //
  // 模式值（`live` / `magic`）与音色值（`毛小球` / `奶萌` / `搞怪`）都是**值**，
  // 匹配与切换仍用原值；展示层走这里的方法。
  // ---------------------------------------------------------------------------

  /// 二级页标题。
  String get voiceIntercomTitle => _english ? 'Voice intercom' : '语音互动';

  /// 顶部模式切换。
  String get voiceLiveTabLabel => _english ? 'Live voice' : '实时语音';

  String get voiceMagicTabLabel => _english ? 'Magic voice' : '毛球魔音';

  /// 实时传声说明与状态。
  String get voiceLiveHint => _english
      ? 'Your phone mic plays live on the feeder speaker. Tap to start or stop.'
      : '手机收音将实时传到喂食器扬声器，点击即可开始或结束传声。';

  String get voiceLiveOnNotice => _english ? 'Live voice on' : '实时语音已开启';

  String get voiceLiveOffNotice => _english ? 'Live voice ended' : '实时语音已结束';

  String get voiceLivePlayingHint =>
      _english ? 'Streaming live, tap again to stop' : '正在实时传声，再次点击结束';

  String get voiceLiveIdleHint =>
      _english ? 'Tap to start live voice' : '点击开始实时语音';

  String get voiceFeederPlayingLabel =>
      _english ? 'Playing on the feeder' : '喂食器正在播放';

  /// 魔音说明、字段与按钮。
  String get voiceMagicHint => _english
      ? 'Type what you want to say, then pick a voice for the feeder to play.'
      : '输入想对毛球说的话，再选择一种魔音通过喂食器播放。';

  String get voiceMagicContentLabel =>
      _english ? 'Magic voice content' : '毛球魔音内容';

  String get voiceMagicGeneratingLabel =>
      _english ? 'Generating and playing…' : '正在生成并播放…';

  String get voiceMagicPlayLabel => _english ? 'Play magic voice' : '播放毛球魔音';

  String get voiceMagicEmptyNotice =>
      _english ? 'Enter something to play' : '请输入要播放的内容';

  String get voiceMagicPlayedNotice =>
      _english ? 'Magic voice played' : '毛球魔音已播放';

  /// 魔音输入框的默认内容（用户可改，中文仍是「毛球，开饭啦」）。
  String get voiceMagicDefaultText =>
      _english ? 'Furball, dinner time!' : '毛球，开饭啦';

  /// 魔音音色名（值是 `毛小球` / `奶萌` / `搞怪`，展示按语言取）。
  String voiceStyleLabel(String style) => switch (style) {
    '毛小球' => _english ? 'Meiqiu' : '煤球',
    '奶萌' => _english ? 'Cute' : '奶萌',
    '搞怪' => _english ? 'Goofy' : '搞怪',
    _ => style,
  };

  /// 播放中的状态行（音色 + 内容）。
  String voiceMagicPlayingStatus(String style, String text) => _english
      ? '${voiceStyleLabel(style)} voice is playing: "$text"'
      : '${voiceStyleLabel(style)}魔音正在播放：「$text」';

  /// 当前音色。
  String voiceMagicCurrentStyle(String style) => _english
      ? 'Voice: ${voiceStyleLabel(style)}'
      : '当前音色：${voiceStyleLabel(style)}';

  /// 设备行：名称与状态。
  String get voiceFeederSpeakerLabel => _english ? 'Feeder speaker' : '喂食器扬声器';

  String get voiceFeederSpeakerStatus =>
      _english ? 'Volume 60% · online' : '音量 60% · 当前在线';

  String get voiceWaterDeviceStatus =>
      _english ? 'Tank 72% · water quality good' : '水箱余量 72% · 水质良好';

  String get voiceFeederDeviceStatus =>
      _english ? 'Bin 01 · food 68%' : '01 仓 · 主粮充足 68%';

  String get voiceAvailableLabel => _english ? 'Ready' : '可使用';

  String get voiceOnlineLabel => _english ? 'Online' : '在线';

  // ---------------------------------------------------------------------------
  // 添加设备链路（步骤标题 / 蓝牙搜索 / Wi-Fi 配网）
  //
  // SSID、服务 UUID、特征值、协议字段、状态码、设备广播名都是**值**，保持原样；
  // `DeviceAddStep` 等页面层枚举的映射留在页面文件里（避免 device → pages 反向依赖）。
  // ---------------------------------------------------------------------------

  /// 添加设备流程：分步标题（`添加设备` 复用 [addDeviceLabel]）。
  String get addDeviceStepBluetoothSearchingTitle =>
      _english ? 'Nearby devices' : '发现附近设备';

  String get addDeviceStepConnectionTypeTitle =>
      _english ? 'Connection type' : '选择联网方式';

  String get addDeviceStepWifiConfigTitle =>
      _english ? 'Wi-Fi setup' : '配置 Wi-Fi 信息';

  String get addDeviceStepPhoneQrTitle =>
      _english ? 'Device scans your QR code' : '设备扫手机二维码';

  String get addDeviceStepConnectingTitle => _english ? 'Connecting' : '设备连接';

  String get addDeviceStepNamingTitle => _english ? 'Device added' : '添加完成';

  /// 添加流程收尾页：设备已添加（不再有自定义名称输入）。
  String get addFlowFinishTitle => _english ? 'Device added' : '设备已添加';

  /// 添加流程收尾页：项圈选择绑定宠物提示。
  String get addFlowCollarPetHint =>
      _english ? 'Choose the pet to bind to this collar' : '为项圈选择要绑定的宠物';

  /// 配网下发按钮状态。
  String get addFlowWifiSendingLabel => _english ? 'Sending…' : '正在发送…';

  String get addFlowWifiDoneLabel => _english ? 'Setup complete' : '配置完成';

  /// 手机二维码已被设备扫描。
  String get addFlowDeviceScannedLabel =>
      _english ? 'QR code scanned' : '设备已扫码';

  /// 绑定中按钮文案（`完成` 复用 [doneLabel]）。
  String get addFlowBindingLabel => _english ? 'Binding…' : '绑定中…';

  /// 添加设备绑定成功、回到设备页后的页面中间 toast。
  ///
  /// 2026-11-25 用户口径（逐字）：「完成进入设备页面，要有页面中间的toast提示呀，
  /// 就是设备添加成功就好了」。
  String get deviceAddedToast => _english ? 'Device added' : '设备添加成功';

  /// 连接失败后的重试按钮。
  String get addFlowRetryNowLabel => _english ? 'Try again' : '立即重试';

  /// 连接页等待设备上线时的大标题（原先是组件里的硬编码中文，收进目录）。
  String get addFlowConnectingTitle => _english ? 'Almost connected' : '立即就连好啦';

  /// 连接页失败态的大标题（手机扫码配网等服务端确认超时）。
  String get addFlowConnectionFailedTitle =>
      _english ? 'Connection failed' : '设备连接失败';

  /// 连接页失败态的说明行（用户口径 2026-10-10：服务端没响应时提示检查手机网络）。
  String get addFlowConnectionFailedHint =>
      _english ? 'Check your phone network' : '请检查手机网络';

  /// 连接页失败态的说明行（扫机身二维码 / 设备自己联网这条链路，用户口径 2026-10-12）：
  /// 等 60 秒设备都没上线，问题在设备侧而不在手机上，所以不能沿用「请检查手机网络」。
  String get addFlowDeviceConnectionFailedHint =>
      _english ? 'Check that the device is online' : '请确认设备已联网';

  /// 命名页输入框预填的默认设备名（用户口径 2026-10-12：原来是空白）。
  ///
  /// 设备名上限 10 个字符（见 [addFlowDeviceNameLengthNotice]）。
  ///
  /// 2026-10-23 用户口径：「命名设备页，设备名称默认是毛球智能设备」——
  /// 从「煤球宠物智能设备」改为「毛球智能设备」。
  String get addFlowDefaultDeviceName =>
      _english ? 'Furball Smart Device' : '毛球智能设备';

  /// 命名页：运动项圈在账号还没有宠物（没有选择绑定宠物）时的默认名称。
  ///
  /// 2026-12-02 用户口径（逐字）：「没有宠物的时候添加项圈设备，应该有一个默认的
  /// 设备名字，就用毛球智能项圈」——替换同日的「毛球默认项圈」。
  ///
  /// 中文名 6 个字符，在 10 字上限内；英文沿用 `My Collar`（9 个字符），
  /// 不引入超过契约上限的默认名。
  String get addFlowDefaultCollarName => _english ? 'My Collar' : '毛球智能项圈';

  /// 命名页：项圈选中宠物后的自动名称「{宠物名}的智能项圈」。
  ///
  /// 设备名契约上限 10 个字符（见 [addFlowDeviceNameLengthNotice]），宠物名过长时
  /// 截断宠物名、保留完整后缀，保证自动生成的名字一定可提交（中文后缀 5 字，宠物名
  /// 最多留 5 字；英文后缀 ` Collar` 7 字，宠物名最多留 3 字）。
  String addFlowCollarNameForPet(String petName) {
    final name = petName.trim();
    if (name.isEmpty) return addFlowDefaultCollarName;
    final suffix = _english ? ' Collar' : '的智能项圈';
    final room = 10 - suffix.length;
    if (room <= 0) return addFlowDefaultCollarName;
    final trimmed = String.fromCharCodes(name.runes.take(room));
    return '$trimmed$suffix';
  }

  /// 蓝牙搜索空态与进行中提示。
  String get addFlowNoBleDeviceLabel =>
      _english ? 'No Furball device ready for setup nearby' : '暂未发现可配网的毛球设备';

  /// 扫到设备后、候选列表左上角的小标题（用户口径 2026-11-20：「应该是设备列表的
  /// 一个左上角标题，叫做设备列表」）。
  String get addFlowCandidateListTitle => _english ? 'Devices found' : '设备列表';

  String get addFlowSearchingLabel =>
      _english ? 'Searching for nearby devices' : '正在搜索附近设备';

  String get addFlowKeepPoweredHint =>
      _english ? 'Keep the device powered on and reset it' : '请保持设备通电并重置设备';

  /// 蓝牙失败提示（按 `BleScannerFailure` 分支）。
  String get bleUnsupportedLabel =>
      _english ? 'This device does not support Bluetooth' : '当前设备不支持蓝牙';

  /// 「蓝牙未开」的指引（用户口径 2026-10-13）：「应该提示需要在右上角下滑到
  /// 控制中心打开蓝牙」——控制中心的入口写在文案里，不摆「重新搜索」按钮
  /// （蓝牙都没开，点了也扫不到；打开蓝牙切回 App 会自动重扫，见
  /// `DeviceAddBluetoothErrorCard`）。
  String get bleOffLabel => _english
      ? 'Swipe down from the top-right corner to open Control Center, then turn on Bluetooth'
      : '请从右上角下滑打开控制中心，打开蓝牙';

  String get blePermissionLabel =>
      _english ? 'Allow Bluetooth and nearby devices access' : '请允许使用蓝牙和附近设备权限';

  String get bleUnavailableLabel => _english
      ? 'Bluetooth is unavailable right now. Try again later'
      : '蓝牙功能暂时不可用，请稍后重试';

  String get bleSearchFailedLabel =>
      _english ? 'Search failed. Try again' : '搜索附近设备失败，请重试';

  String get bleRescanLabel => _english ? 'Search again' : '重新搜索';

  /// 蓝牙权限被拒时的**分项**文案：两项都缺。
  ///
  /// 用户口径 2026-11-20：原句「请在设置中允许「附近设备」和「位置信息」两项权限」太长、
  /// 在失败卡里换行，从候选里选定这句 15 字版本。
  String get blePermissionBothMissing => _english
      ? 'Turn on "Nearby devices" and "Location" permissions'
      : '请开启“附近设备”和“位置信息”权限';

  /// 只缺「附近设备」权限。
  String get bleNeedBluetoothPermission =>
      _english ? 'Turn on "Nearby devices" permission' : '还需要开启「附近设备」权限';

  /// 只缺「位置信息」权限。
  String get bleNeedLocationPermission =>
      _english ? 'Turn on "Location" permission' : '还需要开启「位置信息」权限';

  /// 两项权限都有、但手机「定位服务」总开关没开（这种情况下系统照样扫不到）。
  String get bleNeedLocationService =>
      _english ? 'Turn on your phone\'s location service' : '请打开手机定位服务';

  /// 蓝牙权限被拒时那枚主行动按钮（跳系统设置开权限）。
  String get bleOpenSettingsLabel => _english ? 'Open settings' : '去开启';

  /// 「去开启」跳转失败时的提示。
  String get bleOpenSettingsFailed => _english
      ? 'Couldn\'t open settings. Please try again.'
      : '打开系统设置失败，请稍后再试。';

  /// 联网方式选项：蓝牙。
  String get connectionTypeBluetoothLabel => _english ? 'Bluetooth' : '蓝牙';

  /// Wi-Fi 配置页说明与字段。
  String get addFlowWifiNetworkHint => _english
      ? 'Enter your home Wi-Fi name and password; the device will use this network.'
      : '填写家里 Wi-Fi 的名称和密码，设备将使用该网络联网。';

  String get wifiNameLabel => _english ? 'Wi-Fi name' : 'Wi-Fi 名称';

  /// 名称输入框**框内**的提示（用户口径 2026-10-10：名称 / 密码两个框里都要有提示文案）。
  String get wifiNameHint => _english ? 'Enter the Wi-Fi name' : '请输入 Wi-Fi 名称';

  String get wifiSwitchNetworkLabel => _english ? 'Switch network' : '切换网络';

  String get wifiPasswordLabel => _english ? 'Wi-Fi password' : 'Wi-Fi 密码';

  /// 密码输入框**框内**的提示（与 [wifiNameHint] 同一口径）。
  String get wifiPasswordHint =>
      _english ? 'Enter the Wi-Fi password' : '请输入 Wi-Fi 密码';

  /// Wi-Fi 列表弹层：标题与各状态提示。
  String get wifiPickerTitle =>
      _english ? 'Choose a Wi-Fi network' : '选择 Wi-Fi 网络';

  String get wifiScanningLabel =>
      _english ? 'Scanning nearby Wi-Fi' : '正在扫描附近 Wi-Fi';

  String get wifiEmptyLabel =>
      _english ? 'No Wi-Fi found. Try again later' : '未发现可用 Wi-Fi，请稍后重试';

  String get wifiDisabledLabel => _english
      ? "Turn on your phone's Wi-Fi before switching networks"
      : '请先打开手机 Wi-Fi 后再切换网络';

  String get wifiLocationDisabledLabel => _english
      ? 'Turn on phone location before scanning Wi-Fi'
      : '请先打开手机定位后再扫描 Wi-Fi';

  String get wifiPermissionLabel => _english
      ? 'Location permission is needed to list nearby Wi-Fi'
      : '需要位置权限才能获取附近 Wi-Fi';

  String get wifiUnsupportedLabel => _english
      ? 'This device cannot list Wi-Fi networks'
      : '当前设备暂不支持获取 Wi-Fi 列表';

  String get wifiListFailedLabel => _english
      ? 'Could not get the Wi-Fi list. Try again later'
      : '获取 Wi-Fi 列表失败，请稍后重试';

  /// Wi-Fi 信号档位（由 RSSI 分级；`信号未知` 是系统通道未回传时的兜底）。
  String get wifiSignalGood => _english ? 'Strong' : '信号良好';

  String get wifiSignalFair => _english ? 'Good' : '信号较强';

  String get wifiSignalWeak => _english ? 'Fair' : '信号一般';

  String get wifiSignalUnknown => _english ? 'Signal unknown' : '信号未知';

  // —— 添加设备流程的用户提示（配网 / 绑定 / 二维码）——

  /// 未填写完整 Wi-Fi 信息。
  String get addFlowWifiInfoRequiredNotice =>
      _english ? 'Enter the full Wi-Fi details' : '请填写完整的 Wi-Fi 信息';

  /// 设备连不上 Wi-Fi。
  String get addFlowWifiConnectFailedNotice => _english
      ? 'The device could not join the Wi-Fi. Check the password and try again'
      : '设备未能连上 Wi-Fi，请检查密码后重试';

  /// Wi-Fi 配置下发失败。
  String get addFlowWifiSendFailedNotice => _english
      ? 'Could not send the Wi-Fi setup. Try again'
      : 'Wi-Fi 配置发送失败，请重试';

  /// 设备已在当前账号的设备列表里。
  String get addFlowDeviceAlreadyAddedNotice =>
      _english ? 'This device is already in your device list' : '设备已在你的设备列表中';

  /// 设备已被其他账号绑定。
  String get addFlowDeviceBoundByOtherNotice => _english
      ? 'This device is already bound to another account'
      : '该设备已被其他账号绑定';

  /// 设备未注册（配网链路）。
  String get addFlowDeviceNotRegisteredNotice => _english
      ? 'The device is not registered. Make sure setup is finished'
      : '设备未注册，请确认设备已完成配网';

  /// 设备状态查询失败。
  String get addFlowDeviceStatusFailedNotice => _english
      ? 'Could not check the device status. Try again later'
      : '设备状态查询失败，请稍后重试';

  /// 未注册（绑定链路）。
  String get addFlowDeviceNotRegisteredSetupNotice => _english
      ? 'The device is not registered. Finish setup first'
      : '设备未注册，请先完成配网';

  /// 宠物列表获取失败（请求失败 / 结果失败两种口径）。
  String get addFlowPetsUnavailableNotice =>
      _english ? 'Could not load your pets. Try again later' : '无法获取宠物列表，请稍后重试';

  String get addFlowPetsLoadFailedNotice => _english
      ? 'Could not load the pet list. Try again later'
      : '宠物列表加载失败，请稍后重试';

  /// 命名页校验。
  String get addFlowDeviceNameRequiredNotice =>
      _english ? 'Give the device a name' : '请为设备填写名称';

  String get addFlowDeviceNameLengthNotice =>
      _english ? 'Device name must be 1-10 characters' : '设备名称需为 1-10 个字符';

  /// 绑定失败（按 `DeviceFailure.kind` 分支）。
  String get addFlowBindConflictNotice =>
      _english ? 'This device is already bound' : '设备已被其他账号绑定';

  String get addFlowDeviceNameInvalidNotice => _english
      ? 'That device name is not valid, please re-enter'
      : '设备名称不合法，请重新填写';

  String get addFlowBindFailedNotice =>
      _english ? 'Binding failed. Try again later' : '设备绑定失败，请稍后重试';

  /// 二维码相关提示。
  String get addFlowQrGenerateFailedNotice => _english
      ? 'Could not generate the QR code. Try again later'
      : '二维码生成失败，请稍后重试';

  String get addFlowQrExpiredNotice => _english
      ? 'The QR code expired, please generate a new one'
      : '二维码已过期，请重新生成';

  String get addFlowScanQrFirstNotice => _english
      ? 'Scan the device QR code to get its ID first'
      : '请先扫描设备二维码获取设备识别码';

  // ---------------------------------------------------------------------------
  // 蓝牙扫描层的展示映射（扫描层没有 language，合成值保持中文口径，这里只做展示）
  // ---------------------------------------------------------------------------

  /// 蓝牙候选设备的类型名：入参是扫描层合成值（`Wi-Fi 设备` / `4G 设备` /
  /// `未知设备类型`），未收录时原样返回。
  String bleDeviceTypeLabel(String label) => _english
      ? switch (label) {
          'Wi-Fi 设备' => 'Wi-Fi device',
          '4G 设备' => '4G device',
          '未知设备类型' => 'Unknown device',
          _ => label,
        }
      : label;

  /// 蓝牙候选设备卡片的副标题（`类型 · 设备 ID：xxx`）。
  ///
  /// 入参是 [DeviceAddBleCandidate.summary] 的中文合成值；英文态下按同一
  /// 分隔符还原成「类型 + Device ID」两段再拼英文。
  String bleCandidateSummary(String summary) {
    if (!_english) return summary;
    const separator = ' · 设备 ID：';
    final index = summary.indexOf(separator);
    if (index < 0) return summary;
    final typeLabel = summary.substring(0, index);
    final license = summary.substring(index + separator.length);
    return '${bleDeviceTypeLabel(typeLabel)} · Device ID: $license';
  }

  /// Wi-Fi 加密方式名：入参是配网层合成值（`开放网络` / `未知加密方式` 或系统
  /// 回传的 WPA/WPA2 等），未收录时原样返回。
  String wifiSecurityLabel(String label) => _english
      ? switch (label) {
          '开放网络' => 'Open network',
          '未知加密方式' => 'Unknown security',
          _ => label,
        }
      : label;

  // ---------------------------------------------------------------------------
  // 设备分享页 / 加入分享页（补齐第 1 批未覆盖的展示位）
  // ---------------------------------------------------------------------------

  /// 分享成员名为空时的兜底称呼（窄头像/标题）。
  String get shareFamilyFallbackName => _english ? 'Family' : '家人';

  /// 二维码卡片：空态 / 过期 / 刷新。
  String get qrEmptyLabel => _english ? 'No QR code yet' : '暂无二维码';

  String get qrExpiredLabel =>
      _english ? 'QR code expired, please refresh' : '二维码已过期，请刷新';

  String get refreshQrLabel => _english ? 'Refresh QR code' : '刷新二维码';

  String get refreshingLabel => _english ? 'Refreshing…' : '刷新中…';

  /// 成员列表「加载更多」。
  String get loadMoreLabel => _english ? 'Load more' : '加载更多';

  /// 成员加入时间（真实日期口径，带年月日）。
  ///
  /// 用户口径 2026-10-13：「删除名称下面的家人文案，只有什么时候加入」——不再带
  /// 「家人 ·」前缀，只留加入时间。
  String shareMemberJoinedAtLabel(int year, int month, int day) =>
      _english ? 'Joined $month/$day/$year' : '$year年$month月$day日加入';

  /// 分享页整页加载失败。
  String get shareLoadFailedLabel =>
      _english ? 'Could not load device sharing info' : '暂时无法加载设备分享信息';

  /// 被分享设备类型名：入参是页面层按 `DeviceType` 合成的中文值，未收录时原样返回。
  String sharedDeviceTypeLabel(String label) => _english
      ? switch (label) {
          '喂食器' => 'Feeder',
          '猫砂盆' => 'Litter box',
          '项圈' => 'Collar',
          '饮水机' => 'Water fountain',
          '摄像机' => 'Camera',
          '未知设备' => 'Unknown device',
          _ => label,
        }
      : label;

  /// 加入分享页：顶栏标题 / 加载态 / 卡片标题。
  String get joinShareHeaderTitle =>
      _english ? 'Join a shared device' : '加入分享设备';

  String get joinShareLoadingLabel =>
      _english ? 'Getting the share info…' : '正在获取设备分享信息…';

  String get joinShareConfirmTitle => _english ? 'Join this device' : '确认加入设备';

  /// 加入分享页：信息行标签。
  String get joinShareOwnerLabel => _english ? 'Shared by' : '分享人';

  String get joinShareDeviceTypeLabel => _english ? 'Device type' : '设备类型';

  String get joinShareModelLabel => _english ? 'Model' : '设备型号';

  String get joinShareValidityLabel => _english ? 'Valid for' : '有效期';

  /// 加入分享页：按钮与结果。
  String get joinShareJoiningLabel => _english ? 'Joining…' : '加入中…';

  String get joinShareConfirmLabel => _english ? 'Join' : '确认加入';

  String get joinShareDoneHint => _english
      ? 'Device joined. Returning to the device list soon'
      : '设备已加入，稍后返回设备列表';

  /// 加入分享页：邀请已失效。
  String get joinShareExpiredLabel => _english ? 'Expired' : '已失效';

  /// 导航地图 App 名：入参是 `map_navigation.dart` 里的中文 App 名（值），
  /// 未收录时原样返回。
  String mapAppNameLabel(String name) => _english
      ? switch (name) {
          '高德地图' => 'Amap',
          '百度地图' => 'Baidu Maps',
          '腾讯地图' => 'Tencent Maps',
          '苹果地图' => 'Apple Maps',
          _ => name,
        }
      : name;

  /// 导航地图 App 的圆形头像字（窄容器，英文取单字母）。
  String mapAppShortLabel(String shortName) => _english
      ? switch (shortName) {
          '高' => 'A',
          '百' => 'B',
          '腾' => 'T',
          '苹' => 'M',
          _ => shortName,
        }
      : shortName;

  /// 设备名展示：入参是服务端 `name` 为空时由 `device_api.dart` 的
  /// `_fallbackDeviceName` 合成的兜底名。
  ///
  /// **这些兜底名是值不是文案**：它们会被写进 `DeviceSummaryDto.name`，参与设备列表
  /// 去重与本地改名回写判定（`device_list_controller_notifier`），任何语言下都保持
  /// 中文；只在这里做展示层映射，用户自己起的设备名（含中文）原样返回。
  ///
  /// 命名避开已有的 [deviceNameLabel]（那是「设备名称」这一行标签）。
  String sharedDeviceNameLabel(String name) => _english
      ? switch (name) {
          '共享喂食器' => 'Shared feeder',
          '共享猫砂盆' => 'Shared litter box',
          '共享项圈' => 'Shared collar',
          '共享饮水机' => 'Shared water fountain',
          '共享摄像机' => 'Shared camera',
          '共享设备' => 'Shared device',
          _ => name,
        }
      : name;

  /// 蓝牙候选卡片的设备名：入参是扫描层合成值——广播名为空时回落
  /// `ble_device_scanner.dart` 的「毛球设备」或 `tracker_models.dart` 的「几米定位器」，
  /// 否则是设备真实广播名（数据，任何语言下都不译）。
  ///
  /// **兜底名同样保持中文**（参与候选列表去重与选中回填），英文展示走本方法。
  String bleCandidateNameLabel(String name) => _english
      ? switch (name) {
          '毛球设备' => 'Furball Device',
          '几米定位器' => 'Jimi Tracker',
          _ => name,
        }
      : name;

  // ---------------------------------------------------------------------------
  // 摄像机设置页补充文案（`pages/devices_camera_pages.dart`）
  //
  // 其余行标签 / 开关 / 提示沿用上面的 §「各设备设置页公共文案」，
  // 这里只补摄像机独有的三条开关行与流量卡行。
  // ---------------------------------------------------------------------------

  /// 摄像机设置页：概览卡「流量卡号」行标签（仅设备属主会返回该行）。
  String get iccIdLabel => _english ? 'SIM card' : '流量卡号';

  /// 摄像机设置页：「移动侦测」开关标题。
  String get motionDetectionTitle => _english ? 'Motion detection' : '移动侦测';

  /// 摄像机设置页：「移动侦测」开关说明。
  String get motionDetectionDetail =>
      _english ? 'Save clips when pet activity is detected' : '检测到宠物活动时保存片段';

  /// 摄像机设置页：「隐私模式」开关标题。
  String get privacyModeTitle => _english ? 'Privacy mode' : '隐私模式';

  /// 摄像机设置页：「隐私模式」开关说明。
  String get privacyModeDetail =>
      _english ? 'Pauses video and audio capture' : '开启后暂停画面与声音采集';

  // ---------------------------------------------------------------------------
  // 实时播放器控制行（`pages/devices_camera_pages.dart` 的 CameraLivePlayerVideo）
  //
  // 清晰度 / 声音 / 横屏三个按钮文案沿用上面的 [clarityControlLabel] 等，
  // 这里只补加载占位、连接失败与重连。
  // ---------------------------------------------------------------------------

  /// 实时画面加载中的占位文案。
  String get livePlayerLoadingLabel =>
      _english ? 'Meiqiu is loading the live view' : '煤球正在加载画面';

  /// 实时画面连接失败时的兜底文案（真实错误信息优先）。
  String get liveConnectFailedLabel =>
      _english ? 'Could not connect to the live view' : '实时画面连接失败';

  /// 实时画面「重连」按钮。
  String get liveReconnectLabel => _english ? 'Reconnect' : '重连';

  // ---------------------------------------------------------------------------
  // 设备添加流程：手机二维码配网（`pages/device_add_flow_phone_qr.dart`）
  // ---------------------------------------------------------------------------

  /// 二维码已过期，点击刷新重新生成。
  String get addPhoneQrExpiredRefreshHint => _english
      ? 'QR code expired — tap refresh for a new one'
      : '二维码已过期，点击刷新重新生成';

  /// 倒计时前缀（后接 `mm:ss`；中英都保留尾随空格，拼接结构不变）。
  String get addPhoneQrCountdownPrefix =>
      _english ? 'QR code expires in ' : '二维码剩余 ';

  /// 「刷新二维码」按钮。
  String get addPhoneQrRefreshLabel => _english ? 'Refresh QR code' : '刷新二维码';

  /// 二维码已过期（二维码框内占位）。
  String get addPhoneQrExpiredLabel => _english ? 'QR code expired' : '二维码已过期';

  /// 二维码生成失败（二维码框内占位）。
  String get addPhoneQrFailedLabel =>
      _english ? 'Could not generate the QR code' : '二维码生成失败';

  /// 手机屏幕正对设备摄像头的距离提示。
  String get addPhoneQrDistanceHint => _english
      ? 'Hold the phone screen facing the device camera, about 15–20 cm away.'
      : '将手机屏幕正对设备摄像头，保持约 15–20 厘米距离。';

  // ---------------------------------------------------------------------------
  // 设备添加流程：退出确认弹窗（`pages/device_add_flow_widgets.dart`）
  //
  // 中文问号「？」是既有口径，逐字保留；英文用半角 `?`。
  // ---------------------------------------------------------------------------

  /// 退出确认弹窗标题。
  String get deviceAddExitTitle =>
      _english ? 'Quit adding the device?' : '确认退出设备添加？';

  /// 退出确认弹窗说明（窄容器单行，英文取短写法）。
  String get deviceAddExitHint => _english
      ? 'Reset the device before adding it again.'
      : '此时返回，需要先重置设备后再重新添加。';

  /// 退出确认弹窗「继续添加」。
  String get deviceAddContinueLabel => _english ? 'Keep adding' : '继续添加';

  /// 退出确认弹窗「确认返回」。
  String get deviceAddExitConfirmLabel => _english ? 'Go back' : '确认返回';
}
