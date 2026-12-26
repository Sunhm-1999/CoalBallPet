/// 服务端可下发的**功能开关**（`GET /furball_home/public/feature_flags`）。
///
/// 与 [feature_flags.dart] 的本地联调开关分开：这里每一项都由服务端下发，客户端
/// 只负责读值后决定「这个入口 / 模块画不画」或「这个能力能不能用」。
///
/// 约定：
/// * **缺字段 / 接口失败 / 旧服务端没有该路由** ⇒ 除 [RemoteFeatureFlag.mapEnabled]
///   外的开关一律按 `true`（展示）处理，与改造前的可见性一致；
/// * [RemoteFeatureFlag.mapEnabled] 是**能力开关**，按「默认关、失败关」处理：
///   只有服务端明确下发 `true` 才允许调用地图 API，字段缺失或拉取失败一律视为关闭；
/// * 隐藏的只是入口 / 模块，页面、路由、下单与数据链路全部保持不动；地图开关关闭时
///   客户端不创建地图 SDK，也不请求逆地理 / 周边 / 路径规划等高德 Web 服务。
enum RemoteFeatureFlag {
  /// 首页宠物卡左下角「专属形象」入口。
  signatureAvatarEntry('showSignatureAvatarEntry'),

  /// 首页「任务中心」入口卡。
  taskCenterEntry('showTaskCenterEntry'),

  /// 摄像头「卡回看」页未开通云回看时的底部购买入口。
  cameraPlaybackPurchaseEntry('showCameraPlaybackPurchaseEntry'),

  /// 「我的」页会员（铲屎官中心）卡片。
  profileMembershipCard('showProfileMembershipCard'),

  /// 「我的」页宫格「我的订单」入口。
  profileOrdersEntry('showProfileOrdersEntry'),

  /// App 全部支付入口（会员中心、毛球增购、我的订单、已购权益、云回看、
  /// 全能 AI、专属形象、智能喂食、福利中心的购买按钮）。
  ///
  /// 与其他入口开关的兜底相反：本项是**合规闸门**，服务端还没拉回 / 首次拉取失败时
  /// 按隐藏处理（见 [RemoteFeatureFlags.isEnabled]），避免冷启动瞬间闪出支付入口。
  paymentEntries('showPaymentEntries'),

  /// App 地图能力总开关（2026-11-24 新增）。
  ///
  /// 关闭时：所有地图位置只显示占位，不创建高德地图 SDK、不请求逆地理编码 /
  /// 周边与文本检索 / 路径规划等高德 Web 服务，也不发起客户端「贴路」兜底。
  /// 兜底口径是**默认关、失败关**：字段缺失、旧服务端 404、接口拉取失败都按关闭处理；
  /// 只有服务端明确返回 `true` 才打开。服务端另有 device_rpc / device-tcp-a64
  /// 的同名部署开关，三处取同一部署值。
  mapEnabled('mapEnabled');

  const RemoteFeatureFlag(this.wireKey);

  /// 服务端 JSON 里的字段名。
  final String wireKey;

  /// 按响应解析出本项；字段缺失或类型不合法时返回 `null`（调用方按各自兜底处理）。
  bool? parse(Object? value) {
    if (value is bool) return value;
    // 兼容部分网关把布尔值编码成字符串的情况；其它值一律视为未下发。
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
          return true;
        case 'false':
          return false;
      }
    }
    return null;
  }
}

/// 一份功能开关快照（不可变；未下发的项按各自兜底处理）。
final class RemoteFeatureFlags {
  const RemoteFeatureFlags._(this._values, {required this.loaded});

  /// 默认快照：尚未拿到服务端结论。
  ///
  /// 入口开关按展示处理；支付入口与地图能力按关闭处理（失败即关闭）。
  const RemoteFeatureFlags.allEnabled()
    : _values = const <RemoteFeatureFlag, bool>{},
      loaded = false;

  final Map<RemoteFeatureFlag, bool> _values;

  /// 是否已经成功拿到过至少一次服务端响应。
  ///
  /// 只用于支付闸门与地图开关的失败兜底，不参与其他入口开关的展示判断。
  final bool loaded;

  /// 解析服务端响应。
  ///
  /// 推荐形状：
  /// ```json
  /// {"flags":{"showSignatureAvatarEntry":false,"mapEnabled":true}}
  /// ```
  /// 同时兼容把字段直接铺在顶层的扁平写法。
  factory RemoteFeatureFlags.fromJson(Map<String, Object?> json) {
    final rawFlags = json['flags'];
    final source = rawFlags is Map<String, Object?> ? rawFlags : json;
    final values = <RemoteFeatureFlag, bool>{};
    for (final flag in RemoteFeatureFlag.values) {
      final enabled = flag.parse(source[flag.wireKey]);
      if (enabled != null) values[flag] = enabled;
    }
    return RemoteFeatureFlags._(
      Map<RemoteFeatureFlag, bool>.unmodifiable(values),
      loaded: true,
    );
  }

  /// 该项是否可用；未下发时按各自兜底处理。
  ///
  /// * [RemoteFeatureFlag.mapEnabled]：**只有明确 `true` 才算开启**（默认关、失败关）；
  /// * [RemoteFeatureFlag.paymentEntries]：未拿到服务端结论时关闭，拿到响应后缺字段按展示；
  /// * 其余入口开关：未下发按展示，与改造前一致。
  bool isEnabled(RemoteFeatureFlag flag) {
    final explicit = _values[flag];
    if (explicit != null) return explicit;
    if (flag == RemoteFeatureFlag.mapEnabled) return false;
    if (flag == RemoteFeatureFlag.paymentEntries && !loaded) return false;
    return true;
  }

  /// 拉取失败时的兜底快照：保留已拿到的入口开关，但**强制关闭地图能力**。
  ///
  /// 口径是「失败按关处理」：只要本次没能拿到服务端结论，就不允许继续调用地图
  /// API；下一次拉取成功且明确返回 true 时再打开。
  RemoteFeatureFlags withMapDisabled() {
    return RemoteFeatureFlags._(
      Map<RemoteFeatureFlag, bool>.unmodifiable(<RemoteFeatureFlag, bool>{
        ..._values,
        RemoteFeatureFlag.mapEnabled: false,
      }),
      loaded: loaded,
    );
  }
}
