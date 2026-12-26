import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/knowledge_qa_providers.dart';
import 'knowledge_qa_models.dart';
import 'knowledge_qa_repository.dart';

/// 问答配置（引导问题 + 免费额度 + 单价 + 钱包快照）。
///
/// 首页入口卡片与问答页共享同一份配置；每次提问完成后通过
/// [applyAskResult] 原地更新配额与钱包，避免重复拉取。
final class KnowledgeQaConfigNotifier extends AsyncNotifier<KnowledgeQaConfig> {
  KnowledgeQaRepository get _repository =>
      ref.watch(knowledgeQaRepositoryProvider) ??
      ref.watch(previewKnowledgeQaRepositoryProvider);

  @override
  Future<KnowledgeQaConfig> build() async {
    // 引导问题按首页当前选中的宠物下发：换宠物时本 provider 会重新构建并自动重拉一次
    // 配置（`knowledgeQaSelectedPetIdProvider` 只产出字符串，首页刷新但宠物没换时不会
    // 触发重拉）。重建期间 Riverpod 会保留上一次的值，页面 `.value` 不会闪空、额度文案
    // 也不会消失。
    final petId = ref.watch(knowledgeQaSelectedPetIdProvider);
    final repository = _repository;
    // 只有正式仓库实现了「按宠物拉配置」；演示 / 直连代理仓库不实现，回落普通配置即可。
    // 用模式匹配绑定能力类型：`is` 判断不会把「无关接口」提升成新类型，绑定才会。
    final result = switch (repository) {
      final KnowledgeQaPetScopedConfigSource scoped =>
        await scoped.fetchConfigForPet(petId: petId),
      _ => await repository.fetchConfig(),
    };
    return switch (result) {
      KnowledgeQaSucceeded<KnowledgeQaConfig>(:final value) => value,
      KnowledgeQaFailed<KnowledgeQaConfig>(:final failure) => throw failure,
    };
  }

  /// 问答完成后同步服务端返回的最新配额与钱包。
  ///
  /// 配置首次加载失败（如启动时后端暂不可用）时 [state] 是 AsyncError，
  /// 无法原地更新；此时提问成功恰好证明服务端已恢复，直接重新拉取配置，
  /// 让首页「问问」红点按真实免费额度恢复显示。
  void applyAskResult({
    required int chargedPoints,
    required int balance,
    required int totalUsed,
    required int totalRemaining,
  }) {
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    state = AsyncData(
      current.copyWithQuotaWallet(
        quota: KnowledgeQaQuota(
          totalLimit: current.quota.totalLimit,
          used: totalUsed,
          remaining: totalRemaining,
        ),
        wallet: KnowledgeQaWallet(balance: balance),
      ),
    );
  }
}
