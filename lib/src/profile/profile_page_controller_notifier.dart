import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_registry.dart';
import '../app/providers/analytics_providers.dart';
import '../app/providers/app_providers.dart';
import '../app/providers/profile_providers.dart';
import '../auth/auth_models.dart';
import '../auth/auth_repository.dart';
import '../config/app_log.dart';
import '../data/pet_demo_data.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_models.dart';
import '../home/home_models.dart';
import '../home/home_repository.dart';
import '../network/api_transport_types.dart';
import '../pet_share/pet_share_repository.dart';
import '../theme/pet_tokens.dart';
import 'profile_membership_types.dart';
import 'profile_messages.dart';

enum ProfilePageSurface {
  main,
  addresses,
  addressEditor,
  security,
  password,
  deactivation,
  membership,
  ledger,
  topup,
  orders,
  orderDetail,
  pets,
  petDetail,
  help,
  about,
  userAgreement,
  privacyPolicy,

  /// 「我的」主页任务中心 / 邀请卡这几个**同级入口**的页内二级面。
  ///
  /// 它们原来各自 `petSlideRoute` 成整页路由（新页整块含背景盖上来）；改成页内
  /// surface 后，打开/返回统一走 `_ProfileSurfaceSwitcher` 的左右推入、页底不再各铺一层。
  taskCenter,
  assets,
  invite,
}

final class ProfilePageEntry {
  const ProfilePageEntry({
    this.homePets = const <HomePet>[],
    this.openMembership = false,
    this.openOrders = false,
    this.openOrderNo,
    this.openPets = false,
    this.openPetDetail = false,
    this.openTopup = false,
    this.openLedger = false,
    this.openHelp = false,
  });

  final List<HomePet> homePets;
  final bool openMembership;
  final bool openOrders;

  /// 外部入口直达订单详情时携带的商户订单号；为空表示不直达详情。
  final String? openOrderNo;
  final bool openPets;
  final bool openPetDetail;
  final bool openTopup;

  /// 直达「我的毛球」（毛球明细）二级表面。
  ///
  /// 用户口径 2026-11-23（逐字）：「毛球小屋右上角的我的毛球的点击路由要改一下，
  /// 统一进入到我的毛球的页面，现在是到了铲屎官中心的页面」——首页顶栏那枚余额胶囊
  /// 从「进铲屎官中心」改为「进我的毛球」，与「我的」页 / 福利中心那几处「我的毛球」
  /// 入口落到同一个表面。
  final bool openLedger;

  /// 直达「帮助与反馈」（与 [openTopup] 同一套直达口径）。
  ///
  /// 入口：云回看开通页常见问题（列表卡与二级问答页底部的「帮助与反馈」行）——
  /// 该页本来只存在于「我的」页的二级表面里，没有独立路由，故按既有直达开关打开。
  final bool openHelp;

  /// 本次打开是否**指定了目的地**（任一 `openXxx` 为真）。
  ///
  /// 为真时首屏 surface 只认这些开关，一次性文档（[openPets] 那类直达的另一半，
  /// 见 `profileInitialLegalDocumentProvider`）不参与判定——避免一次没被消费的
  /// 残留文档把「我的宠物」劫持成隐私协议页（2026-10-27 用户口径）。
  bool get hasExplicitEntry =>
      openMembership ||
      openOrders ||
      (openOrderNo?.trim().isNotEmpty ?? false) ||
      openPets ||
      openPetDetail ||
      openTopup ||
      openLedger ||
      openHelp;
}

const _unset = Object();

final class ProfilePageState {
  const ProfilePageState({
    this.surface = ProfilePageSurface.main,
    this.surfaceHistory = const <ProfilePageSurface>[],
    this.billingCycle = ProfileMembershipBillingCycle.month,
    this.selectedPlan = 'free',
    this.membershipPurchaseFlowActive = false,
    this.pointBalance,
    this.selectedTopupPoints = 500,
    this.nickname = '',
    this.maskedPhone = '',
    this.userProfile,
    this.profilePets = const <PetDemoProfile>[],
    this.homePetsById = const <String, HomePet>{},
    this.editingHomePet,
    this.editingPetSex,
    this.editingPetBirthMonth,
    this.editingPetWeightKg,
    this.editingPetBreed,
    this.editingPetSpecies,
    this.editingPetIdentityEdited = false,
    this.previewPetSequence = 0,
    this.deactivationAccepted = false,
    this.editingAddressId,
  });

