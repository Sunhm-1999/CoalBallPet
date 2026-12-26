import 'package:flutter/foundation.dart' show compute;

import '../auth/authenticated_api_client.dart';
import '../network/api_client.dart';
import '../network/api_transport_types.dart';
import '../network/json_reader.dart';

/// 宠物帧动画「云端清单」网关契约。
///
/// 服务端把 24 套帧动画（22 个犬种 + 通用犬 + 通用猫，429 个 WebP）放在对象存储上，
/// 只下发**清单**（每套的完整参数 + 每支素材的 URL/字节数/sha256），App 按需下载到本地缓存：
/// - `GET /furball_home/pets/animations`（整册，一次拉全部套，见
///   `docs/宠物帧动画云端接入-后端需求.md` §6.1）；
/// - `GET /furball_home/pets/animations/{setId}`（**单套，现网热路径走这条**，见
///   [PetAnimationSetSource]）。
///
/// 两种口径同一套 `Authorization: Bearer`；服务端按 `ETag = version` 支持 `If-None-Match` 304。
/// **动作文案、气泡台词不下发**（那些是 App 的 UI 文案，跟着客户端版本走）。
///
/// ⚠ **整册口径不能放在渲染热路径上**（2026-11-20 真机口径）：现网整册 **162 套 /
/// 1.23 MB**、服务端不压缩、`Transfer-Encoding: chunked` 下发；真机上（尤其挂了代理 /
/// 走蜂窝时）这条请求会**稳定吃满 20s 超时**，于是 `petIdleAnimation` 一直拿不到清单、
/// 卡上只剩加载占位（日志：`Pet animation manifest refresh failed` +
/// `pet_animation idle asset set=... source=unavailable path=`）。同一台设备拉单套只要
/// ~0.9s（实测 8.6 KB / 1 套），所以「当前这一只宠物」改成先拉单套，整册退成
/// 「单套拿不到时的兜底 / 后台刷新」。
final class PetAnimationApi
    implements PetAnimationManifestSource, PetAnimationSetSource {
  const PetAnimationApi(this._client);

  /// 整册清单路径。
  static const manifestPath = '/furball_home/pets/animations';

  /// 清单请求超时（整册与单套共用）。
  ///
  /// **为什么是 60s（2026-11-20 用户口径）**：用户逐字「那就海外版本的超时20秒再放长
  /// 一点？放到1min」。背景：海外环境整册 **162 套 / 1.23 MB**、服务端不压缩、chunked
  /// 下发，真机（流量走 VPN 代理）上 `20s` 连续两次都读不完（日志
  /// `timeout: TimeoutException after 0:00:20`），于是清单一直为空、卡上只剩加载占位。
  ///
  /// 60s 只对「整册兜底 / 后台刷新」这一档有意义：单套只要 ~9 KB，用不到这么长；
  /// 而整册一旦真被触发（单套口径拿不到时），弱网下多等 40s 也胜过直接放弃。
  /// 热路径（当前这一只宠物）仍是单套口径，所以这个值不会让用户多等。
  static const manifestTimeout = Duration(seconds: 60);

  /// 单套清单路径：`/furball_home/pets/animations/{setId}`。
  ///
  /// `setId` 是品种 id（`hashiqi` / `cat_generic` …），只允许 `[A-Za-z0-9_-]`，
  /// 仍然按 URI 规则编码一次，避免服务端加新 id 时把路径拼坏。
  static String setPath(String setId) =>
      '$manifestPath/${Uri.encodeComponent(setId)}';

  final AuthenticatedApiClient _client;

  /// 拉**一套**清单（`GET /furball_home/pets/animations/{setId}`）。
  ///
  /// 响应形状是 `{version, set}`（`set` 与整册 `sets[]` 里那一项逐字节相同，已核对），
  /// 单套现网实测 **~9 KB**，所以在弱网 / 代理链路上也能秒回——渲染热路径用它先把
  /// 这一只宠物的素材要下来，不必等 1.23 MB 的整册。
  @override
  Future<PetAnimationSetFetch?> fetchSet(
    String setId, {
    RequestCancellation? cancellation,
  }) async {
    final id = setId.trim();
    if (id.isEmpty) return null;
    final response = await _client.getJson(
      setPath(id),
      cancellation: cancellation,
      timeout: manifestTimeout,
    );
    return compute(_parseSetFetch, response);
  }

  /// 拉整册清单；[etag] 非空时带上 `If-None-Match`。
  ///
  /// 服务端 `ETag` 就是**带引号的 `version`**，所以这里直接把上次存下的 `version`
  /// 当 ETag 回传（客户端只拿得到状态码与响应体，读不到响应头）。
  @override
  Future<PetAnimationManifestResult> fetchManifest({
    String? etag,
    RequestCancellation? cancellation,
  }) async {
    final version = etag?.trim() ?? '';
    try {
      final response = await _client.getJson(
        manifestPath,
        headers: version.isEmpty
            ? const <String, String>{}
            : <String, String>{'If-None-Match': '"$version"'},
        cancellation: cancellation,
        timeout: manifestTimeout,
      );
      return PetAnimationManifestLoaded(
        await compute(_parseManifest, response),
      );
    } on ApiException catch (error) {
      // 304 不是错误：清单没变，直接用本地存的那一份。
      if (error.failure case ApiServerFailure(statusCode: 304)) {
        return const PetAnimationManifestNotModified();
      }
      rethrow;
    }
  }
}

