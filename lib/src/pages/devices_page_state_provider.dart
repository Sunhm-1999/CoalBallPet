import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/camera_feed_mock_data.dart';
import '../device/device_models.dart';
import '../device/device_repository.dart';
import 'devices_common_types.dart';
import 'devices_feeder_litter_providers.dart';

typedef DeviceMessageDetailRecord = ({
  DeviceKind type,
  String time,
  String title,
  String? avatar,
  String detail,
  String? imageUrl,
  String? videoUrl,
});

final class DevicesPageState {
  const DevicesPageState({
    this.activeDetail,
    this.activeDevice,
    this.activeFeature,
    this.activeMessageDetail,
    this.cloudPlaybackActive = false,
    this.videoReady = false,
    this.videoControlsVisible = false,
    this.cameraClarityMenuVisible = false,
    this.cameraSoundEnabled = true,
    this.cameraTalkActive = false,
    this.cameraLandscapeVisible = false,
    this.cameraLandscapeClarityMenuVisible = false,
    this.cameraLandscapeTalkActive = false,
    this.cameraQuality = CameraQuality.hd,
    this.collarLocationLoading = false,
    this.collarDetailInitialTab = 0,
    this.collarDetailInitialLocation,
    this.collarDetailInitialLocationFailure,
    this.feederBound = true,
    this.litterBound = true,
  });

  final DeviceKind? activeDetail;
  final DeviceSummary? activeDevice;
  final DeviceFeatureRequest? activeFeature;
  final DeviceMessageDetailRecord? activeMessageDetail;
  final bool cloudPlaybackActive;
  final bool videoReady;
  final bool videoControlsVisible;
  final bool cameraClarityMenuVisible;
  final bool cameraSoundEnabled;
  final bool cameraTalkActive;
  final bool cameraLandscapeVisible;
  final bool cameraLandscapeClarityMenuVisible;
  final bool cameraLandscapeTalkActive;
  final CameraQuality cameraQuality;
  final bool collarLocationLoading;

  /// 项圈详情页进入时的默认 tab（0 地图 / 1 运动轨迹 / 2 安全围栏 / 3 功能）。
  final int collarDetailInitialTab;

  /// 项圈卡片「地图」按钮预取的实时位置：成功时透传给详情地图 tab，
  /// 避免进入详情后重复请求实时定位。
  final DeviceLocation? collarDetailInitialLocation;
  final DeviceFailure? collarDetailInitialLocationFailure;
  final bool feederBound;
  final bool litterBound;

  bool get hasOverlay =>
      activeDetail != null ||
      activeFeature != null ||
      cameraLandscapeVisible ||
      collarLocationLoading;

  DevicesPageState copyWith({
    Object? activeDetail = _unset,
    Object? activeDevice = _unset,
    Object? activeFeature = _unset,
    Object? activeMessageDetail = _unset,
    bool? cloudPlaybackActive,
    bool? videoReady,
    bool? videoControlsVisible,
    bool? cameraClarityMenuVisible,
    bool? cameraSoundEnabled,
    bool? cameraTalkActive,
    bool? cameraLandscapeVisible,
    bool? cameraLandscapeClarityMenuVisible,
    bool? cameraLandscapeTalkActive,
    CameraQuality? cameraQuality,
    bool? collarLocationLoading,
    int? collarDetailInitialTab,
    Object? collarDetailInitialLocation = _unset,
    Object? collarDetailInitialLocationFailure = _unset,
    bool? feederBound,
    bool? litterBound,
  }) {
    return DevicesPageState(
      activeDetail: identical(activeDetail, _unset)
          ? this.activeDetail
          : activeDetail as DeviceKind?,
      activeDevice: identical(activeDevice, _unset)
          ? this.activeDevice
          : activeDevice as DeviceSummary?,
      activeFeature: identical(activeFeature, _unset)
          ? this.activeFeature
          : activeFeature as DeviceFeatureRequest?,
      activeMessageDetail: identical(activeMessageDetail, _unset)
          ? this.activeMessageDetail
          : activeMessageDetail as DeviceMessageDetailRecord?,
      cloudPlaybackActive: cloudPlaybackActive ?? this.cloudPlaybackActive,
      videoReady: videoReady ?? this.videoReady,
      videoControlsVisible: videoControlsVisible ?? this.videoControlsVisible,
      cameraClarityMenuVisible:
          cameraClarityMenuVisible ?? this.cameraClarityMenuVisible,
      cameraSoundEnabled: cameraSoundEnabled ?? this.cameraSoundEnabled,
      cameraTalkActive: cameraTalkActive ?? this.cameraTalkActive,
      cameraLandscapeVisible:
          cameraLandscapeVisible ?? this.cameraLandscapeVisible,
      cameraLandscapeClarityMenuVisible:
          cameraLandscapeClarityMenuVisible ??
          this.cameraLandscapeClarityMenuVisible,
      cameraLandscapeTalkActive:
          cameraLandscapeTalkActive ?? this.cameraLandscapeTalkActive,
      cameraQuality: cameraQuality ?? this.cameraQuality,
      collarLocationLoading:
          collarLocationLoading ?? this.collarLocationLoading,
      collarDetailInitialTab:
          collarDetailInitialTab ?? this.collarDetailInitialTab,
      collarDetailInitialLocation:
          identical(collarDetailInitialLocation, _unset)
          ? this.collarDetailInitialLocation
          : collarDetailInitialLocation as DeviceLocation?,
      collarDetailInitialLocationFailure:
          identical(collarDetailInitialLocationFailure, _unset)
          ? this.collarDetailInitialLocationFailure
          : collarDetailInitialLocationFailure as DeviceFailure?,
      feederBound: feederBound ?? this.feederBound,
      litterBound: litterBound ?? this.litterBound,
    );
  }

