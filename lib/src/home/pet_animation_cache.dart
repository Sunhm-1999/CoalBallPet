import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/in_flight_task.dart';
import '../app/off_thread_hash.dart';
import '../config/app_log.dart';
import '../network/api_client.dart';
import 'pet_animation_api.dart';

/// 宠物帧动画本地缓存：清单持久化 + 按需下载 + 校验 + LRU 清理。
///
/// 与教学视频缓存同一套口径（`learning/pet_learning_video_cache.dart`）：
/// 1. 进宠物卡先问本地缓存要路径（[resolveIdleAssetPath]），命中就直接用本地文件；
/// 2. 没有就按需下载（[ensureIdleAssetPath] **先下静态首帧再下待机动画**），下完下次直接用；
/// 3. 清单里没有这个品种 / 下载失败 / 校验不过，一律返回 null，
///    调用方回退**包内内置素材**（`pet_idle_animations.dart` 的本地注册表）；
///    三种失败都**不提示弹窗、不白屏、不清掉已下好的文件**。
///
/// 落盘布局（应用私有目录 `getApplicationSupportDirectory()/pet_animations/`）：
/// - 文件 `<setId>.<槽位>.<sha256 前 16 位>.webp`：文件名带哈希前缀，
///   同一套素材内容变了（哈希变）就自动不会命中旧文件，换版本也不需要清目录；
/// - 清单与「最近使用时刻」表存在 [SharedPreferences]（体积 KB 级）。
///
/// 形态遵循 Riverpod：共享缓存由 Provider 注入（`petAnimationCacheProvider`），
/// 不写模块级单例（AGENTS §7/§50）；目录、下载器、清单来源都可注入，测试用受控替身。
final class PetAnimationCache {
  PetAnimationCache({
    required PetAnimationManifestSource source,
    PetAnimationSetSource? singleSetSource,
    required Future<SharedPreferences> preferences,
    Future<Directory> Function()? directoryProvider,
    PetAnimationDownloader? downloader,
    DateTime Function()? now,
    int? maxCacheBytes,
  }) : _manifestSource = source,
       _setSource = singleSetSource,
       _sharedPreferences = preferences,
       _directoryProvider = directoryProvider ?? defaultDirectory,
       _downloader = downloader ?? downloadBytes,
       _now = now ?? DateTime.now,
       _maxCacheBytes = maxCacheBytes ?? defaultMaxCacheBytes;

  /// 缓存上限：超过就按最近最少使用删最久没用过的那几个文件。
  ///
  /// 帧动画素材单支 0.15～2.6 MB，一只宠物实际用到的是「待机 + 静态首帧」两支
  /// （其余动作仍走包内注册表），所以 120 MB 足够覆盖几十只宠物的待机素材。
  static const int defaultMaxCacheBytes = 120 * 1024 * 1024;

  /// 缓存目录名（应用私有目录下的子目录）。
  static const String directoryName = 'pet_animations';

  /// 清单持久化键（存的就是清单 JSON：`version` + `sets`）。
  static const String manifestPrefsKey = 'pet_animation.manifest.v1';

  /// 「最近使用时刻」持久化键（文件名 → epoch 毫秒）。
  static const String usagePrefsKey = 'pet_animation.usage.v1';

  /// 单个文件下载超时（素材单支 ≤ 2.6 MB）。
  ///
  /// **2026-11-20 起 30s → 60s**：待机动画单支就有 **1.37 MB**（`hashiqi/idle_a`），
  /// 而真机上整册清单 1.23 MB 都读不完 20s ⇒ 有效带宽可能低到 ~60 KB/s，1.37 MB 就要
  /// 二十几秒到四十几秒，30s 很容易正好卡掉。同仓大图下载已经用 60s
  /// （`PetSpineAvatarCache.downloadTimeout`），口径一致。
  ///
  /// 超时只影响这一次下载的等待上限：超时仍然按原逻辑「不写盘、返回 null、下次再试」，
  /// 不会留下半截文件（先写 `.part` 再改名）。
  static const Duration downloadTimeout = Duration(seconds: 60);

  final PetAnimationManifestSource _manifestSource;

  /// 单套口径（`GET /pets/animations/{setId}`）：渲染热路径先走它。
  ///
  /// `null` = 不提供单套口径（老调用方 / 测试替身），此时完全按原来的「整册」链路走。
  final PetAnimationSetSource? _setSource;

  final Future<SharedPreferences> _sharedPreferences;
  final Future<Directory> Function() _directoryProvider;
  final PetAnimationDownloader _downloader;
  final DateTime Function() _now;
  final int _maxCacheBytes;

  PetAnimationManifest? _manifest;
  bool _manifestChecked = false;
  bool _storedManifestRead = false;

  final InFlightTask<void> _manifestTask = InFlightTask<void>();
  final InFlightTaskMap<String?> _downloads = InFlightTaskMap<String?>();

