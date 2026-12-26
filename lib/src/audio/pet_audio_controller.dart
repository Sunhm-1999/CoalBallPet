import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

/// 全 App 的**单条音频播放器**（宠物翻译页 / 宠物在说话 / 声音库共用）。
///
/// 页面里有多处「点一下播一段」：翻译结果的原声 / 声音库 / 项圈声音。统一收在本类里，
/// 保证**同一时间只响一段**、切条前先停上一条，
/// 并在页面 dispose 时释放 `media_kit` 的 Player。支持三种来源：
/// * 随包 assets（`asset:///`）；
/// * 本机录音文件（`file://`，宠物翻译页的原声回放）；
/// * 网络原声（声音库的 COS 预签名 URL，原样交给播放器，只发 GET）。
///
/// 同一条被再次点击时的语义由 [pauseOnRetap] 决定：缺省「停止」（翻译页 / 声音库
/// 的既有行为），传 `true` 时走「暂停 / 继续」。
///
/// 资源不经过后端；录音文件只在本机临时目录，页面退出后由系统回收。
final class PetAudioController {
  PetAudioController({
    required VoidCallback onStateChanged,
    required VoidCallback onPlaybackFailed,
    this.onPlaybackError,
    this.pauseOnRetap = false,
  }) : _onChanged = onStateChanged,
       _onFailed = onPlaybackFailed {
    _completedSubscription = _player.stream.completed.listen((completed) {
      if (_disposed || !completed) return;
      if (_currentId == null || _starting) return;
      _currentId = null;
      _paused = false;
      _notify();
    });
    _errorSubscription = _player.stream.error.listen(
      (message) => unawaited(_handleFailure(message)),
      onError: (Object error, StackTrace _) =>
          unawaited(_handleFailure(error.toString())),
    );
  }

  final Player _player = Player();
  final VoidCallback _onChanged;
  final VoidCallback _onFailed;

  /// 同一条被再次点击时是否走「暂停 / 继续」；缺省 `false` 走「停止」。
  final bool pauseOnRetap;

  /// 播放失败的**原始错误文本**（可选）。
  ///
  /// 声音库用它判断是不是预签名地址过期；调用方**不得**把这段文本（可能含完整
  /// URL）写日志 / 埋点 / 分享出去。现有页面不传，行为完全不变。
  final void Function(String? message)? onPlaybackError;

  StreamSubscription<bool>? _completedSubscription;
  StreamSubscription<String>? _errorSubscription;

  String? _currentId;
  bool _starting = false;
  bool _paused = false;
  bool _disposed = false;

  /// 当前这一条是否在播（打开中 / 暂停中都不算）。页面用它切播放 / 暂停图标。
  bool isPlaying(String id) => _currentId == id && !_starting && !_paused;

  /// 当前这一条是否正在打开（语音条据此显示加载圈）。
  bool isBusy(String id) => _currentId == id && _starting;

  /// 当前激活的音频 id；无播放时为 null。声音库用它决定哪张卡显示暂停图标。
  String? get currentId => _currentId;

  /// 是否有任意一条在播（含暂停 / 正在打开）。
  bool get hasActive => _currentId != null;

  /// 点一条随包音频：正在播同一条则停止（[pauseOnRetap] 时改为暂停 / 继续）；
  /// 不同条先停上一条再打开新一条。
  Future<void> toggle({required String id, required String asset}) =>
      _toggle(id: id, media: Media('asset:///$asset'));

  /// 点一条本机录音：与 [toggle] 同一套「同一条停 / 不同条换」语义。
  ///
  /// [path] 可以是普通文件路径，也可以是 web 端录音返回的 blob URL；含 `://`
  /// 的原样交给 media_kit，其余按本地文件补 `file://`。
  Future<void> toggleFile({required String id, required String path}) =>
      _toggle(
        id: id,
        media: Media(path.contains('://') ? path : Uri.file(path).toString()),
      );

  /// 点一条网络原声（声音库）：URL **原样**交给 media_kit。
  ///
  /// 不发 HEAD（COS 预签名绑定 GET），不自己拼 host / 磁盘路径，也不解码 query；
  /// 返回的是完整原声，不截 4 秒。空 URL 直接按打开失败处理。
  Future<void> toggleUrl({required String id, required String url}) {
    if (url.trim().isEmpty) {
      _onFailed();
      return Future<void>.value();
    }
    return _toggle(id: id, media: Media(url));
  }

  Future<void> _toggle({required String id, required Media media}) async {
    if (_disposed) return;
    if (_currentId == id) {
      if (pauseOnRetap) {
        await _togglePause();
        return;
      }
      await stop();
      return;
    }
    _currentId = id;
    _starting = true;
    _paused = false;
    _notify();
    try {
      await _player.stop();
      // 停的这一步里用户可能又点了同一条（stop）或另一条（换了 id）：
      // 当前 id 已经不是「这次要打开的那条」时，别再把它打开。
      if (_disposed || _currentId != id) return;
      await _player.open(media);
      // 打开期间用户点了另一条时，不能把新一条的「打开中」提前清掉。
      if (_disposed || _currentId != id) return;
      _starting = false;
      _notify();
    } catch (error) {
      if (_disposed || _currentId != id) return;
      _starting = false;
      _paused = false;
      _currentId = null;
      _notify();
      _onFailed();
      onPlaybackError?.call(error.toString());
    }
  }

  /// [pauseOnRetap] 下点「当前这条」：播放中暂停、暂停中继续。
  Future<void> _togglePause() async {
    if (_starting) return;
    if (_paused) {
      _paused = false;
      _notify();
      try {
        await _player.play();
      } catch (_) {
        if (_disposed) return;
        _paused = true;
        _notify();
      }
    } else {
      _paused = true;
      _notify();
      try {
        await _player.pause();
      } catch (_) {
        if (_disposed) return;
        _paused = false;
        _notify();
      }
    }
  }

  /// 主动停止当前音频（关闭弹层 / 离开页 / 重新录音前调用）。
  Future<void> stop() async {
    if (_disposed) return;
    final hadActive = _currentId != null || _starting;
    _currentId = null;
    _starting = false;
    _paused = false;
    if (!hadActive) return;
    _notify();
    try {
      await _player.stop();
    } catch (_) {
      // Player 已出错时 stop 也可能抛；UI 已复位，不再放大错误。
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _completedSubscription?.cancel();
    await _errorSubscription?.cancel();
    try {
      await _player.dispose();
    } catch (_) {
      // 已经释放时忽略。
    }
  }

  Future<void> _handleFailure([String? message]) async {
    if (_disposed) return;
    _currentId = null;
    _starting = false;
    _paused = false;
    _notify();
    _onFailed();
    onPlaybackError?.call(message);
  }

  void _notify() {
    if (!_disposed) _onChanged();
  }
}
