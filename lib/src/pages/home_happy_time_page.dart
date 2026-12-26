import 'package:flutter/material.dart';

import '../happy_time/happy_time_models.dart';
import '../happy_time/happy_time_page.dart';
import '../happy_time/happy_time_repository.dart';

/// 快乐时光详情页入口（毛球小屋「快乐时光」卡片点击进入）。
///
/// 页面本体在 [HappyTimePage]（`lib/src/happy_time/`），本文件仅做参数透传，
/// 保证首页卡片与路由语义不变。
class HomeHappyTimePage extends StatelessWidget {
  const HomeHappyTimePage({required this.pets, this.repository, super.key});

  /// 当前家庭宠物（来自首页已加载数据）。
  final List<HappyTimePetOption> pets;

  /// 云回看素材与旧版成片数据源；null 时仍可查看本机保存的回忆。
  final HappyTimeRepository? repository;

  @override
  Widget build(BuildContext context) {
    return HappyTimePage(pets: pets, repository: repository);
  }
}