  final ProfilePageSurface surface;
  final List<ProfilePageSurface> surfaceHistory;
  final ProfileMembershipBillingCycle billingCycle;
  final String selectedPlan;
  final bool membershipPurchaseFlowActive;
  final int? pointBalance;
  final int selectedTopupPoints;
  final String nickname;
  final String maskedPhone;
  final UserProfile? userProfile;
  final List<PetDemoProfile> profilePets;
  final Map<String, HomePet> homePetsById;
  final HomePet? editingHomePet;
  final PetSex? editingPetSex;
  final PetBirthMonth? editingPetBirthMonth;

  /// 详情页「体重」行的展示值（千克，`null` = 服务端档案未填写）。
  ///
  /// 2026-10-27 起体重是服务端字段（`pet.weight_kg`）：进入详情面时由 `HomePet.weightKg`
  /// 初始化，弹层确认时立即调用专用接口保存并回写共享状态；不再读写本机 SharedPreferences。
  final double? editingPetWeightKg;

  /// 详情页「品种」行当前展示的落库值（`pet.breed` 为空时由资料行兜底，见 `build()`）。
  final String? editingPetBreed;

  /// 用户在选择器里选中的**物种**（与 [editingPetBreed] 一起被写入的；`pet.species`
  /// 的编辑态副本，与 [editingPetSex] 同构）。
  final HomePetSpecies? editingPetSpecies;

  /// 用户是否在「物种与品种」选择器里**真的改过**身份。
  ///
  /// 保存时只有它为 `true` 才下发 `species` / `breed`：老路径（只改昵称 / 性别 /
  /// 生日）一个字节都不变，也不会把「客户端从展示数据推断出来的品种」写回服务端
  /// （见 `home_models.dart` 的 `HomePetUpdateRequest.breed`）。
  final bool editingPetIdentityEdited;

  final int previewPetSequence;
  final bool deactivationAccepted;
  final String? editingAddressId;

  ProfilePageState copyWith({
    ProfilePageSurface? surface,
    List<ProfilePageSurface>? surfaceHistory,
    ProfileMembershipBillingCycle? billingCycle,
    String? selectedPlan,
    bool? membershipPurchaseFlowActive,
    Object? pointBalance = _unset,
    int? selectedTopupPoints,
    String? nickname,
    String? maskedPhone,
    Object? userProfile = _unset,
    List<PetDemoProfile>? profilePets,
    Map<String, HomePet>? homePetsById,
    Object? editingHomePet = _unset,
    Object? editingPetSex = _unset,
    Object? editingPetBirthMonth = _unset,
    Object? editingPetWeightKg = _unset,
    Object? editingPetBreed = _unset,
    Object? editingPetSpecies = _unset,
    bool? editingPetIdentityEdited,
    int? previewPetSequence,
    bool? deactivationAccepted,
    Object? editingAddressId = _unset,
  }) {
    return ProfilePageState(
      surface: surface ?? this.surface,
      surfaceHistory: surfaceHistory == null
          ? this.surfaceHistory
          : List<ProfilePageSurface>.unmodifiable(surfaceHistory),
      billingCycle: billingCycle ?? this.billingCycle,
      selectedPlan: selectedPlan ?? this.selectedPlan,
      membershipPurchaseFlowActive:
          membershipPurchaseFlowActive ?? this.membershipPurchaseFlowActive,
      pointBalance: pointBalance == _unset
          ? this.pointBalance
          : pointBalance as int?,
      selectedTopupPoints: selectedTopupPoints ?? this.selectedTopupPoints,
      nickname: nickname ?? this.nickname,
      maskedPhone: maskedPhone ?? this.maskedPhone,
      userProfile: userProfile == _unset
          ? this.userProfile
          : userProfile as UserProfile?,
      profilePets: profilePets == null
          ? this.profilePets
          : List<PetDemoProfile>.unmodifiable(profilePets),
      homePetsById: homePetsById == null
          ? this.homePetsById
          : Map<String, HomePet>.unmodifiable(homePetsById),
      editingHomePet: editingHomePet == _unset
          ? this.editingHomePet
          : editingHomePet as HomePet?,
      editingPetSex: editingPetSex == _unset
          ? this.editingPetSex
          : editingPetSex as PetSex?,
      editingPetBirthMonth: editingPetBirthMonth == _unset
          ? this.editingPetBirthMonth
          : editingPetBirthMonth as PetBirthMonth?,
      editingPetWeightKg: editingPetWeightKg == _unset
          ? this.editingPetWeightKg
          : editingPetWeightKg as double?,
      editingPetBreed: editingPetBreed == _unset
          ? this.editingPetBreed
          : editingPetBreed as String?,
      editingPetSpecies: editingPetSpecies == _unset
          ? this.editingPetSpecies
          : editingPetSpecies as HomePetSpecies?,
      editingPetIdentityEdited:
          editingPetIdentityEdited ?? this.editingPetIdentityEdited,
      previewPetSequence: previewPetSequence ?? this.previewPetSequence,
      deactivationAccepted: deactivationAccepted ?? this.deactivationAccepted,
      editingAddressId: editingAddressId == _unset
          ? this.editingAddressId
          : editingAddressId as String?,
    );
  }
}

