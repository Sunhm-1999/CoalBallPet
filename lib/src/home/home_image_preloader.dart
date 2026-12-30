import 'dart:async';

import 'package:flutter/widgets.dart';

import '../network/api_transport_types.dart';
import 'home_models.dart';
import 'home_repository.dart';

/// 首页冷启动预取：分两阶段，供 Splash「路由先推 + 图片后台继续预取」使用。
///
/// 1. [fetchPets]：只取 pets 列表（缓存到 [lastPets]，供首页 seed，避免二次拉取）；
/// 2. [precacheFor]：按宠物预取首页头像的两种 cache key
///    （远程图，带 [timeout] 兜底，失败静默，首页走自身图片回退）。
///
/// [prepare] 保留原「取 pets + 选宠物 + 等图片」的组合语义（一次性返回选中宠物）。
final class HomeImagePreloader {
  HomeImagePreloader(
    this.repository, {
    this.timeout = const Duration(milliseconds: 800),
  });

  final HomeRepository repository;
  final Duration timeout;

  /// 最近一次 [fetchPets] 成功取回的完整宠物列表（供 Splash 注入首页做 seed，
  /// 冷启动避免再次拉取 pets 接口）；失败/取消/未执行时为 null。
  List<HomePet>? _lastPets;

  List<HomePet>? get lastPets => _lastPets;

  Future<HomePet?> prepare({
    required BuildContext context,
    required Future<String?> preferredPetId,
    RequestCancellation? cancellation,
  }) => _prepare(
    context: context,
    preferredPetId: preferredPetId,
    cancellation: cancellation,
  );

  /// 第一阶段：只取 pets 列表并缓存；失败返回 null（调用方走首页自身加载）。
  Future<List<HomePet>?> fetchPets({RequestCancellation? cancellation}) async {
    // 每次尝试都清空上轮结果：失败/取消时不得回灌上一会话的旧宠物列表。
    _lastPets = null;
    final petsResult = await repository.getPets(cancellation: cancellation);
    if (cancellation?.isCancelled ?? false) return null;
    switch (petsResult) {
      case HomeFailed<List<HomePet>>():
        return null;
      case HomeSucceeded<List<HomePet>>(:final value):
        if (value.isEmpty) return null;
        _lastPets = List<HomePet>.unmodifiable(value);
        return _lastPets;
    }
  }

  /// 按 [`preferredPetId`] 从 [`pets`] 选定首页宠物（与 prepare 内规则一致）。
  HomePet? preferredPetOf(List<HomePet> pets, String? preferredPetId) {
    if (pets.isEmpty) return null;
    if (preferredPetId == null) return pets.first;
    return pets.where((pet) => pet.petId == preferredPetId).firstOrNull ??
        pets.first;
  }

  /// 第二阶段：预取首页所需图片（不阻塞路由；超时/失败静默）。
  Future<void> precacheFor({
    required BuildContext context,
    required HomePet pet,
    RequestCancellation? cancellation,
  }) async {
    if (!context.mounted || (cancellation?.isCancelled ?? false)) return;
    await _precachePet(context, pet, cancellation: cancellation);
  }

  Future<HomePet?> _prepare({
    required BuildContext context,
    required Future<String?> preferredPetId,
    required RequestCancellation? cancellation,
  }) async {
    final pets = await fetchPets(cancellation: cancellation);
    final preferredPetIdValue = await preferredPetId;
    if (!context.mounted || (cancellation?.isCancelled ?? false)) return null;
    if (pets == null) return null;
    final pet = preferredPetOf(pets, preferredPetIdValue);
    if (pet == null) return null;
    await _precachePet(context, pet, cancellation: cancellation);
    if (!context.mounted || (cancellation?.isCancelled ?? false)) return null;
    return pet;
  }

  Future<void> _precachePet(
    BuildContext context,
    HomePet pet, {
    required RequestCancellation? cancellation,
  }) async {
    final images = <Future<void>>[
      // 宠物卡主体改用包内待机素材（品种待机动画 / 通用兜底立绘）后，首页不再有
      // 远程待机图可预取；这里只预取头部与底部导航共用的 avatarUrl。
      // 宠物卡主体一律用**包内**待机素材（品种专属动画 WebP / 通用狗 / 通用猫，
      // 或通用立绘），不再有远程待机图可预取；头像/底部导航所需 avatarUrl 仍按
      // 原逻辑预取。
      if (pet.avatarUrl case final url? when url.trim().isNotEmpty) ...[
        // The header and bottom nav use independent image cache keys.
        _precache(context, url.trim(), cacheWidth: 192),
        _precache(context, url.trim(), cacheWidth: 108),
      ],
    ];
    if (images.isEmpty) return;
    try {
      await Future.wait(images).timeout(timeout);
    } on TimeoutException {
      // Pet metadata is already ready; the images can load on HomePage.
    }
  }

  Future<void> _precache(
    BuildContext context,
    String url, {
    required int cacheWidth,
  }) async {
    try {
      await precacheImage(
        ResizeImage.resizeIfNeeded(cacheWidth, null, NetworkImage(url)),
        context,
        onError: (_, _) {},
      );
    } on Object {
      // HomePage retries through its normal network image fallback.
    }
  }
}
