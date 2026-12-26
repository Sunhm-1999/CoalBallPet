import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/pet_age_stage_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../data/pet_hair_color.dart';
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
    this.manualBreedPick = false,
    this.petAgeStage,
    this.petHairColorCode,
    this.petHairColor,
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

  /// 用户是否在「选择品种」页**手动选过**物种 / 品种（走 `PetBreedPickerPage`）。
  ///
  /// 识别结果与手动选择要分开对待：识别建议是按**当时那只宠物**给的，用户一旦手改成
  /// 别的品种就不再对应——所以手动选过之后立绘改为「按注册表解析」（有专属素材用专属，
  /// 没有落通用狗 / 猫），并且品种目录里那一支线上素材也不再顶替内置注册表。
  final bool manualBreedPick;

  /// 识别建议的**年龄阶段**（照片体态阶段的中文文案 `年幼` / `成年`，见
  /// [PetPhotoRecognition.ageStage]）：只用于展示与立绘年龄档。2026-12-02 起建档请求
  /// 会把它映射成 `PET_AGE_STAGE_YOUNG` / `PET_AGE_STAGE_ADULT` 下发；服务端未落库时
  /// 仍由本机 `PetAgeStageStore` 兜底记一份。更新接口暂不接受它。
  ///
  /// `无法判断`（这次没判断出年龄）在预填时就归一成 `null`：它**不是一个档位**；
  /// 档案页按用户口径 2026-12-02 默认显示并播放**成年**那一档，不再让用户手改。
  final String? petAgeStage;

  /// 识别建议的**毛色机器码**（定长字符串，**前导零有含义**，见
  /// [PetPhotoRecognition.hairColorCode]）：只用于查本地化展示文案（选色块 / 埋点同理），
  /// **不落库**、也不允许数值化。
  ///
  /// `99`（无法判断）在预填时就归一成 `null`：这次没识别出毛色，**不能当成一个颜色选项**
  /// （见 `data/pet_hair_color.dart` 的 [petHairColorIsUnspecified]）。
  final String? petHairColorCode;

  /// 识别建议的**毛色展示文案**（后端解析好的中文文案，见 [PetPhotoRecognition.hairColor]）：
  /// 同样只用于表单预填与展示，**不落库**。缺失时为 `null`；`99` 同样归一成 `null`。
  ///
  /// **不要**在这里重新拼装 / 重排 4 位双色的中文——拼装规则由后端维护。
  ///
  /// ⚠ 用户**手动改过**物种 / 品种后这两个毛色字段都会被清空（[selectBreedFromCatalog] /
  /// [setPetType]）：那条建议只对应**识别到的那只**宠物，品种一换就不成立了；档案页
  /// 「毛色」行此时改为**从当前品种派生**（`PetBreedOption.hairColor`，用户口径
  /// 2026-10-19），不在这里缓存第二份会漂移的副本。
  final String? petHairColor;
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
    bool? manualBreedPick,
    Object? petAgeStage = _unset,
    Object? petHairColorCode = _unset,
    Object? petHairColor = _unset,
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
      manualBreedPick: manualBreedPick ?? this.manualBreedPick,
      petAgeStage: identical(petAgeStage, _unset)
          ? this.petAgeStage
          : petAgeStage as String?,
      petHairColorCode: identical(petHairColorCode, _unset)
          ? this.petHairColorCode
          : petHairColorCode as String?,
      petHairColor: identical(petHairColor, _unset)
          ? this.petHairColor
          : petHairColor as String?,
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
  RequestCancellation? _recognitionCancellation;
  RequestCancellation? _avatarUploadCancellation;
  int _recognitionGeneration = 0;
  int _avatarUploadGeneration = 0;
  // 组2 已停用（home_idle_generation）：生成任务的防过期计数器随链路一并停用。
  // int _homeIdleGeneration = 0;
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

  /// 从品种页进入相机前的状态快照：取消 / 从相机返回时恢复已选的品种与
  /// 之前那次识别建议，避免重拍没确认就把旧资料清掉。
  PetCreationFlowState? _cameraEntrySnapshot;

  DateTime get _now => args.now?.call() ?? DateTime.now();

  @override
  PetCreationFlowState build() {
    ref.onDispose(() {
      _disposed = true;
      _requestGeneration += 1;
      _recognitionGeneration += 1;
      _avatarUploadGeneration += 1;
      _requestCancellation?.cancel();
      _recognitionCancellation?.cancel();
      _avatarUploadCancellation?.cancel();
    });
    return PetCreationFlowState(petBirthMonth: defaultPetBirthMonth(_now));
  }

  void capturePhoto(Uint8List photo) {
    state = state.copyWith(
      capturedPhoto: photo,
      photoSource: PetCreationPhotoSource.camera,
      stage: PetCreationStage.cameraConfirm,
      // 换了一张照片，上一张的识别建议就作废了：清空而不是留着旧值（缺失时界面显示
      // 「未知」，不写死默认值）。
      petAgeStage: null,
      petHairColorCode: null,
      petHairColor: null,
    );
  }

  void captureAlbumPhoto(Uint8List photo) {
    state = state.copyWith(
      capturedPhoto: photo,
      photoSource: PetCreationPhotoSource.album,
      stage: PetCreationStage.cameraConfirm,
      petAgeStage: null,
      petHairColorCode: null,
      petHairColor: null,
    );
  }

  void retakePhoto() {
    state = state.copyWith(
      capturedPhoto: null,
      photoSource: null,
      photoChosen: false,
      avatarObjectKey: null,
      petAgeStage: null,
      petHairColorCode: null,
      petHairColor: null,
      stage: PetCreationStage.camera,
    );
  }

  Future<void> confirmPhoto() async {
    _cancelRecognition();
    final photo = state.capturedPhoto;
    if (photo == null) return;
    final cancellation = RequestCancellation();
    _recognitionCancellation = cancellation;
    final generation = ++_recognitionGeneration;
    final minimumDelay = Future<void>.delayed(
      args.reduceMotion ? Duration.zero : const Duration(milliseconds: 1250),
    );
    state = state.copyWith(
      photoChosen: true,
      stage: PetCreationStage.recognizing,
    );
    final result = await args.repository.recognizePetPhoto(
      photoData: photo,
      cancellation: cancellation,
    );
    if (_disposed || generation != _recognitionGeneration) return;
    _recognitionCancellation = null;
    // 组2 已停用（home_idle_generation）：识别结果不再触发专属待机形象生成。
    // 原文：生成任务和识别结果同源，拿到 avatarObjectKey 就立刻启动；不为页面
    // 那 1.25 秒识别动画等待，尽量把 Seedance 时间留在用户填表期间。
    // if (result case FirstUseRecognitionSucceeded(:final recognition)) {
    //   unawaited(_startHomeIdleGeneration(recognition.avatarObjectKey, photo));
    // }
    await minimumDelay;
    if (_disposed || generation != _recognitionGeneration) return;
    switch (result) {
      case FirstUseRecognitionSucceeded(:final recognition):
        _cameraEntrySnapshot = null;
        final species = recognition.species == PetSpecies.cat ? '猫咪' : '狗狗';
        final breed = recognition.breed?.trim();
        // 识别结果要落回品种目录的规范名；识别不出品种时**不再替用户填一个默认
        // 品种**：如果当前选的还是同一物种就沿用刚才手选的那支，否则留空让用户
        // 回品种页确认（不能在没确认前悄悄建档成「萨摩耶 / 银渐层」）。
        final recognizedBreed = breed == null || breed.isEmpty
            ? null
            : petBreedCanonicalName(
                breedWithHairColor(breed, hairColor: recognition.hairColor),
              );
        final nextBreed =
            recognizedBreed ?? (state.petType == species ? state.petBreed : '');
        // 识别建议的预填口径（**只预填 / 展示，不落库**）：`99`（无法判断）等于「这次没
        // 识别出毛色」，机器码与文案一起作废，表单留空让用户自己选 —— 不能把「无法判断」
        // 当成一个颜色选项展示（`98` 无毛是**有效结论**，照常预填）。
        final hairColorUnspecified = petHairColorIsUnspecified(
          code: recognition.hairColorCode,
          text: recognition.hairColor,
        );
        // 年龄阶段的**表单预填值**先算出来：既用于那一栏的展示，也参与下面的品种合成
        // （`无法判断` / 缺失 / 空串归一成 `null` = 「没有建议」）。
        final ageStage = args.messages.petAgeStageSuggestion(
          recognition.ageStage,
        );
        state = state.copyWith(
          avatarObjectKey: recognition.avatarObjectKey,
          petType: species,
          // 品种文案**只带上识别出的毛色**（用户口径 2026-10-20 / 2026-11-02）：服务端的毛色
          // （`hairColor`）与年龄阶段（`ageStage`）都是**单独字段**，品种字段只给「柯基犬」
          // 这种裸名，而宠物卡 / 品种选择器读的都是落库的品种文案——所以这里把毛色合成进去，
          // 能落到目录里某一支更具体的形象（如「柯基犬」+「黑棕白色」→「柯基犬-三色黑棕」）
          // 就落那一支的目录名，落不到就原样保留。
          //
          // ⚠ **年龄不再合成进品种文案**（用户口径 2026-11-02：品种里不带年龄）：识别到「年幼」
          // 只填「年龄阶段」那一栏（[PetCreationFlowState.petAgeStage]），立绘按年龄档换素材
          // （见 `new_user_pet_creation_flow.dart` 的 `_profileHeroIdleAnimation`）；品种文案
          // 始终是成年那一条，宠物卡上也一样（按宠物年龄推档位）。
          petBreed: nextBreed,
          // 识别结果是新的预填建议：毛色行应优先展示这次识别出的毛色，
          // 不能因为用户此前手选过品种就继续拿品种自带的颜色顶替。
          manualBreedPick: false,
          // 识别建议（年龄阶段 / 毛色）直接预填表单；服务端没给（老版本 / 空串）就是
          // `null`，界面显示「未知」。这两个值只用于展示与表单预填，**不回写**
          // 建档 / 更新宠物请求（品种那一处合成都是**品种字段自身**的取值，不是把毛色 /
          // 年龄当字段发给服务端）。
          // `无法判断`（年龄）与 `99`（毛色）表示「这次没判断出来」：归一成 `null`，
          // 不能当成档位 / 颜色选项；年龄阶段在档案页按默认「成年」展示（用户口径
          // 2026-12-02），毛色则整行不显示。
          petAgeStage: ageStage,
          petHairColorCode: hairColorUnspecified
              ? null
              : recognition.hairColorCode,
          petHairColor: hairColorUnspecified ? null : recognition.hairColor,
          formError: null,
          stage: PetCreationStage.profile,
        );
      case FirstUseRecognitionFailed(:final failure):
        if (failure.kind == FirstUseFailureKind.cancelled) {
          state = state.copyWith(stage: PetCreationStage.cameraConfirm);
          return;
        }
        final message = args.messages.present(failure);
        state = state.copyWith(
          photoChosen: false,
          avatarObjectKey: null,
          stage: PetCreationStage.cameraConfirm,
          formError: message,
          noticeSequence: state.noticeSequence + 1,
          notice: message,
        );
    }
  }

  void cancelRecognition() {
    _recognitionGeneration += 1;
    _recognitionCancellation?.cancel();
    _recognitionCancellation = null;
    state = state.copyWith(stage: PetCreationStage.cameraConfirm);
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

  /// 类型页点「下一步」：没选类型就留在原页并给出提示（不替用户默认选一个）。
  void continueFromType() {
    if (state.petType.isEmpty) {
      final message = args.messages.petTypeSelectRequired;
      state = state.copyWith(
        noticeSequence: state.noticeSequence + 1,
        notice: message,
      );
      return;
    }
    state = state.copyWith(stage: PetCreationStage.breed, formError: null);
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

  /// 从相机（含预览 / 识别中）返回：恢复进入相机前已选的品种与识别建议。
  void cancelCameraToBreed() {
    final snapshot = _cameraEntrySnapshot;
    _cameraEntrySnapshot = null;
    if (snapshot == null) {
      state = state.copyWith(stage: PetCreationStage.breed, formError: null);
      return;
    }
    state = state.copyWith(
      stage: PetCreationStage.breed,
      petType: snapshot.petType,
      petBreed: snapshot.petBreed,
      manualBreedPick: snapshot.manualBreedPick,
      petAgeStage: snapshot.petAgeStage,
      petHairColorCode: snapshot.petHairColorCode,
      petHairColor: snapshot.petHairColor,
      avatarObjectKey: snapshot.avatarObjectKey,
      capturedPhoto: snapshot.capturedPhoto,
      photoSource: snapshot.photoSource,
      photoChosen: snapshot.photoChosen,
      pickerMode: null,
      photoSourceOpen: false,
      formError: null,
    );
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

  void openCameraFromBreed() {
    // 头像上传与这次相机尝试互不相干；进入相机前先停掉在途上传，避免取消相机
    // 恢复快照时把刚上传成功的头像又覆盖回旧图。
    if (state.avatarUploading) {
      _avatarUploadGeneration += 1;
      _avatarUploadCancellation?.cancel();
      _avatarUploadCancellation = null;
      state = state.copyWith(avatarUploading: false);
    }
    _cameraEntrySnapshot = state;
    state = state.copyWith(stage: PetCreationStage.camera, formError: null);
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
    final ageStage =
        PetAgeStage.fromRecognition(draft.petAgeStage) ?? PetAgeStage.adult;
    final fingerprint = <Object?>[
      draftName,
      draft.petType,
      draft.petBreed,
      draft.petBirthMonth.requestDate,
      draft.petSex?.wireValue,
      draft.avatarObjectKey,
      draft.petWeightKg,
      ageStage.wireValue,
      draft.petHairColorCode,
      draft.petHairColor,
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
      // 年龄阶段（2026-12-02）：识别结果年幼 / 成年；识别不出按口径默认成年。
      // 服务端已回带 ageStage，随建档一次写入，保存后不再按出生日期重推。
      ageStage: ageStage,
      idempotencyKey: idempotencyKey,
      // 组2 已停用（home_idle_generation）：建档不再带上专属待机形象生成任务。
      // homeIdleGenerationJobId: state.homeIdleGeneration?.jobId,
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
  ///
  /// 识别不出年龄时按用户口径 2026-12-02 默认**成年**；写失败只丢兜底，不影响建档成功。
  Future<void> _rememberAgeStage(String petId, PetAgeStage? saved) async {
    if (_disposed) return;
    final stage =
        saved ??
        PetAgeStage.fromRecognition(state.petAgeStage) ??
        PetAgeStage.adult;
    final store = ref.read(petAgeStageStoreProvider);
    await store.write(petId, stage);
  }

  void closePhotoSource() {
    state = state.copyWith(photoSourceOpen: false);
  }

  void selectPhoto() {
    state = state.copyWith(photoChosen: true, photoSourceOpen: false);
  }

  /// 档案页头像位拍 / 选的普通头像：只上传照片，不改动物种、品种与识别建议。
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
    // 换物种后，上一种物种的品种、识别建议、头像与在途头像上传都不能再落到
    // 新档案上。
    _avatarUploadGeneration += 1;
    _avatarUploadCancellation?.cancel();
    _avatarUploadCancellation = null;
    _cameraEntrySnapshot = null;
    state = state.copyWith(
      petType: value,
      petBreed: '',
      manualBreedPick: false,
      petAgeStage: null,
      // 品种一起被换掉了，识别建议的毛色随之作废（见 [petHairColor] 的注释）。
      petHairColorCode: null,
      petHairColor: null,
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

  /// 打开「年龄阶段」选择弹层（旧入口）。
  ///
  /// 用户口径 2026-12-02：档案页的年龄阶段**只读**，不再提供手改入口；本方法与
  /// `PetCreationPickerMode.ageStage` 保留只为既有预览 / 测试调用点继续编译，
  /// 生产流程不会再调用。
  void chooseAgeStage() {
    state = state.copyWith(pickerMode: PetCreationPickerMode.ageStage);
  }

  /// 选中一个年龄阶段档位（旧入口，档案页已不调用）。
  ///
  /// **只改年龄档这一栏，不动品种**（用户口径 2026-11-02：品种里不带年龄）。原先这里按
  /// 「年龄阶段 ↔ 品种」联动把品种换成 `xx-幼犬 / xx-幼猫` 那一支（[petBreedInAgeStage]），
  /// 现在年龄档只驱动**立绘素材的档位**（见 `new_user_pet_creation_flow.dart` 的
  /// `_profileHeroIdleAnimation`）：选「年幼」当场换成幼年那一套形象，品种文案始终是成年那一条。
  /// 保留方法只为既有预览 / 测试调用点继续编译；生产入口已下线（用户口径 2026-12-02）。
  void selectAgeStage(String value) {
    state = state.copyWith(petAgeStage: value, pickerMode: null);
  }

  /// 品种选择页选中一项：**物种与品种一起改**（目录里每行自带物种），并打上
  /// 「手动改过」标记（见 [PetCreationFlowState.manualBreedPick]）。
  ///
  /// 同时：
  /// · 丢掉识别建议出来的立绘口径（那份是按**识别到的**宠物给的，品种一换就不
  ///   对应了）：立绘改为按注册表解析；
  /// · 丢掉识别建议出来的**毛色**（[PetCreationFlowState.petHairColorCode] /
  ///   [PetCreationFlowState.petHairColor]）——理由同上，那条建议同样只对应识别到的
  ///   那只宠物。档案页「毛色」行从此改由**所选品种自己的颜色**决定
  ///   （`PetBreedOption.hairColor`，如「泰迪犬-灰色」→「灰色」）；该品种没有声明颜色
  ///   （哈士奇 / 萨摩耶这类裸名）时**整行不显示**（用户口径 2026-10-19）。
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
      manualBreedPick: true,
      petHairColorCode: null,
      petHairColor: null,
      pickerMode: null,
      formError: null,
    );
  }

  void close() {
    _requestCancellation?.cancel();
    _requestGeneration += 1;
    _recognitionGeneration += 1;
    _recognitionCancellation?.cancel();
    _recognitionCancellation = null;
    _avatarUploadGeneration += 1;
    _avatarUploadCancellation?.cancel();
    _avatarUploadCancellation = null;
    _cameraEntrySnapshot = null;
  }

  void _cancelRecognition() {
    _recognitionGeneration += 1;
    _recognitionCancellation?.cancel();
    _recognitionCancellation = null;
  }
}

final petCreationFlowStateProvider = NotifierProvider.autoDispose
    .family<
      PetCreationFlowControllerNotifier,
      PetCreationFlowState,
      (Object, PetCreationFlowArgs)
    >((key) => PetCreationFlowControllerNotifier(key.$2));