final class ProfilePageControllerNotifier extends Notifier<ProfilePageState> {
  ProfilePageControllerNotifier(this.entry);

  final ProfilePageEntry entry;

  @override
  ProfilePageState build() {
    final suppliedPets = ref.read(profilePetsProvider);
    final profile = ref.read(resolvedUserProfileProvider);
    final selectedPet = ref.read(profileSelectedPetProvider);
    final legalDocument = ref.read(profileInitialLegalDocumentProvider);
    final messages = ref.read(profileMessagesProvider);

    final profilePets = _initialProfilePets(
      entry: entry,
      suppliedPets: suppliedPets,
      profile: profile,
      selectedPet: selectedPet,
      messages: messages,
    );
    final homePetsById = <String, HomePet>{
      for (final pet in entry.homePets) pet.petId: pet,
    };

    // 首屏 surface 的**优先级**：显式入口（`openPets` / `openOrders` …）最高，
    // 一次性文档（首屏隐私弹窗、登录页「用户协议 · 隐私政策」链接）只在**没有显式
    // 入口**时生效。
    //
    // 2026-10-27 用户口径：「为什么在切换宠物的弹窗，点击左上角的我的宠物，进入的是
    // 隐私协议页面」——就是这里反了：`profileInitialLegalDocumentProvider` 里残留了
    // 上一次没被消费的 `privacyPolicy`，它抢在 `entry.openPets` 前面把首屏判成了隐私
    // 协议页。带参数打开本页是调用方**明确要求**去哪，不能被一次性状态劫持。
    final surface = switch (legalDocument) {
      _ when entry.openMembership => ProfilePageSurface.membership,
      _ when (entry.openOrderNo?.trim().isNotEmpty ?? false) =>
        ProfilePageSurface.orderDetail,
      _ when entry.openOrders => ProfilePageSurface.orders,
      _ when entry.openPets => ProfilePageSurface.pets,
      _ when entry.openPetDetail => ProfilePageSurface.petDetail,
      _ when entry.openTopup => ProfilePageSurface.topup,
      _ when entry.openLedger => ProfilePageSurface.ledger,
      _ when entry.openHelp => ProfilePageSurface.help,
      ProfileLegalDocument.userAgreement => ProfilePageSurface.userAgreement,
      ProfileLegalDocument.privacyPolicy => ProfilePageSurface.privacyPolicy,
      null => ProfilePageSurface.main,
    };

    HomePet? editingHomePet;
    PetSex? editingPetSex;
    PetBirthMonth? editingPetBirthMonth;
    String? editingPetBreed;
    HomePetSpecies? editingPetSpecies;
    if (surface == ProfilePageSurface.petDetail) {
      final found = _selectedDetailPet(
        homePetsById: homePetsById,
        profilePets: profilePets,
        preferredId: selectedPet?.petId,
      );
      if (found != null) {
        editingHomePet = found.$1;
        final breed = found.$1.breed?.trim();
        editingPetSex = found.$1.sex.isKnown ? found.$1.sex : null;
        editingPetBirthMonth = found.$1.birthDate == null
            ? null
            : PetBirthMonth.fromDateTime(found.$1.birthDate!);
        editingPetBreed = breed == null || breed.isEmpty
            ? (found.$2 == null ? null : _breedFromPetRow(found.$2!))
            : breed;
        // 物种的编辑态：选择器给当前项打勾时要用它（与建档页的 `petType` 同一口径，
        // 只是详情页从来没展示过物种，所以只进状态、不上屏）。未知物种留 null，
        // 选择器按「一个都没勾」处理。
        editingPetSpecies = found.$1.species == HomePetSpecies.unknown
            ? null
            : found.$1.species;
      }
    }

    return ProfilePageState(
      surface: editingHomePet == null && surface == ProfilePageSurface.petDetail
          ? ProfilePageSurface.main
          : surface,
      profilePets: List<PetDemoProfile>.unmodifiable(profilePets),
      homePetsById: Map<String, HomePet>.unmodifiable(homePetsById),
      nickname: profile?.displayName ?? '',
      maskedPhone: profile?.maskedPhone ?? '',
      userProfile: profile,
      editingHomePet: editingHomePet,
      editingPetSex: editingPetSex,
      editingPetBirthMonth: editingPetBirthMonth,
      editingPetBreed: editingPetBreed,
      editingPetSpecies: editingPetSpecies,
    );
  }