  /// 单套清单的在飞合并（同一只宠物并发要清单只发一条 wire 请求）。
  final InFlightTaskMap<PetAnimationSetFetch?> _setFetches =
      InFlightTaskMap<PetAnimationSetFetch?>();

  /// 本次会话里**靠单套口径**拿到的那几只 setId。
  ///
  /// 用途只有一个：`_manifestForSet` 里「清单已有这一套要不要顺手后台刷整册」——
  /// 单套拿到的套件已经是最新下发（单套口径不带 `If-None-Match`，每次都回当前版本），
  /// 不必再为它去拉 1.23 MB 的整册（真机上那正是把素材下载挤到超时的元凶）。
  final Set<String> _singleSetIds = <String>{};

  /// 清单**换版本**（`version` 变了）时自增：渲染层靠它把**当前这一只**的素材重新解析一遍。
  ///
  /// 为什么必须发这一次通知：清单是「本地那份先出画面、后台静默刷新」（见
  /// [_manifestForSet]，接口实测 ~700ms，等它会白等），而素材文件名带着 sha 前缀
  /// ⇒ 后台刷新拿到新版本之后，页面上那支**旧素材的路径与已解码的帧都还挂着**
  /// （[_pruneUnreferencedFiles] 只删磁盘文件，不会去动渲染层记着的路径）。
  /// 不重新解析的话整场会话都继续播旧素材 —— 真机口径 2026-10-16「**后端都换好了，
  /// App 上播放的还是旧的**」，非得杀掉进程再来一次才换得过来。
  ///
  /// 监听方（宠物卡 / 立绘 / 家园）在回调里把「已解析」标记与路径全部作废、再解析一次；
  /// 只在**真的换版本**时自增（首次拉清单、`304` 都不发）。
  final ValueNotifier<int> manifestRevision = ValueNotifier<int>(0);

  /// 已经就绪的待机素材路径（`setId|reduceMotion` → 本地路径）。
  ///
  /// 只为「切宠物」这条热路径服务：上一只宠物的素材解析过之后，切回来时**同步**就能拿到路径，
  /// 不必再走「读盘 → 校验 → prefs 记录」这一串异步（那会让卡片先闪一下加载占位）。
  final Map<String, String> _readyIdlePaths = <String, String>{};

  /// 已经就绪的**静态首帧**路径（`setId` → 本地路径）。
  ///
  /// 首帧每支只有 ~20-30 KB：**当前这一只**宠物解析待机素材时先把它落盘
  /// （[resolveIdleForRendering] 的第 ② 步）就能立刻出画面，动画在后台下好再换上，
  /// 避免"空白几秒"；用户切到别的宠物时，新那一只按同样的时序自己落一次。
  ///
  /// ⚠ 原来还有一条「进卡后把**所有品种**的首帧都预热一遍」（`warmUpStillFrames`）——
  /// 用户口径 2026-10-14「预热用户当前的宠物就可以了，然后如果用户产生切换后再预热
  /// 切换的宠物」把那一条整条去掉了，所以本表只会被**当前这一只**填充。
  final Map<String, String> _readyStillPaths = <String, String>{};

  /// 已经就绪的**任意槽位**路径（`setId|槽位名` → 本地路径）。
  ///
  /// 待机那两支另走 [_readyIdlePaths] / [_readyStillPaths]（它们有「减少动效」与
  /// 「首帧打底」两条特殊语义）；这里是上云白名单里其余动作槽位（走 / 跑 / 跳 /
  /// 转身 / 睡觉 / 睡觉循环 / 待机插播）的同步命中表，作用同样是让切宠物与
  /// 反复触发的动作不再走一遍异步。
  final Map<String, String> _readySlotPaths = <String, String>{};

  Directory? _directory;
  Map<String, int>? _usage;

  /// 同步取「已就绪」的待机素材路径：命中内存表就是零 I/O，切宠物时先看它。
  String? readyIdleAssetPath(String setId, {required bool reduceMotion}) =>
      _readyIdlePaths['$setId|$reduceMotion'];

  /// 同步取「已就绪」的静态首帧路径（用于在动画还没下好时先出画面）。
  String? readyIdleStillPath(String setId) => _readyStillPaths[setId];

  /// 同步取「已就绪」的任意槽位路径（走 / 跑 / 跳 / 转身 / 睡觉 / 插播…）。
  ///
  /// 命中内存表就是零 I/O：动作被反复触发（项圈事件、待机插播）时直接拿本地文件。
  String? readySlotPath(String setId, String? slot) {
    final name = slot?.trim() ?? '';
    if (name.isEmpty) return null;
    return _readySlotPaths['$setId|$name'];
  }

