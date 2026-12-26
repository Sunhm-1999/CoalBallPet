import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/pet_tokens.dart';

/// 登录 / 注册页顶部的一套宠物待机素材：轮播列表 + 视觉缩放。
///
/// 为什么需要 [scale]：两套素材的画布不同（柯基是 720×720 方图、内容宽约 0.697；
/// 蓝猫是 640×480 横图、内容宽 378/640），在同一个 150dp 槽位里用 `BoxFit.contain`
/// 显示时，猫的可见内容会比狗小一圈。用户口径 2026-11-11（逐字）：「好像猫的动画
/// 位置、大小和登录页顶部的不一样」——这里按**内容宽度**对齐：蓝猫那套放大 1.25 倍，
/// 以底边为锚，位置不变；柯基内容本身够宽（约 105dp），登录那套 scale 取 1。
class AuthPetIdleSet {
  const AuthPetIdleSet({required this.assets, this.scale = 1});

  /// 轮换的素材列表（[PetAssets] 常量）。
  final List<String> assets;

  /// 视觉缩放（1 = 原样）。按内容宽度与另一套对齐时使用。
  final double scale;
}

/// 登录 / 注册页顶部的**宠物待机轮播**：给一组循环动画 WebP，按固定间隔轮换。
///
/// 用户口径 2026-11-11：
/// * 「登录页顶部的动画换为这三个轮流循环播放」→ 登录态用金毛 idle_a / idle_c；
/// * 「注册页顶部的换为这三个循环，删除旧的，然后新的位置、大小都和登录页一样」→
///   注册态用英短蓝猫 idle_a / idle_b / idle_c。
///
/// 用法：由调用方传入 [AuthPetIdleSet]（见 [AuthPetIdleSets]），尺寸与位置由登录页
/// 那一层的 `SizedBox` 决定——两个页面共用同一个槽位，所以「位置」天然一致；
/// 「大小」由每套的 [AuthPetIdleSet.scale] 按内容宽度对齐。
///
/// 每支之间用 [gaplessPlayback] 过渡，换支那一刻保留上一帧，不会闪白。
class AuthPetIdleCycle extends StatefulWidget {
  const AuthPetIdleCycle({
    required this.set,
    super.key,
    this.interval = defaultInterval,
  });

  /// 这一态使用的那套素材。
  final AuthPetIdleSet set;

  /// 每支停留时长：待机动作本身是 3~5 秒一个循环，4 秒换一支不会切到半截。
  final Duration interval;

  /// 默认停留时长。
  static const Duration defaultInterval = Duration(seconds: 4);

  @override
  State<AuthPetIdleCycle> createState() => _AuthPetIdleCycleState();
}

class _AuthPetIdleCycleState extends State<AuthPetIdleCycle> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || widget.set.assets.isEmpty) return;
      setState(() => _index = (_index + 1) % widget.set.assets.length);
    });
  }

  @override
  void didUpdateWidget(covariant AuthPetIdleCycle oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 素材换了（例如登录 / 注册态切换）就回到第一支，避免下标越界。
    if (oldWidget.set.assets.length != widget.set.assets.length) _index = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.set.assets.isEmpty) return const SizedBox.shrink();
    return Transform.scale(
      // 以底边为锚放大：只改「看起来多大」，不改变贴底的位置。
      scale: widget.set.scale,
      alignment: Alignment.bottomCenter,
      child: Image.asset(
        widget.set.assets[_index],
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        cacheWidth: 256,
        filterQuality: FilterQuality.high,
        // 换支时保留上一帧，避免中间出现一帧空白。
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// 登录 / 注册页两套待机素材（与云端 set 一一对应）。
///
/// `scale` 是按**内容宽度**对齐后的实测值（见 [AuthPetIdleSet] 的说明）：
/// 柯基内容宽约 0.70 × 画布、内容高约 0.69 → 150dp 槽位里约 105dp；
/// 2026-11-16 用户口径「好像有点稍微小了」后放大到 1.1（约 115dp，与旧萨摩耶 1.1
/// 同档），以底边为锚，位置不变。
abstract final class AuthPetIdleSets {
  /// 登录态（狗）：柯基扭臀动画（720×720 / 241 帧循环 WebP）自身循环。
  ///
  /// 2026-11-16 用户口径（逐字）：「登录页面顶部的动画换为这个，删除旧的」——
  /// 素材换成 `auth-corgi-wiggle.webp`，旧的萨摩耶登录素材下线。
  /// 同日晚些时候用户口径「好像有点稍微小了」，`scale` 1 → **1.1**。
  static const AuthPetIdleSet corgiLogin = AuthPetIdleSet(
    assets: <String>[PetAssets.authCorgiWiggle],
    scale: 1.1,
  );

  /// 注册态（猫）：英短蓝猫 idle_a / idle_b / idle_c 三连循环。
  static const AuthPetIdleSet britishBlueRegister = AuthPetIdleSet(
    assets: <String>[
      PetAssets.authBritishBlueIdleA,
      PetAssets.authBritishBlueIdleB,
      PetAssets.authBritishBlueIdleC,
    ],
    scale: 1.25,
  );
}
