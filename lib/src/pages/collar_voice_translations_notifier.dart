// 项圈「宠物在说话」的译文状态 / 本地缓存控制器。
//
// 用户 2026-12-01 口径：「如果翻译过了，就要把宠物翻译过的文案一直显示在语音
// 下面，不要让用户每次进入后都重新翻译一遍。」
//
// 分工：
// * 成功译文落 `device/voice_translation_store.dart`（按账号 + eventId）；进入页面
//   先读回来，直接画在语音气泡下面，不再发请求；
// * 翻译中 / 没结果只活在本 provider 生命周期内，不落盘——「无法识别翻译」是一个
//   结论而不是可缓存的译文，不能当成结果长期展示；
// * 同一条同时只有一个在飞请求；页面销毁时统一取消，迟到响应丢弃。
//
// provider 是 autoDispose：离开页面即释放内存态，下次进入重新从本地缓存读；
// 在飞的请求随 dispose 取消，不会把状态写回已销毁的页面。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/device_ui_providers.dart';
import '../app/providers/pet_translator_providers.dart';
import '../app/providers/session_providers.dart';
import '../device/voice_event_models.dart';
import '../device/voice_translation_store.dart';
import '../network/api_transport_types.dart';
import '../pet_translator/pet_translator_models.dart';
import '../pet_translator/pet_translator_repository.dart';

/// 单条译文的展示阶段。
enum VoiceTranslationPhase { loading, ready, failed }

/// 翻译失败原因：UI 据此选文案，不把服务端机器码抛给用户。
enum VoiceTranslationFailure { empty, network, other }

/// 一条声音的译文状态：翻译中 / 成功正文 / 失败提示。
final class VoiceTranslationEntry {
  const VoiceTranslationEntry.loading()
    : phase = VoiceTranslationPhase.loading,
      text = '',
      failure = null;

  const VoiceTranslationEntry.ready(this.text)
    : phase = VoiceTranslationPhase.ready,
      failure = null;

  const VoiceTranslationEntry.failed(this.failure)
    : phase = VoiceTranslationPhase.failed,
      text = '';

  final VoiceTranslationPhase phase;

  /// 成功时的译文正文；进行中 / 失败时为空串。
  final String text;

  /// 失败原因；成功 / 进行中为 null。
  final VoiceTranslationFailure? failure;
}

/// 译文缓存的加载阶段（只用于「进入页面读一次」的调度）。
enum VoiceTranslationsPhase { idle, loading, ready }

/// 「宠物在说话」页的译文状态。
final class VoiceTranslationsState {
  const VoiceTranslationsState({
    this.phase = VoiceTranslationsPhase.idle,
    this.entries = const <String, VoiceTranslationEntry>{},
  });

  static const VoiceTranslationsState initial = VoiceTranslationsState();

  final VoiceTranslationsPhase phase;

  /// eventId → 显示状态；成功译文来自本地缓存，其余只活在本 provider 里。
  final Map<String, VoiceTranslationEntry> entries;

  VoiceTranslationEntry? entryFor(String eventId) => entries[eventId];
}

/// 本地译文存储（`shared_preferences`）。
final voiceTranslationStoreProvider = Provider<VoiceTranslationStore>(
  (ref) => VoiceTranslationStore(ref.watch(sharedPreferencesProvider)),
);

final class VoiceTranslationsNotifier extends Notifier<VoiceTranslationsState> {
  /// 已落盘的译文记录（含本次新翻译成功的），落盘时整份覆盖写。
  final Map<String, VoiceTranslationRecord> _records =
      <String, VoiceTranslationRecord>{};

  /// 正在飞的翻译请求（eventId → 取消句柄）；dispose 时统一取消。
  final Map<String, RequestCancellation> _requests =
      <String, RequestCancellation>{};

  Future<void>? _loadTask;
  Future<void> _persistTask = Future<void>.value();
  bool _loaded = false;
  bool _disposed = false;
  String? _accountKey;

  @override
  VoiceTranslationsState build() {
    // 与声音列表控制器同口径：provider 重建时清掉上一生命周期的标记，并让在飞
    // 请求作废。
    _disposed = false;
    _loaded = false;
    _loadTask = null;
    _persistTask = Future<void>.value();
    _accountKey = null;
    _records.clear();
    for (final cancellation in _requests.values) {
      cancellation.cancel();
    }
    _requests.clear();
    ref.onDispose(() {
      _disposed = true;
      for (final cancellation in _requests.values) {
        cancellation.cancel();
      }
      _requests.clear();
    });
    return VoiceTranslationsState.initial;
  }