/// 整册清单（现网 162 套 / **1.23 MB**）在**后台 isolate** 里解析：它正好发生在
/// 「进宠物卡」这一帧上，主线程解析会直接吃掉十几毫秒。
/// [compute] 的入口必须是顶层函数，参数（`Map<String, Object?>`）与结果都要能跨 isolate 传递。
PetAnimationManifest _parseManifest(Map<String, Object?> json) =>
    PetAnimationManifest.fromJson(json);

/// 单套清单的解析入口（后台 isolate，与 [_parseManifest] 同一套理由）。
PetAnimationSetFetch? _parseSetFetch(Map<String, Object?> json) {
  final raw = json['set'];
  if (raw is! Map) return null;
  final set = PetAnimationSet.fromParams(_stringKeyedMap(raw));
  if (set == null) return null;
  final version = json['version'];
  return PetAnimationSetFetch(
    version: version is String ? version : '',
    set: set,
  );
}

/// 拉清单的入口：生产走 [PetAnimationApi]，测试注入受控替身。
abstract interface class PetAnimationManifestSource {
  Future<PetAnimationManifestResult> fetchManifest({
    String? etag,
    RequestCancellation? cancellation,
  });
}

/// 「只取一套」的清单口径：`GET /furball_home/pets/animations/{setId}`。
///
/// 与 [PetAnimationManifestSource]（整册）分开成两条接口，是因为**用途完全不同**：
/// 整册是「后台刷新 / 单套拿不到时的兜底」，单套是「进宠物卡的渲染热路径」。
/// 分成两条还让既有只实现整册口径的替身（测试 / 预览）不必改动。
abstract interface class PetAnimationSetSource {
  /// 取 [setId] 这一套；清单里没有这一套（服务端 404）或响应不可解析时返回 `null`。
  Future<PetAnimationSetFetch?> fetchSet(
    String setId, {
    RequestCancellation? cancellation,
  });
}

/// 单套口径的结果：`version` + 这一套的参数（`set` 与整册 `sets[]` 里那一项同一形状）。
final class PetAnimationSetFetch {
  const PetAnimationSetFetch({required this.version, required this.set});

  /// 与服务端整册清单同一个版本号（用于把单套并进内存清单）。
  final String version;

  final PetAnimationSet set;
}

/// 拉清单的结果：换到新清单，或「没变」（`304`）。
sealed class PetAnimationManifestResult {
  const PetAnimationManifestResult();
}

