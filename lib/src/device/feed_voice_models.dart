// 出粮语音领域模型：每台设备只有一个当前语音，支持替换，不支持多语音列表。
//
// 服务端契约：`GET/POST /furball_home/devices/items/{license}/feed_voice`
// `POST .../feed_voice/clear`、`POST .../feed_voice/sync`。
// URL 是 COS 2 小时签名地址，同一音频每次签发都不同；客户端只把 URL 当下载/试听地址，
// 语音身份用 voiceId + format + duration + size + createdAt，不能把 URL 当缓存键。

/// 出粮语音设备支持/同步状态。
enum FeedVoiceSupportReason {
  supported,
  featureDisabled,
  licenseNotWhitelisted,
  deviceTypeMismatch,
  capabilityNotReported,
  capabilityMissing,
  unbound,
  ownerOnly,
  unknown,
}

FeedVoiceSupportReason feedVoiceSupportReasonFromApi(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'SUPPORTED':
      return FeedVoiceSupportReason.supported;
    case 'FEATURE_DISABLED':
      return FeedVoiceSupportReason.featureDisabled;
    case 'LICENSE_NOT_WHITELISTED':
      return FeedVoiceSupportReason.licenseNotWhitelisted;
    case 'DEVICE_TYPE_MISMATCH':
      return FeedVoiceSupportReason.deviceTypeMismatch;
    case 'CAPABILITY_NOT_REPORTED':
      return FeedVoiceSupportReason.capabilityNotReported;
    case 'CAPABILITY_MISSING':
      return FeedVoiceSupportReason.capabilityMissing;
    case 'UNBOUND':
      return FeedVoiceSupportReason.unbound;
    case 'OWNER_ONLY':
      return FeedVoiceSupportReason.ownerOnly;
    default:
      return FeedVoiceSupportReason.unknown;
  }
}

/// 设备下发状态；新 SDK 只回受理，不回报下载完成。
enum FeedVoiceSyncStatus { notConfigured, pending, sent, failed, unsupported }

FeedVoiceSyncStatus feedVoiceSyncStatusFromApi(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'NOT_CONFIGURED':
      return FeedVoiceSyncStatus.notConfigured;
    case 'SENT':
    case 'SYNCED':
      return FeedVoiceSyncStatus.sent;
    case 'FAILED':
      return FeedVoiceSyncStatus.failed;
    case 'UNSUPPORTED':
      return FeedVoiceSyncStatus.unsupported;
    default:
      return FeedVoiceSyncStatus.pending;
  }
}

/// 当前语音。
final class FeedVoiceInfo {
  const FeedVoiceInfo({
    required this.voiceId,
    required this.format,
    required this.durationMs,
    required this.sizeBytes,
    required this.previewUrl,
    required this.previewUrlExpiresAt,
    required this.createdAt,
  });

  final String voiceId;
  final String format;
  final int durationMs;
  final int sizeBytes;
  final String previewUrl;
  final DateTime? previewUrlExpiresAt;
  final DateTime? createdAt;

  bool get isPlayable =>
      voiceId.isNotEmpty &&
      (format == 'WAV' || format == 'WAV_PCM_16K_MONO') &&
      durationMs > 0 &&
      sizeBytes > 0;

  Duration get duration => Duration(milliseconds: durationMs);
}

/// 配置同步状态。
final class FeedVoiceSyncState {
  const FeedVoiceSyncState({
    required this.status,
    required this.configVersion,
    required this.lastSyncedAt,
    required this.lastError,
  });

  final FeedVoiceSyncStatus status;
  final int configVersion;
  final DateTime? lastSyncedAt;
  final String lastError;
}

/// 输入/输出限制。
final class FeedVoiceLimits {
  const FeedVoiceLimits({
    required this.minDurationMs,
    required this.maxDurationMs,
    required this.maxSizeBytes,
    required this.formats,
    required this.maxInputBytes,
    required this.inputFormats,
    required this.transcodeEnabled,
  });

  final int minDurationMs;
  final int maxDurationMs;
  final int maxSizeBytes;
  final List<String> formats;
  final int maxInputBytes;
  final List<String> inputFormats;
  final bool transcodeEnabled;

  Duration get minDuration => Duration(milliseconds: minDurationMs);
  Duration get maxDuration => Duration(milliseconds: maxDurationMs);
}

/// `GET/POST .../feed_voice` 的统一响应。
final class FeedVoiceStatus {
  const FeedVoiceStatus({
    required this.license,
    required this.supported,
    required this.supportReason,
    required this.canEdit,
    required this.enabled,
    required this.voice,
    required this.sync,
    required this.limits,
  });

  final String license;
  final bool supported;
  final FeedVoiceSupportReason supportReason;
  final bool canEdit;
  final bool enabled;
  final FeedVoiceInfo? voice;
  final FeedVoiceSyncState sync;
  final FeedVoiceLimits limits;

  bool get hasVoice => voice != null && voice!.isPlayable;
  bool get isSynced => sync.status == FeedVoiceSyncStatus.sent;
  bool get isPending => sync.status == FeedVoiceSyncStatus.pending;
}

/// 上传结果。
enum FeedVoiceSaveOutcome {
  saved,
  unsupported,
  invalid,
  tooLarge,
  busy,
  failed,
}