  /// 该素材集在当前清单里的参数（拿不到清单 / 清单里没这一套时为 null）。
  ///
  /// 卡片用它把「要播的动作 id」翻成「该下哪支槽位」以及取气泡锚点；本地清单优先、
  /// 缺这一套才联网拉一次（与 [_manifestForSet] 同一口径，不挡渲染）。
  Future<PetAnimationSet?> setFor(String setId) async =>
      (await _manifestForSet(setId))?.setFor(setId);

  /// 拉一次整册清单（进程内只拉一次，[force] 可强制重新核对）。
  ///
  /// 带上次的 `version` 作 `If-None-Match`：服务端回 `304` 就沿用本地那份，不当错误。
  /// 401/404/503/504/网络失败一律**静默**：继续用本地存下的清单（有缓存文件照样能渲染），
  /// 并允许下次进宠物卡重试。
  Future<void> refreshManifest({bool force = false}) async {
    if (!force && _manifestChecked) return;
    await _manifestTask.run(_loadManifest);
  }

  /// 本地缓存里的待机素材路径：**只读**，不下载。
  ///
  /// 文件存在且长度与清单 `bytes` 一致才算命中；长度不符（半截文件）就删掉并返回 null，
  /// 绝不把残缺文件喂给渲染层。清单里没有这一套、或文件不在，返回 null。
  Future<String?> resolveIdleAssetPath(
    String setId, {
    required bool reduceMotion,
  }) async {
    final ready = readyIdleAssetPath(setId, reduceMotion: reduceMotion);
    if (ready != null) return ready;
    await _loadStoredManifestOnce();
    final slot = _slotFor(setId, reduceMotion: reduceMotion);
    if (slot == null) return null;
    final directory = await _existingDirectory();
    if (directory == null) return null;
    final file = await _cachedFile(directory, setId, slot);
    if (file == null) return null;
    _rememberReady(setId, reduceMotion: reduceMotion, path: file.path);
    unawaited(_touch(file));
    return file.path;
  }

  /// 本地缓存里**任意槽位**的素材路径：**只读**，不下载（与 [resolveIdleAssetPath]
  /// 同一套校验：文件存在且长度与清单 `bytes` 一致才算命中）。
  Future<String?> resolveSlotPath(String setId, String? slot) async {
    final name = slot?.trim() ?? '';
    if (name.isEmpty) return null;
    final ready = readySlotPath(setId, name);
    if (ready != null) return ready;
    final manifest = await _manifestForSet(setId);
    final slotSpec = manifest?.setFor(setId)?.slots[name];
    if (slotSpec == null) return null;
    final directory = await _existingDirectory();
    if (directory == null) return null;
    final cached = await _cachedFile(directory, setId, slotSpec);
    if (cached == null) return null;
    _readySlotPaths['$setId|$name'] = cached.path;
    unawaited(_touch(cached));
    return cached.path;
  }

  /// 按需下载并缓存**任意槽位**的素材（同一支并发调用只下一次）。
  ///
  /// 上云白名单里的动作素材（走 / 跑 / 跳 / 转身 / 睡觉 / 睡觉循环 / 待机插播）
  /// 都走这一条：卡片要播哪条动作就按它的槽位要路径，拿不到（清单没这一套 / 没这支
  /// 槽位 / 下载或校验失败）返回 null，调用方回退**包内（程序本地）**素材。
  Future<String?> ensureSlotPath(String setId, String? slot) {
    final name = slot?.trim() ?? '';
    if (name.isEmpty) return Future<String?>.value();
    return _downloads.run('$setId|$name', () => _downloadSlot(setId, name));
  }

  /// 只解析**静态首帧**（小图）：切宠物时用它即时占位。
  Future<String?> ensureIdleStillPath(String setId) async {
    final ready = readyIdleStillPath(setId);
    if (ready != null) return ready;
    final manifest = await _manifestForSet(setId);
    final slot = manifest?.setFor(setId)?.idleStillSlot;
    if (slot == null) return null;
    final directory = await _ensureDirectory();
    if (directory == null) return null;
    final file = await _ensureFile(directory, setId, slot);
    if (file == null) return null;
    _readyStillPaths[setId] = file.path;
    return file.path;
  }

  /// 按需下载并缓存该品种的待机素材（同一套素材并发调用只下一次）。
  ///
  /// 先静态首帧后待机动画：首帧只有 ~30 KB，先落盘能立刻出画面；
  /// 「减少动效」时只取静态首帧，不浪费一次动画下载。
  Future<String?> ensureIdleAssetPath(
    String setId, {
    required bool reduceMotion,
  }) => _downloads.run(
    '$setId|$reduceMotion',
    () => _download(setId, reduceMotion: reduceMotion),
  );

