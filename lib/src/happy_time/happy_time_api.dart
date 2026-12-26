import '../auth/authenticated_api_client.dart';
import '../network/api_transport_types.dart';
import '../theme/pet_tokens.dart';
import 'happy_time_messages.dart';
import 'happy_time_models.dart';

/// 快乐时光接口层：只读云回看素材与旧版成片，不再上传或生成视频。
///
/// - `GET /furball_home/devices/cloud_record_materials` -> `items,pageSize`
/// - `GET /furball_home/devices/memory_videos` -> `videos,pageSize`
///
/// 列表项逐条宽松解析：一个异常项不拖垮整页。新的私人回忆保存在本机
/// `HappyTimeMemoryStore`，没有伪造尚不存在的后端接口。
final class HappyTimeApi {
  const HappyTimeApi(
    this._client, {
    this.messages = const HappyTimeMessageCatalog.chinese(),
  });

  final AuthenticatedApiClient _client;

  /// 语言目录：只用于把服务端数据换算成展示文本或兜底标题。
  final HappyTimeMessageCatalog messages;

  /// 当前账号云回看素材（自有 + 获分享设备），时间倒序分页。
  ///
  /// `date` 为账号时区 `YYYY-MM-DD`，不传返回全部。
  Future<List<HappyTimeMaterialClip>> getCloudRecordMaterials({
    DateTime? date,
    int page = 1,
    int pageSize = 50,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/devices/cloud_record_materials',
      query: <String, String>{
        if (date != null) 'date': _localDateParam(date),
        'page': '$page',
        'pageSize': '$pageSize',
      },
      cancellation: cancellation,
    );
    final reader = _HappyTimeJsonReader(response);
    return reader
        .objectList('items')
        .map(_parseMaterial)
        .whereType<HappyTimeMaterialClip>()
        .toList(growable: false);
  }

  /// 当前账号旧版回忆视频列表。
  Future<List<HappyTimeVideoFile>> getMemoryVideos({
    int page = 1,
    int pageSize = 50,
    RequestCancellation? cancellation,
  }) async {
    final response = await _client.getJson(
      '/furball_home/devices/memory_videos',
      query: <String, String>{'page': '$page', 'pageSize': '$pageSize'},
      cancellation: cancellation,
    );
    final reader = _HappyTimeJsonReader(response);
    return reader
        .objectList('videos')
        .map(_parseVideo)
        .whereType<HappyTimeVideoFile>()
        .toList(growable: false);
  }

  /// 素材项宽松解析；无法识别 id 的异常项返回 null（整页不受影响）。
  HappyTimeMaterialClip? _parseMaterial(Map<String, Object?> source) {
    final reader = _HappyTimeJsonReader(source);
    final id = reader.optionalString('mediaId') ?? reader.optionalString('id');
    if (id == null || id.isEmpty) return null;
    final startedAt = reader.optionalUnixDateTime('startedAt');
    final device =
        reader.optionalString('deviceName') ??
        reader.optionalString('device') ??
        '';
    final timeText = startedAt == null ? '' : _localTimeText(startedAt);
    final meta = <String>[
      if (timeText.isNotEmpty) timeText,
      if (device.isNotEmpty) device,
    ].join(' · ');
    final durationSec = reader.optionalInt('durationSec');
    final duration =
        reader.optionalDurationMs('durationMs') ??
        (durationSec == null ? null : Duration(seconds: durationSec));
    return HappyTimeMaterialClip(
      id: id,
      title:
          reader.optionalString('title') ??
          reader.optionalString('scene') ??
          messages.fallbackClipTitle,
      meta: meta,
      duration: duration == null
          ? messages.emptyDurationLabel
          : messages.secondsLabel(duration.inSeconds),
      imageAsset: PetAssets.petSamoyed,
      capturedAt: startedAt?.toLocal(),
      imageUrl: _firstUri(
        reader.optionalHttpsUri('thumbnailUrl'),
        reader.optionalHttpsUri('coverUrl'),
        reader.optionalHttpsUri('imageUrl'),
      ),
      videoUrl:
          reader.optionalString('videoUrl') ??
          reader.optionalString('mediaUrl') ??
          reader.optionalString('playUrl'),
      durationMs: duration?.inMilliseconds ?? 0,
      deviceName: device,
    );
  }

