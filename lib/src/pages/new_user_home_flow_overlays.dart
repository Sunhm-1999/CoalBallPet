import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers/app_providers.dart';
import '../data/pet_breed_catalog.dart';
import '../first_use/first_use_models.dart';
import '../theme/pet_page_transitions.dart';
import 'new_user_device_setup_controller_notifier.dart';
import 'new_user_device_setup_flow.dart';
import 'new_user_device_setup_types.dart';
import 'new_user_pet_creation_controller_notifier.dart';
import 'new_user_pet_creation_flow.dart';
import 'pet_breed_picker_page.dart';
import 'pet_creation_celebration_page.dart';
import 'pet_photo_capture_page.dart';
import 'pet_type_picker_page.dart';

class NewUserHomePetCreateOverlay extends ConsumerStatefulWidget {
  const NewUserHomePetCreateOverlay({
    required this.scopeKey,
    required this.args,
    required this.safeTop,
    required this.safeBottom,
    required this.preview,
    required this.petName,
    required this.onBack,
    required this.onInternalBackChanged,
    required this.onSaved,
    required this.onShowToast,
    super.key,
  });

  final Object scopeKey;
  final PetCreationFlowArgs args;
  final double safeTop;
  final double safeBottom;
  final bool preview;
  final TextEditingController petName;
  final VoidCallback onBack;
  final ValueChanged<VoidCallback?> onInternalBackChanged;
  final void Function(FirstUsePet pet, PetBirthMonth birthMonth) onSaved;
  final ValueChanged<String> onShowToast;

  @override
  ConsumerState<NewUserHomePetCreateOverlay> createState() =>
      _NewUserHomePetCreateOverlayState();
}