final class PetAnimationManifestLoaded extends PetAnimationManifestResult {
  const PetAnimationManifestLoaded(this.manifest);

  final PetAnimationManifest manifest;
}

/// 服务端回 `304`：本地那份清单仍然有效（调用方不得当成错误）。
final class PetAnimationManifestNotModified extends PetAnimationManifestResult {
  const PetAnimationManifestNotModified();
}

/// 一份清单：`version` + `setId → 该套参数`。
///
/// **某个品种不在 [sets] 里 = 这个品种暂时没有云端素材**：调用方回退包内
/// 内置素材（`pet_idle_animations.dart` 的本地注册表），不弹窗、不白屏。
final class PetAnimationManifest {
  const PetAnimationManifest({required this.version, required this.sets});

  static const empty = PetAnimationManifest(
    version: '',
    sets: <String, PetAnimationSet>{},
  );

  /// 清单版本（持久化后同时当作下次请求的 `If-None-Match`）。
  final String version;

  /// 素材集 id → 该套参数。
  final Map<String, PetAnimationSet> sets;

  bool get isEmpty => sets.isEmpty;

  PetAnimationSet? setFor(String setId) => sets[setId];

  /// 并入一套（单套口径拿到的，见 [PetAnimationSetSource]），返回新实例。
  ///
  /// 单套走的是渲染热路径，整册只作后台刷新，所以内存里这份清单通常是**部分集**：
  /// 进来几只宠物就有几套，`version` 取服务端那一个（两种口径同值）。
  /// [sets] 是 unmodifiable，这里复制一份而不是原地写。
  PetAnimationManifest withSet(PetAnimationSet set, {String version = ''}) {
    final merged = <String, PetAnimationSet>{...sets, set.setId: set};
    return PetAnimationManifest(
      version: version.isNotEmpty ? version : this.version,
      sets: Map<String, PetAnimationSet>.unmodifiable(merged),
    );
  }

  /// 解析清单响应 / 本地存档（两者同一形状，便于原样回读）。
  ///
  /// 单套不合法（缺 `setId`、缺 `slots`、槽位字段不合法）只**跳过这一套**并记日志，
  /// 不让整册清单作废：那个品种按「没有云端素材」处理，其余品种照常可用。
  factory PetAnimationManifest.fromJson(Map<String, Object?> json) {
    final reader = JsonReader(json);
    final version = reader.requiredString('version');
    final sets = <String, PetAnimationSet>{};
    for (final raw in reader.objectList('sets')) {
      final set = PetAnimationSet.fromParams(raw);
      if (set == null) continue;
      sets[set.setId] = set;
    }
    return PetAnimationManifest(
      version: version,
      sets: Map<String, PetAnimationSet>.unmodifiable(sets),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version,
    'sets': <Map<String, Object?>>[
      for (final set in sets.values) set.rawParams,
    ],
  };
}

/// 一套素材的参数（只解析 App 需要用的那几项，其余原样留在 [rawParams] 里）。
///
/// 解析范围（2026-09-25 云端「上云白名单」口径，见
/// `docs/宠物帧动画云端接入-后端需求.md` §12）：
/// - 待机主体：`idle` + `slots`（App 下载与校验都取 [slots]）；
/// - 动作素材与气泡锚点：`actions[]`（走 / 跑 / 跳 / 转身 / 睡觉 + 待机插播）；
/// - 持续姿态：`poses[]`（睡觉的进门动作 + 循环素材槽）；
/// - 待机插播：`idle.interludes[]`。
///
/// **播放语义仍由客户端注册表提供**（`pet_idle_animations.dart`：路线、时长、朝向、
/// 手势与项圈事件的映射），云端这份负责「用哪支素材」「气泡锚点在哪」；没进清单的
/// 动作（哈士奇专有动作、按住互动、家园立绘、整卡序列帧）继续只走包内注册表。
/// 清单里没有 `actions` / `poses` 键时按空处理（老清单照样能解析）。
final class PetAnimationSet {
  const PetAnimationSet({
    required this.setId,
    required this.displayName,
    required this.species,
    required this.isSpeciesDefault,
    required this.bodyScale,
    required this.idle,
    required this.slots,
    this.actions = const <String, PetAnimationAction>{},
    this.poses = const <String, PetAnimationPose>{},
    required this.rawParams,
  });

