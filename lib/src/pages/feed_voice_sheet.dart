// 出粮语音设置（喂食器设置页入口 + 底部编辑面板）。
//
// 交互约束：单语音，保存即替换；录制/选择文件后必须先保存才会上传。
// 上传是 multipart；服务端负责转码成 16k mono WAV，客户端不做音频处理。
//
// 视觉口径（2026-11-17 用户口径「出粮语音弹窗内 UI 不好看，请根据当前 App 整体的
// 风格帮我美化」，采纳「方案 A · 序列式」）：
// * 外壳 / 关闭键 / 按钮 / 波形一律走全 App 的共享件——`PetBottomSheetSurface`
//   （纯白面 + 顶圆角 28 + 向上柔影，无抓手）、`PrototypeDialogCloseButton`、
//   `PetPrimaryActionButton`、`PetDialogActionButton`、`PetWaveform`；
// * 颜色 / 间距 / 圆角 / 字号全部取 `pet_tokens.dart`，不再用 `Theme.of(context)` 的
//   `colorScheme` 与 M3 自动生成的灰（原来的 `surfaceContainerLow` 灰卡压在纯白面板上
//   发脏，`onSurfaceVariant` 也不在 App 色板里）；
// * 主行动只有一枚，随状态切换：开始录音 → 停止录音 → 保存并下发 → 试听这段语音；
// * 同步状态升格为一枚彩色胶囊（绿 / 珊瑚 + 转圈 / 红 + 重试）。

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../app/providers/infrastructure_providers.dart';
import '../config/app_config.dart';
import '../device/device_idempotency_key_pool.dart';
import '../device/device_messages.dart';
import '../device/device_repository.dart';
import '../device/feed_voice_models.dart';
import '../device/feed_voice_repository.dart';
import '../theme/pet_tokens.dart';
import '../widgets/common_messages.dart';
import '../widgets/pet_action_button.dart';
import '../widgets/pet_bottom_sheet_surface.dart';
import '../widgets/pet_pressable.dart';
import '../widgets/pet_waveform.dart';
import '../widgets/prototype_dialog_close_button.dart';
import 'devices_common_display.dart';
import 'devices_feeder_settings.dart';

import '../theme/pet_typography.dart';

/// 设置页里的「出粮语音」行；只在设备支持且当前账号是所有者时出现。
class FeedVoiceSettingsTile extends ConsumerStatefulWidget {
  const FeedVoiceSettingsTile({
    super.key,
    required this.license,
    this.messages = const DeviceMessageCatalog.chinese(),
    this.last = false,
  });

  final String license;
  final DeviceMessageCatalog messages;

  /// 是否作为卡片里的最后一行（不画行底分割线）。
  ///
  /// 2026-11-19 喂食器设置页删掉状态通知 / 单份重量 / 防卡粮提醒 / 设备童锁之后，
  /// 「出粮语音」成了卡片里唯一的一行，调用处传 `true` 去掉那条悬空的底分割线。
  final bool last;

  @override
  ConsumerState<FeedVoiceSettingsTile> createState() =>
      _FeedVoiceSettingsTileState();
}

class _FeedVoiceSettingsTileState extends ConsumerState<FeedVoiceSettingsTile> {
  FeedVoiceStatus? _status;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final repository = ref.read(productionFeedVoiceRepositoryProvider);
    final result = await repository.getStatus(license: widget.license);
    if (!mounted) return;
    switch (result) {
      case DeviceSucceeded(:final value):
        setState(() {
          _status = value;
          _loading = false;
        });
      case DeviceFailed():
        setState(() => _loading = false);
    }
  }

  Future<void> _openSheet() async {
    final status = _status;
    if (status == null || !status.supported || !status.canEdit) return;
    await showFeedVoiceSheet(
      context: context,
      license: widget.license,
      initialStatus: status,
      repository: ref.read(productionFeedVoiceRepositoryProvider),
      messages: FeedVoiceMessages(widget.messages.language),
      // 2026-11-17 用户口径：「设置完出粮语音后，设备设置页面还是显示未设置，
      // 要退出设备设置页面再进来才会显示已设置」——面板里保存 / 删除 / 同步成功
      // 后就地刷新这一行，不用退出重进。
      onChanged: () => unawaited(_load()),
    );
    // 面板里 mutate 成功时已通过 `onChanged` 刷新；关闭后再取一次，跟上服务端
    // 异步变化的「等待下发 → 已下发」。
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (_loading || status == null || !status.supported || !status.canEdit) {
      return const SizedBox.shrink();
    }
    final messages = FeedVoiceMessages(widget.messages.language);
    return FeederSettingsRow(
      title: messages.title,
      detail: _detailText(status, messages),
      onTap: () => unawaited(_openSheet()),
      last: widget.last,
      // 2026-11-17 用户口径：「不应该只有点到 > 才弹窗，而是出粮语音这一整块点击
      // 都有效」——点击热区交给整行（`FeederSettingsRow.onTap`），右侧箭头降级为
      // 纯装饰。
      //
      // 2026-11-20 用户口径（逐字）：「右边的箭头要统一样式并且右对齐」——原先这里
      // 是 Material 字形箭头 + 左右各 12dp 留白（右缘比同卡其它行靠里 12dp），
      // 现在换成与「分享设备 / 固件版本」同一枚 `DeviceSettingsChevron`。
      trailing: const DeviceSettingsChevron(),
    );
  }

  String _detailText(FeedVoiceStatus status, FeedVoiceMessages messages) {
    // 2026-11-19 用户口径（逐字）：「删除出粮语音设置项下面的未设置」
    // ——没有录制语音时不再显示「未设置」这行小字，行里只留标题与右侧箭头；
    // 返回空串后由 `FeederSettingsRow` 跳过 detail 的渲染（连 4dp 间距一起去掉）。
    if (!status.hasVoice) return '';
    final duration = (status.voice!.durationMs / 1000).toStringAsFixed(1);
    final durationLabel = '${duration}s';
    return '${messages.setWithDuration(durationLabel)} · '
        '${messages.syncLabel(status.sync.status)}';
  }
}