  /// 进入页面读一次本地译文；重复调用复用同一次读取。
  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loadTask ??= _load();
  }

  Future<void> _load() async {
    final accountKey = _resolveAccountKey();
    _accountKey = accountKey;
    state = VoiceTranslationsState(
      phase: VoiceTranslationsPhase.loading,
      entries: state.entries,
    );
    final stored = await ref
        .read(voiceTranslationStoreProvider)
        .load(accountKey);
    if (_disposed) return;
    _records.addAll(stored);
    final entries = <String, VoiceTranslationEntry>{...state.entries};
    for (final record in stored.values) {
      // 用户可能在缓存读完前就长按翻译了：内存里已有的状态优先，不被旧缓存覆盖。
      entries.putIfAbsent(
        record.eventId,
        () => VoiceTranslationEntry.ready(record.text),
      );
    }
    _loaded = true;
    state = VoiceTranslationsState(
      phase: VoiceTranslationsPhase.ready,
      entries: Map<String, VoiceTranslationEntry>.unmodifiable(entries),
    );
  }

  /// 翻译一条项圈原声。
  ///
  /// 已翻译成功 / 正在翻译时直接返回（不重复请求）；没结果的条目不缓存、也不在
  /// UI 上留重试入口（用户口径：一律只显示「无法识别翻译」）。
  /// 成功正文写入本地缓存，下一次进入页面直接从 [_load] 读回来展示。
  Future<void> translate({
    required VoiceEvent event,
    required String petId,
    required PetTranslatorSpecies species,
  }) async {
    final eventId = event.eventId.trim();
    if (eventId.isEmpty) return;
    await load();
    if (_disposed) return;
    final current = state.entryFor(eventId);
    if (current != null && current.phase != VoiceTranslationPhase.failed) {
      return;
    }
    if (_requests.containsKey(eventId)) return;

    final cancellation = RequestCancellation();
    _requests[eventId] = cancellation;
    _setEntry(eventId, const VoiceTranslationEntry.loading());

    PetTranslatorTranslationOutcome outcome;
    try {
      outcome = await ref
          .read(petTranslatorRepositoryProvider)
          .translateRemote(
            audioUrl: event.audioUrl,
            species: species,
            cancellation: cancellation,
          );
    } catch (error, stackTrace) {
      // Repository 已归一化网络 / 解析失败；这里只兜底不可预期异常，
      // 保证长按动作一定落到一个可展示的状态。
      outcome = PetTranslatorTranslationFailed(
        PetTranslatorFailure(
          kind: PetTranslatorFailureKind.server,
          cause: error,
          stackTrace: stackTrace,
        ),
      );
    }

    // 页面已销毁 / 请求已被取消：忽略迟到响应。
    if (!identical(_requests[eventId], cancellation)) return;
    _requests.remove(eventId);
    if (_disposed) return;

    switch (outcome) {
      case PetTranslatorTranslationSucceeded(:final result):
        final text = result.text.trim();
        if (result.rejected || text.isEmpty) {
          _setEntry(
            eventId,
            const VoiceTranslationEntry.failed(VoiceTranslationFailure.empty),
          );
          return;
        }
        _setEntry(eventId, VoiceTranslationEntry.ready(text));
        _records[eventId] = VoiceTranslationRecord(
          eventId: eventId,
          petId: petId.trim(),
          text: text,
          translatedAtMs: DateTime.now().millisecondsSinceEpoch,
        );
        _persist();
      case PetTranslatorTranslationFailed(:final failure):
        // 主动取消（返回 / dispose）不展示错误态。
        if (failure.kind == PetTranslatorFailureKind.cancelled) {
          _removeEntry(eventId);
          return;
        }
        _setEntry(
          eventId,
          VoiceTranslationEntry.failed(switch (failure.kind) {
            PetTranslatorFailureKind.timeout ||
            PetTranslatorFailureKind.network => VoiceTranslationFailure.network,
            _ => VoiceTranslationFailure.other,
          }),
        );
    }
  }

  /// 当前账号（11 位裸号；未登录为空串，由 store 归到 anonymous）。
  String _resolveAccountKey() => (ref.read(accountPhoneProvider) ?? '').trim();

  void _setEntry(String eventId, VoiceTranslationEntry entry) {
    final entries = <String, VoiceTranslationEntry>{
      ...state.entries,
      eventId: entry,
    };
    state = VoiceTranslationsState(
      phase: state.phase,
      entries: Map<String, VoiceTranslationEntry>.unmodifiable(entries),
    );
  }

  void _removeEntry(String eventId) {
    if (!state.entries.containsKey(eventId)) return;
    final entries = <String, VoiceTranslationEntry>{...state.entries}
      ..remove(eventId);
    state = VoiceTranslationsState(
      phase: state.phase,
      entries: Map<String, VoiceTranslationEntry>.unmodifiable(entries),
    );
  }

  /// 整份覆盖写入本地缓存；按调用顺序串行落盘，避免并发翻译时旧快照覆盖新快照。
  void _persist() {
    final store = ref.read(voiceTranslationStoreProvider);
    final accountKey = _accountKey ?? _resolveAccountKey();
    final records = _records.values.toList(growable: false);
    _persistTask = _persistTask.then((_) => store.save(accountKey, records));
  }
}

/// 「宠物在说话」页的译文状态（进入页面读一次本地缓存，长按翻译写回）。
final voiceTranslationsProvider =
    NotifierProvider.autoDispose<
      VoiceTranslationsNotifier,
      VoiceTranslationsState
    >(VoiceTranslationsNotifier.new);