  /// 素材集 id（等于品种 id），也是 `HomePet.homeAnimationSetId` 的取值。
  final String setId;

  /// 品种展示名（日志与排查用）。
  final String displayName;

  /// 物种机器码：`DOG` / `CAT`。
  final String species;

  /// 是否是物种兜底套（通用犬 / 通用猫）。
  final bool isSpeciesDefault;

  /// 卡片上宠物主体的绘制缩放（1.0 = 原样）。
  final double bodyScale;

  /// 待机口径（主槽位 / 静态首帧槽位 / 一圈时长）。
  final PetAnimationIdle idle;

  /// 槽位名 → 素材文件（App 下载与校验都取这里）。
  final Map<String, PetAnimationSlot> slots;

  /// 动作 id → 云端动作参数（含该动作的槽位与气泡锚点）。
  final Map<String, PetAnimationAction> actions;

  /// 持续姿态 id → 云端姿态参数（进门动作 id + 循环素材槽）。
  final Map<String, PetAnimationPose> poses;

  /// 该套参数的原始 JSON（持久化与后续扩展用）。
  final Map<String, Object?> rawParams;

  /// 待机素材槽（[PetAnimationIdle.slot]）。
  PetAnimationSlot? get idleSlot => slots[idle.slot];

  /// 减少动效时用的静态首帧槽（缺席时回退用待机槽）。
  PetAnimationSlot? get idleStillSlot =>
      slots[idle.stillSlot] ?? slots[idle.slot];

  /// [actionId] 的云端动作参数；清单里没有这条动作时返回 null。
  PetAnimationAction? actionFor(String actionId) => actions[actionId];

  /// [actionId] 该用哪支素材槽；清单里没有这条动作（＝不上云）时返回 null。
  String? slotForAction(String actionId) => actions[actionId]?.slot;

  /// 持续姿态 [poseId] 停住后循环播放的素材槽；清单里没有这个姿态时返回 null。
  String? slotForPoseLoop(String poseId) => poses[poseId]?.loopSlot;

  /// [actionId] 的气泡锚点（云端下发的那一份）；清单里没有或该条为 `null` 时返回 null。
  PetAnimationSpeechAnchor? speechAnchorFor(String actionId) =>
      actions[actionId]?.speechAnchor;

  /// 解析一份 `params`（清单 `sets[]` 的每一项）。
  static PetAnimationSet? fromParams(Map<String, Object?> raw) {
    try {
      final reader = JsonReader(raw);
      final setId = reader.requiredString('setId');
      final idleJson = reader.requiredObject('idle');
      final idleReader = JsonReader(idleJson);
      final idle = PetAnimationIdle(
        slot: idleReader.requiredString('slot'),
        stillSlot: idleReader.optionalString('stillSlot') ?? '',
        loopDurationMs: _nonNegativeInt(idleJson['loopDurationMs']) ?? 0,
        interludes: _parseInterludes(idleJson['interludes']),
      );
      final slots = <String, PetAnimationSlot>{};
      for (final entry in reader.requiredObject('slots').entries) {
        final value = entry.value;
        if (value is! Map) continue;
        final slot = PetAnimationSlot.fromJson(
          setId,
          entry.key,
          _stringKeyedMap(value),
        );
        if (slot != null) slots[entry.key] = slot;
      }
      if (slots.isEmpty) throw const FormatException('slots is empty');
      return PetAnimationSet(
        setId: setId,
        displayName: reader.optionalString('displayName') ?? setId,
        species: (reader.optionalString('species') ?? '').toUpperCase(),
        isSpeciesDefault: raw['isSpeciesDefault'] == true,
        bodyScale: _positiveDouble(raw['bodyScale']) ?? 1.0,
        idle: idle,
        slots: Map<String, PetAnimationSlot>.unmodifiable(slots),
        actions: Map<String, PetAnimationAction>.unmodifiable(
          _parseActions(raw['actions']),
        ),
        poses: Map<String, PetAnimationPose>.unmodifiable(
          _parsePoses(raw['poses']),
        ),
        rawParams: raw,
      );
    } on FormatException {
      return null;
    }
  }
}

/// 待机口径：主槽位 / 静态首帧槽位 / 一圈时长 / 插播列表。
final class PetAnimationIdle {
  const PetAnimationIdle({
    required this.slot,
    required this.stillSlot,
    this.loopDurationMs = 0,
    this.interludes = const <PetAnimationInterlude>[],
  });