  /// 解析「渲染这个 [setId] 要用的那一支」并把每步拿到的路径回调出去。
  ///
  /// 这是**全 App 唯一的待机素材解析时序**（宠物卡待机主体 / 家园宠物主体 / 建档页
  /// 与档案页立绘共用同一份实现，见 AGENTS §56「只写一次」）：
  /// 1. 已就绪（本次会话解析过）：直接回调，零 I/O——切回看过的宠物不闪占位；
  /// 2. 静态首帧先落地（~20-30 KB）：切到没下过的品种先有几帧画面可看；
  /// 3. 本地缓存命中（只读，不下载）；命中不了就把首帧交出去，别让上一只留在画面上；
  /// 4. 按需下载（[ensureIdleAssetPath]，先首帧后动画，同一支并发只下一次）。
  ///
  /// [onPaths] 的 `animationPath` 是**渲染主体**该用的那一支：正常是待机动画本体，
  /// 「减少动效」或动画没下到时可能是静态首帧（调用方按「两者相同＝只有一层」处理）。
  /// 拿不到任何路径时回调 `(null, null)`，由调用方决定降级（回退包内素材或停在占位）。
  ///
  /// [isActive] 返回 `false`＝这次解析已作废（调用方换了 setId / 换了宠物 / 已 dispose）：
  /// 之后的每一步与回调一律丢弃，绝不让上一只宠物的动图挂到新宠物身上
  /// （2026-09-24 用户反馈过「A 切到 B 之后还在放 A 的动画」）。
  Future<String?> resolveIdleForRendering(
    String setId, {
    required bool reduceMotion,
    required void Function(String? stillPath, String? animationPath) onPaths,
    bool Function()? isActive,
  }) async {
    bool active() => isActive == null || isActive();
    var still = readyIdleStillPath(setId);
    // ① 已就绪：一次回调就够，不再走异步（切回看过的宠物零 I/O、零占位闪烁）。
    final ready = readyIdleAssetPath(setId, reduceMotion: reduceMotion);
    if (ready != null) {
      onPaths(still, ready);
      return ready;
    }
    // ② 静态首帧先出画面。
    final ensuredStill = await ensureIdleStillPath(setId);
    if (!active()) return null;
    if (ensuredStill != null) still = ensuredStill;
    // ③ 本地缓存命中（只读，不下载）；先查一次内存表——[ensureIdleStillPath]
    // 那一步可能已经把待机那一支也带进「已就绪」表（清单把首帧指到同一个槽位时）。
    var animation = readyIdleAssetPath(setId, reduceMotion: reduceMotion);
    if (animation == null) {
      animation = await resolveIdleAssetPath(setId, reduceMotion: reduceMotion);
      if (!active()) return null;
    }
    if (animation != null) {
      onPaths(still, animation);
      return animation;
    }
    // ④ 动画还没到位：先把**这只宠物自己的静态首帧**交出去——等待下载期间必须立刻
    // 收起上一只的动图，否则切换后会继续放上一只（见 [isActive] 的说明）。
    if (still != null) onPaths(still, null);
    // ⑤ 按需下载：拿不到任何路径时回调 `(null, null)`，调用方据此走降级。
    final downloaded = await ensureIdleAssetPath(
      setId,
      reduceMotion: reduceMotion,
    );
    if (!active()) return null;
    animation = downloaded;
    onPaths(still, animation);
    return animation;
  }

  /// 丢掉这一套已落盘的素材（解码失败时用：文件长度对得上、内容却读不出来时，
  /// 只把引用置空下次还会命中同一份坏文件，删掉它下次会重新下载）。
  Future<void> discard(String setId) async {
    await _loadStoredManifestOnce();
    final set = _manifest?.setFor(setId);
    if (set == null) return;
    _readySlotPaths.removeWhere((key, _) => key.startsWith('$setId|'));
    final directory = await _existingDirectory();
    if (directory == null) return;
    for (final slot in set.slots.values) {
      final file = File(
        '${directory.path}/${petAnimationCacheFileName(setId, slot)}',
      );
      try {
        if (file.existsSync()) await file.delete();
      } on Object catch (error) {
        appLog('Pet animation cache discard failed (${file.path}): $error');
      }
    }
  }

  PetAnimationSlot? _slotFor(String setId, {required bool reduceMotion}) {
    final set = _manifest?.setFor(setId);
    if (set == null) return null;
    return reduceMotion ? set.idleStillSlot : set.idleSlot;
  }