class _NewUserHomePetCreateOverlayState
    extends ConsumerState<NewUserHomePetCreateOverlay> {
  int _handledNoticeSequence = 0;
  bool _listening = false;
  bool _finishing = false;

  PetCreationFlowControllerNotifier get _notifier => ref.read(
    petCreationFlowStateProvider((widget.scopeKey, widget.args)).notifier,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<PetCreationFlowState>(
      petCreationFlowStateProvider((widget.scopeKey, widget.args)),
      _handleStateChanged,
      fireImmediately: true,
    );
  }

  void _handleStateChanged(
    PetCreationFlowState? previous,
    PetCreationFlowState next,
  ) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      widget.onShowToast(notice);
    }
  }

  void _handleBack() {
    final state = ref.read(
      petCreationFlowStateProvider((widget.scopeKey, widget.args)),
    );
    final notifier = _notifier;
    if (state.photoSourceOpen) {
      notifier.closePhotoSource();
      return;
    }
    if (state.pickerMode != null) {
      notifier.closePicker();
      return;
    }
    switch (state.stage) {
      case PetCreationStage.type:
        widget.onBack();
        break;
      case PetCreationStage.breed:
        notifier.backToType();
        break;
      case PetCreationStage.camera:
      case PetCreationStage.cameraConfirm:
        notifier.cancelCameraToBreed();
        break;
      case PetCreationStage.recognizing:
        notifier.cancelRecognition();
        break;
      case PetCreationStage.profile:
        notifier.backToBreed();
        break;
      case PetCreationStage.celebrating:
        switch (state.submitState) {
          case PetCreationSubmitState.submitting:
            return;
          case PetCreationSubmitState.success:
            _finishCelebration();
            break;
          case PetCreationSubmitState.idle:
          case PetCreationSubmitState.failure:
            notifier.backToProfileFromCelebration();
            break;
        }
        break;
    }
  }

  void _finishCelebration() {
    if (_finishing) return;
    final state = ref.read(
      petCreationFlowStateProvider((widget.scopeKey, widget.args)),
    );
    final pet = state.savedPet;
    if (state.submitState != PetCreationSubmitState.success || pet == null) {
      return;
    }
    _finishing = true;
    widget.onSaved(pet, state.petBirthMonth);
  }

  Future<void> _pickAvatarPhoto() async {
    final messages = widget.args.messages;
    final photo = await Navigator.of(context).push<Uint8List>(
      petSlideRoute<Uint8List>(
        pageBuilder: (_) => PetPhotoCapturePage(
          hint: messages.petAvatarPhotoHint,
          language: messages.language,
          keyPrefix: 'new-user-home-pet-avatar-camera',
          confirmLabel: messages.useThisPhoto,
          onConfirm: (captureContext, photo) async {
            Navigator.of(captureContext).pop(photo);
          },
        ),
      ),
    );
    if (!mounted || photo == null) return;
    await _notifier.uploadAvatarPhoto(photo);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      petCreationFlowStateProvider((widget.scopeKey, widget.args)),
    );
    final messages = widget.args.messages;
    switch (state.stage) {
      case PetCreationStage.type:
        return PetTypePickerPage(
          safeTop: widget.safeTop,
          safeBottom: widget.safeBottom,
          messages: messages,
          petType: state.petType,
          onBack: _handleBack,
          onSelected: (species) => _notifier.setPetType(species.label),
          onNext: _notifier.continueFromType,
        );
      case PetCreationStage.breed:
        return PetBreedPickerPage(
          messages: messages,
          safeTop: widget.safeTop,
          safeBottom: widget.safeBottom,
          petType: state.petType,
          selectedBreed: state.petBreed,
          ageStage: state.petAgeStage,
          onBack: _handleBack,
          onSelected: (species, breed) =>
              _notifier.selectBreedFromCatalog(species: species, breed: breed),
          creationWizard: true,
          onNext: _notifier.continueFromBreed,
          onCameraRecognize: _notifier.openCameraFromBreed,
        );
      case PetCreationStage.celebrating:
        return PetCreationCelebrationPage(
          safeTop: widget.safeTop,
          safeBottom: widget.safeBottom,
          messages: messages,
          petName: state.draftName,
          petType: state.petType,
          petBreed: state.petBreed,
          petAgeStage: state.petAgeStage,
          submitState: state.submitState,
          errorMessage: state.formError,
          onBack: _handleBack,
          onStartExperience: () => unawaited(_notifier.startExperience()),
          onFinishCelebration: _finishCelebration,
        );
      case PetCreationStage.camera:
      case PetCreationStage.cameraConfirm:
      case PetCreationStage.recognizing:
      case PetCreationStage.profile:
        return NewUserPetCreatePage(
          safeTop: widget.safeTop,
          safeBottom: widget.safeBottom,
          stage: state.stage,
          petName: widget.petName,
          petType: state.petType,
          petBirthMonth: state.petBirthMonth,
          currentDate: widget.args.now?.call() ?? DateTime.now(),
          petBreed: state.petBreed,
          manualBreedPick: state.manualBreedPick,
          petAgeStage: state.petAgeStage,
          petHairColorCode: state.petHairColorCode,
          petHairColor: state.petHairColor,
          petSex: state.petSex,
          petWeightKg: state.petWeightKg,
          capturedPhoto: state.capturedPhoto,
          preview: widget.preview,
          photoSourceOpen: state.photoSourceOpen,
          pickerMode: state.pickerMode,
          formError: state.formError,
          avatarUploading: state.avatarUploading,
          onInternalBackChanged: widget.onInternalBackChanged,
          onBack: _handleBack,
          onPickAvatarPhoto: () => unawaited(_pickAvatarPhoto()),
          onCapturePhoto: _notifier.capturePhoto,
          onRetakePhoto: _notifier.retakePhoto,
          onConfirmPhoto: () => unawaited(_notifier.confirmPhoto()),
          onCancelRecognition: _notifier.cancelRecognition,
          onAlbumPhotoPicked: _notifier.captureAlbumPhoto,
          onClosePhotoSource: _notifier.closePhotoSource,
          onSelectPhoto: _notifier.selectPhoto,
          onPetSex: _notifier.setPetSex,
          onChooseAge: _notifier.chooseAge,
          onChooseAgeStage: _notifier.chooseAgeStage,
          onChooseWeight: _notifier.chooseWeight,
          onClosePicker: _notifier.closePicker,
          onSelectAge: _notifier.selectAge,
          onSelectAgeStage: _notifier.selectAgeStage,
          onSelectWeight: _notifier.selectWeight,
          onSave: () => unawaited(_notifier.save(widget.petName.text)),
        );
    }
  }
}

class NewUserHomeDeviceSetupOverlay extends ConsumerStatefulWidget {
  const NewUserHomeDeviceSetupOverlay({
    required this.scopeKey,
    required this.args,
    required this.safeTop,
    required this.safeBottom,
    required this.preview,
    required this.wifiName,
    required this.wifiPassword,
    required this.deviceName,
    required this.onBack,
    required this.onCancelExit,
    required this.onConfirmExit,
    required this.onCompleted,
    required this.onShowToast,
    super.key,
  });

  final Object scopeKey;
  final DeviceSetupFlowArgs args;
  final double safeTop;
  final double safeBottom;
  final bool preview;
  final TextEditingController wifiName;
  final TextEditingController wifiPassword;
  final TextEditingController deviceName;
  final VoidCallback onBack;
  final VoidCallback onCancelExit;
  final VoidCallback onConfirmExit;

  /// 设备绑定流程收尾回调。
  final VoidCallback onCompleted;
  final ValueChanged<String> onShowToast;

  @override
  ConsumerState<NewUserHomeDeviceSetupOverlay> createState() =>
      _NewUserHomeDeviceSetupOverlayState();
}