  /// 待机主槽位（无限循环的动画 WebP）。
  final String slot;

  /// 「减少动效」用的静态首帧槽位；为空时回退 [slot]。
  final String stillSlot;

  /// 待机动画跑完一圈的时长（毫秒）；`0` = 清单没给（节拍沿用包内注册表）。
  final int loopDurationMs;

  /// 待机插播：待机跑够 [PetAnimationInterlude.idleLoops] 圈插播一次。
  final List<PetAnimationInterlude> interludes;
}

/// 待机插播的一条：插播哪个动作、用哪支槽位、待机跑几圈插一次。
///
/// 被插播的动作**同时**出现在 `actions[]` 里（云端口径：插播、项圈事件、动作弹层
/// 都从同一份 `actions[]` 取参数），所以这里只留这三个字段。
final class PetAnimationInterlude {
  const PetAnimationInterlude({
    required this.actionId,
    required this.slot,
    required this.idleLoops,
  });

  /// 插播的动作 id（如通用犬的 `idle_b`）。
  final String actionId;

  /// 这支插播用的素材槽。
  final String slot;

  /// 待机循环播够这么多遍才插播一次。
  final int idleLoops;
}

/// 云端动作参数里 App 需要的那几项。
///
/// 路线（`legs`）、淡出（`edgeFades`）等播放语义仍由客户端注册表提供，这里只解析
/// 「用哪支素材」「气泡锚点」以及动作的标识信息（分类 / 是否进弹层 / 是否循环），
/// 便于日志排查与后续把播放语义也搬到云端。
final class PetAnimationAction {
  const PetAnimationAction({
    required this.id,
    required this.slot,
    this.category = '',
    this.listedInSheet = false,
    this.loop = false,
    this.canvasWidth = 0,
    this.canvasHeight = 0,
    this.groundLineRatio = 0,
    this.gaitMs = 0,
    this.speechAnchor,
  });

  /// 动作 id（与包内注册表的 `PetStageAction.id` 一致，如 `walk_left`）。
  final String id;

  /// 这支动作的素材槽（`slots` 的键）。
  final String slot;

  /// 云端给的分类（`interaction` / `talent` / `life`），空串＝清单没给。
  final String category;

  /// 是否出现在动作弹层里（云端口径：在 `actions[]` 里且该标志为真）。
  final bool listedInSheet;

  /// 是否无限循环（按住那类语义；上云白名单里恒为 false）。
  final bool loop;

  /// 素材画布与脚底比例（画布像素）。
  final int canvasWidth;
  final int canvasHeight;
  final double groundLineRatio;

  /// 素材跑一遍的时长（毫秒）＝气泡锚点 [PetAnimationSpeechAnchor.lift] 的采样周期。
  final int gaitMs;

  /// 气泡锚点（尾巴尖）；清单里为 `null` 表示这条动作不下发锚点。
  final PetAnimationSpeechAnchor? speechAnchor;
}

/// 持续姿态（如睡觉）：进门动作播一遍后停在循环素材上。
final class PetAnimationPose {
  const PetAnimationPose({
    required this.id,
    required this.enterActionId,
    required this.loopSlot,
    this.canvasWidth = 0,
    this.canvasHeight = 0,
    this.groundLineRatio = 0,
  });