  /// 取「能查到 [setId] 的清单」。
  ///
  /// 顺序（2026-11-20 真机口径重排）：
  /// 1. **本地存下的清单**（不联网、不等待）里有这一套 ⇒ 直接用它（切宠物不闪占位）；
  ///    顺手后台刷一次整册（带 `If-None-Match`，通常回 `304`，小响应）；
  /// 2. 本地没有这一套 ⇒ **只拉这一套**（`GET /pets/animations/{setId}`，实测 ~9 KB，
  ///    弱网也是秒级）；
  /// 3. 单套也拿不到（服务端还没上这条口径 / 403 / 网络彻底不通）⇒ 退回**整册**口径，
  ///    与改造前完全一致（拿不到就按「没有云端素材」处理）。
  ///
  /// ⚠ 第 2、3 步的顺序是这次改动的全部意义：整册现网 **162 套 / 1.23 MB**、服务端不压缩，
  /// 真机上会稳定吃满 20s 超时（日志 `Pet animation manifest refresh failed` +
  /// `source=unavailable`），而单套 8.6 KB 同机 ~0.9s 就回来了。所以**整册不在渲染热路径上**。
  Future<PetAnimationManifest?> _manifestForSet(String setId) async {
    await _loadStoredManifestOnce();
    final stored = _manifest;
    if (stored != null && stored.setFor(setId) != null) {
      // 单套拿到的那几只已经是最新下发，别再为它拉整册（省一次 1.23 MB 抢占带宽）。
      if (!_singleSetIds.contains(setId)) unawaited(refreshManifest());
      return stored;
    }
    final single = await _fetchSingleSet(setId);
    if (single != null) return _manifest;
    await refreshManifest();
    return _manifest;
  }

  /// 拉**一套**清单并并入内存清单（[PetAnimationSetSource] 的实现）。
  ///
  /// 并入结果只留在内存里、**不落盘**：落盘的清单是「整册存档」，掺进部分集会让
  /// [_pruneUnreferencedFiles] 按部分集清理别的品种已下好的文件。单套只有几 KB，
  /// 每次冷启动按需重拉一次完全划算。
  Future<PetAnimationSetFetch?> _fetchSingleSet(String setId) {
    final source = _setSource;
    if (source == null) return Future<PetAnimationSetFetch?>.value();
    return _setFetches.run(setId, () async {
      final PetAnimationSetFetch? fetched;
      try {
        fetched = await source.fetchSet(setId);
      } on Object catch (error) {
        appLog(
          'Pet animation set fetch failed ($setId): ${_describeFailure(error)}',
        );
        return null;
      }
      if (fetched == null) {
        appLog('Pet animation set unavailable ($setId)');
        return null;
      }
      _manifest = (_manifest ?? PetAnimationManifest.empty).withSet(
        fetched.set,
        version: fetched.version,
      );
      _singleSetIds.add(setId);
      appLog(
        'Pet animation set loaded (version ${fetched.version}, set $setId)',
      );
      return fetched;
    });
  }

  Future<void> _loadManifest() async {
    await _loadStoredManifestOnce();
    final stored = _manifest;

    final PetAnimationManifestResult result;
    try {
      result = await _manifestSource.fetchManifest(etag: stored?.version);
    } on Object catch (error) {
      // 打具体失败类型：`Instance of 'ApiException'` 这种日志看不出是超时还是 401，
      // 而现网整册超时（1.23 MB / 不压缩）正是「卡上一直占位」的头号原因。
      appLog(
        'Pet animation manifest refresh failed: ${_describeFailure(error)}',
      );
      return;
    }

    switch (result) {
      case PetAnimationManifestNotModified():
        if (stored == null) {
          appLog('Pet animation manifest not modified without local copy');
          return;
        }
        // 304 不是错误：继续用本地那份。把版本打出来，联调时一眼能看出
        // 「App 手里到底是哪一版清单」（换素材 / 换版本排查的第一步）。
        appLog(
          'Pet animation manifest not modified (version ${stored.version})',
        );
        _manifest = stored;
        _manifestChecked = true;
      case PetAnimationManifestLoaded(:final manifest):
        if (manifest.isEmpty) {
          // 空清单只会来自异常响应（服务端契约是「拉不到就 503，不返回空清单」），
          // 保留本地那份，免得把已经下好的文件按「清单里没有」全清掉。
          appLog('Pet animation manifest ignored: empty sets');
          return;
        }
        final versionChanged =
            stored != null && stored.version != manifest.version;
        if (versionChanged) {
          appLog(
            'Pet animation manifest updated ${stored.version} -> '
            '${manifest.version}',
          );
          // 换版本：素材文件名带着 sha 前缀，旧文件紧接着会被 [_pruneUnreferencedFiles]
          // 删掉，所以「已经就绪」表里记的那些路径也跟着作废——不清掉的话，切回某只
          // 宠物会拿一个已经被删掉的文件路径去渲染。
          _readyIdlePaths.clear();
          _readyStillPaths.clear();
          _readySlotPaths.clear();
        } else {
          appLog('Pet animation manifest loaded (version ${manifest.version})');
        }
        _manifest = manifest;
        _manifestChecked = true;
        await _writeStoredManifest(manifest);
        // 换版本 / 换素材后旧哈希文件不再被清单引用，这里顺手清掉。
        await _pruneUnreferencedFiles(manifest);
        if (versionChanged) {
          // 最后一步才通知渲染层：这时 `_manifest` 已经是新的、旧的哈希文件也清干净了，
          // 监听方重新解析拿到的一定是新素材（见 [manifestRevision]）。
          manifestRevision.value += 1;
        }
    }
  }

