// HTTP 超时的**唯一登记处**（2026-11-10 起）。
//
// 规则：任何接口的 HTTP 超时都必须登记在本文件，并在注释里写清
// 「出处 + 为什么是这个值」；禁止在 repository / api 调用点 / 页面里另写
// `Duration`。
//
// 【待收敛】下列历史常量目前仍分散在各自的 Api 类里（本轮只盘点、未改任何
// 数字，避免「顺手重构网络层」）：`CameraRecordApi.timeout`、
// `CameraPtzApi.timeout`、`PetLearningApi.uploadTimeout/reviewTimeout/
// queryTimeout`、`PetLearningVideoApi.manifestTimeout`、
// `PetAnimationApi.manifestTimeout`、`PetRoomSitLookApi.timeout`、
// `KnowledgeQaApi.askStreamTimeout`、`PetSpineAvatarApi.masterImageTimeout`、
// `HappyTimeApi.memoryVideoUploadTimeout`、`FirstUseApi.photoRecognitionTimeout`、
// `AppConfig.arkChatTimeout/reverseGeocodeTimeout/petFoodScanTimeout`，
// 以及 `DeviceApi` 里的 4 处内联 `timeout:`。后续单独一次提交迁入本文件。
//
// 允许的出处只有四种：
//   a) 后端接口文档里明确写出的客户端超时要求（优先）；
//   b) 服务端接口的服务端等待上限 + 文档明确规定的最小余量；
//   c) 仓库里已存在的单一超时配置项（且被文档背书）；
//   d) 用户 / 负责人明确指示的值（必须同时 ≥ 契约下界，并注明指示日期与原话）。
// 找不到出处的接口**不填默认值**，进 `codex_log/后端接口契约修改.md` 的
// 「待确认清单」，由后端 / 负责人给出契约后再补。
//
// 三类语义不要混（`dart:io` 只有两个旋钮，映射如下）：
//   * **connect（连接建立）**：`AppConfig.connectTimeout` →
//     `HttpClient.connectionTimeout`（见 `api_transport_io.dart` 的
//     `createApiTransport`）。只约束 DNS/TCP/TLS，默认与 `requestTimeout`
//     同值（5s）；连接建好后的等待与它无关。
//   * **send（请求体送出）+ receive（等服务端响应头 / 响应体）**：
//     `ApiClient` 每次请求的 `timeout`，落在
//     `request.close().timeout(...)` 与 `_readBody(...).timeout(...)` 上。
//     `dart:io` 不拆 send / receive，因此本文件按「等响应」的语义登记；
//     长任务接口只放宽这一类，不要动 connect。
//   * **未显式传 `timeout`** 的请求沿用 `AppConfig.requestTimeout`
//     （默认 5s，可用 `--dart-define=FURBALL_REQUEST_TIMEOUT_MS` 覆盖），
//     只适合秒回的普通查询。
abstract final class ApiTimeouts {
  /// 「开始升级」：`POST /furball_home/devices/firmware/upgrade`。
  ///
  /// **契约下界（不允许低于）**：服务端 2026-11-10 确认——该接口同步等待设备
  /// `set_thing_reply` 后才返回，**服务端等待上限 30000ms**；契约要求客户端
  /// 超时 **≥ 35000ms**（30s 服务端等待 + 文档规定的最小余量 5s）。低于该值
  /// 会出现「客户端已超时、设备其实在升级」的假失败。
  ///
  /// **取值（为什么是 60s）**：2026-11-10 用户口径（逐字）「超时时长 1 分钟」
  /// → 60s。60s ≥ 契约下界 35s，因此合规；比下界多出的 25s 只用于覆盖「服务端
  /// 已按时返回、响应在弱网回程里走得慢」的场景——服务端最迟约 30s 就会回
  /// 200 或业务错误（409/412/403/420），正常情况客户端等不到 60s。
  ///
  /// 为什么必须显式给：`ApiClient` 的默认值是 `AppConfig.requestTimeout`
  /// （5s）。2026-11-10 两次复现中，请求分别在 4.977s / 4.992s 被客户端
  /// `request.abort()` 掐断，服务端看到 gRPC `Canceled`（不是
  /// `DeadlineExceeded`），随后把任务标记为已放弃(6)。
  static const Duration firmwareUpgrade = Duration(minutes: 1);

  /// 宠物清单的**单页**查询：`GET /furball_home/users/home/pets`。
  ///
  /// **出处**：2026-11-11 真机日志（专属形象切换卡顿 / 超时那一单）。同一账号 31 只
  /// 宠物、`pageSize=20`，客户端逐页拉完：
  /// * 第 1 页实测 **4165ms**；
  /// * 第 2 页实测 295ms，另一次 **5004ms 直接超时**（`TimeoutException after 5s`）。
  ///
  /// 默认 5s 正好压在正常响应上，于是"换个形象 / 下拉刷新"会间歇性判成超时并弹
  /// 「请求超时，请重试」。取 15s ≈ 实测最慢一页的 3 倍余量。
  ///
  /// ⚠ 这是**单页**的等待上限，不是整次刷新的上限；客户端仍逐页拉（`_fetchAllPets`）。
  static const Duration homePetList = Duration(seconds: 15);

  /// 设备清单的分页查询：`GET /furball_home/devices`（含后续分页）。
  ///
  /// **出处**：2026-12-03 真机日志（debug，dev 档 `maoqiu1`）。冷启动同一批并发
  /// 请求里，这条在客户端 `TimeoutException after 0:00:05` 被掐断（5036ms），同批
  /// 其它接口都是 300~800ms；设备清单是设备页 / 签到 / 权益兑换 / 小屋等 6 处入口
  /// 共用的**首屏清单**，一次超时会把整张设备页打回空态（详见 `devices_page.dart`
  /// 的 `_syncDeviceListRetry`）。
  ///
  /// **取值**：15s ≈ 观测到的 3 倍余量，与同一类「整页清单」[homePetList] 同档。
  /// 只放宽 request（等服务端响应）这一类；连接建立仍受 `AppConfig.connectTimeout`
  /// 约束，本常量管不到。
  ///
  /// ⚠ 这是**单页**的等待上限；客户端仍逐页拉（`_fetchAllDevices`）。
  static const Duration deviceList = Duration(seconds: 15);
}
