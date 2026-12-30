import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_age_stage_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_sex.dart';
import '../first_use/first_use_messages.dart';
import '../first_use/first_use_models.dart';
import '../first_use/first_use_repository.dart';
import '../home/pet_age_stage.dart';
import '../network/api_transport_types.dart';
import '../widgets/pet_name_field.dart';
import 'new_user_pet_creation_types.dart';

typedef PetCreationFlowArgs = ({
  FirstUseRepository repository,
  FirstUseMessageCatalog messages,
  DateTime Function()? now,
  bool reduceMotion,
});

final class PetCreationFlowState {
  const PetCreationFlowState({
    required this.petBirthMonth,
    this.stage = PetCreationStage.type,
    this.pickerMode,
    this.photoChosen = false,
    this.capturedPhoto,
    this.photoSource,
    this.avatarObjectKey,
    this.photoSourceOpen = false,
    this.avatarUploading = false,
    this.petType = '',
    this.petBreed = '',
    this.petAgeChoice,
    this.petAgeMonths,
    this.petSex,
    this.petWeightKg,
    this.draftName = '',
    this.formError,
    this.submitState = PetCreationSubmitState.idle,
    this.noticeSequence = 0,
    this.notice,
    this.savedPet,
    this.savedSequence = 0,
  });

  static const Object _unset = Object();

  final PetBirthMonth petBirthMonth;
  final PetCreationStage stage;
  final PetCreationPickerMode? pickerMode;
  final bool photoChosen;
  final Uint8List? capturedPhoto;
  final PetCreationPhotoSource? photoSource;
  final String? avatarObjectKey;
  final bool photoSourceOpen;
  final bool avatarUploading;
  final String petType;
  final String petBreed;

  /// 添加爱宠首屏选中的月龄方式；`null` = 还没选。
  ///
  /// `forgotten` 是明确选了「忘记了」；`custom` 的实际月数在 [petAgeMonths]，
  /// 不能只看 [petAgeMonths] 是否为 null 来判断有没有选过。
  final PetAgeChoice? petAgeChoice;

  /// 选中的月数：快速选项为 3 / 6，手填为输入值，`forgotten` 没有月数。
  final int? petAgeMonths;
  final PetSex? petSex;

  /// 用户在选择弹层里选的体重（千克，`null` = 还没选 / 不填）。
  ///
  /// 用户口径 2026-10-23：创建宠物档案页新增「体重」一行，点击底部弹出上下滑动的
  /// 体重弹层。2026-10-27 起体重是服务端字段（`pet.weight_kg` / 建档请求 `weightKg`）：
  /// [startExperience] 时随建档一次提交，服务端在响应 `HomePet.weightKg` 里回显，
  /// 不再写本机。
  final double? petWeightKg;

  /// 档案页点「保存」后落下的草稿昵称。
  ///
  /// 庆祝页开始创建时只按这份草稿提交；资料改了必须重新回档案页点保存，
  /// 避免页面里输入到一半的昵称被悄悄带进请求。
  final String draftName;
  final String? formError;
  final PetCreationSubmitState submitState;
  final int noticeSequence;
  final String? notice;
  final FirstUsePet? savedPet;
  final int savedSequence;

  /// 是否已经选过一个可用于继续填写的月龄。
  ///
  /// 「忘记了」也是有效选择；手填只有大于 0 才有效，避免输入过程中的 `0`
  /// 被误认为是已选年龄。
  bool get hasPetAge => petAgeSelectionIsValid(petAgeChoice, petAgeMonths);

