// 摄像机「虚拟体验」（未接入摄像机时进入消息页）注入的预览数据源。
//
// 为什么不能只靠嵌套 `ProviderScope` 覆盖：Riverpod 3 的嵌套 scope 只对**在该
// scope 内被直接覆盖**的 provider 生效；像 `cameraEventsStateProvider` /
// `cameraAiStateProvider` 这类 family provider 仍会复用上层容器里的实例，于是
// 它们读到的仍是生产装配的数据源。预览页因此拿「演示 license」发了真实请求，
// 表现为消息列表「消息加载失败，请稍后重试」。
//
// 因此预览数据源随 family 参数（页面构造参数）显式传入，语义与
// `HomeDailyDetailPage(repository: PreviewHomeRepository())` 一致。

import 'camera_ai_repository.dart';
import 'camera_event_repository.dart';

/// 摄像机消息链路的预览数据源（消息事件列表 + 全能 AI）。
///
/// 生产链路不注入（`preview` 为 null，各 provider 从装配的 provider 取真实
/// 数据源）；「虚拟体验」页传入本对象后，消息列表、AI 权益状态、关注配置
/// 与最新总结全部走这里的 Mock 数据源，不请求真实设备接口。
///
/// 实例身份即 family 参数的相等性：调用方（虚拟体验入口）构造一次并在整页
/// 生命周期内复用同一实例。
final class CameraPreviewSources {
  const CameraPreviewSources({required this.events, required this.ai});

  /// 消息列表数据源（`PreviewCameraEventRepository` 的内置演示事件）。
  final CameraEventRepository events;

  /// 全能 AI 数据源（`MockCameraAiRepository` 的权益状态/AI 事件/关注/总结）。
  final CameraAiRepository ai;
}