class _NewUserHomeDeviceSetupOverlayState
    extends ConsumerState<NewUserHomeDeviceSetupOverlay> {
  int _handledNoticeSequence = 0;
  int _handledPopSequence = 0;
  bool _listening = false;

  DeviceSetupFlowControllerNotifier get _notifier => ref.read(
    deviceSetupFlowStateProvider((widget.scopeKey, widget.args)).notifier,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _listening = true;
    ref.listenManual<DeviceSetupFlowState>(
      deviceSetupFlowStateProvider((widget.scopeKey, widget.args)),
      _handleStateChanged,
      fireImmediately: true,
    );
  }

  void _handleStateChanged(
    DeviceSetupFlowState? previous,
    DeviceSetupFlowState next,
  ) {
    if (!mounted) return;
    final notice = next.notice;
    if (next.noticeSequence > _handledNoticeSequence && notice != null) {
      _handledNoticeSequence = next.noticeSequence;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onShowToast(notice.message);
      });
    }
    if (next.popSequence > _handledPopSequence) {
      _handledPopSequence = next.popSequence;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCompleted();
      });
    }
  }

  void _generateWifiQr() {
    FocusScope.of(context).unfocus();
    if (widget.wifiName.text.trim().isEmpty ||
        widget.wifiPassword.text.trim().isEmpty) {
      widget.onShowToast(ref.read(firstUseMessagesProvider).fillWifiInfo);
      return;
    }
    // Wi-Fi 参数要随二维码一起交给设备（协议见 `protocol/wifi_provision_qr.dart`）。
    _notifier.generateWifiQr(
      ssid: widget.wifiName.text,
      password: widget.wifiPassword.text,
    );
  }

  void _finish() {
    FocusScope.of(context).unfocus();
    final messages = ref.read(firstUseMessagesProvider);
    final state = ref.read(
      deviceSetupFlowStateProvider((widget.scopeKey, widget.args)),
    );
    final license = state.license;
    if (license == null) {
      widget.onShowToast(messages.scanLicenseFirst);
      return;
    }
    if (widget.deviceName.text.trim().isEmpty) {
      widget.onShowToast(messages.enterDeviceName);
      return;
    }
    final name = widget.deviceName.text.trim();
    if (name.length > 10) {
      widget.onShowToast(messages.deviceNameLength);
      return;
    }
    if (state.namingSubmit == DeviceNamingSubmitState.loading) return;
    unawaited(_notifier.submitBinding(license: license, name: name));
  }

  @override
  Widget build(BuildContext context) {
    // 订阅口径见 [deviceSetupFlowShellOf]：不含每秒写入的倒计时字段
    //（倒计时由二维码卡内的局部 Consumer 单独 select）。
    final state = ref.watch(
      deviceSetupFlowStateProvider((
        widget.scopeKey,
        widget.args,
      )).select(deviceSetupFlowShellOf),
    );
    return NewUserDeviceSetupPage(
      safeTop: widget.safeTop,
      safeBottom: widget.safeBottom,
      flow: state.flow,
      wifiName: widget.wifiName,
      wifiPassword: widget.wifiPassword,
      deviceName: widget.deviceName,
      boundPet: state.boundPet,
      primaryPet: widget.args.primaryPet,
      petPickerOpen: state.petPickerOpen,
      wifiPickerOpen: state.wifiPickerOpen,
      exitConfirmationOpen: state.exitConfirmationOpen,
      onBack: widget.onBack,
      onBluetooth: _notifier.beginBluetoothSearch,
      onRetryBluetooth: _notifier.beginBluetoothSearch,
      onPhoneQr: _notifier.openConnectionType,
      onSelectWifi: () => _notifier.selectNetwork(true),
      onSelect4g: () => _notifier.selectNetwork(false),
      onGenerateWifiQr: _generateWifiQr,
      onOpenWifiPicker: _notifier.openWifiPicker,
      onCloseWifiPicker: _notifier.closeWifiPicker,
      onSelectWifiNetwork: (value) {
        widget.wifiName.text = value;
        _notifier.selectWifiNetwork();
        // `value` 是 **SSID 值**（不译），只把「已选择 $value」这句提示按语言取。
        widget.onShowToast(
          ref.read(firstUseMessagesProvider).selectedNetworkToast(value),
        );
      },
      onConnectBluetooth: _notifier.connectBluetooth,
      onConfirmScan: () => unawaited(_notifier.continueFromLicense()),
      onLicenseDetected: _notifier.handleLicenseDetected,
      onConfirmPhoneQr: () => unawaited(_notifier.confirmDeviceScanned()),
      bindCode: state.bindCode,
      phoneQrPayload: state.phoneQrPayload,
      phoneQrRegionPending: state.phoneQrRegionPending,
      countdownScope: (widget.scopeKey, widget.args),
      bleCandidate: state.bleCandidate,
      bleFailure: state.bleFailure,
      bindCodeLoading: state.bindCodeLoading,
      bindCodeExpired: state.bindCodeExpired,
      onRefreshBindCode: () => unawaited(_notifier.allocateBindCode()),
      onOpenPetPicker: _notifier.openPetPicker,
      onClosePetPicker: _notifier.closePetPicker,
      onSelectPet: _notifier.selectPet,
      onFinish: _finish,
      onCancelExit: widget.onCancelExit,
      onConfirmExit: widget.onConfirmExit,
      preview: widget.preview,
      namingSubmit: state.namingSubmit,
    );
  }
}