  static const Object _unset = Object();
}

final class DevicesPageControllerNotifier extends Notifier<DevicesPageState> {
  bool _initialized = false;

  bool get cameraLandscapeVisible => state.cameraLandscapeVisible;

  @override
  DevicesPageState build() => const DevicesPageState();

  void initialize(DeviceKind? initialDetail, {DeviceSummary? device}) {
    if (_initialized) return;
    _initialized = true;
    if (initialDetail == null) return;
    state = state.copyWith(
      activeDetail: initialDetail,
      activeDevice: device ?? state.activeDevice,
    );
  }

  void openDetail(
    DeviceKind type, {
    DeviceSummary? device,
    required bool videoReady,
    int? collarInitialTab,
    DeviceLocation? collarInitialLocation,
    DeviceFailure? collarInitialLocationFailure,
  }) {
    state = state.copyWith(
      activeDetail: type,
      activeDevice: device ?? state.activeDevice,
      activeFeature: null,
      activeMessageDetail: null,
      videoReady: videoReady,
      videoControlsVisible: false,
      cameraClarityMenuVisible: false,
      cameraTalkActive: false,
      cameraLandscapeVisible: false,
      cameraLandscapeClarityMenuVisible: false,
      cameraLandscapeTalkActive: false,
      collarLocationLoading: false,
      collarDetailInitialTab: collarInitialTab ?? 0,
      collarDetailInitialLocation: collarInitialLocation,
      collarDetailInitialLocationFailure: collarInitialLocationFailure,
    );
    _syncDeviceUiState(type, state.activeDevice);
  }

  void closeDetail() {
    state = state.copyWith(
      activeDetail: null,
      activeDevice: null,
      activeMessageDetail: null,
      videoReady: false,
      videoControlsVisible: false,
      cameraClarityMenuVisible: false,
      cameraTalkActive: false,
      cameraLandscapeVisible: false,
      cameraLandscapeClarityMenuVisible: false,
      cameraLandscapeTalkActive: false,
      collarDetailInitialTab: 0,
      collarDetailInitialLocation: null,
      collarDetailInitialLocationFailure: null,
    );
  }

  void markVideoReady() {
    state = state.copyWith(videoReady: true);
  }

  void clearActiveDevice() {
    state = state.copyWith(activeDevice: null);
  }

  void openMessageDetail(DeviceKind type, CameraFeedMessage item) {
    state = state.copyWith(
      activeMessageDetail: (
        type: type,
        time: item.time,
        title: item.title,
        avatar: item.avatar,
        detail: item.detail,
        imageUrl: item.imageUrl,
        videoUrl: item.videoUrl,
      ),
    );
  }

  void closeMessageDetail() {
    state = state.copyWith(activeMessageDetail: null);
  }

  void toggleVideoControls() {
    state = state.copyWith(
      videoControlsVisible: !state.videoControlsVisible,
      cameraClarityMenuVisible: false,
    );
  }

  void toggleCameraClarityMenu() {
    state = state.copyWith(
      cameraClarityMenuVisible: !state.cameraClarityMenuVisible,
    );
  }

  void selectCameraQuality(CameraQuality quality) {
    state = state.copyWith(cameraQuality: quality);
  }

  void toggleCameraSound() {
    state = state.copyWith(cameraSoundEnabled: !state.cameraSoundEnabled);
  }

  void setCameraSoundEnabled(bool enabled) {
    state = state.copyWith(cameraSoundEnabled: enabled);
  }

  void toggleCameraTalk() {
    state = state.copyWith(cameraTalkActive: !state.cameraTalkActive);
  }