  Future<String?> _download(String setId, {required bool reduceMotion}) async {
    final manifest = await _manifestForSet(setId);
    final set = manifest?.setFor(setId);
    if (set == null) return null;
    final directory = await _ensureDirectory();
    if (directory == null) return null;

    final still = await _ensureFile(directory, setId, set.idleStillSlot);
    final animation = reduceMotion
        ? null
        : await _ensureFile(directory, setId, set.idleSlot);
    if (still != null) _readyStillPaths[setId] = still.path;
    // 只有真的往磁盘写过东西才做一次 LRU 盘查：命中缓存时**不要**扫整个目录
    // （切宠物是热路径，扫目录 + 逐个 stat 会白白拖慢每一次切换）。
    if (still != null || animation != null) {
      await _enforceLimit(
        directory,
        keep: <String>{
          if (still != null) _fileNameOf(still),
          if (animation != null) _fileNameOf(animation),
        },
      );
    }
    // 「减少动效」下只要有静态首帧就够；否则要动画本体。
    final target = reduceMotion ? still : animation;
    if (target != null) {
      _rememberReady(setId, reduceMotion: reduceMotion, path: target.path);
      return target.path;
    }
    // 动画没下到（或清单里没有那支槽位）时退回静态首帧，宠物不会消失。
    // 但**不**把这支首帧记进「待机素材已就绪」表：那张表是
    // [readyIdleAssetPath] / [resolveIdleAssetPath] 的命中依据，语义是「清单要求的
    // 那个槽位（动画本体 / 减少动效时的首帧）已经在本地」，混进回退的首帧会让
    // 「动画半截 / 没下到」被当成命中。首帧自己另有 [readyIdleStillPath] 这条
    // 同步路径，切宠物时照样零 I/O 出画面。
    return still?.path;
  }

  /// 记下「这套素材已就绪」，供下次切换时同步命中。
  void _rememberReady(
    String setId, {
    required bool reduceMotion,
    required String path,
  }) {
    _readyIdlePaths['$setId|$reduceMotion'] = path;
  }

  /// 下载单个槽位的素材（[ensureSlotPath] 的实现）：命中本地文件就用本地的，
  /// 否则下载 + 校验 + 落盘，最后做一次 LRU 盘查。
  Future<String?> _downloadSlot(String setId, String slotName) async {
    final manifest = await _manifestForSet(setId);
    final slot = manifest?.setFor(setId)?.slots[slotName];
    if (slot == null) return null;
    final directory = await _ensureDirectory();
    if (directory == null) return null;
    final file = await _ensureFile(directory, setId, slot);
    if (file == null) return null;
    _readySlotPaths['$setId|$slotName'] = file.path;
    await _enforceLimit(directory, keep: <String>{_fileNameOf(file)});
    return file.path;
  }

  /// 取一个缓存文件：命中直接返回，否则下载、校验、落盘后再返回。
  ///
  /// 校验口径 = `bytes`（长度）+ `sha256`（内容），任一不符都不写盘、返回 null。
  Future<File?> _ensureFile(
    Directory directory,
    String setId,
    PetAnimationSlot? slot,
  ) async {
    if (slot == null) return null;
    final cached = await _cachedFile(directory, setId, slot);
    if (cached != null) {
      await _touch(cached);
      return cached;
    }
    final name = petAnimationCacheFileName(setId, slot);
    final target = File('${directory.path}/$name');
    final temp = File('${target.path}.part');
    try {
      final bytes = await _downloader(
        Uri.parse(slot.url),
      ).timeout(downloadTimeout);
      if (bytes.length != slot.bytes) {
        throw FormatException('size ${bytes.length} != manifest ${slot.bytes}');
      }
      final digest = await offThreadSha256Hex(bytes);
      if (digest != slot.sha256) {
        throw FormatException('sha256 $digest != manifest ${slot.sha256}');
      }
      // 先写 `.part` 再改名：中断只会留下临时文件，不会留下半截 webp。
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(target.path);
      await _touch(target);
      return target;
    } on Object catch (error) {
      appLog('Pet animation download failed ($name): $error');
      try {
        if (temp.existsSync()) await temp.delete();
      } on Object catch (error) {
        appLog('Pet animation temp cleanup failed: $error');
      }
      return null;
    }
  }

  /// 读一个缓存文件（长度必须与清单 `bytes` 一致，否则删掉重下）。
  Future<File?> _cachedFile(
    Directory directory,
    String setId,
    PetAnimationSlot slot,
  ) async {
    final file = File(
      '${directory.path}/${petAnimationCacheFileName(setId, slot)}',
    );
    try {
      if (!file.existsSync()) return null;
      final length = file.lengthSync();
      if (length == slot.bytes) return file;
      appLog(
        'Pet animation cache dropped (size $length != ${slot.bytes}): '
        '${file.path}',
      );
      await file.delete();
      return null;
    } on Object catch (error) {
      appLog('Pet animation cache lookup failed: $error');
      return null;
    }
  }