  /// 姿态 id（与包内注册表的 `PetIdlePose.id` 一致，如 `sleep`）。
  final String id;

  /// 进门动作 id（播完才停到 [loopSlot] 上）。
  final String enterActionId;

  /// 停住之后循环播放的素材槽（如 `sleep_loop`）。
  final String loopSlot;

  /// 循环素材的画布与脚底比例。
  final int canvasWidth;
  final int canvasHeight;
  final double groundLineRatio;
}

/// 气泡锚点（画布像素）：尾巴尖的横向位置、纵向下限，以及逐帧纵向轨迹。
final class PetAnimationSpeechAnchor {
  const PetAnimationSpeechAnchor({
    required this.x,
    required this.y,
    required this.lift,
  });

  /// 尾巴尖的横向锚点。
  final double x;

  /// 尾巴尖的纵向**下限**（气泡不许再往上，避免盖住顶部 HUD）。
  final double y;

  /// 逐帧尾巴尖的纵向轨迹（按动作 `gaitMs` 等分采样）。
  final List<double> lift;
}

/// 一支素材文件：绝对 URL、字节数、sha256 与类型。
///
/// `bytes` 在清单里是**数字**（不是字符串），所以按 `num` 解析。
final class PetAnimationSlot {
  const PetAnimationSlot({
    required this.slot,
    required this.url,
    required this.bytes,
    required this.sha256,
    required this.contentType,
  });

  /// 槽位名（缓存文件名用）。
  final String slot;

  /// 绝对 https 地址（App 只用清单里的这一份，不自己拼桶名）。
  final String url;

  /// 文件字节数（校验下载结果与本地缓存是否完整）。
  final int bytes;

  /// 小写十六进制 sha256（64 位）。
  final String sha256;

  /// 固定为 `image/webp`。
  final String contentType;

  /// 缓存文件名里的哈希前缀：sha256 前 16 位。
  String get hashPrefix => sha256.substring(0, 16);

  static PetAnimationSlot? fromJson(
    String setId,
    String slot,
    Map<String, Object?> raw,
  ) {
    try {
      final reader = JsonReader(raw);
      final url = reader.requiredString('url');
      final uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw const FormatException('url is not https');
      }
      final rawBytes = raw['bytes'];
      if (rawBytes is! num) {
        throw const FormatException('bytes is not a number');
      }
      final bytes = rawBytes.toInt();
      final sha256 = reader.requiredString('sha256').toLowerCase();
      if (bytes <= 0 || !_sha256Pattern.hasMatch(sha256)) {
        throw const FormatException('bytes/sha256 invalid');
      }
      return PetAnimationSlot(
        slot: slot,
        url: url,
        bytes: bytes,
        sha256: sha256,
        contentType: reader.optionalString('contentType') ?? 'image/webp',
      );
    } on FormatException {
      return null;
    }
  }
}

final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

/// 解析 `idle.interludes[]`：缺字段 / 类型不对的条目**整条跳过**（不影响这一套）。
List<PetAnimationInterlude> _parseInterludes(Object? raw) {
  if (raw is! List) return const <PetAnimationInterlude>[];
  final result = <PetAnimationInterlude>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final json = _stringKeyedMap(item);
    final actionId = json['actionId'];
    final slot = json['slot'];
    if (actionId is! String || actionId.isEmpty) continue;
    if (slot is! String || slot.isEmpty) continue;
    result.add(
      PetAnimationInterlude(
        actionId: actionId,
        slot: slot,
        idleLoops: _nonNegativeInt(json['idleLoops']) ?? 0,
      ),
    );
  }
  return List<PetAnimationInterlude>.unmodifiable(result);
}