/// 打开出粮语音编辑面板；设备设置页与设备主页常用功能共用同一入口。
Future<void> showFeedVoiceSheet({
  required BuildContext context,
  required String license,
  required FeedVoiceStatus initialStatus,
  required FeedVoiceRepository repository,
  required FeedVoiceMessages messages,
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // 安全区由面板内部那层 `SafeArea(top: false)` 处理：白面一直铺到屏幕底，
    // 内容再让出底部安全区（外壳因此不会被托盘/Home Indicator 顶出白边）。
    useSafeArea: false,
    backgroundColor: Colors.transparent,
    barrierColor: PetColors.modalScrim,
    constraints: const BoxConstraints(maxWidth: 600),
    sheetAnimationStyle: const AnimationStyle(
      duration: PetMotion.slow,
      reverseDuration: PetMotion.normal,
    ),
    builder: (context) => FeedVoiceSheet(
      license: license,
      initialStatus: initialStatus,
      repository: repository,
      messages: messages,
      onChanged: onChanged,
    ),
  );
}

/// 出粮语音编辑面板。
class FeedVoiceSheet extends StatefulWidget {
  const FeedVoiceSheet({
    super.key,
    required this.license,
    required this.initialStatus,
    required this.repository,
    required this.messages,
    required this.onChanged,
  });

  final String license;
  final FeedVoiceStatus initialStatus;
  final FeedVoiceRepository repository;
  final FeedVoiceMessages messages;

  /// 保存 / 删除 / 重试同步成功后回调，让设置页那一行立刻刷新（面板不必先关掉）。
  final VoidCallback onChanged;

  @override
  State<FeedVoiceSheet> createState() => _FeedVoiceSheetState();
}

class _FeedVoiceSheetState extends State<FeedVoiceSheet> {
  /// 录音上限：产品口径 60 秒（服务端也按 60 秒 / 2 MiB 校验）。
  ///
  /// 客户端不再直接把 `limits.maxDurationMs` 当自动停止时长：该值历史上下发过
  /// 1 秒级的异常值，录音会在用户没点停止时被截断（用户口径 2026-11-17：
  /// 「点击录音后，我还没点击停止就自动停止了，只录了一秒」）。只有服务端给出
  /// 可信的上限（≥ [_minPlausibleLimit]）时才采信，其余一律回落到 60 秒；
  /// 真正超长由服务端拒收，文案见 `FeedVoiceMessages.errorForCode`。
  static const _maxRecordLimit = Duration(seconds: 60);
  static const _minPlausibleLimit = Duration(seconds: 10);

  /// 面板内容的内边距与卡片间距（全部取 `PetSpacing`，不在这里写字面量）。
  static const EdgeInsets _sheetPadding = EdgeInsets.fromLTRB(
    PetSpacing.s5,
    PetSpacing.s4,
    PetSpacing.s5,
    PetSpacing.s5,
  );

  /// 前台短录音的口径：系统打断与输入设备切换都不许让这一条提前结束。
  ///
  /// `audioInterruption: none` 同时意味着不去向系统抢音频焦点，避免和试听播放器、
  /// 背景音乐互抢导致录音被挂起。
  static const _recordConfig = RecordConfig(
    encoder: AudioEncoder.wav,
    sampleRate: 16000,
    numChannels: 1,
    bitRate: 256000,
    audioInterruption: AudioInterruptionMode.none,
    audioRouteChange: AudioRouteChangeMode.follow,
  );

  final AudioRecorder _recorder = AudioRecorder();
  final DeviceIdempotencyKeyPool _keys = DeviceIdempotencyKeyPool();
  final Player _player = Player();
  StreamSubscription<RecordState>? _recordStates;
  late FeedVoiceStatus _status;
  Timer? _recordTimer;