  List<PetDemoProfile> _initialProfilePets({
    required ProfilePageEntry entry,
    required List<PetDemoProfile>? suppliedPets,
    required UserProfile? profile,
    required PetDemoProfile? selectedPet,
    required ProfileMessageCatalog messages,
  }) {
    if (suppliedPets != null) {
      final uniquePets = <String, PetDemoProfile>{};
      for (final pet in suppliedPets) {
        uniquePets[pet.petId ?? pet.name] = pet;
      }
      return uniquePets.values.toList(growable: true);
    }

    if (entry.homePets.isNotEmpty) {
      return entry.homePets
          .map((pet) => _toProfilePet(pet, messages))
          .toList(growable: true);
    }

    if (profile?.petCount == 0) {
      return <PetDemoProfile>[];
    }

    return selectedPet == null
        ? <PetDemoProfile>[]
        : <PetDemoProfile>[selectedPet];
  }

  (HomePet, PetDemoProfile?)? _selectedDetailPet({
    required Map<String, HomePet> homePetsById,
    required List<PetDemoProfile> profilePets,
    required String? preferredId,
  }) {
    HomePet? pet;
    PetDemoProfile? profilePet;
    if (preferredId != null) {
      pet = homePetsById[preferredId];
      for (final candidate in profilePets) {
        if (candidate.petId == preferredId) {
          profilePet = candidate;
          break;
        }
      }
    }
    if (pet == null && homePetsById.isNotEmpty) {
      pet = homePetsById.values.first;
      profilePet = profilePets.isEmpty ? null : profilePets.first;
    }
    if (pet == null) return null;
    return (pet, profilePet);
  }

  String? _breedFromPetRow(PetDemoProfile pet) {
    final first = pet.meta.split('·').first.trim();
    if (first.isEmpty) return null;
    // 物种兜底名是**值**：中文 meta 给中文名，英文 meta 给英文名，两种都要能识别，
    // 否则英文界面下会把「Dog」当成品种写进 `petBreed` 落库（国际化边界）。
    const speciesFallbacks = {'狗', '狗狗', '猫', '猫咪', '宠物', 'Dog', 'Cat', 'Pet'};
    return speciesFallbacks.contains(first) ? null : first;
  }

  PetDemoProfile _toProfilePet(HomePet pet, ProfileMessageCatalog messages) {
    final breed = pet.breed?.trim();
    final age = pet.ageYears == null
        ? messages.ageUnknownLabel
        : messages.ageYearsLabel(pet.ageYears!);
    final fallbackImage = pet.species == HomePetSpecies.cat
        ? PetAssets.petCat
        : PetAssets.petSamoyed;
    final avatarUrl = pet.avatarUrl?.trim();
    return PetDemoProfile(
      petId: pet.petId,
      name: pet.name,
      meta:
          '${breed == null || breed.isEmpty ? _profileSpeciesName(pet.species, messages) : breed} · $age',
      image: fallbackImage,
      networkImageUrl: avatarUrl == null || avatarUrl.isEmpty
          ? null
          : avatarUrl,
      companionDays: 0,
      weight: 0,
      waterCount: 0,
      waterTotal: '0 ml',
      mealCount: 0,
      mealTotal: '0 g',
      activityMinutes: 0,
      sex: pet.sex,
      sharedByDisplayName: pet.sharedByDisplayName,
    );
  }

  String _profileSpeciesName(
    HomePetSpecies species,
    ProfileMessageCatalog messages,
  ) => switch (species) {
    HomePetSpecies.dog => messages.speciesDogLabel,
    HomePetSpecies.cat => messages.speciesCatLabel,
    HomePetSpecies.unknown => messages.speciesPetLabel,
  };

  void open(ProfilePageSurface surface) {
    if (state.surface == surface) return;
    _trackSurfaceChange(from: state.surface, to: surface);
    state = state.copyWith(
      surface: surface,
      surfaceHistory: List<ProfilePageSurface>.unmodifiable([
        ...state.surfaceHistory,
        state.surface,
      ]),
    );
  }

  bool back() {
    if (state.surface == ProfilePageSurface.main) return false;
    final history = state.surfaceHistory;
    final next = history.isEmpty
        ? ProfilePageSurface.main
        : history[history.length - 1];
    _trackSurfaceChange(from: state.surface, to: next);
    state = state.copyWith(
      surface: next,
      surfaceHistory: history.isEmpty
          ? const <ProfilePageSurface>[]
          : List<ProfilePageSurface>.unmodifiable(
              history.sublist(0, history.length - 1),
            ),
    );
    return true;
  }

  void resetToMain() {
    _trackSurfaceChange(from: state.surface, to: ProfilePageSurface.main);
    state = state.copyWith(
      surface: ProfilePageSurface.main,
      surfaceHistory: const <ProfilePageSurface>[],
    );
  }