/// 解析 `actions[]`：按 id 建索引；缺 id 的条目跳过，重复 id 以**先出现**的为准。
Map<String, PetAnimationAction> _parseActions(Object? raw) {
  if (raw is! List) return const <String, PetAnimationAction>{};
  final result = <String, PetAnimationAction>{};
  for (final item in raw) {
    if (item is! Map) continue;
    final json = _stringKeyedMap(item);
    final id = json['id'];
    final slot = json['slot'];
    if (id is! String || id.isEmpty) continue;
    if (slot is! String || slot.isEmpty) continue;
    if (result.containsKey(id)) continue;
    result[id] = PetAnimationAction(
      id: id,
      slot: slot,
      category: json['category'] is String ? json['category']! as String : '',
      listedInSheet: json['listedInSheet'] == true,
      loop: json['loop'] == true,
      canvasWidth: _nonNegativeInt(json['canvasWidth']) ?? 0,
      canvasHeight: _nonNegativeInt(json['canvasHeight']) ?? 0,
      groundLineRatio: _positiveDouble(json['groundLineRatio']) ?? 0,
      gaitMs: _nonNegativeInt(json['gaitMs']) ?? 0,
      speechAnchor: _parseSpeechAnchor(json['speechAnchor']),
    );
  }
  return result;
}

/// 解析 `poses[]`：按 id 建索引；缺 id / 缺进场动作 / 缺循环槽的条目跳过。
Map<String, PetAnimationPose> _parsePoses(Object? raw) {
  if (raw is! List) return const <String, PetAnimationPose>{};
  final result = <String, PetAnimationPose>{};
  for (final item in raw) {
    if (item is! Map) continue;
    final json = _stringKeyedMap(item);
    final id = json['id'];
    final enterActionId = json['enterActionId'];
    final loopSlot = json['loopSlot'];
    if (id is! String || id.isEmpty) continue;
    if (enterActionId is! String || enterActionId.isEmpty) continue;
    if (loopSlot is! String || loopSlot.isEmpty) continue;
    if (result.containsKey(id)) continue;
    result[id] = PetAnimationPose(
      id: id,
      enterActionId: enterActionId,
      loopSlot: loopSlot,
      canvasWidth: _nonNegativeInt(json['canvasWidth']) ?? 0,
      canvasHeight: _nonNegativeInt(json['canvasHeight']) ?? 0,
      groundLineRatio: _positiveDouble(json['groundLineRatio']) ?? 0,
    );
  }
  return result;
}

/// 解析一条 `speechAnchor`：`x` / `y` 必须是数字、`lift` 必须是非空数字数组，
/// 否则按「这条不下发锚点」处理（调用方回退包内注册表那份）。
PetAnimationSpeechAnchor? _parseSpeechAnchor(Object? raw) {
  if (raw is! Map) return null;
  final json = _stringKeyedMap(raw);
  final x = _doubleOrNull(json['x']);
  final y = _doubleOrNull(json['y']);
  final rawLift = json['lift'];
  if (x == null || y == null || rawLift is! List || rawLift.isEmpty) {
    return null;
  }
  final lift = <double>[];
  for (final value in rawLift) {
    final point = _doubleOrNull(value);
    if (point == null) return null;
    lift.add(point);
  }
  return PetAnimationSpeechAnchor(
    x: x,
    y: y,
    lift: List<double>.unmodifiable(lift),
  );
}

int? _nonNegativeInt(Object? value) {
  if (value is! num) return null;
  final result = value.toInt();
  return result >= 0 ? result : null;
}

double? _doubleOrNull(Object? value) {
  if (value is! num) return null;
  final result = value.toDouble();
  return result.isFinite ? result : null;
}

Map<String, Object?> _stringKeyedMap(Map<Object?, Object?> raw) {
  final result = <String, Object?>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is String) result[key] = entry.value;
  }
  return result;
}

double? _positiveDouble(Object? value) {
  if (value is! num) return null;
  final result = value.toDouble();
  return result.isFinite && result > 0 ? result : null;
}