  /// 录音计时的秒脉冲：只驱动界面上的 `0:07 / 1:00`，不参与收尾。
  ///
  /// 与 [_recordTimer] 分开：那个是「到上限自动停」的一次性定时器，行为一个字都不能
  /// 动（用户口径 2026-11-17 明确抱怨过录音被提前结束），这里只是显示用的心跳。
  Timer? _recordTicker;
  Duration _recordElapsed = Duration.zero;
  String? _recordPath;
  Uint8List? _pickedBytes;
  String? _pickedName;
  String? _pickedMime;
  bool _recording = false;
  bool _stoppingRecord = false;
  bool _busy = false;
  bool _previewing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _player.stream.completed.listen((completed) {
      if (completed && mounted) setState(() => _previewing = false);
    });
    _recordStates = _recorder.onStateChanged().listen(
      _onRecorderState,
      onError: (Object _) => unawaited(_finishInterruptedTake()),
    );
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _recordTicker?.cancel();
    unawaited(_recordStates?.cancel());
    unawaited(_recorder.dispose());
    unawaited(_player.dispose());
    super.dispose();
  }

  bool get _hasSelection => _pickedBytes != null && _pickedBytes!.isNotEmpty;

  /// 是否能从手机里选音频文件。
  ///
  /// 2026-11-17 用户口径（逐字）：「如果是iOS，不要有选择文件的按钮」——iOS 上只保留
  /// 录音，弹窗里不出现「选择文件」；`_pickFile` 本身仍保留给其它平台。
  ///
  /// 判据用 `Platform.isIOS`（本文件本来就用 `dart:io` 读录音文件）：Material
  /// 没有转出 `defaultTargetPlatform`，这里不额外引 `foundation`，与
  /// `services/map_navigation.dart` 等处的写法一致。
  bool get _canPickFile => !Platform.isIOS;

  Duration get _recordLimit {
    final limit = widget.initialStatus.limits.maxDuration;
    if (limit < _minPlausibleLimit || limit > _maxRecordLimit) {
      return _maxRecordLimit;
    }
    return limit;
  }

  /// 平台侧录音状态：系统打断、输入设备变化、采集失败都会从这里冒出来。
  ///
  /// 口径是「只有用户点停止才结束这一条」：被挂起就直接续录；真的被平台结束时
  /// 按真实状态收尾（界面不能一直显示在录，也不能悄悄丢一段）。
  void _onRecorderState(RecordState state) {
    if (!mounted || !_recording || _stoppingRecord) return;
    switch (state) {
      case RecordState.record:
        break;
      case RecordState.pause:
        unawaited(_resumeRecord());
      case RecordState.stop:
        unawaited(_finishInterruptedTake());
    }
  }

  Future<void> _resumeRecord() async {
    try {
      await _recorder.resume();
    } catch (_) {
      await _finishInterruptedTake();
    }
  }

  Future<void> _stopPreviewIfPlaying() async {
    if (!_previewing) return;
    await _player.stop();
    if (mounted) setState(() => _previewing = false);
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      await _stopRecord();
      return;
    }
    if (_busy) return;
    // 试听中的播放器会占着音频输出：先停掉再录，避免录进喇叭里的声音。
    await _stopPreviewIfPlaying();
    if (!await _recorder.hasPermission()) {
      _toast(widget.messages.microphoneDenied);
      return;
    }
    if (!mounted) return;
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/feed_voice_${DateTime.now().microsecondsSinceEpoch}.wav';
    if (!mounted) return;
    try {
      await _recorder.start(_recordConfig, path: path);
    } catch (_) {
      unawaited(_recorder.cancel());
      _toast(widget.messages.recordFailed);
      return;
    }
    if (!mounted) return;
    setState(() {
      _recording = true;
      _recordPath = path;
      _recordElapsed = Duration.zero;
      _error = null;
    });
    _recordTicker?.cancel();
    _recordTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_recording) return;
      setState(() => _recordElapsed += const Duration(seconds: 1));
    });
    _recordTimer?.cancel();
    final limit = _recordLimit;
    _recordTimer = Timer(limit, () {
      if (!mounted || !_recording) return;
      _toast(widget.messages.recordLimitReached(limit.inSeconds));
      unawaited(_stopRecord());
    });
  }

  Future<void> _stopRecord() async {
    if (!_recording) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    _recordTicker?.cancel();
    _recordTicker = null;
    _stoppingRecord = true;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {
      path = null;
    } finally {
      _stoppingRecord = false;
    }
    // 平台已经自己结束过这一条时 `stop()` 拿不到路径，回落到开始时的落盘路径。
    await _finishTake(path ?? _recordPath);
  }

  /// 平台单方面结束了这一条（采集失败 / 设备消失 / 打断未能续录）：按真实状态收尾。
  Future<void> _finishInterruptedTake() async {
    if (!mounted || !_recording) return;
    _recordTimer?.cancel();
    _recordTimer = null;
    _recordTicker?.cancel();
    _recordTicker = null;
    await _finishTake(_recordPath, interrupted: true);
  }

  /// 收尾一条录音：读文件、校验大小、进入「已选择、待保存」态。
  Future<void> _finishTake(String? target, {bool interrupted = false}) async {
    if (!mounted) return;
    if (_recording) setState(() => _recording = false);
    if (target == null) {
      if (interrupted) _toast(widget.messages.recordInterrupted);
      return;
    }
    try {
      final bytes = await File(target).readAsBytes();
      if (!mounted) return;
      final limits = widget.initialStatus.limits;
      if (bytes.isEmpty) {
        _toast(widget.messages.recordEmpty);
        return;
      }
      if (bytes.length > limits.maxInputBytes) {
        _toast(widget.messages.fileTooLarge);
        return;
      }
      setState(() {
        _pickedBytes = bytes;
        _pickedName = 'feed_voice.wav';
        _pickedMime = 'audio/wav';
        _error = null;
      });
      if (interrupted) _toast(widget.messages.recordInterrupted);
    } catch (_) {
      _toast(widget.messages.recordFailed);
    }
  }

  Future<void> _pickFile() async {
    final limits = widget.initialStatus.limits;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: limits.inputFormats.isEmpty
          ? const <String>['m4a', 'aac', 'mp3', 'wav']
          : limits.inputFormats,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      _toast(widget.messages.fileReadFailed);
      return;
    }
    if (bytes.length > limits.maxInputBytes) {
      _toast(widget.messages.fileTooLarge);
      return;
    }
    if (!mounted) return;
    setState(() {
      _pickedBytes = bytes;
      _pickedName = file.name.isEmpty ? 'feed_voice' : file.name;
      _pickedMime = _mimeForName(file.name);
      _recordPath = null;
      _error = null;
    });
  }

  Future<void> _save() async {
    final bytes = _pickedBytes;
    if (bytes == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final signature =
        'upload:${widget.license}:${_pickedName ?? ''}:${bytes.length}';
    final key = _keys.keyFor(signature);
    final result = await widget.repository.upload(
      license: widget.license,
      bytes: bytes,
      fileName: _pickedName ?? 'feed_voice',
      mimeType: _pickedMime ?? 'audio/wav',
      idempotencyKey: key,
      source: _recordPath != null ? 'RECORD' : 'FILE',
    );
    if (!mounted) return;
    switch (result) {
      case DeviceSucceeded(:final value):
        _keys.release(signature);
        setState(() {
          _status = value;
          _busy = false;
          _pickedBytes = null;
          _pickedName = null;
          _pickedMime = null;
          _recordPath = null;
        });
        widget.onChanged();
        _toast(widget.messages.saved);
      case DeviceFailed(:final failure):
        setState(() {
          _busy = false;
          _error = _errorText(failure);
        });
    }
  }

  // 2026-11-17 用户口径（方案 A）：「删除这段语音」入口下线，面板里不再有清空动作
  // ——已经设置过就只能「重新录音 / 选择文件」替换。服务端 `POST .../feed_voice/clear`
  // 与 `FeedVoiceRepository.clear` 保留在契约层（以后有别的入口再接），这里不再调用。

  Future<void> _sync() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.repository.sync(license: widget.license);
    if (!mounted) return;
    switch (result) {
      case DeviceSucceeded(:final value):
        setState(() {
          _status = value;
          _busy = false;
        });
        widget.onChanged();
        _toast(widget.messages.syncRequested);
      case DeviceFailed(:final failure):
        setState(() {
          _busy = false;
          _error = _errorText(failure);
        });
    }
  }

  Future<void> _preview() async {
    final voice = _status.voice;
    if (voice == null || voice.previewUrl.isEmpty) {
      _toast(widget.messages.previewUnavailable);
      return;
    }
    try {
      if (_previewing) {
        await _player.stop();
        if (mounted) setState(() => _previewing = false);
        return;
      }
      await _player.open(Media(voice.previewUrl));
      if (mounted) setState(() => _previewing = true);
    } catch (_) {
      _toast(widget.messages.previewUnavailable);
    }
  }

  String _errorText(DeviceFailure failure) {
    final code = failure.serverCode ?? '';
    return widget.messages.errorForCode(code);
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final messages = widget.messages;
    // 主角卡只在「有东西可看」时占位：还没设置 / 没在录音时这一块整块不出现
    // （2026-11-17 用户口径：「还没有出粮语音那块去掉」）。
    final Widget? hero = _buildHero(status, messages);
    return PetBottomSheetSurface(
      constraints: BoxConstraints(
        maxWidth: 600,
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: _sheetPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildHeader(context, messages),
              if (hero != null) ...<Widget>[
                const SizedBox(height: PetSpacing.s4),
                hero,
              ],
              const SizedBox(height: PetSpacing.s4),
              ..._buildActions(status, messages),
              // 底部常驻说明已按用户口径撤掉；失败原因仍然要留一行（否则保存 / 下发
              // 失败时界面上没有任何解释），所以只保留错误条。
              if (_error != null) ...<Widget>[
                const SizedBox(height: PetSpacing.s2),
                _FeedVoiceErrorBar(text: _error!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 标题行：居中标题 + 右上角关闭键（左侧留等宽占位，标题才真正居中）。
  Widget _buildHeader(BuildContext context, FeedVoiceMessages messages) {
    return Row(
      children: <Widget>[
        const SizedBox(width: PetSizes.controlSmall),
        Expanded(
          child: Text(
            messages.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: PetColors.text,
              fontSize: PetTextSize.pageTitle,
              height: PetTextHeight.title,
              fontWeight: PetTextWeight.bold,
            ),
          ),
        ),
        PrototypeDialogCloseButton(
          messages: CommonMessageCatalog(messages.language),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  /// 主角卡：正在录音 / 已有语音（带同步状态胶囊）。
  ///
  /// 还没有语音时返回 null——空态不再占一张「还没有出粮语音」的卡
  /// （2026-11-17 用户口径）。
  Widget? _buildHero(FeedVoiceStatus status, FeedVoiceMessages messages) {
    if (_recording) {
      return _FeedVoiceRecordingCard(
        messages: messages,
        elapsed: _recordElapsed,
        limit: _recordLimit,
      );
    }
    final voice = status.voice;
    if (!status.hasVoice || voice == null) return null;
    return _FeedVoiceSavedCard(
      messages: messages,
      meta: messages.voiceMeta(
        (voice.durationMs / 1000).toStringAsFixed(1),
        (voice.sizeBytes / 1024).toStringAsFixed(0),
      ),
      sync: status.sync.status,
      retryable:
          !_busy &&
          (status.sync.status == FeedVoiceSyncStatus.failed ||
              status.isPending),
      onRetry: () => unawaited(_sync()),
      previewing: _previewing,
      onPreview: _busy ? null : () => unawaited(_preview()),
    );
  }

  List<Widget> _buildActions(
    FeedVoiceStatus status,
    FeedVoiceMessages messages,
  ) {
    // 待保存：录完 / 选完文件，还没上传。这一段单独成卡（浅珊瑚水洗底），
    // 「不点保存就不会上传」这件事才看得见。
    if (_hasSelection) {
      return <Widget>[
        _FeedVoicePendingCard(
          messages: messages,
          fileName: _pickedName ?? '',
          busy: _busy,
          onCancel: _busy
              ? null
              : () => setState(() {
                  _pickedBytes = null;
                  _pickedName = null;
                  _pickedMime = null;
                  _recordPath = null;
                }),
          onSave: _busy ? null : () => unawaited(_save()),
        ),
      ];
    }
    // 录音中：唯一出口是「停止录音」，其它入口全部收起，避免误触。
    if (_recording) {
      return <Widget>[
        PetPrimaryActionButton(
          label: messages.stopRecord,
          height: PetSizes.controlLarge,
          fontSize: PetTextSize.button,
          leading: const Icon(
            LucideIcons.square,
            size: _FeedVoiceCard.glyph,
            color: PetColors.onCoral,
          ),
          onTap: _busy ? null : () => unawaited(_stopRecord()),
        ),
      ];
    }
    // 「还没有语音」与「已有语音」两档的按钮区完全同构（§56/§58：同一结构不写
    // 第二份），唯一差别是录音那枚的文案：没有语音叫「开始录音」，已经有了叫
    // 「重新录音」（2026-11-17 用户口径，同日「删除这段语音」入口按方案 A 下线）。
    //
    // 2026-11-17 用户口径（逐字）：「开始录音按钮颜色不要和选择文件按钮颜色一致」——
    // 原来已有语音那档是两枚同款白底次按钮并排（重新录音 / 选择文件），读起来分不出
    // 主次；录音这枚统一为珊瑚主行动，与空态同一套「一主一次」的层级。
    return <Widget>[
      PetPrimaryActionButton(
        label: status.hasVoice ? messages.rerecord : messages.record,
        height: PetSizes.controlLarge,
        fontSize: PetTextSize.button,
        leading: const Icon(
          LucideIcons.mic,
          size: _FeedVoiceCard.glyph,
          color: PetColors.onCoral,
        ),
        onTap: _busy ? null : () => unawaited(_toggleRecord()),
      ),
      // 2026-11-17 用户口径：「如果是iOS，不要有选择文件的按钮」——iOS 上只留录音，
      // 这一枚整块不出现（空的间距也跟着一起收掉，不留一条悬空的缝）。
      if (_canPickFile) ...<Widget>[
        const SizedBox(height: PetSpacing.s3),
        PetDialogActionButton(
          label: messages.pickFile,
          fontSize: PetTextSize.button,
          leading: Icon(
            LucideIcons.fileUp,
            size: _FeedVoiceCard.glyphSmall,
            color: _busy ? PetColors.textTertiary : PetColors.text,
          ),
          onTap: _busy ? null : () => unawaited(_pickFile()),
        ),
      ],
    ];
  }
}

/// 面板里所有卡片的公共几何与材质（白面 / 16 圆角 / 16 内距）。
///
/// 背景、描边、落影由三种卡片各自给：空态是浅薄荷（"还没有"不必浮起来），
/// 有语音是白面 + 发丝线 + 极轻暖影（与设置页 `DeviceCarePanel` 同一套语言），
/// 录音中是珊瑚水洗底 + 珊瑚描边（"正在进行"）。
class _FeedVoiceCard extends StatelessWidget {
  const _FeedVoiceCard({
    required this.child,
    this.background = PetColors.surface,
    this.borderColor,
    this.shadowed = false,
  });

  /// 卡片内图标块的边长 / 圆角（44dp，与设置页图标块同档）。
  static const double iconBlock = 44;
  static const double iconBlockRadius = PetRadius.glassControl;

  /// 图标块里的图形、以及按钮里领头的图形笔形。
  static const double glyph = 20;
  static const double glyphSmall = 18;

  /// 说明条 / 文字键里那枚小图标的笔形。
  static const double iconSmall = 16;

  /// 播放键里三角形往右的光学补偿（dp）：几何居中会让 ▶ 看着偏左。
  static const double playGlyphNudge = 1;

  /// 卡片标题字号：15（正文 16 / 标签 14 之间的那一档，与设置页、
  /// 「选择分享方式」弹层里的 15 号卡片标题同一观感）。
  static const double titleSize = 15;

  final Widget child;
  final Color background;
  final Color? borderColor;
  final bool shadowed;

  @override
  Widget build(BuildContext context) {
    final Color? border = borderColor;
    return Container(
      padding: const EdgeInsets.all(PetSpacing.s4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.control),
        border: border == null ? null : Border.all(color: border),
        boxShadow: shadowed ? PetShadows.xs : null,
      ),
      child: child,
    );
  }
}

/// 录音中主角卡：珊瑚水洗底 + 波形 + 计时（"到底在录吗"的答案）。
class _FeedVoiceRecordingCard extends StatelessWidget {
  const _FeedVoiceRecordingCard({
    required this.messages,
    required this.elapsed,
    required this.limit,
  });

  final FeedVoiceMessages messages;
  final Duration elapsed;
  final Duration limit;

  @override
  Widget build(BuildContext context) {
    return _FeedVoiceCard(
      background: PetFlatButtons.washFace,
      borderColor: PetFlatButtons.washBorder,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: _FeedVoiceCard.iconBlock,
            height: _FeedVoiceCard.iconBlock,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: PetColors.coral,
              borderRadius: BorderRadius.circular(
                _FeedVoiceCard.iconBlockRadius,
              ),
            ),
            // 一枚实心白点：录制中的指示，不随波形跳动。
            child: const SizedBox.square(
              dimension: PetSpacing.s3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: PetColors.surface,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  messages.recording,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: _FeedVoiceCard.titleSize,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s2),
                PetWaveform(
                  color: PetColors.coral,
                  animate: !MediaQuery.disableAnimationsOf(context),
                ),
                const SizedBox(height: PetSpacing.s2),
                Text(
                  '${_clockOf(elapsed)} / ${_clockOf(limit)}',
                  style: const TextStyle(
                    color: PetColors.coralDeep,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.fixed,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 已设置主角卡：白面 + 发丝线 + 极轻暖影，左侧一枚播放键、底部一枚同步状态胶囊。
class _FeedVoiceSavedCard extends StatelessWidget {
  const _FeedVoiceSavedCard({
    required this.messages,
    required this.meta,
    required this.sync,
    required this.retryable,
    required this.onRetry,
    required this.previewing,
    required this.onPreview,
  });

  final FeedVoiceMessages messages;
  final String meta;
  final FeedVoiceSyncStatus sync;
  final bool retryable;
  final VoidCallback onRetry;
  final bool previewing;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onPreview = this.onPreview;
    return _FeedVoiceCard(
      borderColor: PetColors.surfaceBorder,
      shadowed: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          // 2026-11-17 用户口径：试听从底部主按钮挪到卡片左侧，直接占用原来那枚
          // 音符图标的位置（圆形播放键，播放中变停止）。
          //
          // 同日美化（方案 1「珊瑚实心键」）：桃色平底圆片 → **品牌珊瑚渐变 +
          // 一层珊瑚柔影 + 白色 ▶**，材质直接取共享的 `PetFlatButtons.primaryFace` /
          // `primaryShadowSmall`，与底部主按钮同一套，不再自造色值；播放中换实色
          // 按下档（`pressedFace`）+ 白色 ■；`_busy` 时退回共享禁用档（米白底 +
          // 次要字色），两态几何一致不跳。
          PetPressable(
            onTap: onPreview,
            borderRadius: PetRadius.round,
            semanticLabel: previewing
                ? messages.stopPreview
                : messages.previewVoice,
            clip: false,
            child: Container(
              width: _FeedVoiceCard.iconBlock,
              height: _FeedVoiceCard.iconBlock,
              alignment: Alignment.center,
              decoration: _playFace(
                previewing: previewing,
                enabled: onPreview != null,
              ),
              child: previewing || onPreview == null
                  ? Icon(
                      previewing ? LucideIcons.square : LucideIcons.play,
                      size: _FeedVoiceCard.glyph,
                      color: onPreview == null
                          ? PetColors.textTertiary
                          : PetColors.onCoral,
                    )
                  // 三角形在几何圆心里会偏左，往右让 1dp 才是"看着正"。
                  : Transform.translate(
                      offset: const Offset(_FeedVoiceCard.playGlyphNudge, 0),
                      child: const Icon(
                        LucideIcons.play,
                        size: _FeedVoiceCard.glyph,
                        color: PetColors.onCoral,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: PetSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  messages.currentVoice,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: _FeedVoiceCard.titleSize,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.heavy,
                  ),
                ),
                const SizedBox(height: PetSpacing.s1),
                Text(
                  meta,
                  style: const TextStyle(
                    color: PetColors.textSecondary,
                    fontSize: PetTextSize.caption,
                    height: PetTextHeight.title,
                    fontWeight: PetTextWeight.medium,
                  ),
                ),
                _FeedVoiceSyncChip(
                  messages: messages,
                  status: sync,
                  retryable: retryable,
                  onRetry: onRetry,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 播放键的面（三档，几何一致不跳）：
  /// * 可用 —— 品牌珊瑚渐变 + 一层珊瑚柔影；
  /// * 播放中 —— 实色按下档（`pressedFace`）+ 同款柔影，读作"正在响"；
  /// * 不可用（保存 / 同步进行中）—— 共享禁用档的米白平底，不落影。
  BoxDecoration _playFace({required bool previewing, required bool enabled}) {
    if (!enabled) {
      return const BoxDecoration(
        color: PetFlatButtons.disabledFace,
        shape: BoxShape.circle,
      );
    }
    return BoxDecoration(
      shape: BoxShape.circle,
      color: previewing ? PetFlatButtons.pressedFace : null,
      gradient: previewing ? null : PetFlatButtons.primaryFace,
      boxShadow: PetFlatButtons.primaryShadowSmall,
    );
  }
}

/// 同步状态胶囊：只标「需要用户知道 + 带动作」的状态——等待下发（珊瑚 + 转圈）/
/// 下发失败（红 + 重试）；一切正常（已下发）时整枚不出现（2026-11-18 用户口径）。
class _FeedVoiceSyncChip extends StatelessWidget {
  const _FeedVoiceSyncChip({
    required this.messages,
    required this.status,
    required this.retryable,
    required this.onRetry,
  });

  /// 胶囊里那枚小图形（勾 / 感叹号 / 转圈）的边长。
  static const double glyphSize = 12;

  final FeedVoiceMessages messages;
  final FeedVoiceSyncStatus status;
  final bool retryable;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // 2026-11-18 用户口径（逐字）：「出粮语音弹窗内，去掉『已下发到设备』的文案」——
    // 一切正常时不摆这枚胶囊（全绿是常态，占一行只是噪音，与本工程「已就绪不标」
    // 同一口径）；只有「等待下发 / 下发失败（可重试）」这类需要用户知道、且带动作的
    // 状态才出现，否则下发失败就没有重试入口了。
    if (status == FeedVoiceSyncStatus.sent) return const SizedBox.shrink();
    final label = messages.syncLabel(status);
    final (
      Color foreground,
      Color background,
      Widget? leading,
    ) = switch (status) {
      FeedVoiceSyncStatus.sent => (
        PetColors.success,
        PetColors.successSoft,
        const Icon(
          LucideIcons.check,
          size: glyphSize,
          color: PetColors.success,
        ),
      ),
      FeedVoiceSyncStatus.failed => (
        PetColors.danger,
        PetColors.dangerSoft,
        const Icon(
          LucideIcons.circleAlert,
          size: glyphSize,
          color: PetColors.danger,
        ),
      ),
      FeedVoiceSyncStatus.pending => (
        PetColors.coralDeep,
        PetColors.peach,
        const SizedBox.square(
          dimension: glyphSize,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: PetColors.coralDeep,
          ),
        ),
      ),
      FeedVoiceSyncStatus.notConfigured || FeedVoiceSyncStatus.unsupported => (
        PetColors.textTertiary,
        PetColors.surfaceMuted,
        null,
      ),
    };
    final chip = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s2,
        vertical: PetSpacing.s1,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(PetRadius.round),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading,
            const SizedBox(width: PetSpacing.s1),
          ],
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: foreground,
              fontSize: PetTextSize.micro,
              height: PetTextHeight.fixed,
              fontWeight: PetTextWeight.heavy,
            ),
          ),
          if (retryable) ...<Widget>[
            Container(
              width: 1,
              height: PetSpacing.s2,
              margin: const EdgeInsets.symmetric(horizontal: PetSpacing.s1 + 1),
              color: foreground.withValues(alpha: 0.3),
            ),
            Text(
              messages.retrySyncShort,
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontSize: PetTextSize.micro,
                height: PetTextHeight.fixed,
                fontWeight: PetTextWeight.heavy,
                decoration: TextDecoration.underline,
                decorationColor: foreground,
              ),
            ),
          ],
        ],
      ),
    );
    if (!retryable) return chip;
    // 胶囊本身只有 20 出头高：外面补一圈透明留白，把触控区撑到 44（§22），
    // 视觉尺寸不变。
    return PetPressable(
      onTap: onRetry,
      borderRadius: PetRadius.round,
      semanticLabel: '$label，${messages.retrySyncShort}',
      clip: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: PetSpacing.s3),
        child: chip,
      ),
    );
  }
}

/// 待保存卡：浅珊瑚水洗底把"还没上传"单独隔出来，保存键独占一行。
class _FeedVoicePendingCard extends StatelessWidget {
  const _FeedVoicePendingCard({
    required this.messages,
    required this.fileName,
    required this.busy,
    required this.onCancel,
    required this.onSave,
  });

  final FeedVoiceMessages messages;
  final String fileName;
  final bool busy;
  final VoidCallback? onCancel;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onCancel = this.onCancel;
    final VoidCallback? onSave = this.onSave;
    return _FeedVoiceCard(
      background: PetFlatButtons.washFace,
      borderColor: PetFlatButtons.washBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.fileAudio,
                size: _FeedVoiceCard.glyphSmall,
                color: PetColors.coralDeep,
              ),
              const SizedBox(width: PetSpacing.s2),
              Expanded(
                child: Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PetColors.text,
                    fontSize: PetTextSize.label,
                    height: PetTextHeight.single,
                    fontWeight: PetTextWeight.bold,
                  ),
                ),
              ),
              _FeedVoiceTextKey(
                label: messages.cancelSelection,
                color: PetColors.textTertiary,
                onTap: onCancel,
              ),
            ],
          ),
          // 2026-11-18 用户口径（逐字）：「把『保存后才会下发到设备播放』的文案去掉」——
          // 这一行整句下线，卡片只剩「文件名 + 取消 + 保存」。
          const SizedBox(height: PetSpacing.s3),
          PetPrimaryActionButton(
            label: messages.save,
            loading: busy,
            loadingLabel: messages.saving,
            height: PetSizes.controlMedium,
            fontSize: PetTextSize.button,
            onTap: onSave,
          ),
        ],
      ),
    );
  }
}

