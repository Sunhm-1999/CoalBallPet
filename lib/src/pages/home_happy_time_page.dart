import 'package:flutter/material.dart';

import '../happy_time/happy_time_page.dart';

/// 快乐时光详情页入口（毛球小屋「快乐时光」卡片点击进入）。
///
/// 页面本体在 [HappyTimePage]（`lib/src/happy_time/`）。详情页展示数据由页面
/// 自己的 mock 接口提供，首页只负责保留入口与路由语义。
class HomeHappyTimePage extends StatelessWidget {
  const HomeHappyTimePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const HappyTimePage();
  }
}