  PetCreationFlowState copyWith({
    PetCreationStage? stage,
    Object? pickerMode = _unset,
    bool? photoChosen,
    Object? capturedPhoto = _unset,
    Object? photoSource = _unset,
    Object? avatarObjectKey = _unset,
    bool? photoSourceOpen,
    bool? avatarUploading,
    String? petType,
    PetBirthMonth? petBirthMonth,
    String? petBreed,
    Object? petAgeChoice = _unset,
    Object? petAgeMonths = _unset,
    PetSex? petSex,
    double? petWeightKg,
    String? draftName,
    Object? formError = _unset,
    PetCreationSubmitState? submitState,
    int? noticeSequence,
    String? notice,
    FirstUsePet? savedPet,
    int? savedSequence,
  }) {
    return PetCreationFlowState(
      stage: stage ?? this.stage,
      pickerMode: identical(pickerMode, _unset)
          ? this.pickerMode
          : pickerMode as PetCreationPickerMode?,
      photoChosen: photoChosen ?? this.photoChosen,
      capturedPhoto: identical(capturedPhoto, _unset)
          ? this.capturedPhoto
          : capturedPhoto as Uint8List?,
      photoSource: identical(photoSource, _unset)
          ? this.photoSource
          : photoSource as PetCreationPhotoSource?,
      avatarObjectKey: identical(avatarObjectKey, _unset)
          ? this.avatarObjectKey
          : avatarObjectKey as String?,
      photoSourceOpen: photoSourceOpen ?? this.photoSourceOpen,
      avatarUploading: avatarUploading ?? this.avatarUploading,
      petType: petType ?? this.petType,
      petBirthMonth: petBirthMonth ?? this.petBirthMonth,
      petBreed: petBreed ?? this.petBreed,
      petAgeChoice: identical(petAgeChoice, _unset)
          ? this.petAgeChoice
          : petAgeChoice as PetAgeChoice?,
      petAgeMonths: identical(petAgeMonths, _unset)
          ? this.petAgeMonths
          : petAgeMonths as int?,
      petSex: petSex ?? this.petSex,
      petWeightKg: petWeightKg ?? this.petWeightKg,
      draftName: draftName ?? this.draftName,
      formError: identical(formError, _unset)
          ? this.formError
          : formError as String?,
      submitState: submitState ?? this.submitState,
      noticeSequence: noticeSequence ?? this.noticeSequence,
      notice: notice ?? this.notice,
      savedPet: savedPet ?? this.savedPet,
      savedSequence: savedSequence ?? this.savedSequence,
    );
  }
}