  /// 旧版成片宽松解析；无法识别 id 的异常项返回 null。
  HappyTimeVideoFile? _parseVideo(Map<String, Object?> source) {
    final reader = _HappyTimeJsonReader(source);
    final id = reader.optionalString('videoId') ?? reader.optionalString('id');
    if (id == null || id.isEmpty) return null;
    final status = _parseVideoStatus(reader.optionalString('status'));
    final createdAt = reader.optionalUnixDateTime('createdAt');
    final durationSec = reader.optionalInt('durationSec');
    final duration =
        reader.optionalDurationMs('durationMs') ??
        (durationSec == null ? null : Duration(seconds: durationSec));
    final metaParts = <String>[
      if (createdAt != null) _localDateText(createdAt),
      if (duration != null) messages.secondsLabel(duration.inSeconds),
    ];
    return HappyTimeVideoFile(
      id: id,
      title: reader.optionalString('title') ?? messages.fallbackVideoTitle,
      meta: metaParts.join(' · '),
      status: status,
      imageAsset: PetAssets.petSamoyed,
      duration: duration == null
          ? messages.emptyDurationLabel
          : messages.secondsLabel(duration.inSeconds),
      createdAt: createdAt?.toLocal(),
      // 封面只接受服务端下发的图片地址，避免把 MP4 当网络图片解码。
      imageUrl: _firstUri(
        reader.optionalHttpsUri('coverUrl'),
        reader.optionalHttpsUri('imageUrl'),
      ),
      videoUrl:
          reader.optionalString('videoUrl') ??
          reader.optionalString('playUrl') ??
          reader.optionalString('localPath'),
      durationMs: duration?.inMilliseconds ?? 0,
    );
  }

  /// 未知状态安全兜底为「生成中」，避免把未完成任务当成成品。
  HappyTimeVideoStatus _parseVideoStatus(String? raw) {
    final value = raw?.toUpperCase() ?? '';
    if (value.contains('COMPLETED') ||
        value.contains('DONE') ||
        value.contains('SUCCESS')) {
      return HappyTimeVideoStatus.completed;
    }
    return HappyTimeVideoStatus.generating;
  }

  String _localTimeText(DateTime utc) {
    final local = utc.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String _localDateParam(DateTime date) {
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  String _localDateText(DateTime utc) {
    final local = utc.toLocal();
    final now = DateTime.now();
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    if (sameDay) {
      final hh = local.hour.toString().padLeft(2, '0');
      final mm = local.minute.toString().padLeft(2, '0');
      return messages.todayTimeLabel('$hh:$mm');
    }
    return messages.monthDayLabel(local.month, local.day);
  }

  String? _firstUri(Uri? first, Uri? second, [Uri? third]) {
    for (final uri in <Uri?>[first, second, third]) {
      if (uri != null) return uri.toString();
    }
    return null;
  }
}

final class _HappyTimeJsonReader {
  const _HappyTimeJsonReader(this.source);

  final Map<String, Object?> source;

  String? optionalString(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! String) throw FormatException('$key must be a string.');
    return value.isEmpty ? null : value;
  }

  int? optionalInt(String key) {
    final value = source[key];
    if (value == null) return null;
    if (value is! int) throw FormatException('$key must be an integer.');
    return value;
  }

  DateTime? optionalUnixDateTime(String key) {
    final value = source[key];
    if (value == null || value == '') return null;
    if (value is! String) {
      throw FormatException('$key must be a Unix milliseconds string.');
    }
    final milliseconds = int.tryParse(value);
    if (milliseconds == null || milliseconds <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
  }

  Duration? optionalDurationMs(String key) {
    final value = source[key];
    if (value == null || value == 0) return null;
    if (value is! int && value is! String) {
      throw FormatException('$key must be milliseconds.');
    }
    final parsed = value is int ? value : int.tryParse(value as String);
    if (parsed == null || parsed <= 0) return null;
    return Duration(milliseconds: parsed);
  }

  Uri? optionalHttpsUri(String key) {
    final value = optionalString(key);
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  List<Map<String, Object?>> objectList(String key) {
    final value = source[key];
    if (value == null) return const <Map<String, Object?>>[];
    if (value is! List) throw FormatException('$key must be an array.');
    return value
        .map((item) {
          if (item is! Map) throw FormatException('$key must contain objects.');
          return item.map((key, value) => MapEntry('$key', value));
        })
        .toList(growable: false);
  }
}
