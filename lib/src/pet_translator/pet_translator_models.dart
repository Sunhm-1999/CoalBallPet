/// 宠物翻译（2026-11-27）的页面状态与会话模型。
///
/// 2026-11-30 起录音与翻译结果都走真实链路：宠物叫声由 `PetChatRecorder` 产出
/// m4a（AAC LC / 44.1kHz / 单声道 / 96kbps），结束时先调 `/pet/v1/isolate` 再调
/// `/pet/v1/translate`。本文件只保留页面枚举、会话内容与声音库演示素材，不保存任何
/// mock 翻译结果。
///
/// **2026-11-30 二次调整**：用户要求去掉「录制人声」功能，翻译页只保留宠物录音
/// 链路；人声相关的模式枚举、可用性枚举、转写 / 匹配模型与内容类型一并删除。
library;

import 'pet_translator_translate_models.dart';

/// 宠物物种。聊天页的语言 tab 与声音库只保留猫 / 狗。
enum PetTranslatorSpecies { dog, cat }

extension PetTranslatorSpeciesX on PetTranslatorSpecies {
  bool get isCat => this == PetTranslatorSpecies.cat;

  /// 稳定 key：用于声音库筛选与调试，不写进用户可见文案。
  String get key => this == PetTranslatorSpecies.cat ? 'cat' : 'dog';
}

/// 页内两个一级视图。
enum PetTranslatorTab { chat, sounds }

/// 翻译流程的阶段。`idle` 时会话只展示历史。
///
/// 2026-11-30 起录音 / 识别 / 结果都在同一条会话里就地发生，不再有独立的
/// `result` 覆盖页：成功的结果直接追加到会话历史，随后回到 `idle`。
///
/// * `recording`：正在录这一段，会话末尾显示「录制中」气泡。
/// * `analyzing`：录音已结束，宠物翻译请求进行中；此时用户仍可返回。
/// * `failed`：录音 / 宠物翻译失败（可重录）。
enum PetTranslatorStage { idle, recording, analyzing, failed }

/// 会话里的一条 turn：**本机原声 + 翻译结果**。
///
/// 录音文件由页面保留在本次会话里供回放；翻译失败 / 取消 / 离开页面时由页面
/// 删除对应的临时文件，不让文件无声堆积。
final class PetTranslatorTurn {
  const PetTranslatorTurn({
    required this.id,
    required this.species,
    required this.result,
    required this.audioPath,
    required this.durationSeconds,
  });

  /// 页内自增 id：播放器 id 与 widget key 都用它，不随列表下标漂移。
  final int id;

  /// 这条 turn 属于哪个物种 tab（录音开始那一刻的物种，不随之后切 tab 漂移）。
  final PetTranslatorSpecies species;

  final TranslateResult result;

  /// 本机录音路径；空串表示文件已不可用，气泡降级成纯文本。
  final String audioPath;

  /// 这段录音的时长（按页面计时，四舍五入到秒，至少 1 秒）。
  final int durationSeconds;

  /// 原声的播放器 / widget key。
  String get audioId => 'pet-translator-turn-$id';

  /// 是否有可回放的宠物原声。
  bool get hasAudio => audioPath.isNotEmpty;
}

/// 声音库里的固定情绪入口；标签按语言 / 物种从文案目录取。
///
/// 前 12 个是需求方第一张图（狗狗声音 01-12），后 12 个是第二张图
/// （狗狗声音 13-24）；猫猫当前仍使用前 12 个入口。
enum PetTranslatorSoundMood {
  likeYou,
  hello,
  potty,
  lonely,
  loveYou,
  hungry,
  clingy,
  baby,
  cuddle,
  spoiled,
  cozy,
  yawn,
  playWithMe,
  helpMe,
  playTogether,
  hugMe,
  comfort,
  wantOutside,
  unwell,
  angry,
  happy,
  missYou,
  sleepTight,
  apologize,
}

/// 声音库的一张卡：固定图片 + 固定情绪标签 + 可播音频。
final class PetTranslatorGalleryItem {
  const PetTranslatorGalleryItem({
    required this.id,
    required this.species,
    required this.mood,
    required this.durationSeconds,
    required this.imageAsset,
    required this.audioAsset,
  });

  final String id;
  final PetTranslatorSpecies species;
  final PetTranslatorSoundMood mood;

  /// 卡片左下角展示的时长（来自需求方截图，声音片段本身是演示素材）。
  final int durationSeconds;
  final String imageAsset;
  final String audioAsset;
}