final class PetCreationFlowControllerNotifier
    extends Notifier<PetCreationFlowState> {
  PetCreationFlowControllerNotifier(this.args);

  final PetCreationFlowArgs args;

  RequestCancellation? _requestCancellation;
  RequestCancellation? _avatarUploadCancellation;
  int _avatarUploadGeneration = 0;
  int _requestGeneration = 0;
  bool _disposed = false;
  final SecureUuidV7Generator _idempotencyKeyGenerator =
      SecureUuidV7Generator();

  /// 最近一次「开始体验」使用的草稿指纹与幂等键。
  ///
  /// 同一份草稿失败重试必须复用同一把键；草稿的请求内容只要有一项变了就换新键，
  /// 避免服务端把两次不同的建档当成同一次请求。
  String? _createFingerprint;
  String? _createIdempotencyKey;

  DateTime get _now => args.now?.call() ?? DateTime.now();

  @override
  PetCreationFlowState build() {
    ref.onDispose(() {
      _disposed = true;
      _requestGeneration += 1;
      _avatarUploadGeneration += 1;
      _requestCancellation?.cancel();
      _avatarUploadCancellation?.cancel();
    });
    return PetCreationFlowState(petBirthMonth: defaultPetBirthMonth(_now));
  }

  Future<void> save(String name) async {
    if (state.avatarUploading) {
      final message = args.messages.petAvatarUploadingHint;
      state = state.copyWith(
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    final messages = args.messages;
    final trimmedName = name.trim();
    final missing = <String>[
      if (trimmedName.isEmpty) messages.requiredPetName,
      if (state.petType.isEmpty) messages.requiredPetType,
      if (state.petBreed.isEmpty) messages.requiredPetBreed,
      if (state.petSex == null) messages.requiredPetGender,
    ];
    if (missing.isNotEmpty) {
      final missingSexOnly =
          missing.length == 1 && missing.single == messages.requiredPetGender;
      final message = missingSexOnly
          ? messages.selectGenderPrompt
          : messages.completeFieldsPrompt(missing);
      state = state.copyWith(
        formError: message,
        noticeSequence: missingSexOnly
            ? state.noticeSequence + 1
            : state.noticeSequence,
        notice: missingSexOnly ? message : state.notice,
      );
      return;
    }
    // 昵称超长（> 12 字）：输入框不截断，所以这里必须自己拦——提示重填，不建档。
    if (petNameTooLong(trimmedName)) {
      final message = messages.petNameTooLong;
      state = state.copyWith(
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    // 昵称命中内容安全词库：审核实测项（国家领导人姓名等），提示重填、不建档。
    // 与服务端审核是两道独立防线，客户端这一道只负责让用户当场改、不白跑请求。
    if (petNameContainsSensitive(trimmedName)) {
      final message = messages.petNameSensitive;
      state = state.copyWith(
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    // 档案页的「保存」只校验并产出草稿；真正的创建调用留到庆祝页点
    // 「开始体验」时由 [startExperience] 发出，返回改资料不会重复建宠。
    state = state.copyWith(
      stage: PetCreationStage.celebrating,
      draftName: trimmedName,
      submitState: PetCreationSubmitState.idle,
      formError: null,
    );
  }

  /// 添加爱宠首屏点「完成」：直接创建一份可继续完善的宠物档案。
  ///
  /// 只提交首屏已有的姓名、物种与月龄；品种、性别、生日、体重、头像留给
  /// 欢迎吊牌上的「继续完善」。成功后的 `savedPet` 会由流程页收尾并退出。
  Future<void> createPetFromType(String name) async {
    if (state.submitState == PetCreationSubmitState.submitting ||
        state.submitState == PetCreationSubmitState.success) {
      return;
    }
    final trimmedName = name.trim();
    final messages = args.messages;
    if (state.petType.isEmpty) {
      final message = messages.petTypeSelectRequired;
      state = state.copyWith(
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    if (trimmedName.isEmpty) {
      final message = messages.completeFieldsPrompt(<String>[
        messages.requiredPetName,
      ]);
      state = state.copyWith(
        formError: message,
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    if (!state.hasPetAge) {
      final message = messages.petAgeSelectRequired;
      state = state.copyWith(
        formError: message,
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    if (petNameTooLong(trimmedName)) {
      final message = messages.petNameTooLong;
      state = state.copyWith(
        formError: message,
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    if (petNameContainsSensitive(trimmedName)) {
      final message = messages.petNameSensitive;
      state = state.copyWith(
        formError: message,
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    final ageMonths = state.petAgeChoice == PetAgeChoice.forgotten
        ? null
        : state.petAgeMonths;
    final ageStage = switch (ageMonths) {
      null => null,
      < 12 => PetAgeStage.young,
      _ => PetAgeStage.adult,
    };
    final fingerprint = <Object?>[
      trimmedName,
      state.petType,
      state.petAgeChoice,
      ageMonths,
    ].join('|');
    if (_createFingerprint != fingerprint) {
      _createFingerprint = fingerprint;
      _createIdempotencyKey = _idempotencyKeyGenerator.generate();
    }
    final idempotencyKey = _createIdempotencyKey!;
    _requestCancellation?.cancel();
    final cancellation = RequestCancellation();
    _requestCancellation = cancellation;
    final generation = ++_requestGeneration;
    state = state.copyWith(
      submitState: PetCreationSubmitState.submitting,
      draftName: trimmedName,
      formError: null,
    );
    final result = await args.repository.createQuickPet(
      name: trimmedName,
      species: state.petType == '猫咪' ? PetSpecies.cat : PetSpecies.dog,
      ageMonths: ageMonths,
      ageStage: ageStage,
      idempotencyKey: idempotencyKey,
      cancellation: cancellation,
    );
    if (_disposed || generation != _requestGeneration) return;
    _requestCancellation = null;
    switch (result) {
      case FirstUseActionSucceeded(:final pet):
        if (ageStage != null) {
          await _rememberAgeStage(pet.petId, pet.ageStage ?? ageStage);
        }
        if (_disposed || generation != _requestGeneration) return;
        state = state.copyWith(
          submitState: PetCreationSubmitState.success,
          savedPet: pet,
          savedSequence: state.savedSequence + 1,
          draftName: trimmedName,
          formError: null,
        );
      case FirstUseActionFailed(:final failure):
        if (failure.kind == FirstUseFailureKind.cancelled) {
          state = state.copyWith(submitState: PetCreationSubmitState.idle);
          return;
        }
        final message = messages.present(failure);
        state = state.copyWith(
          submitState: PetCreationSubmitState.failure,
          formError: message,
          noticeSequence: state.noticeSequence + 1,
          notice: message,
        );
    }
  }

  /// 品种页点「下一步」：品种必选，空选留在原页提示。
  void continueFromBreed() {
    if (state.petBreed.isEmpty) {
      final message = args.messages.petBreedSelectRequired;
      state = state.copyWith(
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    state = state.copyWith(
      stage: PetCreationStage.profile,
      submitState: PetCreationSubmitState.idle,
      formError: null,
    );
  }

  void backToType() {
    state = state.copyWith(stage: PetCreationStage.type, formError: null);
  }

  void backToBreed() {
    state = state.copyWith(stage: PetCreationStage.breed, formError: null);
  }

  void backToProfileFromCelebration() {
    if (state.submitState == PetCreationSubmitState.submitting ||
        state.submitState == PetCreationSubmitState.success) {
      return;
    }
    state = state.copyWith(
      stage: PetCreationStage.profile,
      submitState: PetCreationSubmitState.idle,
      formError: null,
    );
  }

  /// 庆祝页点「开始体验」时才真正调用建档接口。
  ///
  /// 提交中 / 已成功都直接拒绝重入；失败后保留当前草稿与同一把幂等键，点重试
  /// 会继续用这份键，只有草稿内容变了才换新键。
  Future<void> startExperience() async {
    if (state.stage != PetCreationStage.celebrating) return;
    if (state.submitState == PetCreationSubmitState.submitting ||
        state.submitState == PetCreationSubmitState.success) {
      return;
    }
    final draft = state;
    final messages = args.messages;
    final draftName = draft.draftName.trim();
    if (draftName.isEmpty) {
      state = state.copyWith(
        submitState: PetCreationSubmitState.failure,
        formError: messages.requiredPetName,
      );
      return;
    }
    const ageStage = PetAgeStage.adult;
    final fingerprint = <Object?>[
      draftName,
      draft.petType,
      draft.petBreed,
      draft.petBirthMonth.requestDate,
      draft.petSex?.wireValue,
      draft.avatarObjectKey,
      draft.petWeightKg,
      ageStage.wireValue,
    ].join('|');
    if (_createFingerprint != fingerprint) {
      _createFingerprint = fingerprint;
      _createIdempotencyKey = _idempotencyKeyGenerator.generate();
    }
    final idempotencyKey = _createIdempotencyKey!;
    _requestCancellation?.cancel();
    final cancellation = RequestCancellation();
    _requestCancellation = cancellation;
    final generation = ++_requestGeneration;
    state = state.copyWith(
      submitState: PetCreationSubmitState.submitting,
      formError: null,
    );
    final result = await args.repository.createPetWithAgeStage(
      name: draftName,
      species: draft.petType == '猫咪' ? PetSpecies.cat : PetSpecies.dog,
      birthMonth: draft.petBirthMonth,
      sex: draft.petSex,
      breed: draft.petBreed,
      avatarObjectKey: draft.avatarObjectKey,
      // 体重（2026-10-27 起是服务端字段）：没选就传 null，服务端保持"未填写"；
      // 选了就随建档一次写入 pet.weight_kg，不再像以前那样建档成功后写本机。
      weightKg: draft.petWeightKg,
      // 没有照片识别后，完整建档固定按成年档写入；极速建档仍按所选月龄推导。
      // 服务端已回带 ageStage，随建档一次写入，保存后不再按出生日期重推。
      ageStage: ageStage,
      idempotencyKey: idempotencyKey,
      cancellation: cancellation,
    );
    if (_disposed || generation != _requestGeneration) return;
    _requestCancellation = null;
    switch (result) {
      case FirstUseActionSucceeded(:final pet):
        // 年龄阶段先写本机兜底：服务端 `pet` 档案上还没有这个字段（契约标「服务端待
        // 实现」），不记的话保存后只能按出生日期重推，建档页的幼年形象到了宠物卡上
        // 会变成成年（用户口径 2026-12-02：「保存时是什么素材，之后就是什么素材」）。
        // 服务端字段落地后以服务端回带的 `ageStage` 为准，本机值只补空。
        await _rememberAgeStage(pet.petId, pet.ageStage);
        if (_disposed || generation != _requestGeneration) return;
        // 体重已随建档请求写入服务端；建档响应里的 pet 由首页重新拉取宠物列表刷新。
        state = state.copyWith(
          submitState: PetCreationSubmitState.success,
          savedPet: pet,
          savedSequence: state.savedSequence + 1,
          formError: null,
        );
      case FirstUseActionFailed(:final failure):
        if (failure.kind == FirstUseFailureKind.cancelled) {
          state = state.copyWith(submitState: PetCreationSubmitState.idle);
          return;
        }
        state = state.copyWith(
          submitState: PetCreationSubmitState.failure,
          formError: args.messages.present(failure),
        );
    }
  }

  /// 把这次建档用的年龄阶段记到本机（过渡期兜底，见 `home/pet_age_stage_store.dart`）。
  Future<void> _rememberAgeStage(String petId, PetAgeStage? saved) async {
    if (_disposed) return;
    final stage = saved ?? PetAgeStage.adult;
    final store = ref.read(petAgeStageStoreProvider);
    await store.write(petId, stage);
  }

  void close() {
    _requestCancellation?.cancel();
    _requestGeneration += 1;
    _avatarUploadGeneration += 1;
    _avatarUploadCancellation?.cancel();
    _avatarUploadCancellation = null;
  }

  void closePhotoSource() {
    state = state.copyWith(photoSourceOpen: false);
  }

  void selectPhoto() {
    state = state.copyWith(photoChosen: true, photoSourceOpen: false);
  }

  /// 档案页头像位拍 / 选的普通头像：只上传照片，不改动物种与品种。
  ///
  /// 上传成功前保留原来那张头像与对象键，失败时用户不会得到一张「界面上有图、
  /// 创建时却没有头像」的假状态。
  Future<void> uploadAvatarPhoto(Uint8List photo) async {
    _avatarUploadCancellation?.cancel();
    final cancellation = RequestCancellation();
    _avatarUploadCancellation = cancellation;
    final generation = ++_avatarUploadGeneration;
    state = state.copyWith(avatarUploading: true, formError: null);
    final result = await args.repository.uploadPetPhoto(
      photoData: photo,
      cancellation: cancellation,
    );
    if (_disposed || generation != _avatarUploadGeneration) return;
    _avatarUploadCancellation = null;
    switch (result) {
      case FirstUsePetPhotoUploadSucceeded(:final objectKey):
        state = state.copyWith(
          capturedPhoto: photo,
          photoChosen: true,
          avatarObjectKey: objectKey,
          avatarUploading: false,
          formError: null,
        );
      case FirstUsePetPhotoUploadFailed(:final failure):
        if (failure.kind == FirstUseFailureKind.cancelled) {
          state = state.copyWith(avatarUploading: false);
          return;
        }
        final message = args.messages.present(failure);
        state = state.copyWith(
          avatarUploading: false,
          formError: message,
          noticeSequence: state.noticeSequence + 1,
          notice: message,
        );
    }
  }

  void setPetType(String value) {
    if (value == state.petType) return;
    // 换物种后，上一种物种的品种、头像与在途头像上传都不能再落到新档案上。
    _avatarUploadGeneration += 1;
    _avatarUploadCancellation?.cancel();
    _avatarUploadCancellation = null;
    state = state.copyWith(
      petType: value,
      petBreed: '',
      avatarObjectKey: null,
      capturedPhoto: null,
      photoSource: null,
      photoChosen: false,
      avatarUploading: false,
      pickerMode: null,
      photoSourceOpen: false,
      formError: null,
    );
  }

  /// 记下添加爱宠首屏的月龄选择。
  ///
  /// 快速选项直接落到 3 / 6 个月；`forgotten` 表示明确不知道年龄；手填由页面
  /// 传入解析后的月数（含输入过程中的 0，页面会据此禁用「完成」并提示重填）。
  /// 传 `null` 清空选择。
  void setPetAge(PetAgeChoice? choice, {int? months}) {
    if (choice == PetAgeChoice.custom && (months == null || months < 0)) {
      return;
    }
    final resolvedMonths = switch (choice) {
      PetAgeChoice.threeMonths => 3,
      PetAgeChoice.sixMonths => 6,
      PetAgeChoice.custom => months,
      PetAgeChoice.forgotten || null => null,
    };
    state = state.copyWith(
      petAgeChoice: choice,
      petAgeMonths: resolvedMonths,
      formError: null,
    );
  }

  void setPetSex(PetSex value) {
    state = state.copyWith(petSex: value, formError: null);
  }

  void chooseAge() {
    state = state.copyWith(pickerMode: PetCreationPickerMode.age);
  }

  void closePicker() {
    state = state.copyWith(pickerMode: null);
  }

  void selectAge(PetBirthMonth value) {
    state = state.copyWith(petBirthMonth: value, pickerMode: null);
  }

  /// 打开「体重」选择弹层（底部上下滑动的滚轮，用户口径 2026-10-23）。
  void chooseWeight() {
    state = state.copyWith(pickerMode: PetCreationPickerMode.weight);
  }

  /// 选中一个体重（千克）：记进页面状态，[save] 时随建档请求的 `weightKg` 一起提交。
  void selectWeight(double kilograms) {
    state = state.copyWith(petWeightKg: kilograms, pickerMode: null);
  }

  void selectBreedFromCatalog({
    required PetBreedSpecies species,
    required String breed,
  }) {
    // 品种选择器里**只有成年条目**（年龄档条目不进选项，见 `PetBreedPickerPage._visibleOptions`），
    // 所以选完品种**不动**年龄阶段 —— 那是用户自己选的（或识别建议），品种不该覆盖它
    // （用户口径 2026-11-02：年龄是独立维度）。
    state = state.copyWith(
      petType: species.label,
      petBreed: breed,
      pickerMode: null,
      formError: null,
    );
  }
}

final petCreationFlowStateProvider = NotifierProvider.autoDispose
    .family<
      PetCreationFlowControllerNotifier,
      PetCreationFlowState,
      (Object, PetCreationFlowArgs)
    >((key) => PetCreationFlowControllerNotifier(key.$2));