  /// 删掉清单里不再引用的缓存文件（换 `version` / 换素材后的旧哈希文件）。
  Future<void> _pruneUnreferencedFiles(PetAnimationManifest manifest) async {
    final directory = await _existingDirectory();
    if (directory == null) return;
    final keep = <String>{};
    for (final set in manifest.sets.values) {
      for (final slot in set.slots.values) {
        keep.add(petAnimationCacheFileName(set.setId, slot));
      }
    }
    final usage = await _readUsage();
    var usageChanged = false;
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = _fileNameOf(entity);
      // **正在下载的临时文件不归本函数管**：`.part` 是 [_ensureFile] 写完才改名的中间态，
      // 删掉它会让那次下载在 `rename` 上失败（并发预热 / 进卡后台刷新清单时就会撞上）。
      // 残留的 `.part` 由 [_enforceLimit] 的 [_deleteStaleTemp] 按时间去清。
      if (name.endsWith('.part')) continue;
      if (keep.contains(name)) continue;
      try {
        await entity.delete();
      } on PathNotFoundException {
        // 并发下载刚好把它改名落盘 / 另一轮清理先删掉了：已经不在，就是清掉了。
        continue;
      } on Object catch (error) {
        appLog('Pet animation cache prune failed ($name): $error');
        continue;
      }
      if (usage.remove(name) != null) usageChanged = true;
    }
    if (usageChanged) await _writeUsage(usage);
  }

  /// 超过缓存上限就删最久没用过的文件（[keep] 是本次刚下的，不删）。
  Future<void> _enforceLimit(
    Directory directory, {
    required Set<String> keep,
  }) async {
    final usage = await _readUsage();
    final entries = <_CacheEntry>[];
    var total = 0;
    final now = _now();
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = _fileNameOf(entity);
      if (name.endsWith('.part')) {
        await _deleteStaleTemp(entity, now);
        continue;
      }
      try {
        final bytes = await entity.length();
        total += bytes;
        entries.add(
          _CacheEntry(
            file: entity,
            name: name,
            bytes: bytes,
            usedAtMs: usage[name] ?? 0,
          ),
        );
      } on Object catch (error) {
        appLog('Pet animation cache size read failed: $error');
      }
    }
    if (total <= _maxCacheBytes) return;

    entries.sort((a, b) => a.usedAtMs.compareTo(b.usedAtMs));
    var usageChanged = false;
    for (final entry in entries) {
      if (total <= _maxCacheBytes) break;
      if (keep.contains(entry.name)) continue;
      try {
        await entry.file.delete();
      } on PathNotFoundException {
        // 同上：已经被别的清理删掉了，不用记一笔。
        if (usage.remove(entry.name) != null) usageChanged = true;
        total -= entry.bytes;
        continue;
      } on Object catch (error) {
        appLog('Pet animation cache evict failed: $error');
        continue;
      }
      total -= entry.bytes;
      if (usage.remove(entry.name) != null) usageChanged = true;
    }
    if (usageChanged) await _writeUsage(usage);
  }

  Future<void> _deleteStaleTemp(File file, DateTime now) async {
    final DateTime modified;
    try {
      modified = file.lastModifiedSync();
    } on PathNotFoundException {
      // 并发下载刚把 `.part` 改名成正式文件（或另一轮清理先删掉了）：不是错误。
      return;
    } on Object catch (error) {
      appLog('Pet animation temp cleanup failed: $error');
      return;
    }
    if (now.difference(modified) < const Duration(hours: 1)) return;
    try {
      await file.delete();
    } on PathNotFoundException {
      // 同上：删除时已经不在就当清掉了。
    } on Object catch (error) {
      appLog('Pet animation temp cleanup failed: $error');
    }
  }

  Future<void> _touch(File file) async {
    final usage = await _readUsage();
    usage[_fileNameOf(file)] = _now().millisecondsSinceEpoch;
    await _writeUsage(usage);
  }

  Future<PetAnimationManifest?> _readStoredManifest() async {
    final raw = (await _preferencesOrNull())?.getString(manifestPrefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Stored manifest must be a JSON object.');
      }
      final json = <String, Object?>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        if (key is! String) {
          throw const FormatException('Stored manifest keys must be strings.');
        }
        json[key] = entry.value;
      }
      return PetAnimationManifest.fromJson(json);
    } on Object catch (error) {
      appLog('Pet animation manifest read failed: $error');
      return null;
    }
  }

  /// 读一次本地清单（进程内只读一次，不联网）。
  Future<void> _loadStoredManifestOnce() async {
    if (_manifest != null || _storedManifestRead) return;
    _storedManifestRead = true;
    final stored = await _readStoredManifest();
    if (stored != null) _manifest = stored;
  }

  Future<void> _writeStoredManifest(PetAnimationManifest manifest) async {
    final preferences = await _preferencesOrNull();
    if (preferences == null) return;
    try {
      await preferences.setString(
        manifestPrefsKey,
        jsonEncode(manifest.toJson()),
      );
    } on Object catch (error) {
      appLog('Pet animation manifest write failed: $error');
    }
  }

  Future<Map<String, int>> _readUsage() async {
    final cached = _usage;
    if (cached != null) return cached;
    final usage = <String, int>{};
    final raw = (await _preferencesOrNull())?.getString(usagePrefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final key = entry.key;
            final value = entry.value;
            if (key is String && value is num) {
              usage[key] = value.toInt();
            }
          }
        }
      } on Object catch (error) {
        appLog('Pet animation usage read failed: $error');
      }
    }
    _usage = usage;
    return usage;
  }

  Future<void> _writeUsage(Map<String, int> usage) async {
    _usage = usage;
    final preferences = await _preferencesOrNull();
    if (preferences == null) return;
    try {
      await preferences.setString(usagePrefsKey, jsonEncode(usage));
    } on Object catch (error) {
      appLog('Pet animation usage write failed: $error');
    }
  }

  /// 插件不可用（测试 / 预览 / Web）时返回 null：缓存整体退化为「没有缓存」，
  /// 渲染层照旧回退包内素材，不抛错、不空白。
  Future<SharedPreferences?> _preferencesOrNull() async {
    try {
      return await _sharedPreferences;
    } on Object catch (error) {
      appLog('Pet animation preferences unavailable: $error');
      return null;
    }
  }

  Future<Directory?> _ensureDirectory() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final directory = await _directoryProvider();
      await directory.create(recursive: true);
      _directory = directory;
      return directory;
    } on Object catch (error) {
      appLog('Pet animation cache directory unavailable: $error');
      return null;
    }
  }

  Future<Directory?> _existingDirectory() async {
    final cached = _directory;
    if (cached != null) return cached;
    try {
      final directory = await _directoryProvider();
      if (!directory.existsSync()) return null;
      _directory = directory;
      return directory;
    } on Object catch (error) {
      appLog('Pet animation cache directory unavailable: $error');
      return null;
    }
  }

  /// 生产缓存目录：应用私有支持目录下的 `pet_animations/`。
  static Future<Directory> defaultDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/$directoryName');
  }

  /// 生产下载器：素材是公开可读的绝对 URL，直接 GET（不需要签名、不放任何密钥）。
  static Future<Uint8List> downloadBytes(Uri uri) async {
    final response = await http.get(uri).timeout(downloadTimeout);
    if (response.statusCode != 200) {
      throw HttpException(
        'Pet animation download failed: ${response.statusCode}',
        uri: uri,
      );
    }
    return response.bodyBytes;
  }
}