  /// 「我的」页内二级面的页面曝光。
  ///
  /// 这些面不是路由（由 `_ProfileSurfaceSwitcher` 在同一个页面里推入），
  /// 路由级曝光收不到；在打开 / 返回时成对上报，停留时长按面内真实可见时间计。
  /// 主页 `me.center` 由路由 / Tab 级曝光负责，这里不重复。
  void _trackSurfaceChange({
    required ProfilePageSurface from,
    required ProfilePageSurface to,
  }) {
    final String? fromPageId = _surfacePageId(from);
    final String? toPageId = _surfacePageId(to);
    if (fromPageId == toPageId) return;
    if (fromPageId != null) {
      ref.read(analyticsClientProvider).pageLeave(fromPageId, leave: 'back');
    }
    if (toPageId != null) {
      ref.read(analyticsClientProvider).pageView(toPageId, entry: 'push');
    }
  }

  /// 「我的」二级面 → pageId；没有单独登记的面返回 null。
  String? _surfacePageId(ProfilePageSurface surface) => switch (surface) {
    ProfilePageSurface.orders ||
    ProfilePageSurface.orderDetail => AnalyticsPageId.orderList,
    ProfilePageSurface.membership => AnalyticsPageId.orderMember,
    ProfilePageSurface.pets => AnalyticsPageId.petArchive,
    ProfilePageSurface.taskCenter => AnalyticsPageId.taskCenter,
    ProfilePageSurface.invite => AnalyticsPageId.taskInvite,
    ProfilePageSurface.main ||
    ProfilePageSurface.addresses ||
    ProfilePageSurface.addressEditor ||
    ProfilePageSurface.security ||
    ProfilePageSurface.password ||
    ProfilePageSurface.deactivation ||
    ProfilePageSurface.ledger ||
    ProfilePageSurface.topup ||
    ProfilePageSurface.petDetail ||
    ProfilePageSurface.help ||
    ProfilePageSurface.about ||
    ProfilePageSurface.userAgreement ||
    ProfilePageSurface.privacyPolicy ||
    ProfilePageSurface.assets => null,
  };

  void applyUserProfile(UserProfile profile) {
    state = state.copyWith(
      userProfile: profile,
      nickname: profile.displayName,
      maskedPhone: profile.maskedPhone,
    );
  }

  void setBillingCycle(ProfileMembershipBillingCycle cycle) {
    state = state.copyWith(billingCycle: cycle);
  }

  void selectPlan(String planId) {
    state = state.copyWith(selectedPlan: planId);
  }

  void setMembershipPurchaseFlowActive(bool active) {
    state = state.copyWith(membershipPurchaseFlowActive: active);
  }

  void setPointBalance(int? balance) {
    state = state.copyWith(pointBalance: balance);
  }

  void setSelectedTopupPoints(int points) {
    state = state.copyWith(selectedTopupPoints: points);
  }

  void setDeactivationAccepted(bool accepted) {
    state = state.copyWith(deactivationAccepted: accepted);
  }

  void setEditingAddressId(String? id) {
    state = state.copyWith(editingAddressId: id);
  }

  void setEditingPetSex(PetSex? sex) {
    state = state.copyWith(editingPetSex: sex);
  }

  void setEditingPetBirthMonth(PetBirthMonth? month) {
    state = state.copyWith(editingPetBirthMonth: month);
  }

  /// 详情页「物种与品种」选择器选中一项：物种与品种**同时**写入（与建档页的回调
  /// 一致——目录里每一行本身就带物种），并置上「用户改过身份」的标记，保存时才会
  /// 下发这两个字段。
  void setEditingPetIdentity({
    required HomePetSpecies species,
    required String breed,
  }) {
    state = state.copyWith(
      editingPetBreed: breed,
      editingPetSpecies: species,
      editingPetIdentityEdited: true,
    );
  }

  void preparePetDetail({
    required HomePet pet,
    required PetSex? sex,
    required PetBirthMonth? birthMonth,
    required String? breed,
    required HomePetSpecies? species,
    double? weightKg,
  }) {
    state = state.copyWith(
      editingHomePet: pet,
      editingPetSex: sex,
      editingPetBirthMonth: birthMonth,
      editingPetWeightKg: weightKg,
      editingPetBreed: breed,
      editingPetSpecies: species,
      // 每次进入详情面都从服务端快照重新开始，不能把上一次的「改过」标记带过来。
      editingPetIdentityEdited: false,
    );
  }