/// 面板里的一枚文字键（现在只有待保存卡的「取消」用）。
///
/// 可见的只有文案，整块高度按 [PetSizes.touchTarget]（44）给，
/// 满足 §22 的触控下限而不画任何底色。
class _FeedVoiceTextKey extends StatelessWidget {
  const _FeedVoiceTextKey({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PetPressable(
      onTap: onTap,
      borderRadius: PetRadius.sm,
      semanticLabel: label,
      clip: false,
      child: SizedBox(
        height: PetSizes.touchTarget,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: PetSpacing.s2),
          // 固定 44 高、宽度随文案（Row 里给的是无界宽约束，所以 Center 只按内容收）。
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: PetTextSize.label,
                height: PetTextHeight.fixed,
                fontWeight: PetTextWeight.heavy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 面板里唯一的常驻提示：保存 / 下发失败时的错误条。
///
/// 常驻的说明条已按用户口径撤掉（2026-11-17「底部的文案都去掉」），只留这一条
/// ——否则保存或下发失败时界面上没有任何解释。
class _FeedVoiceErrorBar extends StatelessWidget {
  const _FeedVoiceErrorBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: PetSpacing.s3,
        vertical: PetSpacing.s3,
      ),
      decoration: BoxDecoration(
        color: PetColors.dangerSoft,
        borderRadius: BorderRadius.circular(PetRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              LucideIcons.circleAlert,
              size: _FeedVoiceCard.iconSmall,
              color: PetColors.danger,
            ),
          ),
          const SizedBox(width: PetSpacing.s2),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: PetColors.danger,
                fontSize: PetTextSize.caption,
                height: PetTextHeight.body,
                fontWeight: PetTextWeight.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `0:07` / `1:00` 这种录音计时口径（分钟不补零、秒补零）。
String _clockOf(Duration value) {
  final seconds = value.inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String _mimeForName(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.wav')) return 'audio/wav';
  if (lower.endsWith('.m4a')) return 'audio/mp4';
  if (lower.endsWith('.aac')) return 'audio/aac';
  if (lower.endsWith('.mp3')) return 'audio/mpeg';
  if (lower.endsWith('.flac')) return 'audio/flac';
  if (lower.endsWith('.ogg')) return 'audio/ogg';
  if (lower.endsWith('.amr')) return 'audio/amr';
  return 'application/octet-stream';
}

/// 出粮语音中英文文案；与 DeviceMessageCatalog 语言保持一致。
final class FeedVoiceMessages {
  const FeedVoiceMessages(this.language);

  final AppLanguage language;

  bool get _english => language == AppLanguage.english;

  String get title => _english ? 'Feeding voice' : '出粮语音';
  String get notSet => _english ? 'Not set' : '未设置';
  String setWithDuration(String duration) =>
      _english ? 'Set · $duration' : '已设置 · $duration';
  String get sent => _english ? 'Sent to device' : '已下发到设备';
  String get syncing => _english ? 'Waiting to send' : '等待下发';
  String get syncFailed => _english ? 'Send failed' : '下发失败';
  String get notSynced => _english ? 'Not sent yet' : '尚未下发到设备';

  /// 同步状态的一句话（面板里的状态胶囊与设置页那一行共用同一份口径）。
  String syncLabel(FeedVoiceSyncStatus status) {
    return switch (status) {
      FeedVoiceSyncStatus.sent => sent,
      FeedVoiceSyncStatus.failed => syncFailed,
      FeedVoiceSyncStatus.pending => syncing,
      _ => notSynced,
    };
  }

  String get currentVoice => _english ? 'Current feeding voice' : '当前出粮语音';

  /// 已保存语音的副信息：`3.2 秒 · 48 KB`。
  String voiceMeta(String duration, String size) =>
      _english ? '$duration s · $size KB' : '$duration 秒 · $size KB';

  String get record => _english ? 'Start recording' : '开始录音';

  /// 已经设置过语音时，录音那枚的文案（同一动作，语义是"替换旧的"）。
  String get rerecord => _english ? 'Record again' : '重新录音';
  String get stopRecord => _english ? 'Stop recording' : '停止录音';
  String get recording => _english ? 'Recording…' : '录音中…';
  String get pickFile => _english ? 'Choose file' : '选择文件';

  /// 待保存卡里的保存键（2026-11-17 用户口径：由「保存并下发」改成「保存」）。
  String get save => _english ? 'Save' : '保存';
  String get saving => _english ? 'Saving…' : '正在保存…';
  String get cancelSelection => _english ? 'Cancel' : '取消';
  String get previewVoice => _english ? 'Preview this voice' : '试听这段语音';
  String get stopPreview => _english ? 'Stop preview' : '停止试听';
  String get retrySyncShort => _english ? 'Retry' : '重试';
  String get saved => _english ? 'Feeding voice saved' : '出粮语音已保存';
  String get syncRequested => _english ? 'Sync requested' : '已请求重新同步';
  String get recordEmpty => _english ? 'The recording is empty' : '录音为空，请重试';
  String get recordInterrupted => _english
      ? 'Recording stopped unexpectedly. Please try again'
      : '录音意外中断，请重新录一次';
  String recordLimitReached(int seconds) => _english
      ? 'Recording reached the ${seconds}s limit'
      : '录音已达 $seconds 秒上限';
  String get recordFailed =>
      _english ? 'Could not read the recording' : '录音读取失败';
  String get fileReadFailed =>
      _english ? 'Could not read the selected file' : '文件读取失败';
  String get fileTooLarge => _english ? 'The file is too large' : '文件太大，请换一个';
  String get microphoneDenied =>
      _english ? 'Microphone permission is required' : '需要麦克风权限';
  String get previewUnavailable =>
      _english ? 'Preview is unavailable' : '试听暂不可用';

  String errorForCode(String code) {
    return switch (code) {
      'FEED_VOICE_DEVICE_UNSUPPORTED' =>
        _english
            ? 'This feeder does not support feeding voice'
            : '当前喂食器不支持出粮语音',
      'FEED_VOICE_AUDIO_TOO_LONG' =>
        _english ? 'The audio must be 60 seconds or shorter' : '语音不能超过 60 秒',
      'FEED_VOICE_AUDIO_TOO_SHORT' =>
        _english ? 'The audio is too short' : '语音太短',
      'FEED_VOICE_AUDIO_TOO_LARGE' =>
        _english ? 'The audio file is too large' : '音频文件太大',
      'FEED_VOICE_INPUT_UNSUPPORTED' =>
        _english ? 'This file format is not supported' : '暂不支持这种音频格式',
      'FEED_VOICE_AUDIO_INVALID' =>
        _english ? 'The audio could not be decoded' : '音频无法识别，请换一个文件',
      'FEED_VOICE_IDEMPOTENCY_CONFLICT' =>
        _english
            ? 'This upload conflicts with an earlier one'
            : '这次上传与之前的操作冲突，请重试',
      'FEED_VOICE_STORAGE_UNAVAILABLE' =>
        _english ? 'Storage is temporarily unavailable' : '存储暂不可用，请稍后再试',
      'FEED_VOICE_TRANSCODE_UNAVAILABLE' =>
        _english
            ? 'Audio conversion is temporarily unavailable'
            : '音频转码暂不可用，请稍后再试',
      'FEED_VOICE_TRANSCODE_BUSY' =>
        _english ? 'Please wait a moment and try again' : '处理中，请稍后再试',
      'FEED_VOICE_OWNER_ONLY' =>
        _english ? 'Only the device owner can change this' : '只有设备所有者可以设置',
      _ =>
        _english
            ? 'Could not save the feeding voice. Try again'
            : '出粮语音保存失败，请重试',
    };
  }
}