/// 下载器注入点：生产为裸 `http.get`，测试注入受控字节以锁定校验 / 清理行为。
typedef PetAnimationDownloader = Future<Uint8List> Function(Uri uri);

/// 缓存文件名：`<setId>.<槽位>.<sha256 前 16 位>.webp`
/// （如 `generic_dog.idle_a.65460ccbc898e7cc.webp`）。
String petAnimationCacheFileName(String setId, PetAnimationSlot slot) =>
    '${_sanitize(setId)}.${_sanitize(slot.slot)}.${slot.hashPrefix}.webp';

String _sanitize(String value) =>
    value.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');

String _fileNameOf(File file) => file.uri.pathSegments.last;

/// 把清单请求的失败翻成一行可读文本（`appLog` 用）。
///
/// [ApiException] 没有 `toString`，直接插值只会得到 `Instance of 'ApiException'`——
/// 2026-11-20 排查真机「品种形象一直加载不出来」时日志里就只有这一句，完全看不出
/// 是整册 20s 超时（`FURBALL_API` 那一行才带 `timeout: TimeoutException after 0:00:20`）。
String _describeFailure(Object error) {
  if (error is! ApiException) return '$error';
  return switch (error.failure) {
    ApiCancelledFailure() => 'cancelled',
    ApiTimeoutFailure() => 'timeout',
    ApiConnectionFailure() => 'connection',
    ApiUnsupportedFailure() => 'unsupported',
    ApiServerFailure(:final statusCode, :final code) =>
      'http $statusCode${code == null ? '' : ' ($code)'}',
    ApiContractFailure(:final reason) => 'contract: $reason',
  };
}

final class _CacheEntry {
  const _CacheEntry({
    required this.file,
    required this.name,
    required this.bytes,
    required this.usedAtMs,
  });

  final File file;
  final String name;
  final int bytes;
  final int usedAtMs;
}