  void upsertPreviewPet({
    required String name,
    required String breed,
    required PetSex sex,
  }) {
    final messages = ref.read(profileMessagesProvider);
    final pets = state.profilePets;
    final existingIndex = pets.indexWhere((pet) => pet.name == name);
    final existing = existingIndex < 0 ? null : pets[existingIndex];
    final pet = PetDemoProfile(
      petId: existing?.petId ?? 'profile-local-${state.previewPetSequence + 1}',
      name: name,
      meta: '$breed · ${messages.petAgeYoungLabel}',
      image: existing?.image ?? PetAssets.petSamoyed,
      networkImageUrl: existing?.networkImageUrl,
      companionDays: existing?.companionDays ?? 0,
      weight: existing?.weight ?? 0,
      waterCount: existing?.waterCount ?? 0,
      waterTotal: existing?.waterTotal ?? messages.noRecordsLabel,
      mealCount: existing?.mealCount ?? 0,
      mealTotal: existing?.mealTotal ?? messages.noRecordsLabel,
      activityMinutes: existing?.activityMinutes ?? 0,
      sex: sex,
      sharedByDisplayName: existing?.sharedByDisplayName,
    );
    final next = <PetDemoProfile>[...pets];
    if (existingIndex < 0) {
      next.add(pet);
    } else {
      next[existingIndex] = pet;
    }
    state = state.copyWith(
      profilePets: List<PetDemoProfile>.unmodifiable(next),
      previewPetSequence: state.previewPetSequence + 1,
    );
  }

  void replacePets({
    required List<HomePet> homePets,
    required List<PetDemoProfile> profilePets,
  }) {
    state = state.copyWith(
      homePetsById: Map<String, HomePet>.unmodifiable(<String, HomePet>{
        for (final pet in homePets) pet.petId: pet,
      }),
      profilePets: List<PetDemoProfile>.unmodifiable(profilePets),
    );
  }

  /// 体重保存成功后更新详情快照与宠物映射。
  ///
  /// 只改体重相关的两份状态，**不碰**正在编辑的昵称 / 性别 / 生日 / 身份标记：
  /// 体重弹层是「点确定即保存」的独立动作，不能顺带把档案表单里还没保存的改动提交、
  /// 也不能把用户的编辑态回滚成服务端快照。
  void applyPetWeight(HomePet pet) {
    state = state.copyWith(
      editingPetWeightKg: pet.weightKg,
      // 下次从列表再进这只宠物的详情时，`_preparePetDetail` 直接读这份映射。
      homePetsById: Map<String, HomePet>.unmodifiable({
        ...state.homePetsById,
        pet.petId: pet,
      }),
    );
  }

  void applyUpdatedPet(HomePet pet, PetDemoProfile profilePet) {
    final nextPets = <PetDemoProfile>[...state.profilePets];
    final index = nextPets.indexWhere(
      (candidate) => candidate.petId == pet.petId,
    );
    if (index >= 0) nextPets[index] = profilePet;
    final breed = pet.breed?.trim();
    state = state.copyWith(
      editingHomePet: pet,
      editingPetBreed: breed == null || breed.isEmpty
          ? state.editingPetBreed
          : breed,
      // 保存成功即回到「没改过身份」：服务端回包（或空回包时保留的本地值）就是
      // 当前真值。物种同理，服务端给了就用它的。
      editingPetSpecies: pet.species == HomePetSpecies.unknown
          ? state.editingPetSpecies
          : pet.species,
      editingPetIdentityEdited: false,
      homePetsById: Map<String, HomePet>.unmodifiable({
        ...state.homePetsById,
        pet.petId: pet,
      }),
      profilePets: List<PetDemoProfile>.unmodifiable(nextPets),
    );
  }
}

final profilePageStateProvider = NotifierProvider.autoDispose
    .family<ProfilePageControllerNotifier, ProfilePageState, ProfilePageEntry>(
      ProfilePageControllerNotifier.new,
    );

final class ProfilePageActionState {
  const ProfilePageActionState({
    this.petUpdateSubmitting = false,
    this.petDeleteSubmitting = false,
    this.feedbackSubmitting = false,
    this.accountActionInFlight = false,
  });

  final bool petUpdateSubmitting;

  /// 删除自有宠物的请求是否在飞：页面据此防重复提交（二次确认弹层也会锁住
  /// 取消 / 删除两枚按钮），一次只允许一个删除请求。
  final bool petDeleteSubmitting;

  final bool feedbackSubmitting;
  final bool accountActionInFlight;

  ProfilePageActionState copyWith({
    bool? petUpdateSubmitting,
    bool? petDeleteSubmitting,
    bool? feedbackSubmitting,
    bool? accountActionInFlight,
  }) {
    return ProfilePageActionState(
      petUpdateSubmitting: petUpdateSubmitting ?? this.petUpdateSubmitting,
      petDeleteSubmitting: petDeleteSubmitting ?? this.petDeleteSubmitting,
      feedbackSubmitting: feedbackSubmitting ?? this.feedbackSubmitting,
      accountActionInFlight:
          accountActionInFlight ?? this.accountActionInFlight,
    );
  }
}