  void openCameraLandscape() {
    state = state.copyWith(
      cameraLandscapeVisible: true,
      cameraLandscapeClarityMenuVisible: false,
      cameraLandscapeTalkActive: false,
      cameraClarityMenuVisible: false,
    );
  }

  void closeCameraLandscape() {
    state = state.copyWith(
      cameraLandscapeVisible: false,
      cameraLandscapeClarityMenuVisible: false,
      cameraLandscapeTalkActive: false,
    );
  }

  void toggleLandscapeClarityMenu() {
    state = state.copyWith(
      cameraLandscapeClarityMenuVisible:
          !state.cameraLandscapeClarityMenuVisible,
    );
  }

  void toggleLandscapeTalk() {
    state = state.copyWith(
      cameraLandscapeTalkActive: !state.cameraLandscapeTalkActive,
    );
  }

  void openSettings(
    DeviceKind type, {
    DeviceSummary? device,
    required String petId,
  }) {
    final nextDevice = device ?? state.activeDevice;
    state = state.copyWith(
      videoControlsVisible: type == DeviceKind.litter
          ? false
          : state.videoControlsVisible,
      activeDevice: nextDevice,
      activeFeature: DeviceFeatureRequest(
        type: type,
        kind: DeviceFeatureKind.settings,
        petId: petId,
        device: nextDevice,
      ),
    );
    _syncDeviceUiState(type, nextDevice);
  }

  void openFeature(
    DeviceKind type,
    DeviceFeatureKind kind, {
    DeviceSummary? device,
    required String petId,
  }) {
    final nextDevice = device ?? state.activeDevice;
    state = state.copyWith(
      videoControlsVisible: type == DeviceKind.litter
          ? false
          : state.videoControlsVisible,
      activeDevice: nextDevice,
      activeFeature: DeviceFeatureRequest(
        type: type,
        kind: kind,
        petId: petId,
        device: nextDevice,
        deviceId: nextDevice?.deviceId ?? '',
      ),
    );
    _syncDeviceUiState(type, nextDevice);
  }

  void closeFeature() {
    state = state.copyWith(
      activeFeature: null,
      activeDevice: state.activeDetail == null ? null : state.activeDevice,
    );
  }

  void resolveActiveDevice(DeviceSummary device) {
    state = state.copyWith(activeDevice: device);
    final detail = state.activeDetail;
    if (detail != null) _syncDeviceUiState(detail, state.activeDevice);
  }

  void markUnbound(DeviceType type) {
    state = state.copyWith(
      feederBound: type == DeviceType.feeder ? false : state.feederBound,
      litterBound: type == DeviceType.litterBox ? false : state.litterBound,
    );
  }

  void closeAllLayers() {
    state = state.copyWith(
      activeFeature: null,
      activeDetail: null,
      activeDevice: null,
      activeMessageDetail: null,
    );
  }

  void _syncDeviceUiState(DeviceKind type, DeviceSummary? device) {
    final name = device?.name;
    if (name == null || name.isEmpty) return;
    if (type == DeviceKind.feeder) {
      ref.read(feederUiStateProvider.notifier).syncDeviceName(name);
    }
    if (type == DeviceKind.litter) {
      ref.read(litterUiStateProvider.notifier).syncDeviceName(name);
    }
  }
}

final devicesPageStateProvider = NotifierProvider.autoDispose
    .family<DevicesPageControllerNotifier, DevicesPageState, Object>(
      (_) => DevicesPageControllerNotifier(),
    );

typedef DeviceDetailUiKey = ({Object scope, DeviceKind type});

final class DeviceDetailUiState {
  const DeviceDetailUiState({
    this.selectedTab = 0,
    this.collarAlarmActive = false,
    this.collarTalkActive = false,
  });

  final int selectedTab;
  final bool collarAlarmActive;
  final bool collarTalkActive;

  DeviceDetailUiState copyWith({
    int? selectedTab,
    bool? collarAlarmActive,
    bool? collarTalkActive,
  }) {
    return DeviceDetailUiState(
      selectedTab: selectedTab ?? this.selectedTab,
      collarAlarmActive: collarAlarmActive ?? this.collarAlarmActive,
      collarTalkActive: collarTalkActive ?? this.collarTalkActive,
    );
  }
}

final class DeviceDetailUiControllerNotifier
    extends Notifier<DeviceDetailUiState> {
  @override
  DeviceDetailUiState build() => const DeviceDetailUiState();

  void selectTab(int index) {
    state = state.copyWith(selectedTab: index);
  }

  void reset() {
    state = const DeviceDetailUiState();
  }
}

final devicesDetailUiStateProvider = NotifierProvider.autoDispose
    .family<
      DeviceDetailUiControllerNotifier,
      DeviceDetailUiState,
      DeviceDetailUiKey
    >((_) => DeviceDetailUiControllerNotifier());
