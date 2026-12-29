import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ark_chat/ark_chat_api.dart';
import '../../home/home_controller_notifier.dart';
import '../../home/home_models.dart';
import '../../knowledge_qa/ark_knowledge_qa_repository.dart';
import '../../knowledge_qa/knowledge_qa_api.dart';
import '../../knowledge_qa/knowledge_qa_config_notifier.dart';
import '../../knowledge_qa/knowledge_qa_controller_notifier.dart';
import '../../knowledge_qa/knowledge_qa_guided_questions_notifier.dart';
import '../../knowledge_qa/knowledge_qa_messages.dart';
import '../../knowledge_qa/knowledge_qa_models.dart';
import '../../knowledge_qa/knowledge_qa_repository.dart';
import '../../knowledge_qa/knowledge_qa_sessions_notifier.dart';
import '../../network/api_client.dart';
import 'app_providers.dart';
import 'infrastructure_providers.dart';
import 'navigation_providers.dart';

/// 知识问答数据源。
///
/// 默认 null：首页入口隐藏（避免影响未装配场景的既有页面与测试）。
/// `main.dart` 在当前后端未就绪阶段装配 [previewKnowledgeQaRepositoryProvider]
/// 提供 mock 全链路；后端接口上线后切换
/// [productionKnowledgeQaRepositoryProvider]。
final knowledgeQaRepositoryProvider = Provider<KnowledgeQaRepository?>(
  (ref) => null,
);

/// Preview（mock）数据源：单例缓存，App 生命周期内会话与余额连续。
///
/// 演示问答文案跟随 App 语言（`appConfigProvider.language`）。
final previewKnowledgeQaRepositoryProvider = Provider<KnowledgeQaRepository>(
  (ref) => PreviewKnowledgeQaRepository(
    language: ref.watch(appConfigProvider).language,
  ),
);

/// 生产数据源装配。
///
/// 默认走正式 `service_gateway`；仅 debug/profile 显式配置本地 Ark Chat 代理时
/// 才切换为直连代理数据源，release 始终保留正式计费与配额链路。
final productionKnowledgeQaRepositoryProvider = Provider<KnowledgeQaRepository>(
  (ref) {
    final config = ref.watch(appConfigProvider);
    final localBaseUrl = config.arkChatLocalBaseUrl;
    if (!kReleaseMode && localBaseUrl != null) {
      return ArkKnowledgeQaRepository(
        ArkChatApi(
          ApiClient(
            localBaseUrl,
            ref.watch(apiTransportProvider),
            config.requestTimeout,
          ),
          model: config.arkChatModel,
          localAccessToken: config.arkChatLocalAccessToken,
          timeout: config.arkChatTimeout,
        ),
        language: config.language,
      );
    }
    return RemoteKnowledgeQaRepository(
      KnowledgeQaApi(ref.watch(authenticatedApiClientProvider)),
    );
  },
);

final knowledgeQaMessagesProvider = Provider<KnowledgeQaMessageCatalog>(
  (ref) => KnowledgeQaMessageCatalog(ref.watch(appConfigProvider).language),
);

/// 当前宠物档案摘要（用于问答个性化措辞；生产链路服务端按 petId 补全）。
///
/// 取的是 [knowledgeQaSelectedPetProvider] —— 与问答页 AI 头像、引导问题用的是同一只，
/// 否则会出现「问题是柯基的、回答上下文是另一只猫的」这种错配。
final knowledgeQaPetContextProvider = Provider<KnowledgeQaPetContext?>((ref) {
  final pet = ref.watch(knowledgeQaSelectedPetProvider);
  if (pet == null) return null;
  return KnowledgeQaPetContext(
    petId: pet.petId,
    name: pet.name,
    species: pet.species,
    breed: pet.breed,
    sex: pet.sex,
    ageYears: pet.ageYears,
  );
});

/// 问答页认的「当前宠物」：首页宠物卡里选中的那一只。
///
/// 为什么不直接取宠物列表第一只：多宠家庭切换宠物后，首页选中 B、列表里第一只仍是 A，
/// 按列表取会把「大家都在问」的问题和回答上下文都绑到 A 身上。首页快照为空时
/// （冷启动直连问答页、历史入口）才回落到第一只自有宠物，与改造前口径一致。
final knowledgeQaSelectedPetProvider = Provider<HomePet?>((ref) {
  final selected = ref.watch(
    homePageStateProvider.select((state) => state.snapshot?.pet),
  );
  if (selected != null) return selected;
  final pets = ref.watch(homePetsProvider);
  if (pets.isNotEmpty) {
    return pets.firstWhere(
      (pet) => pet.relationship == HomePetRelationship.owner,
      orElse: () => pets.first,
    );
  }
  // 2026-10-30 用户口径：「那你应该头像就显示那个选中的宠物呀，现在是宠物的爪印图标」
  // ——冷启动直接进问答页 / 历史问答时，首页快照与列表都还没装配，前两级都拿不到宠物，
  // 头像于是退化成爪印圆标。这里再用 splash 预取的宠物列表兜底一次
  // （首页 `initialize` 会 `take()` 清空，本 provider 只 peek、不消费）。
  final preloaded = ref.watch(homePreloadedPetsProvider);
  if (preloaded == null || preloaded.isEmpty) return null;
  return preloaded.firstWhere(
    (pet) => pet.relationship == HomePetRelationship.owner,
    orElse: () => preloaded.first,
  );
});

/// 当前宠物的 **id**，专门给「按宠物拉数据」的 provider 当依赖。
///
/// 只 watch 字符串而不是 [HomePet] 对象：[HomePet] 没有重写 `==`，首页每次刷新都会
/// 产生新实例，直接 watch 对象会让问答配置跟着每次首页刷新重发一次请求。
/// `Provider` 默认按 `!=` 判断变化，同一个 id 字符串不会触发下游重建。
final knowledgeQaSelectedPetIdProvider = Provider<String?>((ref) {
  final petId = ref.watch(
    homePageStateProvider.select((state) => state.snapshot?.pet.petId),
  );
  if (petId != null && petId.isNotEmpty) return petId;
  final fallback = ref.watch(knowledgeQaSelectedPetProvider)?.petId;
  return fallback == null || fallback.isEmpty ? null : fallback;
});

final knowledgeQaConfigProvider =
    AsyncNotifierProvider<KnowledgeQaConfigNotifier, KnowledgeQaConfig>(
      KnowledgeQaConfigNotifier.new,
    );

final knowledgeQaGuidedQuestionsProvider =
    NotifierProvider<
      KnowledgeQaGuidedQuestionsNotifier,
      KnowledgeQaGuidedQuestionsState
    >(KnowledgeQaGuidedQuestionsNotifier.new);

final knowledgeQaControllerProvider =
    NotifierProvider<KnowledgeQaControllerNotifier, KnowledgeQaState>(
      KnowledgeQaControllerNotifier.new,
    );

final knowledgeQaSessionsProvider =
    NotifierProvider<KnowledgeQaSessionsNotifier, KnowledgeQaSessionsState>(
      KnowledgeQaSessionsNotifier.new,
    );