final class ProfilePageActionControllerNotifier
    extends Notifier<ProfilePageActionState> {
  RequestCancellation? _accountActionCancellation;
  RequestCancellation? _accountProfileCancellation;
  RequestCancellation? _feedbackCancellation;
  RequestCancellation? _petListCancellation;
  RequestCancellation? _petRenewCancellation;
  RequestCancellation? _petUpdateCancellation;
  RequestCancellation? _petDeleteCancellation;
  RequestCancellation? _petLeaveShareCancellation;

  @override
  ProfilePageActionState build() {
    ref.onDispose(cancelAll);
    return const ProfilePageActionState();
  }

  void cancelAll() {
    _accountActionCancellation?.cancel();
    _accountActionCancellation = null;
    _accountProfileCancellation?.cancel();
    _accountProfileCancellation = null;
    _feedbackCancellation?.cancel();
    _feedbackCancellation = null;
    _petListCancellation?.cancel();
    _petListCancellation = null;
    _petRenewCancellation?.cancel();
    _petRenewCancellation = null;
    _petUpdateCancellation?.cancel();
    _petUpdateCancellation = null;
    _petDeleteCancellation?.cancel();
    _petDeleteCancellation = null;
    _petLeaveShareCancellation?.cancel();
    _petLeaveShareCancellation = null;
  }

  void cancelPetUpdate() {
    _petUpdateCancellation?.cancel();
    _petUpdateCancellation = null;
    state = state.copyWith(petUpdateSubmitting: false);
  }

  void setPetUpdateSubmitting(bool submitting) {
    state = state.copyWith(petUpdateSubmitting: submitting);
  }

  Future<UserProfileResult?> loadAccountProfile(
    AuthRepository repository,
  ) async {
    _accountProfileCancellation?.cancel();
    final cancellation = RequestCancellation();
    _accountProfileCancellation = cancellation;
    final result = await repository.getUserProfile(cancellation: cancellation);
    if (cancellation.isCancelled ||
        !identical(_accountProfileCancellation, cancellation)) {
      return null;
    }
    _accountProfileCancellation = null;
    return result;
  }

  Future<HomeResult<List<HomePet>>?> loadProfilePets(
    HomeRepository repository,
  ) async {
    _petListCancellation?.cancel();
    final cancellation = RequestCancellation();
    _petListCancellation = cancellation;
    final result = await repository.getPets(cancellation: cancellation);
    if (cancellation.isCancelled ||
        !identical(_petListCancellation, cancellation)) {
      return null;
    }
    _petListCancellation = null;
    return result;
  }

  /// 头像签名续签专用取数：与 [loadProfilePets] **分开取消槽位**。
  ///
  /// 续签是后台静默行为（见 `ProfilePage._renewPetAvatars`），绝不能把用户可见的
  /// 宠物列表加载（建档/扫码分享后刷新）取消掉；反过来续签自己被打断也无所谓。
  Future<HomeResult<List<HomePet>>?> renewPetList(
    HomeRepository repository,
  ) async {
    _petRenewCancellation?.cancel();
    final cancellation = RequestCancellation();
    _petRenewCancellation = cancellation;
    final result = await repository.getPets(cancellation: cancellation);
    if (cancellation.isCancelled ||
        !identical(_petRenewCancellation, cancellation)) {
      return null;
    }
    _petRenewCancellation = null;
    return result;
  }

  /// 提交宠物资料。 [species] / [breed] 只在用户在品种选择器里**改过身份**时才非空
  /// （页面按 `editingPetIdentityEdited` 取值），其余情况请求体与老路径逐字一致。
  Future<HomeResult<HomePet>?> savePetDetail({
    required HomePet pet,
    required String name,
    required PetSex sex,
    required PetBirthMonth birthMonth,
    HomePetSpecies? species,
    String? breed,
    required HomeRepository repository,
  }) async {
    if (state.petUpdateSubmitting) return null;
    _petUpdateCancellation?.cancel();
    final cancellation = RequestCancellation();
    _petUpdateCancellation = cancellation;
    state = state.copyWith(petUpdateSubmitting: true);
    final result = await repository.updatePet(
      pet: pet,
      name: name,
      sex: sex,
      birthDate: birthMonth.firstDayUtc,
      species: species,
      breed: breed,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled ||
        !identical(_petUpdateCancellation, cancellation)) {
      return null;
    }
    _petUpdateCancellation = null;
    state = state.copyWith(petUpdateSubmitting: false);
    return result;
  }

  /// 删除一只**自有**宠物（服务端 `POST …/pets/{petId}/delete`）。
  ///
  /// 与 [savePetDetail] 同一套取消 / 在途语义：
  /// * 请求在飞时再次调用直接返回 `null`（页面也应禁用入口）；
  /// * 被新请求顶掉或页面销毁时返回 `null`，调用方按「什么都没发生」处理；
  /// * 失败原样交给页面，不在仓库 / 控制器吞掉。
  ///
  /// **不做乐观删除**：只有接口成功后才由页面调用
  /// `HomeControllerNotifier.removeDeletedPet` 更新本地列表；`404 USER_PET_NOT_FOUND`
  /// 属于「已删除 / 非所有者」，由页面按已删除收口，不在这里改语义。
  Future<HomeResult<void>?> deletePet({
    required String petId,
    required PetDeletionRepository repository,
  }) async {
    final id = petId.trim();
    if (id.isEmpty || state.petDeleteSubmitting) return null;
    _petDeleteCancellation?.cancel();
    final cancellation = RequestCancellation();
    _petDeleteCancellation = cancellation;
    state = state.copyWith(petDeleteSubmitting: true);
    final result = await repository.deletePet(
      petId: id,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled ||
        !identical(_petDeleteCancellation, cancellation)) {
      return null;
    }
    _petDeleteCancellation = null;
    state = state.copyWith(petDeleteSubmitting: false);
    return result;
  }

  /// 退出宠物分享（「我的宠物」里被分享卡片右侧的删除按钮）。
  ///
  /// 只发一次写请求，**不做乐观删除**：列表的权威来源是服务端返回的可见宠物集合
  /// （`HomeRepository.getPets`），成功之后由页面重拉一次把这只宠物从列表里去掉；
  /// 先删本地再等失败回滚，会在失败瞬间让用户看到「删了又回来」的闪烁。
  ///
  /// 失败原样返回给页面提示，不在这里吞掉；被新请求顶掉或页面已销毁时返回 null，
  /// 由页面按「什么都没发生」处理（与同文件其它动作同一口径）。
  Future<PetShareActionResult?> leaveSharedPet({
    required String petId,
    required PetShareRepository repository,
  }) async {
    _petLeaveShareCancellation?.cancel();
    final cancellation = RequestCancellation();
    _petLeaveShareCancellation = cancellation;
    final result = await repository.leaveSharedPet(
      petId: petId,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled ||
        !identical(_petLeaveShareCancellation, cancellation)) {
      return null;
    }
    _petLeaveShareCancellation = null;
    return result;
  }

  Future<FeedbackSubmissionResult?> submitFeedback(
    AuthRepository repository,
    String content,
  ) async {
    if (state.feedbackSubmitting) return null;
    _feedbackCancellation?.cancel();
    final cancellation = RequestCancellation();
    _feedbackCancellation = cancellation;
    state = state.copyWith(feedbackSubmitting: true);
    final result = await repository.submitFeedback(
      content,
      cancellation: cancellation,
    );
    if (cancellation.isCancelled ||
        !identical(_feedbackCancellation, cancellation)) {
      return null;
    }
    _feedbackCancellation = null;
    state = state.copyWith(feedbackSubmitting: false);
    return result;
  }

  Future<AuthActionResult?> endAccountSession({
    required bool deactivate,
    required AuthRepository repository,
    Future<void> Function()? afterSucceeded,
  }) async {
    if (state.accountActionInFlight) return null;
    _accountActionCancellation?.cancel();
    final cancellation = RequestCancellation();
    _accountActionCancellation = cancellation;
    state = state.copyWith(accountActionInFlight: true);
    final result = deactivate
        ? await repository.deactivateAccount(cancellation: cancellation)
        : await repository.logout(cancellation: cancellation);
    if (cancellation.isCancelled ||
        !identical(_accountActionCancellation, cancellation)) {
      return null;
    }
    // 成功后的本地收尾（注销清账号数据）仍在「提交中」窗口内执行：界面保持
    // loading、不允许重复点击；回调自身已做超时与异常兜底，不会把失败抛回来。
    if (result is AuthActionSucceeded && afterSucceeded != null) {
      try {
        await afterSucceeded();
      } on Object catch (error) {
        appLog('Account session post-success task failed: $error');
      }
    }
    _accountActionCancellation = null;
    state = state.copyWith(accountActionInFlight: false);
    return result;
  }
}

final profilePageActionStateProvider =
    NotifierProvider.autoDispose<
      ProfilePageActionControllerNotifier,
      ProfilePageActionState
    >(ProfilePageActionControllerNotifier.new);
